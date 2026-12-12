import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/config.dart';
import '../models/news_card.dart';
import '../services/location_service.dart';

abstract class NewsRepository {
  Future<List<NewsCardModel>> fetchFeed({
    required String categorySlug,
    int page = 1,
    int pageSize = 20,
    UserLocation? userLocation,
  });

  Future<List<NewsCardModel>> fetchFollowingFeed({
    required List<String> creators,
    int page = 1,
    int pageSize = 20,
    UserLocation? userLocation,
  });

  Future<List<NewsCardModel>> getCachedFeed(String categorySlug);

  Future<List<NewsCardModel>> searchStories(String query);
}

List<NewsCardModel> prioritizeByLocation(
  List<NewsCardModel> items,
  UserLocation? loc,
) {
  if (loc == null) return items;
  final userCc = loc.countryCode.toUpperCase();
  final userCity = (loc.city ?? '').toLowerCase();
  final userRegion = (loc.region ?? '').toLowerCase();

  int rank(NewsCardModel c) {
    final cardRegion = (c.region ?? '').toLowerCase();
    final cardCc = c.countryCode.toUpperCase();
    if (cardRegion.isNotEmpty &&
        ((userCity.isNotEmpty && cardRegion.contains(userCity)) ||
            (userRegion.isNotEmpty && cardRegion.contains(userRegion)))) {
      return 0; // Exact city / region match first
    }
    if (cardCc == userCc) {
      return 1; // Same country second
    }
    return 2; // Global / other countries after
  }

  final indexed = items.asMap().entries.toList();
  indexed.sort((a, b) {
    final rA = rank(a.value);
    final rB = rank(b.value);
    if (rA != rB) return rA.compareTo(rB);
    return a.key.compareTo(b.key);
  });
  return indexed.map((e) => e.value).toList();
}

class HybridNewsRepository implements NewsRepository {
  final SupabaseClient _supabase;
  static const String _cachePrefix = 'feed_cache_v1_';

  HybridNewsRepository(this._supabase);

  @override
  Future<List<NewsCardModel>> getCachedFeed(String categorySlug) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('$_cachePrefix$categorySlug');
    if (raw == null || raw.isEmpty) return const [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map((e) => NewsCardModel.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> _saveCache(String categorySlug, List<NewsCardModel> items) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(items.take(25).map((e) => e.toJson()).toList());
    await prefs.setString('$_cachePrefix$categorySlug', encoded);
  }

  @override
  Future<List<NewsCardModel>> fetchFeed({
    required String categorySlug,
    int page = 1,
    int pageSize = 20,
    UserLocation? userLocation,
  }) async {
    List<NewsCardModel> items = [];

    // 1. Prefer edge CDN JSON if configured (instant & scales to any traffic)
    if (AppConfig.cdnFeedBaseUrl.isNotEmpty) {
      try {
        final bust = DateTime.now().millisecondsSinceEpoch ~/ 60000;
        final uri = Uri.parse(
          '${AppConfig.cdnFeedBaseUrl}/${categorySlug}_$page.json?v=$bust',
        );
        final res = await http
            .get(uri)
            .timeout(const Duration(milliseconds: 2500));
        if (res.statusCode == 200) {
          final data = jsonDecode(res.body) as Map<String, dynamic>;
          final rawItems = data['items'] as List<dynamic>? ?? const [];
          items = rawItems
              .map((e) => NewsCardModel.fromJson(e as Map<String, dynamic>))
              .toList();
          if (items.isNotEmpty) {
            if (page == 1) {
              await _saveCache(categorySlug, items);
            }
            return categorySlug == 'recent'
                ? items
                : prioritizeByLocation(items, userLocation);
          }
        }
      } catch (_) {
        // Fallback to Supabase seamlessly
      }
    }

    // 2. Direct Supabase query with pagination
    final from = (page - 1) * pageSize;
    final to = from + pageSize - 1;

    var query = _supabase.from('news_cards').select(
          'id,title,summary,category,creators,platform,image_url,source_name,source_url,viral_score,country_code,region,published_at',
        );

    if (categorySlug != 'trending' && categorySlug != 'recent') {
      query = query.eq('category', categorySlug);
    }

    final rows = categorySlug == 'recent'
        ? await query
            .order('created_at', ascending: false)
            .order('published_at', ascending: false)
            .range(from, to)
        : categorySlug == 'trending'
            ? await query
                .order('published_at', ascending: false)
                .order('viral_score', ascending: false)
                .range(from, to)
            : await query
                .order('published_at', ascending: false)
                .range(from, to);

    items = (rows as List<dynamic>)
        .map((e) => NewsCardModel.fromJson(e as Map<String, dynamic>))
        .toList();

    if (page == 1 && items.isNotEmpty) {
      await _saveCache(categorySlug, items);
    }

    return categorySlug == 'recent'
        ? items
        : prioritizeByLocation(items, userLocation);
  }

  @override
  Future<List<NewsCardModel>> fetchFollowingFeed({
    required List<String> creators,
    int page = 1,
    int pageSize = 20,
    UserLocation? userLocation,
  }) async {
    if (creators.isEmpty) return const [];
    final filters = creators
        .take(10)
        .expand((c) => ['title.ilike.%$c%', 'summary.ilike.%$c%', 'source_name.ilike.%$c%'])
        .join(',');
    final from = (page - 1) * pageSize;
    final to = from + pageSize - 1;
    final rows = await _supabase
        .from('news_cards')
        .select(
          'id,title,summary,category,creators,platform,image_url,source_name,source_url,viral_score,country_code,region,published_at',
        )
        .or(filters)
        .order('published_at', ascending: false)
        .range(from, to);

    final items = (rows as List<dynamic>)
        .map((e) => NewsCardModel.fromJson(e as Map<String, dynamic>))
        .toList();
    return prioritizeByLocation(items, userLocation);
  }

  @override
  Future<List<NewsCardModel>> searchStories(String query) async {
    final q = query.trim();
    if (q.isEmpty) return const [];
    final rows = await _supabase
        .from('news_cards')
        .select(
          'id,title,summary,category,creators,platform,image_url,source_name,source_url,viral_score,country_code,region,published_at',
        )
        .or('title.ilike.%$q%,summary.ilike.%$q%,source_name.ilike.%$q%')
        .order('published_at', ascending: false)
        .limit(30);

    return (rows as List<dynamic>)
        .map((e) => NewsCardModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }
}
