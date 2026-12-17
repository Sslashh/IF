import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/config.dart';

enum TtsVoiceStyle {
  female(
    id: 'female',
    label: 'Female',
    subtitle: 'Neerja Neural (Warm & clear)',
    pitch: 1.0,
    mobileRate: 0.50,
    webRate: 1.0,
  ),
  male(
    id: 'male',
    label: 'Male',
    subtitle: 'Prabhat Neural (Deep & natural)',
    pitch: 1.0,
    mobileRate: 0.50,
    webRate: 1.0,
  ),
  anchor(
    id: 'anchor',
    label: 'Anchor',
    subtitle: 'Andrew Neural (Newsroom pace)',
    pitch: 1.0,
    mobileRate: 0.55,
    webRate: 1.1,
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

  final AudioPlayer _player = AudioPlayer();
  final FlutterTts _fallbackTts = FlutterTts();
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

    _player.onPlayerComplete.listen((_) {
      if (_speakingCardId != null) {
        _speakingCardId = null;
        notifyListeners();
      }
    });

    _fallbackTts.setCompletionHandler(() {
      _speakingCardId = null;
      notifyListeners();
    });
    _fallbackTts.setCancelHandler(() {
      _speakingCardId = null;
      notifyListeners();
    });
    _fallbackTts.setErrorHandler((_) {
      _speakingCardId = null;
      notifyListeners();
    });

    if (!kIsWeb) {
      await _fallbackTts.awaitSpeakCompletion(false);
    }
    notifyListeners();
  }

  Future<void> setVoiceStyle(TtsVoiceStyle style) async {
    _voiceStyle = style;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefKey, style.id);
    notifyListeners();
  }

  String _toFallbackLocale(String langCode) {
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
        return 'en-US';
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

    await _player.stop();
    await _fallbackTts.stop();

    _speakingCardId = cardId;
    notifyListeners();

    final text = '$title. $summary';

    if (AppConfig.ttsBaseUrl.isNotEmpty) {
      try {
        final uri = Uri.parse(AppConfig.ttsBaseUrl).replace(
          queryParameters: {
            'text': text,
            'lang': langCode,
            'style': _voiceStyle.id,
          },
        );
        await _player.play(UrlSource(uri.toString()));
        return;
      } catch (_) {
        // Fall through to device TTS if offline or worker unreachable
      }
    }

    if (_speakingCardId != cardId) return;
    try {
      await _fallbackTts.setLanguage(_toFallbackLocale(langCode));
      await _fallbackTts.setPitch(_voiceStyle.pitch);
      await _fallbackTts.setSpeechRate(_voiceStyle.rate);
      await _fallbackTts.speak(text);
    } catch (_) {
      _speakingCardId = null;
      notifyListeners();
    }
  }

  Future<void> stop() async {
    if (_speakingCardId == null) return;
    _speakingCardId = null;
    notifyListeners();
    await _player.stop();
    await _fallbackTts.stop();
  }

  @override
  void dispose() {
    _player.dispose();
    _fallbackTts.stop();
    super.dispose();
  }
}
