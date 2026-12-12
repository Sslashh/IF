"""AI summarizer & categorizer using Google Gemini (<=60 words, strict JSON)."""

import json
import re
from dataclasses import dataclass
from typing import Optional

from google import genai
from google.genai import types

from sources import VALID_CATEGORY_SLUGS


@dataclass
class SummarizedCard:
    title: str
    summary: str
    category: str
    creators: list[str]
    platform: str
    viral_score: int
    country_code: str
    region: str | None
    timestamp_seconds: int | None = None


_SYSTEM_PROMPT = """You are an editor for "The Influence Feed", an Inshorts-style news app exclusively about social media personalities, YouTubers, streamers, podcasters, and digital creators.

Given a raw RSS news item or YouTube channel upload, decide:
1. Is this relevant to a social media personality, creator, streamer, or influencer?
   - Accept: creator news, drama, collabs, milestones, brand launches, controversies, or notable new uploads/episodes from major creators.
   - Reject (`relevant: false`): generic movie/TV/sports news without a social media creator, unrelated corporate tech news, or spam/ads.
2. Rewrite the story in neutral, crisp, factual prose of **45 to 60 words** (aim for 50-58 words across 3-4 informative sentences, never exceeding 60 words). Never copy-paste sentences verbatim.
3. Write a punchy headline (<= 12 words).
4. Pick EXACTLY ONE category slug from:
   gaming_esports, entertainment, comedy, podcasts, lifestyle_vlogs_travel, tech, fashion, fitness_sports, food_cooking, finance_business, music, science, education_learning, news_politics, kids_family, beauty_makeup, auto_bikes, spirituality_devotional, motivation_self_improvement, movies_tv_anime, pets_animals, diy_crafts_home, reactions_commentary, new_budding_creators
5. Extract 1-3 creator/personality names mentioned (`creators`).
6. Identify primary platform (`youtube`, `instagram`, `tiktok`, `twitch`, `x`, or `web`).
7. Score `viral_score` from 1 to 100 based on how big/viral/newsworthy the personality and story are.
8. Identify `country_code` (2-letter ISO code like "IN", "US", "GB", "CA", "AU", or "GLOBAL" if worldwide/unclear) based on where the creator is based or where the event takes place.
9. Identify `region` (city or state name like "Mumbai", "Delhi", "Los Angeles", "London", or null if not specific).

Respond ONLY with valid JSON matching this schema:
{
  "relevant": true,
  "title": "...",
  "summary": "...",
  "category": "...",
  "creators": ["..."],
  "platform": "youtube",
  "viral_score": 75,
  "country_code": "US",
  "region": null
}"""


def enforce_word_limit(text: str, max_words: int = 60) -> str:
    """Trim text cleanly to at most `max_words` words."""
    words = text.split()
    if len(words) <= max_words:
        return text.strip()
    trimmed = " ".join(words[:max_words]).rstrip(",;:-")
    if not trimmed.endswith((".", "!", "?")):
        trimmed += "..."
    return trimmed


class NewsSummarizer:
    def __init__(self, api_key: str, model: str = "gemini-3.5-flash-lite") -> None:
        self.client = genai.Client(api_key=api_key)
        self.model = model

    def summarize(
        self,
        raw_title: str,
        raw_text: str,
        source_name: str,
        default_category: str,
        default_platform: str,
        kind: str,
    ) -> Optional[SummarizedCard]:
        clean_body = re.sub(r"<[^>]+>", " ", raw_text or "")
        clean_body = re.sub(r"\s+", " ", clean_body).strip()[:1800]

        user_prompt = (
            f"Source: {source_name} ({kind})\n"
            f"Default Category Hint: {default_category}\n"
            f"Default Platform Hint: {default_platform}\n"
            f"Raw Title: {raw_title}\n"
            f"Raw Content: {clean_body}\n"
        )

        response = self.client.models.generate_content(
            model=self.model,
            contents=user_prompt,
            config=types.GenerateContentConfig(
                system_instruction=_SYSTEM_PROMPT,
                response_mime_type="application/json",
                temperature=0.2,
            ),
        )

        payload = json.loads(response.text)
        if not payload.get("relevant", False):
            return None

        category = payload.get("category", default_category)
        if category not in VALID_CATEGORY_SLUGS:
            category = default_category if default_category in VALID_CATEGORY_SLUGS else "entertainment"

        platform = str(payload.get("platform", default_platform)).lower()
        if platform not in {"youtube", "instagram", "tiktok", "twitch", "x", "web"}:
            platform = default_platform

        creators = [str(c).strip() for c in (payload.get("creators") or []) if str(c).strip()][:4]
        viral_score = max(1, min(100, int(payload.get("viral_score", 50))))
        raw_cc = str(payload.get("country_code") or "GLOBAL").strip().upper()
        country_code = raw_cc if (len(raw_cc) == 2 and raw_cc.isalpha()) or raw_cc == "GLOBAL" else "GLOBAL"
        raw_region = payload.get("region")
        region = str(raw_region).strip() if raw_region else None

        return SummarizedCard(
            title=str(payload.get("title", raw_title)).strip(),
            summary=enforce_word_limit(str(payload.get("summary", "")).strip(), 60),
            category=category,
            creators=creators,
            platform=platform,
            viral_score=viral_score,
            country_code=country_code,
            region=region,
        )

    def summarize_multi_story(
        self,
        video_title: str,
        description: str,
        transcript_text: str,
        source_name: str,
        default_country: str = "IN",
    ) -> list[SummarizedCard]:
        """Extract multiple separate <=60-word news cards from one daily news video."""
        system = """You are an editor for "Influence Feed", an Inshorts-style creator news app.
You are given the title, description/chapters, and timestamped transcript (in English or Hindi/Hinglish) of a daily creator-news roundup video.

Extract ONLY distinct news stories about **social media personalities, YouTubers, streamers, podcasters, influencers, or viral internet creators** covered in the video.
SKIP sponsor reads, intros/outros, and generic non-creator news (such as local crime, politics without a creator, or unrelated corporate executive news).
For EACH story, write in clean English (strictly Latin/English script, transliterate any Hindi names like "Vaibhav Suryavanshi"):
- `title`: punchy headline (<= 12 words)
- `summary`: crisp, neutral, factual prose of **45 to 60 words** (aim for 50-58 words across 3-4 informative sentences, strictly <= 60 words)
- `category`: one of gaming_esports, entertainment, comedy, podcasts, lifestyle_vlogs_travel, tech, fashion, fitness_sports, food_cooking, finance_business, music, science
- `creators`: 1-3 creator/personality names involved
- `viral_score`: 1 to 100
- `country_code`: 2-letter ISO code (e.g., "IN", "US", "GB", or "GLOBAL")
- `region`: city/state if relevant, else null
- `timestamp_seconds`: integer start second in the video where this story begins (from the `[123s]` markers or chapter timestamps; use 0 if unknown)

Respond ONLY with valid JSON:
{"stories": [ ... ]}"""

        user_prompt = (
            f"Channel: {source_name} (Default Country: {default_country})\n"
            f"Video Title: {video_title}\n"
            f"Description/Chapters:\n{description[:1500]}\n\n"
            f"Timestamped Transcript:\n{transcript_text[:14000]}\n"
        )

        response = self.client.models.generate_content(
            model=self.model,
            contents=user_prompt,
            config=types.GenerateContentConfig(
                system_instruction=system,
                response_mime_type="application/json",
                temperature=0.2,
            ),
        )

        payload = json.loads(response.text)
        cards: list[SummarizedCard] = []
        for item in payload.get("stories") or []:
            summary = enforce_word_limit(str(item.get("summary") or "").strip(), 60)
            title = str(item.get("title") or "").strip()
            if not title or not summary:
                continue
            category = str(item.get("category") or "entertainment").strip()
            if category not in VALID_CATEGORY_SLUGS:
                category = "entertainment"
            creators = [str(c).strip() for c in (item.get("creators") or []) if str(c).strip()][:4]
            viral_score = max(1, min(100, int(item.get("viral_score", 70))))
            raw_cc = str(item.get("country_code") or default_country).strip().upper()
            country_code = raw_cc if (len(raw_cc) == 2 and raw_cc.isalpha()) or raw_cc == "GLOBAL" else default_country
            raw_region = item.get("region")
            region = str(raw_region).strip() if raw_region else None
            ts = item.get("timestamp_seconds")
            ts_int = max(0, int(ts)) if ts is not None else 0

            cards.append(
                SummarizedCard(
                    title=title,
                    summary=summary,
                    category=category,
                    creators=creators,
                    platform="youtube",
                    viral_score=viral_score,
                    country_code=country_code,
                    region=region,
                    timestamp_seconds=ts_int,
                )
            )
        return cards
