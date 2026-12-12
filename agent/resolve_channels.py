"""Resolve YouTube channel IDs from creators_seed.csv into channels.json (free, no API key)."""

import asyncio
import csv
import json
import re
from pathlib import Path
from urllib.parse import quote_plus

import httpx

CATEGORY_MAP = {
    "Trending": "entertainment",
    "Gaming & Esports": "gaming_esports",
    "Entertainment": "entertainment",
    "Podcasts": "podcasts",
    "Lifestyle, Vlogs & Travel": "lifestyle_vlogs_travel",
    "Tech": "tech",
    "Fashion": "fashion",
    "Fitness & Sports": "fitness_sports",
    "Food & Cooking": "food_cooking",
    "Finance & Business": "finance_business",
    "Music": "music",
    "Science": "science",
    "Education & Learning": "education_learning",
    "News & Politics": "news_politics",
    "Kids & Family": "kids_family",
    "Beauty & Makeup": "beauty_makeup",
    "Auto & Bikes": "auto_bikes",
    "Spirituality & Devotional": "spirituality_devotional",
    "Motivation & Self-Improvement": "motivation_self_improvement",
    "Movies, TV & Anime": "movies_tv_anime",
    "Pets & Animals": "pets_animals",
    "DIY, Crafts & Home": "diy_crafts_home",
    "Reactions & Commentary": "reactions_commentary",
    "New & Budding Creators": "new_budding_creators",
}

_CHANNEL_ID_RE = re.compile(r'"channelRenderer":\{"channelId":"(UC[A-Za-z0-9_-]{22})"')
_HEADERS = {
    "User-Agent": (
        "Mozilla/5.0 (Windows NT 10.0; Win64; x64) "
        "AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0.0.0 Safari/537.36"
    ),
    "Accept-Language": "en-US,en;q=0.9",
}


async def resolve_one(
    client: httpx.AsyncClient, sem: asyncio.Semaphore, row: dict[str, str]
) -> dict | None:
    name = row["channel_name"].strip()
    cat = CATEGORY_MAP.get(row["category"].strip(), "entertainment")
    country_code = "IN" if row["region"].strip().upper() == "IN" else "GLOBAL"
    url = f"https://www.youtube.com/results?search_query={quote_plus(name)}&sp=EgIQAg%3D%3D"

    async with sem:
        try:
            resp = await client.get(url, headers=_HEADERS, timeout=12.0)
            m = _CHANNEL_ID_RE.search(resp.text)
            if not m:
                return None
            return {
                "name": name,
                "channel_id": m.group(1),
                "category": cat,
                "country_code": country_code,
                "rank": int(row.get("rank") or 99),
                "multi_story": False,
            }
        except Exception:
            return None


async def main() -> None:
    import argparse

    parser = argparse.ArgumentParser()
    parser.add_argument("--csv", default="creators_seed.csv")
    args = parser.parse_args()

    base = Path(__file__).parent
    csv_path = base / args.csv
    out_path = base / "channels.json"

    existing = json.loads(out_path.read_text(encoding="utf-8")) if out_path.exists() else []
    by_id: dict[str, dict] = {c["channel_id"]: c for c in existing if c.get("channel_id")}

    with csv_path.open("r", encoding="utf-8-sig") as f:
        rows = list(csv.DictReader(f))

    # Deduplicate by (name, mapped_category) before querying
    seen_names: set[str] = set()
    unique_rows: list[dict[str, str]] = []
    for r in rows:
        key = r["channel_name"].strip().lower()
        if key not in seen_names:
            seen_names.add(key)
            unique_rows.append(r)

    print(f"Resolving {len(unique_rows)} unique creators from {len(rows)} CSV rows...")
    sem = asyncio.Semaphore(16)
    async with httpx.AsyncClient(follow_redirects=True) as client:
        results = await asyncio.gather(*(resolve_one(client, sem, r) for r in unique_rows))

    resolved = 0
    failed: list[str] = []
    for r, res in zip(unique_rows, results):
        if res:
            prev = by_id.get(res["channel_id"], {})
            if prev.get("avatar_url"):
                res["avatar_url"] = prev["avatar_url"]
            if prev.get("multi_story"):
                res["multi_story"] = prev["multi_story"]
            by_id[res["channel_id"]] = res
            resolved += 1
        else:
            failed.append(r["channel_name"])

    merged = sorted(by_id.values(), key=lambda x: (x.get("country_code", "GLOBAL"), x["category"], x.get("rank", 99)))
    out_path.write_text(json.dumps(merged, ensure_ascii=False, indent=2), encoding="utf-8")
    print(f"Resolved {resolved}/{len(unique_rows)} creators -> saved {len(merged)} total channels to channels.json")
    if failed:
        print(f"Failed ({len(failed)}): {', '.join(failed[:15])}")


if __name__ == "__main__":
    asyncio.run(main())
