import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FollowRepository extends ChangeNotifier {
  static const String _storageKey = 'influence_feed_followed_creators_v1';
  final List<String> _creators = [];

  List<String> get creators => List.unmodifiable(_creators);
  int get count => _creators.length;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);
    if (raw == null || raw.isEmpty) return;
    try {
      final list = (jsonDecode(raw) as List<dynamic>).map((e) => e.toString());
      _creators
        ..clear()
        ..addAll(list);
      notifyListeners();
    } catch (_) {}
  }

  bool isFollowing(String name) {
    final n = name.trim().toLowerCase();
    return _creators.any((c) => c.toLowerCase() == n);
  }

  Future<void> toggle(String name) async {
    final clean = name.trim();
    if (clean.isEmpty) return;
    final idx = _creators.indexWhere(
      (c) => c.toLowerCase() == clean.toLowerCase(),
    );
    if (idx >= 0) {
      _creators.removeAt(idx);
    } else {
      _creators.add(clean);
    }
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_storageKey, jsonEncode(_creators));
  }
}
