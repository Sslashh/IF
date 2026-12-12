"""Supabase persistence and CDN-ready paginated JSON feed exporter."""

import hashlib
import json
from datetime import datetime, timedelta, timezone
from pathlib import Path
from typing import Any

import httpx
from supabase import Client, create_client

from sources import CATEGORIES


class NewsRepository:
    def __init__(self, url: str, service_key: str) -> None:
        self.client: Client = create_client(url, service_key)

    def get_existing_urls(self, urls: list[str]) -> set[str]:
        """Return subset of `urls` already present in `news_cards`."""
        if not urls:
            return set()
        existing: set[str] = set()
        # Query in chunks to keep URL query params compact
        for i in range(0, len(urls), 40):
            chunk = urls[i : i + 40]
            res = (
                self.client.table("news_cards")
                .select("source_url")
                .in_("source_url", chunk)
                .execute()
            )
            for row in res.data or []:
                existing.add(row["source_url"])
        return existing

    def has_video_stories(self, video_id: str) -> bool:
        """Check if any story (base or &t=...s) already exists for a YouTube video_id."""
        res = (
            self.client.table("news_cards")
            .select("id")
            .ilike("source_url", f"%watch?v={video_id}%")
            .limit(1)
            .execute()
        )
        return bool(res.data)

    def get_recent_stories(self, hours: int = 72) -> list[dict[str, Any]]:
        """Fetch recent stories for cross-source duplicate detection."""
        cutoff = (datetime.now(timezone.utc) - timedelta(hours=hours)).isoformat()
        res = (
            self.client.table("news_cards")
            .select("id,title,creators,viral_score")
            .gte("published_at", cutoff)
            .execute()
        )
        return res.data or []

    def boost_viral_score(self, card_id: str, new_score: int) -> None:
        self.client.table("news_cards").update({"viral_score": min(100, new_score)}).eq("id", card_id).execute()

    def prune_old_cards(self, days: int = 30) -> int:
        """Delete stories older than `days` to keep free-tier storage lean."""
        cutoff = (datetime.now(timezone.utc) - timedelta(days=days)).isoformat()
        res = self.client.table("news_cards").delete().lt("published_at", cutoff).execute()
        return len(res.data or [])

    def _mirror_yt3_if_needed(self, url: str | None) -> str | None:
        """Mirror external image URLs (anything except i.ytimg.com / supabase.co) to Supabase Storage."""
        if not url or any(h in url for h in ("i.ytimg.com", "supabase.co")):
            return url
        try:
            key = hashlib.sha1(url.encode("utf-8")).hexdigest()[:16] + ".jpg"
            hdrs = (
                {"User-Agent": "InfluenceFeedBot/1.0 (https://influencefeed.local; contact@influencefeed.local) httpx/0.27"}
                if "wikimedia.org" in url
                else {
                    "User-Agent": (
                        "Mozilla/5.0 (Windows NT 10.0; Win64; x64) "
                        "AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0.0.0 Safari/537.36"
                    )
                }
            )
            resp = httpx.get(
                url,
                headers=hdrs,
                timeout=8.0,
                follow_redirects=True,
            )
            if resp.status_code == 200 and resp.content:
                ct = resp.headers.get("content-type", "image/jpeg").split(";")[0]
                self.client.storage.from_("creator-avatars").upload(
                    key, resp.content, {"content-type": ct, "upsert": "true"}
                )
                return self.client.storage.from_("creator-avatars").get_public_url(key)
        except Exception:
            pass
        return url

    def upload_frame_bytes(self, key: str, data: bytes) -> str | None:
        """Upload raw JPEG frame bytes to Supabase Storage and return public URL."""
        try:
            self.client.storage.from_("creator-avatars").upload(
                key, data, {"content-type": "image/jpeg", "upsert": "true"}
            )
            return self.client.storage.from_("creator-avatars").get_public_url(key)
        except Exception as exc:
            print(f"[WARN] Storage upload failed for {key}: {exc}")
            return None

    def upsert_cards(self, cards: list[dict[str, Any]]) -> int:
        """Insert or update cards by unique `source_url`."""
        if not cards:
            return 0
        for c in cards:
            c["image_url"] = self._mirror_yt3_if_needed(c.get("image_url"))
        res = (
            self.client.table("news_cards")
            .upsert(cards, on_conflict="source_url")
            .execute()
        )
        return len(res.data or [])

    def export_cdn_feeds(self, output_dir: Path, page_size: int = 25, max_pages: int = 4) -> None:
        """Export lightweight paginated JSON per category for edge CDN hosting."""
        output_dir.mkdir(parents=True, exist_ok=True)
        manifest: dict[str, Any] = {"categories": []}

        for slug, label in CATEGORIES:
            limit = page_size * max_pages
            query = self.client.table("news_cards").select(
                "id,title,summary,category,creators,platform,image_url,source_name,source_url,viral_score,country_code,region,published_at"
            )
            if slug == "recent":
                query = query.order("created_at", desc=True).order("published_at", desc=True)
            elif slug == "trending":
                query = query.order("published_at", desc=True).order("viral_score", desc=True)
            else:
                query = query.eq("category", slug).order("published_at", desc=True)

            rows = (query.limit(limit).execute()).data or []
            total_pages = max(1, (len(rows) + page_size - 1) // page_size)

            for page_idx in range(total_pages):
                chunk = rows[page_idx * page_size : (page_idx + 1) * page_size]
                page_file = output_dir / f"{slug}_{page_idx + 1}.json"
                page_file.write_text(
                    json.dumps(
                        {
                            "category": slug,
                            "page": page_idx + 1,
                            "has_more": page_idx + 1 < total_pages,
                            "items": chunk,
                        },
                        ensure_ascii=False,
                    ),
                    encoding="utf-8",
                )

            manifest["categories"].append(
                {"slug": slug, "label": label, "total_items": len(rows), "pages": total_pages}
            )

        (output_dir / "manifest.json").write_text(
            json.dumps(manifest, ensure_ascii=False, indent=2), encoding="utf-8"
        )
