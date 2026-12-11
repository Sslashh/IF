"""Main entrypoint for The Influence Feed AI News Agent."""

import argparse
import os
import random
import re
import time
from concurrent.futures import ThreadPoolExecutor, as_completed
from datetime import datetime, timezone
from email.utils import parsedate_to_datetime
from pathlib import Path
from typing import Any

import feedparser
import httpx
from dotenv import load_dotenv
from youtube_transcript_api import YouTubeTranscriptApi

from db import NewsRepository
from image_extractor import (
    best_youtube_thumbnail,
    extract_rss_image,
    extract_video_frame,
    fetch_og_image,
    get_video_stream_url,
    lookup_creator_avatar,
    resolve_subject_image,
)
from sources import FEED_SOURCES, FeedSource
from summarizer import NewsSummarizer

_YT_ID_RE = re.compile(r"(?:v=|youtu\.be/|/shorts/)([A-Za-z0-9_-]{11})")
_STOP_WORDS = {
    "the", "and", "for", "with", "over", "after", "from", "into", "about",
    "amid", "says", "claims", "new", "top", "viral", "youtube", "creator",
}


def _keywords(text: str) -> set[str]:
    return {
        w.lower()
        for w in re.findall(r"[A-Za-z0-9']+", text or "")
        if len(w) >= 3 and w.lower() not in _STOP_WORDS
    }


def _find_duplicate_story(
    title: str,
    creators: list[str],
    recent_stories: list[dict[str, Any]],
) -> dict[str, Any] | None:
    """Return existing story dict if `title`/`creators` cover the same event."""
    kw_new = _keywords(title)
    if not kw_new:
        return None
    creators_new = {c.strip().lower() for c in creators if c.strip()}

    for row in recent_stories:
        kw_old = _keywords(row.get("title") or "")
        if not kw_old:
            continue
        overlap = kw_new & kw_old
        union = kw_new | kw_old
        jaccard = len(overlap) / len(union) if union else 0.0
        creators_old = {c.strip().lower() for c in (row.get("creators") or []) if c.strip()}
        shared_creator = bool(creators_new & creators_old)
        if jaccard >= 0.50 or (shared_creator and len(overlap) >= 2):
            return row
    return None


def _extract_video_id(entry: Any, url: str) -> str | None:
    vid = entry.get("yt_videoid")
    if vid:
        return str(vid)
    m = _YT_ID_RE.search(url or "")
    return m.group(1) if m else None


def _fetch_youtube_transcript(video_id: str) -> str:
    """Fetch timestamped transcript lines `[123s] text` in English or Hindi."""
    try:
        api = YouTubeTranscriptApi()
        transcript_list = api.list(video_id)
        chosen = None
        for lang in ("en", "en-IN", "en-US", "hi"):
            try:
                chosen = transcript_list.find_transcript([lang])
                break
            except Exception:
                continue
        if chosen is None:
            chosen = next(iter(transcript_list))
        snippets = chosen.fetch()
        lines = []
        for s in snippets:
            start = int(getattr(s, "start", 0) if not isinstance(s, dict) else s.get("start", 0))
            text = (getattr(s, "text", "") if not isinstance(s, dict) else s.get("text", "")).replace("\n", " ").strip()
            if text:
                lines.append(f"[{start}s] {text}")
        return "\n".join(lines)
    except Exception as exc:
        print(f"[WARN] Transcript unavailable for {video_id}: {exc}")
        return ""


def parse_published(entry: Any) -> str:
    for field in ("published", "updated"):
        raw = entry.get(field)
        if raw:
            try:
                dt = parsedate_to_datetime(raw)
                if dt.tzinfo is None:
                    dt = dt.replace(tzinfo=timezone.utc)
                return dt.astimezone(timezone.utc).isoformat()
            except Exception:
                try:
                    dt = datetime.fromisoformat(raw.replace("Z", "+00:00"))
                    return dt.astimezone(timezone.utc).isoformat()
                except Exception:
                    pass
    return datetime.now(timezone.utc).isoformat()


def _fetch_one_feed(src: FeedSource, limit_per_source: int) -> list[tuple[FeedSource, Any, str]]:
    items: list[tuple[FeedSource, Any, str]] = []
    try:
        resp = httpx.get(
            src.url,
            headers={"User-Agent": "TheInfluenceFeedBot/1.0"},
            timeout=8.0,
            follow_redirects=True,
        )
        resp.raise_for_status()
        parsed = feedparser.parse(resp.text)
        for entry in (parsed.entries or [])[:limit_per_source]:
            link = (entry.get("link") or "").strip()
            if link:
                items.append((src, entry, link))
    except Exception:
        pass
    return items


def collect_candidates(limit_per_source: int) -> list[tuple[FeedSource, Any, str]]:
    candidates: list[tuple[FeedSource, Any, str]] = []
    seen_in_run: set[str] = set()

    with ThreadPoolExecutor(max_workers=20) as pool:
        futures = [pool.submit(_fetch_one_feed, src, limit_per_source) for src in FEED_SOURCES]
        for fut in as_completed(futures):
            for src, entry, link in fut.result():
                if link in seen_in_run:
                    continue
                seen_in_run.add(link)
                candidates.append((src, entry, link))
    return candidates


def main() -> None:
    parser = argparse.ArgumentParser(description="Run The Influence Feed AI news agent.")
    parser.add_argument("--limit-per-source", type=int, default=2, help="Max entries per RSS feed")
    parser.add_argument("--max-summarize", type=int, default=30, help="Max new stories to summarize per run")
    parser.add_argument("--dry-run", action="store_true", help="Summarize without writing to Supabase")
    parser.add_argument("--export-only", action="store_true", help="Only export CDN JSON from Supabase")
    args = parser.parse_args()

    load_dotenv(Path(__file__).parent / ".env")
    gemini_key = os.environ["GEMINI_API_KEY"]
    supabase_url = os.environ["SUPABASE_URL"]
    supabase_service_key = os.environ["SUPABASE_SERVICE_ROLE_KEY"]

    repo = NewsRepository(supabase_url, supabase_service_key)
    cdn_dir = Path(__file__).resolve().parent.parent / "cdn_feeds"

    if args.export_only:
        repo.export_cdn_feeds(cdn_dir)
        print(f"[OK] Exported CDN JSON feeds to {cdn_dir}")
        return

    print("[1/4] Collecting RSS & YouTube feed candidates...")
    candidates = collect_candidates(args.limit_per_source)
    print(f"      Found {len(candidates)} unique URLs across {len(FEED_SOURCES)} sources.")

    existing_urls = repo.get_existing_urls([link for _, _, link in candidates])
    fresh = [(s, e, link) for (s, e, link) in candidates if link not in existing_urls]

    # Interleave candidates round-robin across categories (with multi_story first)
    # so every category (Food, Fashion, Music, Science, etc.) gets covered each run.
    multi = [item for item in fresh if item[0].multi_story]
    by_cat: dict[str, list[tuple[FeedSource, Any, str]]] = {}
    for item in fresh:
        if not item[0].multi_story:
            by_cat.setdefault(item[0].default_category, []).append(item)
    # Prefer direct outlet_rss & youtube_rss (with verified thumbnails) over google_news,
    # shuffling within each tier so every run pulls from different creators.
    for bucket in by_cat.values():
        random.shuffle(bucket)
        bucket.sort(key=lambda item: 1 if item[0].kind == "google_news" else 0)
    interleaved: list[tuple[FeedSource, Any, str]] = list(multi)
    buckets = list(by_cat.values())
    idx_b = 0
    while buckets:
        bucket = buckets[idx_b % len(buckets)]
        interleaved.append(bucket.pop(0))
        if not bucket:
            buckets.pop(idx_b % len(buckets))
        else:
            idx_b += 1
    fresh = interleaved
    print(f"[2/4] {len(fresh)} new items after DB deduplication (processing up to {args.max_summarize}).")

    summarizer = NewsSummarizer(api_key=gemini_key)
    recent_stories = repo.get_recent_stories(hours=72)
    cards_to_save: list[dict[str, Any]] = []

    with httpx.Client(timeout=8.0, follow_redirects=True) as http_client:
        for idx, (src, entry, link) in enumerate(fresh[: args.max_summarize], start=1):
            raw_title = (entry.get("title") or "").strip()
            raw_body = entry.get("summary") or entry.get("description") or ""

            if src.multi_story:
                vid = _extract_video_id(entry, link)
                if not vid or repo.has_video_stories(vid):
                    print(f"  - [{idx}] Already extracted multi-story video: {raw_title[:55]}")
                    continue
                transcript = _fetch_youtube_transcript(vid)
                if not transcript and len(raw_body.strip()) < 80:
                    print(f"  - [{idx}] No transcript/chapters yet for {src.name}: {raw_title[:50]}")
                    continue
                stories = []
                for attempt in range(2):
                    try:
                        stories = summarizer.summarize_multi_story(
                            video_title=raw_title,
                            description=raw_body,
                            transcript_text=transcript,
                            source_name=src.name,
                            default_country=src.country_code,
                        )
                        break
                    except Exception as exc:
                        msg = str(exc)
                        if attempt == 0 and (
                            "429" in msg
                            or "503" in msg
                            or "RESOURCE_EXHAUSTED" in msg
                            or isinstance(exc, ValueError)
                        ):
                            time.sleep(12 if "429" in msg else 4)
                            continue
                        print(f"[WARN] Multi-story failed ({src.name}): {exc}")
                        break
                time.sleep(4.2)
                pub = parse_published(entry)
                stream_url = None
                for s_idx, card in enumerate(stories):
                    ts = card.timestamp_seconds or 0
                    story_url = f"https://www.youtube.com/watch?v={vid}&t={ts}s" if ts > 0 else f"https://www.youtube.com/watch?v={vid}#story={s_idx + 1}"
                    story_thumb = resolve_subject_image(http_client, card.creators, card.title)
                    if not story_thumb:
                        if stream_url is None:
                            stream_url = get_video_stream_url(vid) or ""
                        if stream_url:
                            frame_bytes = extract_video_frame(stream_url, ts + 6)
                            if frame_bytes:
                                story_thumb = repo.upload_frame_bytes(f"frames/{vid}_{ts}.jpg", frame_bytes)
                    if not story_thumb:
                        print(f"  - [{idx}.{s_idx + 1}] Skipped (no verified thumbnail): {card.title}")
                        continue
                    dup = _find_duplicate_story(card.title, card.creators, recent_stories)
                    if dup:
                        repo.boost_viral_score(dup["id"], int(dup.get("viral_score") or 50) + 8)
                        print(f"  ~ [{idx}.{s_idx + 1}] Merged duplicate -> boosted: {dup['title'][:45]}")
                        continue
                    record = {
                        "title": card.title,
                        "summary": card.summary,
                        "category": card.category,
                        "creators": card.creators,
                        "platform": "youtube",
                        "image_url": story_thumb,
                        "source_name": src.name,
                        "source_url": story_url,
                        "viral_score": card.viral_score,
                        "country_code": card.country_code,
                        "region": card.region,
                        "published_at": pub,
                    }
                    cards_to_save.append(record)
                    recent_stories.append(record)
                    print(f"  + [{idx}.{s_idx + 1}] ({card.category}, {len(card.summary.split())}w, t={ts}s) {card.title}")
                continue
            card = None
            for attempt in range(2):
                try:
                    card = summarizer.summarize(
                        raw_title=raw_title,
                        raw_text=raw_body,
                        source_name=src.name,
                        default_category=src.default_category,
                        default_platform=src.platform,
                        kind=src.kind,
                    )
                    break
                except Exception as exc:
                    msg = str(exc)
                    if attempt == 0 and ("429" in msg or "503" in msg or "RESOURCE_EXHAUSTED" in msg):
                        wait_s = 12 if "429" in msg else 4
                        print(f"[RETRY] Rate/demand limit on {src.name}, waiting {wait_s}s...")
                        time.sleep(wait_s)
                        continue
                    print(f"[WARN] Summarize failed ({src.name}): {exc}")
                    break

            # Respect Gemini free-tier 15 RPM limit (~4.2s per request)
            time.sleep(4.2)

            if not card:
                print(f"  - [{idx}] Skipped: {raw_title[:60]}")
                continue

            image_url = extract_rss_image(entry, link)
            if not image_url:
                image_url = fetch_og_image(http_client, link)
            if not image_url:
                image_url = resolve_subject_image(http_client, card.creators, card.title)
            if not image_url:
                print(f"  - [{idx}] Skipped (no verified thumbnail): {card.title}")
                continue
            dup = _find_duplicate_story(card.title, card.creators, recent_stories)
            if dup:
                if dup.get("id"):
                    repo.boost_viral_score(dup["id"], int(dup.get("viral_score") or 50) + 8)
                print(f"  ~ [{idx}] Merged duplicate -> boosted: {dup['title'][:45]}")
                continue

            record = {
                "title": card.title,
                "summary": card.summary,
                "category": card.category,
                "creators": card.creators,
                "platform": card.platform,
                "image_url": image_url,
                "source_name": src.name,
                "source_url": link,
                "viral_score": card.viral_score,
                "country_code": card.country_code,
                "region": card.region,
                "published_at": parse_published(entry),
            }
            cards_to_save.append(record)
            recent_stories.append(record)
            wc = len(card.summary.split())
            print(f"  + [{idx}] ({card.category}, {wc}w, score={card.viral_score}) {card.title}")

    if args.dry_run:
        print(f"[DRY RUN] Would save {len(cards_to_save)} cards.")
        return

    saved = repo.upsert_cards(cards_to_save)
    pruned = repo.prune_old_cards(days=30)
    print(f"[3/4] Saved {saved} new cards to Supabase (pruned {pruned} >30d old).")
    repo.export_cdn_feeds(cdn_dir)
    print(f"[4/4] Exported CDN JSON feeds to {cdn_dir}.")


if __name__ == "__main__":
    main()
