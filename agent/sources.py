"""Curated free RSS, Google News RSS, and YouTube Channel RSS sources per category."""

import json
from dataclasses import dataclass
from pathlib import Path
from urllib.parse import quote_plus


CATEGORIES = [
    ("trending", "Trending"),
    ("recent", "Recent"),
    ("gaming_esports", "Gaming & Esports"),
    ("entertainment", "Entertainment"),
    ("comedy", "Comedy"),
    ("podcasts", "Podcasts"),
    ("lifestyle_vlogs_travel", "Lifestyle, Vlogs & Travel"),
    ("tech", "Tech"),
    ("fashion", "Fashion"),
    ("fitness_sports", "Fitness & Sports"),
    ("food_cooking", "Food & Cooking"),
    ("finance_business", "Finance & Business"),
    ("music", "Music"),
    ("science", "Science"),
    ("education_learning", "Education & Learning"),
    ("news_politics", "News & Politics"),
    ("kids_family", "Kids & Family"),
    ("beauty_makeup", "Beauty & Makeup"),
    ("auto_bikes", "Auto & Bikes"),
    ("spirituality_devotional", "Spirituality & Devotional"),
    ("motivation_self_improvement", "Motivation & Self-Improvement"),
    ("movies_tv_anime", "Movies, TV & Anime"),
    ("pets_animals", "Pets & Animals"),
    ("diy_crafts_home", "DIY, Crafts & Home"),
    ("reactions_commentary", "Reactions & Commentary"),
    ("new_budding_creators", "New & Budding Creators"),
]

VALID_CATEGORY_SLUGS = {
    slug for slug, _ in CATEGORIES if slug not in {"trending", "recent"}
}


@dataclass(frozen=True)
class FeedSource:
    name: str
    url: str
    default_category: str
    platform: str  # youtube | web
    kind: str  # outlet_rss | google_news | youtube_rss
    country_code: str = "GLOBAL"
    multi_story: bool = False


def _gnews(query: str) -> str:
    q = quote_plus(query)
    return f"https://news.google.com/rss/search?q={q}&hl=en-US&gl=US&ceid=US:en"


def _yt_rss(channel_id: str) -> str:
    return f"https://www.youtube.com/feeds/videos.xml?channel_id={channel_id}"


# Curated free outlets + Google News RSS queries + YouTube Channel RSS feeds
FEED_SOURCES: list[FeedSource] = [
    # --- Dedicated Creator & Internet Culture Outlets ---
    FeedSource("Tubefilter", "https://www.tubefilter.com/feed/", "entertainment", "web", "outlet_rss"),
    FeedSource("Dexerto", "https://www.dexerto.com/feed/", "gaming_esports", "web", "outlet_rss"),
    FeedSource("Dexerto Entertainment", "https://www.dexerto.com/entertainment/feed/", "entertainment", "web", "outlet_rss"),

    # --- Google News RSS by Niche (Free, aggregates multiple free outlets) ---
    FeedSource("GNews Gaming Creators", _gnews("YouTuber OR streamer OR Twitch OR Kick esports creator"), "gaming_esports", "web", "google_news"),
    FeedSource("GNews Entertainment Creators", _gnews("YouTuber OR TikToker OR Instagram influencer viral news"), "entertainment", "web", "google_news"),
    FeedSource("GNews Comedy Creators", _gnews("standup comedian YouTuber OR sketch comedy creator viral"), "comedy", "web", "google_news"),
    FeedSource("GNews Podcasts", _gnews("podcast host YouTuber Joe Rogan OR Colin and Samir OR creator podcast"), "podcasts", "web", "google_news"),
    FeedSource("GNews Lifestyle & Travel", _gnews("travel vlogger OR lifestyle YouTuber OR family vlogger news"), "lifestyle_vlogs_travel", "web", "google_news"),
    FeedSource("GNews Tech Creators", _gnews("tech YouTuber MKBHD OR Linus Tech Tips OR Mrwhosetheboss"), "tech", "web", "google_news"),
    FeedSource("GNews Fashion & Beauty", _gnews("beauty influencer OR fashion YouTuber OR TikTok makeup creator"), "fashion", "web", "google_news"),
    FeedSource("GNews Fitness & Sports", _gnews("fitness influencer OR YouTuber boxing OR Chris Bumstead OR Sam Sulek"), "fitness_sports", "web", "google_news"),
    FeedSource("GNews Food & Cooking", _gnews("food YouTuber OR TikTok chef OR MrBeast Feastables OR Nick DiGiovanni"), "food_cooking", "web", "google_news"),
    FeedSource("GNews Finance & Business", _gnews("creator economy OR finance YouTuber OR finfluencer business"), "finance_business", "web", "google_news"),
    FeedSource("GNews Music Creators", _gnews("TikTok singer OR YouTube musician viral artist"), "music", "web", "google_news"),
    FeedSource("GNews Science Creators", _gnews("Mark Rober OR Veritasium OR Kurzgesagt OR science YouTuber"), "science", "web", "google_news"),
]


def _load_youtube_channels() -> list[FeedSource]:
    channels_path = Path(__file__).parent / "channels.json"
    if not channels_path.exists():
        return []
    data = json.loads(channels_path.read_text(encoding="utf-8"))
    sources: list[FeedSource] = []
    for item in data:
        cid = (item.get("channel_id") or "").strip()
        if not cid:
            continue
        sources.append(
            FeedSource(
                name=item["name"],
                url=_yt_rss(cid),
                default_category=item.get("category", "entertainment"),
                platform="youtube",
                kind="youtube_rss",
                country_code=item.get("country_code", "GLOBAL"),
                multi_story=bool(item.get("multi_story", False)),
            )
        )
    return sources


FEED_SOURCES.extend(_load_youtube_channels())
