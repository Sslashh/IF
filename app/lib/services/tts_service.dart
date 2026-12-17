import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum TtsVoiceStyle {
  female(
    id: 'female',
    label: 'Female',
    subtitle: 'Clear & warm tone',
    pitch: 1.18,
    mobileRate: 0.49,
    webRate: 0.98,
  ),
  male(
    id: 'male',
    label: 'Male',
    subtitle: 'Calm & natural tone',
    pitch: 0.80,
    mobileRate: 0.48,
    webRate: 0.95,
  ),
  anchor(
    id: 'anchor',
    label: 'Anchor',
    subtitle: 'Crisp newsroom pace',
    pitch: 0.98,
    mobileRate: 0.56,
    webRate: 1.12,
  );

  final String id;
  final String label;
  final String subtitle;
  final double pitch;
  final double mobileRate;
  final double webRate;

  const TtsVoiceStyle({
    required this.id,
    required this.label,
    required this.subtitle,
    required this.pitch,
    required this.mobileRate,
    required this.webRate,
  });

  double get rate => kIsWeb ? webRate : mobileRate;

  static TtsVoiceStyle fromId(String? id) {
    return TtsVoiceStyle.values.firstWhere(
      (v) => v.id == id,
      orElse: () => TtsVoiceStyle.female,
    );
  }
}

class TtsService extends ChangeNotifier {
  static const String _prefKey = 'tts_voice_style_v1';

  final FlutterTts _tts = FlutterTts();
  bool _initialized = false;
  TtsVoiceStyle _voiceStyle = TtsVoiceStyle.female;
  String? _speakingCardId;
  List<Map<String, String>> _cachedVoices = const [];

  TtsVoiceStyle get voiceStyle => _voiceStyle;
  String? get speakingCardId => _speakingCardId;
  bool isSpeakingCard(String cardId) => _speakingCardId == cardId;

  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;

    final prefs = await SharedPreferences.getInstance();
    _voiceStyle = TtsVoiceStyle.fromId(prefs.getString(_prefKey));

    _tts.setStartHandler(() {
      notifyListeners();
    });
    _tts.setCompletionHandler(() {
      _speakingCardId = null;
      notifyListeners();
    });
    _tts.setCancelHandler(() {
      _speakingCardId = null;
      notifyListeners();
    });
    _tts.setErrorHandler((_) {
      _speakingCardId = null;
      notifyListeners();
    });

    if (!kIsWeb) {
      await _tts.awaitSpeakCompletion(false);
    }
    await _loadVoices();
    notifyListeners();
  }

  Future<void> _loadVoices() async {
    try {
      final rawVoices = await _tts.getVoices;
      if (rawVoices is List) {
        final list = <Map<String, String>>[];
        for (final v in rawVoices) {
          if (v is Map) {
            final name = (v['name'] ?? '').toString();
            final locale = (v['locale'] ?? '').toString();
            if (name.isNotEmpty && locale.isNotEmpty) {
              list.add({'name': name, 'locale': locale});
            }
          }
        }
        _cachedVoices = list;
      }
    } catch (_) {
      // Ignore if engine doesn't expose voice list yet
    }
  }

  Future<void> setVoiceStyle(TtsVoiceStyle style) async {
    _voiceStyle = style;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefKey, style.id);
    notifyListeners();
  }

  String _toLocale(String langCode) {
    switch (langCode) {
      case 'hi':
        return 'hi-IN';
      case 'ta':
        return 'ta-IN';
      case 'te':
        return 'te-IN';
      case 'bn':
        return 'bn-IN';
      case 'mr':
        return 'mr-IN';
      case 'kn':
        return 'kn-IN';
      case 'ml':
        return 'ml-IN';
      case 'gu':
        return 'gu-IN';
      case 'pa':
        return 'pa-IN';
      default:
        return 'en-IN';
    }
  }

  Future<void> _applyVoice(String locale) async {
    if (_cachedVoices.isEmpty) {
      await _loadVoices();
    }

    final langPrefix = locale.split('-').first.toLowerCase();
    final matching = _cachedVoices
        .where((v) => v['locale']!.toLowerCase().startsWith(langPrefix))
        .toList();

    final targetLocale = matching.isNotEmpty
        ? matching.first['locale']!
        : (langPrefix == 'en' ? 'en-US' : locale);

    try {
      await _tts.setLanguage(targetLocale);
    } catch (_) {}

    await _tts.setPitch(_voiceStyle.pitch);
    await _tts.setSpeechRate(_voiceStyle.rate);
    await _tts.setVolume(1.0);

    if (matching.isNotEmpty) {
      try {
        Map<String, String> chosen;
        if (_voiceStyle == TtsVoiceStyle.female) {
          chosen = matching.firstWhere(
            (v) {
              final n = v['name']!.toLowerCase();
              return n.contains('female') ||
                  n.contains('neerja') ||
                  n.contains('heera') ||
                  n.contains('zira') ||
                  n.contains('aria') ||
                  n.contains('samantha') ||
                  n.contains('swara') ||
                  n.contains('sfg');
            },
            orElse: () => matching.first,
          );
        } else if (_voiceStyle == TtsVoiceStyle.male) {
          chosen = matching.firstWhere(
            (v) {
              final n = v['name']!.toLowerCase();
              return n.contains('male') ||
                  n.contains('rishi') ||
                  n.contains('prabhat') ||
                  n.contains('david') ||
                  n.contains('mark') ||
                  n.contains('guy') ||
                  n.contains('daniel') ||
                  n.contains('madhur');
            },
            orElse: () => matching.last,
          );
        } else {
          chosen = matching[matching.length ~/ 2];
        }
        await _tts.setVoice(chosen);
      } catch (_) {
        // Pitch & speech rate still differentiate the 3 voices cleanly
      }
    }
  }

  Future<void> toggleSpeak({
    required String cardId,
    required String title,
    required String summary,
    required String langCode,
  }) async {
    if (!_initialized) {
      await init();
    }
    if (_speakingCardId == cardId) {
      await stop();
      return;
    }

    if (_speakingCardId != null) {
      if (kIsWeb) {
        _tts.stop();
      } else {
        await _tts.stop();
      }
    }

    _speakingCardId = cardId;
    notifyListeners();

    final locale = _toLocale(langCode);
    if (kIsWeb) {
      // Fire synchronously within the click gesture so Chrome allows speechSynthesis.speak()
      _applyVoice(locale);
      _tts.speak('$title. $summary');
    } else {
      await _applyVoice(locale);
      await _tts.speak('$title. $summary');
    }
  }

  Future<void> stop() async {
    if (_speakingCardId == null) return;
    _speakingCardId = null;
    notifyListeners();
    await _tts.stop();
  }

  @override
  void dispose() {
    _tts.stop();
    super.dispose();
  }
}
