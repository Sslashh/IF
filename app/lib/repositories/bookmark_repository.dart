import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/news_card.dart';

class BookmarkRepository extends ChangeNotifier {
  static const String _storageKey = 'influence_feed_bookmarks_v1';
  List<NewsCardModel> _items = [];

  List<NewsCardModel> get items => List.unmodifiable(_items);
  int get count => _items.length;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);
    if (raw == null || raw.isEmpty) return;
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      _items = list
          .map((e) => NewsCardModel.fromJson(e as Map<String, dynamic>))
          .toList();
      notifyListeners();
    } catch (_) {}
  }

  bool isBookmarked(String sourceUrl) {
    return _items.any((e) => e.sourceUrl == sourceUrl);
  }

  Future<void> toggle(NewsCardModel card) async {
    final idx = _items.indexWhere((e) => e.sourceUrl == card.sourceUrl);
    if (idx >= 0) {
      _items.removeAt(idx);
    } else {
      _items.insert(0, card);
    }
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _storageKey,
      jsonEncode(_items.map((e) => e.toJson()).toList()),
    );
  }
}
