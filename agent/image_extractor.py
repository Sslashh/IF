"""Extract thumbnail / og:image / creator avatar / video frame URLs."""

import json
import re
import subprocess
import tempfile
from pathlib import Path
from typing import Any
import httpx
from bs4 import BeautifulSoup

_YT_ID_RE = re.compile(r"(?:v=|youtu\.be/|/shorts/)([A-Za-z0-9_-]{11})")
_HEADERS = {
    "User-Agent": (
        "Mozilla/5.0 (Windows NT 10.0; Win64; x64) "
        "AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0.0.0 Safari/537.36"
    )
}
_WIKI_HEADERS = {
    "User-Agent": "InfluenceFeedBot/1.0 (https://influencefeed.local; contact@influencefeed.local) httpx/0.27"
}
_YT_SEARCH_AVATAR_RE = re.compile(r'(?:https?:)?//yt3\.(?:googleusercontent|ggpht)\.com/[^"\'\\]+')
_AVATARS_CACHE: dict[str, str] | None = None


def lookup_creator_avatar(creators: list[str], source_name: str = "") -> str | None:
    """Fallback: return 900x900 creator avatar URL from creator_avatars.json."""
    global _AVATARS_CACHE
    if _AVATARS_CACHE is None:
        p = Path(__file__).parent / "creator_avatars.json"
        _AVATARS_CACHE = json.loads(p.read_text(encoding="utf-8")) if p.exists() else {}

    candidates = [*creators, source_name]
    for name in candidates:
        key = name.strip().lower()
        if not key:
            continue
        if key in _AVATARS_CACHE:
            return _AVATARS_CACHE[key]
        for k, url in _AVATARS_CACHE.items():
            if len(key) >= 4 and (key in k or k in key):
                return url
    return None


def best_youtube_thumbnail(yt_id: str) -> str:
    """Return highest-resolution available YouTube thumbnail (1280x720 preferred)."""
    candidates = [
        f"https://i.ytimg.com/vi/{yt_id}/maxresdefault.jpg",
        f"https://i.ytimg.com/vi/{yt_id}/sddefault.jpg",
        f"https://i.ytimg.com/vi/{yt_id}/hqdefault.jpg",
    ]
    try:
        with httpx.Client(timeout=4.0) as client:
            for url in candidates[:2]:
                r = client.head(url)
                if r.status_code == 200:
                    return url
    except Exception:
        pass
    return candidates[-1]


def extract_rss_image(entry: Any, url: str) -> str | None:
    """Try extracting an image URL directly from an RSS/Atom entry."""
    yt_id = entry.get("yt_videoid")
    if not yt_id and url:
        m = _YT_ID_RE.search(url)
        if m:
            yt_id = m.group(1)
    if yt_id:
        return best_youtube_thumbnail(yt_id)

    thumbs = entry.get("media_thumbnail")
    if thumbs and isinstance(thumbs, list):
        for t in thumbs:
            if t.get("url"):
                return t["url"]

    media_content = entry.get("media_content")
    if media_content and isinstance(media_content, list):
        for m in media_content:
            if m.get("url") and ("image" in (m.get("type") or "image")):
                return m["url"]

    for enc in entry.get("enclosures", []) or []:
        if enc.get("href") and "image" in (enc.get("type") or ""):
            return enc["href"]

    html = entry.get("summary") or ""
    if html:
        soup = BeautifulSoup(html, "html.parser")
        img = soup.find("img")
        if img and img.get("src") and img["src"].startswith("http"):
            return img["src"]

    return None


def fetch_og_image(client: httpx.Client, url: str) -> str | None:
    """Fallback: decode Google News links if needed, then fetch og:image/twitter:image."""
    target_url = url
    if "news.google.com/rss/articles/" in url:
        try:
            from googlenewsdecoder import new_decoderv1

            decoded = new_decoderv1(url, interval=0.5)
            if decoded.get("status") and decoded.get("decoded_url"):
                target_url = decoded["decoded_url"]
        except Exception:
            pass

    try:
        resp = client.get(target_url, headers=_HEADERS, follow_redirects=True, timeout=6.0)
        if resp.status_code >= 400:
            return None
        soup = BeautifulSoup(resp.text[:80_000], "html.parser")
        for attr, key in (("property", "og:image"), ("name", "twitter:image")):
            tag = soup.find("meta", attrs={attr: key})
            if tag and tag.get("content") and tag["content"].startswith("http"):
                return tag["content"]
    except Exception:
        return None
    return None


def search_youtube_avatar(client: httpx.Client, creator_name: str) -> str | None:
    """Live 1-request fallback to find a creator's 900x900 YouTube avatar."""
    if not creator_name or len(creator_name.strip()) < 2:
        return None
    try:
        from urllib.parse import quote_plus

        url = f"https://www.youtube.com/results?search_query={quote_plus(creator_name)}&sp=EgIQAg%3D%3D"
        r = client.get(url, headers=_HEADERS, timeout=8.0, follow_redirects=True)
        m = _YT_SEARCH_AVATAR_RE.search(r.text)
        if m:
            url_found = m.group(0)
            if url_found.startswith("//"):
                url_found = "https:" + url_found
            return re.sub(r"=s\d+-", "=s900-", url_found)
    except Exception:
        pass
    return None


def fetch_wikipedia_image(client: httpx.Client, topic: str) -> str | None:
    """Free, no-key Wikipedia Search + PageImages API lookup for public figures/brands/topics."""
    if not topic or len(topic.strip()) < 2:
        return None
    try:
        r = client.get(
            "https://en.wikipedia.org/w/api.php",
            params={
                "action": "query",
                "generator": "search",
                "gsrsearch": topic.strip(),
                "gsrlimit": 1,
                "prop": "pageimages",
                "pithumbsize": 800,
                "format": "json",
            },
            headers=_WIKI_HEADERS,
            timeout=6.0,
            follow_redirects=True,
        )
        if r.status_code == 200:
            pages = (r.json().get("query") or {}).get("pages") or {}
            for page in pages.values():
                thumb = (page.get("thumbnail") or {}).get("source")
                if thumb and thumb.startswith("http"):
                    return thumb
    except Exception:
        pass
    return None


_SKIP_IMAGE_DOMAINS = (
    "shutterstock",
    "istockphoto",
    "alamy",
    "gettyimages",
    "123rf",
    "depositphotos",
    "dreamstime",
    "apollo247",
    "1mg.com",
    "pharmeasy",
    "etsy.com",
    "etsystatic",
    "amazon.",
    "flipkart",
    "pinterest",
    "pinimg",
    "freepik",
    "artstation",
)


def search_headline_image(client: httpx.Client, headline: str) -> str | None:
    """Search Bing Images by headline and strictly verify caption/URL relevance to avoid wrong thumbnails."""
    if not headline or len(headline.strip()) < 6:
        return None
    try:
        from urllib.parse import quote_plus

        # Extract meaningful subject keywords (skip short stop words)
        stop = {"the", "and", "for", "with", "over", "after", "from", "into", "about", "amid", "says", "claims", "new", "top"}
        keywords = [
            w.lower()
            for w in re.findall(r"[A-Za-z0-9']+", headline)
            if len(w) >= 3 and w.lower() not in stop
        ]
        if len(keywords) < 2:
            return None

        q = quote_plus(f"{headline.strip()} news")
        r = client.get(
            f"https://www.bing.com/images/search?q={q}&qft=+filterui:imagesize-large",
            headers=_HEADERS,
            timeout=8.0,
            follow_redirects=True,
        )
        # Extract pairs of (murl, t) where t is Bing's caption/title for the image
        pairs = re.findall(
            r'murl&quot;:&quot;(https?://[^&]+?)&quot;.*?&quot;t&quot;:&quot;([^&]*?)&quot;',
            r.text,
            flags=re.DOTALL,
        )
        for url, caption in pairs[:10]:
            low = url.lower()
            if any(w in low for w in _SKIP_IMAGE_DOMAINS):
                continue
            haystack = f"{caption} {url}".lower()
            matches = sum(1 for kw in keywords if kw in haystack)
            # Require at least 2 headline keywords to appear in the image's caption/URL
            if matches < 2:
                continue
            try:
                head = client.get(url, headers=_HEADERS, timeout=5.0, follow_redirects=True)
                ct = (head.headers.get("content-type") or "").lower()
                if head.status_code == 200 and ct.startswith("image/") and len(head.content) > 10_000:
                    return url
            except Exception:
                continue
    except Exception:
        pass
    return None


def resolve_subject_image(
    client: httpx.Client, creators: list[str], fallback_title: str = ""
) -> str | None:
    """Pick the story subject's own photo (creator avatar -> YouTube search -> Wikipedia -> headline image search)."""
    avatar = lookup_creator_avatar(creators)
    if avatar:
        return avatar

    for name in creators:
        yt_img = search_youtube_avatar(client, name)
        if yt_img:
            return yt_img
        img = fetch_wikipedia_image(client, name)
        if img:
            return img

    if fallback_title:
        return search_headline_image(client, fallback_title)

    return None


def get_video_stream_url(video_id: str) -> str | None:
    """Resolve direct <=720p video stream URL via yt-dlp (no full download)."""
    try:
        import yt_dlp

        ydl_opts = {
            "quiet": True,
            "no_warnings": True,
            "format": "bestvideo[height<=720][ext=mp4]/bestvideo[height<=720]/best[height<=720]/best",
            "noplaylist": True,
        }
        with yt_dlp.YoutubeDL(ydl_opts) as ydl:
            info = ydl.extract_info(
                f"https://www.youtube.com/watch?v={video_id}", download=False
            )
            if info.get("url"):
                return info["url"]
            for fmt in reversed(info.get("formats") or []):
                if fmt.get("vcodec") != "none" and fmt.get("url"):
                    return fmt["url"]
            return None
    except Exception as exc:
        print(f"[WARN] yt-dlp stream resolve failed for {video_id}: {exc}")
        return None


def extract_video_frame(stream_url: str, timestamp_seconds: int) -> bytes | None:
    """Seek directly to timestamp_seconds + 8s and extract a single JPEG frame."""
    try:
        import imageio_ffmpeg

        ffmpeg_exe = imageio_ffmpeg.get_ffmpeg_exe()
        seek_sec = max(1, int(timestamp_seconds) + 8)
        with tempfile.NamedTemporaryFile(suffix=".jpg", delete=False) as tmp:
            out_path = Path(tmp.name)

        cmd = [
            ffmpeg_exe,
            "-y",
            "-ss",
            str(seek_sec),
            "-i",
            stream_url,
            "-frames:v",
            "1",
            "-q:v",
            "2",
            str(out_path),
        ]
        res = subprocess.run(cmd, capture_output=True, timeout=20)
        if res.returncode == 0 and out_path.exists() and out_path.stat().st_size > 1000:
            data = out_path.read_bytes()
            out_path.unlink(missing_ok=True)
            return data
        out_path.unlink(missing_ok=True)
    except Exception as exc:
        print(f"[WARN] ffmpeg frame extract failed at {timestamp_seconds}s: {exc}")
    return None
