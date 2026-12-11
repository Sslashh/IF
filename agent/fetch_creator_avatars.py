"""Fetch official 900x900 YouTube creator avatar URLs for channels.json (free, no API key)."""

import asyncio
import json
import re
from pathlib import Path

import httpx

_AVATAR_RE = re.compile(r'https://yt3\.googleusercontent\.com/[^"\'\\]+')
_HEADERS = {
    "User-Agent": (
        "Mozilla/5.0 (Windows NT 10.0; Win64; x64) "
        "AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0.0.0 Safari/537.36"
    )
}


async def fetch_avatar(
    client: httpx.AsyncClient, sem: asyncio.Semaphore, ch: dict
) -> tuple[str, str | None]:
    cid = ch.get("channel_id", "")
    url = f"https://www.youtube.com/channel/{cid}"
    async with sem:
        try:
            r = await client.get(url, headers=_HEADERS, timeout=12.0)
            m = _AVATAR_RE.search(r.text)
            if m:
                img = m.group(0)
                # Ensure high-res 900x900
                img = re.sub(r"=s\d+-", "=s900-", img)
                return cid, img
        except Exception:
            pass
    return cid, None


async def main() -> None:
    base = Path(__file__).parent
    channels_path = base / "channels.json"
    avatars_path = base / "creator_avatars.json"

    channels = json.loads(channels_path.read_text(encoding="utf-8"))
    existing_avatars: dict[str, str] = (
        json.loads(avatars_path.read_text(encoding="utf-8"))
        if avatars_path.exists()
        else {}
    )

    to_fetch = [c for c in channels if not c.get("avatar_url")]
    print(f"Fetching avatars for {len(to_fetch)}/{len(channels)} channels...")

    sem = asyncio.Semaphore(20)
    async with httpx.AsyncClient(follow_redirects=True) as client:
        results = await asyncio.gather(*(fetch_avatar(client, sem, c) for c in to_fetch))

    by_cid = {cid: img for cid, img in results if img}
    for c in channels:
        cid = c.get("channel_id", "")
        if cid in by_cid:
            c["avatar_url"] = by_cid[cid]
        if c.get("avatar_url"):
            existing_avatars[c["name"].strip().lower()] = c["avatar_url"]

    channels_path.write_text(json.dumps(channels, ensure_ascii=False, indent=2), encoding="utf-8")
    avatars_path.write_text(json.dumps(existing_avatars, ensure_ascii=False, indent=2), encoding="utf-8")
    print(f"Saved {len(by_cid)} new avatars -> {len(existing_avatars)} entries in creator_avatars.json")


if __name__ == "__main__":
    asyncio.run(main())
