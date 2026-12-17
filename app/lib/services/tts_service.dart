import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum TtsVoiceStyle {
  female(
    id: 'female',
    label: 'Female',
    subtitle: 'Clear & warm tone',
    pitch: 1.16,
    rate: 0.49,
  ),
  male(
    id: 'male',
    label: 'Male',
    subtitle: 'Calm & natural tone',
    pitch: 0.84,
    rate: 0.48,
  ),
  anchor(
    id: 'anchor',
    label: 'Anchor',
    subtitle: 'Crisp newsroom pace',
    pitch: 0.98,
    rate: 0.56,
  );

  final String id;
  final String label;
  final String subtitle;
  final double pitch;
  final double rate;

  const TtsVoiceStyle({
    required this.id,
    required this.label,
    required this.subtitle,
    required this.pitch,
    required this.rate,
  });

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

  TtsVoiceStyle get voiceStyle => _voiceStyle;
  String? get speakingCardId => _speakingCardId;
  bool isSpeakingCard(String cardId) => _speakingCardId == cardId;

  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;

    final prefs = await SharedPreferences.getInstance();
    _voiceStyle = TtsVoiceStyle.fromId(prefs.getString(_prefKey));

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
    notifyListeners();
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
    await _tts.setLanguage(locale);
    await _tts.setPitch(_voiceStyle.pitch);
    await _tts.setSpeechRate(_voiceStyle.rate);

    try {
      final rawVoices = await _tts.getVoices;
      if (rawVoices is List && rawVoices.isNotEmpty) {
        final langPrefix = locale.split('-').first.toLowerCase();
        final matching = <Map<String, String>>[];
        for (final v in rawVoices) {
          if (v is Map) {
            final name = (v['name'] ?? '').toString();
            final vLoc = (v['locale'] ?? '').toString().toLowerCase();
            if (vLoc.startsWith(langPrefix)) {
              matching.add({'name': name, 'locale': (v['locale'] ?? '').toString()});
            }
          }
        }
        if (matching.isNotEmpty) {
          Map<String, String>? chosen;
          if (_voiceStyle == TtsVoiceStyle.female) {
            chosen = matching.firstWhere(
              (v) =>
                  v['name']!.toLowerCase().contains('female') ||
                  v['name']!.toLowerCase().contains('sfg') ||
                  v['name']!.toLowerCase().contains('neerja') ||
                  v['name']!.toLowerCase().contains('heera') ||
                  v['name']!.toLowerCase().contains('samantha') ||
                  v['name']!.toLowerCase().contains('swara'),
              orElse: () => matching.first,
            );
          } else if (_voiceStyle == TtsVoiceStyle.male) {
            chosen = matching.firstWhere(
              (v) =>
                  v['name']!.toLowerCase().contains('male') ||
                  v['name']!.toLowerCase().contains('rishi') ||
                  v['name']!.toLowerCase().contains('prabhat') ||
                  v['name']!.toLowerCase().contains('daniel') ||
                  v['name']!.toLowerCase().contains('madhur'),
              orElse: () => matching.last,
            );
          } else {
            chosen = matching[matching.length ~/ 2];
          }
          await _tts.setVoice(chosen);
        }
      }
    } catch (_) {
      // Pitch & speech rate still differentiate the 3 voices cleanly
    }
  }

  Future<void> toggleSpeak({
    required String cardId,
    required String title,
    required String summary,
    required String langCode,
  }) async {
    await init();
    if (_speakingCardId == cardId) {
      await stop();
      return;
    }

    await _tts.stop();
    _speakingCardId = cardId;
    notifyListeners();

    final locale = _toLocale(langCode);
    await _applyVoice(locale);
    await _tts.speak('$title. $summary');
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
