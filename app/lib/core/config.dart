class AppConfig {
  static const String supabaseUrl = 'https://mkidpyczjubeckipwfdg.supabase.co';
  static const String supabaseAnonKey =
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Im1raWRweWN6anViZWNraXB3ZmRnIiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTY5NzYzMDEsImV4cCI6MjExMjU1MjMwMX0.YeHVgolruqKnKScUfzTfSm398kdZ5JUhX1r5eqDNLCk';

  /// Optional Cloudflare Pages / R2 CDN base URL for edge-cached JSON feeds.
  /// Leave empty to query Supabase directly; set when CDN hosting is enabled.
  static const String cdnFeedBaseUrl = 'https://theinfluencefeed.com/cdn_feeds';

  /// Cloudflare Worker URL for Neural TTS audio streaming.
  static const String ttsBaseUrl =
      'https://influence-feed-tts.kumar-rahit25.workers.dev';
}
