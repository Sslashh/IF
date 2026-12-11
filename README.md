# The Influence Feed

An Inshorts-style, 60-word creator news app built with **Flutter** (Android & iOS), **Supabase**, **Google Gemini**, and **CDN-ready JSON feeds**.

## Project Structure
- `agent/` — Python AI news agent (`sources.py`, `summarizer.py`, `image_extractor.py`, `db.py`, `main.py`)
- `app/` — Cross-platform Flutter mobile app (`lib/`)
- `cdn_feeds/` — Paginated JSON feeds per category for edge CDN hosting (Cloudflare Pages / GitHub Pages)
- `.github/workflows/fetch_news.yml` — Scheduled GitHub Actions workflow (runs every 2 hours)

## Run the AI News Agent
```powershell
D:\TheInfluenceFeed\agent\.venv\Scripts\python.exe D:\TheInfluenceFeed\agent\main.py --limit-per-source 2 --max-summarize 35
```

## Run the Flutter App
```powershell
cd D:\TheInfluenceFeed\app
D:\flutter\bin\flutter.bat run -d chrome   # or windows / android / ios
```

## Scaling with Edge CDN (Optional, $0)
1. Push this repo to GitHub and add repository secrets: `GEMINI_API_KEY`, `SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY`.
2. Deploy the `cdn_feeds/` directory via Cloudflare Pages or GitHub Pages.
3. Set `AppConfig.cdnFeedBaseUrl` in `app/lib/core/config.dart` to that CDN URL.
