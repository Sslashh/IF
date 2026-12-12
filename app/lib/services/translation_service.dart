import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class AppLanguage {
  final String code;
  final String name;
  final String nativeName;

  const AppLanguage({
    required this.code,
    required this.name,
    required this.nativeName,
  });
}

const List<AppLanguage> kSupportedLanguages = [
  AppLanguage(code: 'en', name: 'English', nativeName: 'English'),
  AppLanguage(code: 'hi', name: 'Hindi', nativeName: 'हिन्दी'),
  AppLanguage(code: 'ta', name: 'Tamil', nativeName: 'தமிழ்'),
  AppLanguage(code: 'te', name: 'Telugu', nativeName: 'తెలుగు'),
  AppLanguage(code: 'kn', name: 'Kannada', nativeName: 'ಕನ್ನಡ'),
  AppLanguage(code: 'ml', name: 'Malayalam', nativeName: 'മലയാളം'),
  AppLanguage(code: 'bn', name: 'Bengali', nativeName: 'বাংলা'),
  AppLanguage(code: 'mr', name: 'Marathi', nativeName: 'मराठी'),
  AppLanguage(code: 'gu', name: 'Gujarati', nativeName: 'ગુજરાતી'),
  AppLanguage(code: 'pa', name: 'Punjabi', nativeName: 'ਪੰਜਾਬੀ'),
];

class TranslatedStory {
  final String title;
  final String summary;

  const TranslatedStory({required this.title, required this.summary});
}

class TranslationService {
  static const String _langPrefKey = 'influence_feed_lang_v1';
  final Map<String, TranslatedStory> _memoryCache = {};

  Future<String> loadSavedLanguage() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_langPrefKey) ?? 'en';
  }

  Future<void> saveLanguage(String code) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_langPrefKey, code);
  }

  TranslatedStory? getCached(String cardId, String langCode) {
    if (langCode == 'en') return null;
    return _memoryCache['$langCode:$cardId'];
  }

  Future<TranslatedStory?> translateCard({
    required String cardId,
    required String title,
    required String summary,
    required String targetLang,
  }) async {
    if (targetLang == 'en') return null;
    final key = '$targetLang:$cardId';
    if (_memoryCache.containsKey(key)) return _memoryCache[key];

    try {
      final results = await Future.wait([
        _translateText(title, targetLang),
        _translateText(summary, targetLang),
      ]);
      final translated = TranslatedStory(
        title: results[0],
        summary: results[1],
      );
      _memoryCache[key] = translated;
      return translated;
    } catch (_) {
      return null;
    }
  }

  Future<String> _translateText(String text, String targetLang) async {
    if (text.trim().isEmpty) return text;
    final uri = Uri.https('translate.googleapis.com', '/translate_a/single', {
      'client': 'gtx',
      'sl': 'en',
      'tl': targetLang,
      'dt': 't',
      'q': text,
    });
    final res = await http.get(uri).timeout(const Duration(seconds: 6));
    if (res.statusCode != 200) return text;
    final data = jsonDecode(res.body) as List<dynamic>;
    final segments = data[0] as List<dynamic>;
    final buf = StringBuffer();
    for (final seg in segments) {
      if (seg is List && seg.isNotEmpty && seg[0] != null) {
        buf.write(seg[0].toString());
      }
    }
    final out = buf.toString().trim();
    return out.isEmpty ? text : out;
  }
}
