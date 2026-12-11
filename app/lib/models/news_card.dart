class NewsCardModel {
  final String id;
  final String title;
  final String summary;
  final String category;
  final List<String> creators;
  final String platform;
  final String? imageUrl;
  final String sourceName;
  final String sourceUrl;
  final int viralScore;
  final String countryCode;
  final String? region;
  final DateTime publishedAt;

  const NewsCardModel({
    required this.id,
    required this.title,
    required this.summary,
    required this.category,
    required this.creators,
    required this.platform,
    required this.imageUrl,
    required this.sourceName,
    required this.sourceUrl,
    required this.viralScore,
    this.countryCode = 'GLOBAL',
    this.region,
    required this.publishedAt,
  });

  factory NewsCardModel.fromJson(Map<String, dynamic> json) {
    return NewsCardModel(
      id: (json['id'] ?? json['source_url'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
      summary: (json['summary'] ?? '').toString(),
      category: (json['category'] ?? 'entertainment').toString(),
      creators: (json['creators'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
      platform: (json['platform'] ?? 'web').toString(),
      imageUrl: json['image_url']?.toString(),
      sourceName: (json['source_name'] ?? 'Source').toString(),
      sourceUrl: (json['source_url'] ?? '').toString(),
      viralScore: (json['viral_score'] as num?)?.toInt() ?? 50,
      countryCode: (json['country_code'] ?? 'GLOBAL').toString().toUpperCase(),
      region: json['region']?.toString(),
      publishedAt: DateTime.tryParse((json['published_at'] ?? '').toString()) ??
          DateTime.now().toUtc(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'summary': summary,
        'category': category,
        'creators': creators,
        'platform': platform,
        'image_url': imageUrl,
        'source_name': sourceName,
        'source_url': sourceUrl,
        'viral_score': viralScore,
        'country_code': countryCode,
        'region': region,
        'published_at': publishedAt.toUtc().toIso8601String(),
      };
}
