"""Mirror all channels.json creator avatars into Supabase Storage (`creators/<channel_id>.jpg`)
so every listed creator has a permanent, zero-429, CORS-friendly ultimate fallback image.
"""

import asyncio
import json
import os
from pathlib import Path

import httpx
from dotenv import load_dotenv
from supabase import create_client

_HEADERS = {
    "User-Agent": (
        "Mozilla/5.0 (Windows NT 10.0; Win64; x64) "
        "AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0.0.0 Safari/537.36"
    )
}


async def download_avatar(
    client: httpx.AsyncClient, sem: asyncio.Semaphore, ch: dict
) -> tuple[str, bytes | None]:
    cid = ch.get("channel_id", "")
    url = ch.get("avatar_url") or ""
    if not cid or not url or "supabase.co" in url:
        return cid, None
    async with sem:
        try:
            r = await client.get(url, headers=_HEADERS, timeout=10.0)
            if r.status_code == 200 and len(r.content) > 500:
                return cid, r.content
        except Exception:
            pass
    return cid, None


async def main() -> None:
    base = Path(__file__).parent
    load_dotenv(base / ".env")
    sb = create_client(os.environ["SUPABASE_URL"], os.environ["SUPABASE_SERVICE_ROLE_KEY"])

    channels_path = base / "channels.json"
    avatars_path = base / "creator_avatars.json"
    channels = json.loads(channels_path.read_text(encoding="utf-8"))

    sem = asyncio.Semaphore(20)
    async with httpx.AsyncClient(follow_redirects=True) as client:
        downloads = await asyncio.gather(*(download_avatar(client, sem, c) for c in channels))

    uploaded = 0
    url_by_cid: dict[str, str] = {}
    for cid, data in downloads:
        if not data:
            continue
        key = f"creators/{cid}.jpg"
        try:
            sb.storage.from_("creator-avatars").upload(
                key, data, {"content-type": "image/jpeg", "upsert": "true"}
            )
            url_by_cid[cid] = sb.storage.from_("creator-avatars").get_public_url(key)
            uploaded += 1
        except Exception as exc:
            print(f"[WARN] Upload failed for {cid}: {exc}")

    avatars_map: dict[str, str] = {}
    for c in channels:
        cid = c.get("channel_id", "")
        if cid in url_by_cid:
            c["avatar_url"] = url_by_cid[cid]
        if c.get("avatar_url"):
            avatars_map[c["name"].strip().lower()] = c["avatar_url"]

    channels_path.write_text(json.dumps(channels, ensure_ascii=False, indent=2), encoding="utf-8")
    avatars_path.write_text(json.dumps(avatars_map, ensure_ascii=False, indent=2), encoding="utf-8")
    print(f"Uploaded {uploaded} creator avatars -> {len(avatars_map)} permanent fallback URLs saved.")


if __name__ == "__main__":
    asyncio.run(main())
