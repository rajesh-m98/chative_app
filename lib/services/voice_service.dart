import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

enum VoiceCommandType {
  newChat,
  readSlowly,
  stopSpeaking,
  askQuery,
}

class ParsedVoiceCommand {
  final VoiceCommandType type;
  final String text;

  const ParsedVoiceCommand(this.type, this.text);
}

class VoiceService {
  final stt.SpeechToText _speech = stt.SpeechToText();
  final FlutterTts _tts = FlutterTts();

  bool _speechReady = false;
  bool _ttsReady = false;
  bool isListening = false;
  bool isSpeaking = false;

  VoidCallback? onStateChanged;

  Future<void> init() async {
    if (!_ttsReady) {
      await _configureFemaleVoice();
      _tts.setStartHandler(() {
        isSpeaking = true;
        onStateChanged?.call();
      });
      _tts.setCompletionHandler(() {
        isSpeaking = false;
        onStateChanged?.call();
      });
      _tts.setCancelHandler(() {
        isSpeaking = false;
        onStateChanged?.call();
      });
      _tts.setErrorHandler((_) {
        isSpeaking = false;
        onStateChanged?.call();
      });
      _ttsReady = true;
    }

    if (!_speechReady) {
      _speechReady = await _speech.initialize(
        onStatus: (status) {
          if (status == 'done' || status == 'notListening') {
            isListening = false;
            onStateChanged?.call();
          }
        },
        onError: (_) {
          isListening = false;
          onStateChanged?.call();
        },
      );
    }
  }

  Future<void> _configureFemaleVoice() async {
    await _tts.setLanguage('en-IN');
    await _tts.setVolume(1.0);
    await _tts.setPitch(1.06);
    await _tts.setSpeechRate(0.48);

    try {
      final rawVoices = await _tts.getVoices;
      if (rawVoices is List) {
        final voices = rawVoices
            .whereType<Map>()
            .map((v) => v.map((k, val) => MapEntry(k.toString(), val.toString())))
            .toList();

        final selected = _pickBestFemaleVoice(voices);
        if (selected != null) {
          await _tts.setVoice({
            'name': selected['name'] ?? '',
            'locale': selected['locale'] ?? 'en-IN',
          });
        }
      }
    } catch (_) {
      // Fallback to default platform voice with slightly elevated pitch.
    }
  }

  Map<String, String>? _pickBestFemaleVoice(List<Map<String, String>> voices) {
    const femaleTokens = [
      'female',
      'samantha',
      'karen',
      'veena',
      'lekha',
      'serena',
      'victoria',
      'moira',
      'tessa',
      'allison',
      'ava',
      'susan',
      'zoe',
      'sfg',
      'tpf',
      'ene',
      'enp',
      'ahp',
      'iom',
    ];
    const maleTokens = ['male', 'daniel', 'alex', 'fred', 'rishi', 'aaron', 'gba', 'end'];

    final englishVoices = voices.where((v) {
      final locale = (v['locale'] ?? '').toLowerCase();
      return locale.startsWith('en');
    }).toList();

    for (final v in englishVoices) {
      final gender = (v['gender'] ?? '').toLowerCase();
      final name = (v['name'] ?? '').toLowerCase();
      if (gender == 'female') return v;
      if (femaleTokens.any((t) => name.contains(t)) &&
          !maleTokens.any((m) => name.contains(m))) {
        return v;
      }
    }

    for (final v in englishVoices) {
      final name = (v['name'] ?? '').toLowerCase();
      if (!maleTokens.any((m) => name.contains(m))) {
        return v;
      }
    }
    return englishVoices.isNotEmpty ? englishVoices.first : null;
  }

  Future<bool> startListening({
    required void Function(String partialOrFinal, bool isFinal) onResult,
  }) async {
    await init();
    if (!_speechReady) return false;

    await stopSpeaking();
    isListening = true;
    onStateChanged?.call();

    await _speech.listen(
      onResult: (SpeechRecognitionResult result) {
        onResult(result.recognizedWords, result.finalResult);
      },
      listenOptions: stt.SpeechListenOptions(
        listenMode: stt.ListenMode.dictation,
        partialResults: true,
        cancelOnError: true,
        autoPunctuation: true,
      ),
    );
    return true;
  }

  Future<void> stopListening() async {
    if (_speech.isListening) {
      await _speech.stop();
    }
    isListening = false;
    onStateChanged?.call();
  }

  /// Instant local command parser (0ms, no LLM call needed).
  static ParsedVoiceCommand parseVoiceCommand(String spokenText) {
    final normalized = spokenText
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[^\w\s]'), '')
        .replaceAll(RegExp(r'\s+'), ' ');

    if (RegExp(r'^(please\s+)?(start\s+(a\s+)?new\s+chat|new\s+chat|clear\s+chat|reset\s+chat)$')
        .hasMatch(normalized)) {
      return ParsedVoiceCommand(VoiceCommandType.newChat, spokenText.trim());
    }

    if (RegExp(r'^(please\s+)?(read\s+(it\s+|this\s+|that\s+)?(aloud\s+)?slowly(\s+.*)?|speak\s+slowly(\s+.*)?|read\s+slowly(\s+.*)?|read\s+aloud(\s+.*)?)$')
        .hasMatch(normalized)) {
      return ParsedVoiceCommand(VoiceCommandType.readSlowly, spokenText.trim());
    }

    if (RegExp(r'^(stop|stop\s+reading|stop\s+speaking|quiet|mute|cancel)$')
        .hasMatch(normalized)) {
      return ParsedVoiceCommand(VoiceCommandType.stopSpeaking, spokenText.trim());
    }

    return ParsedVoiceCommand(VoiceCommandType.askQuery, spokenText.trim());
  }

  static String cleanMarkdownForSpeech(String markdown) {
    return markdown
        .replaceAll(RegExp(r'```[\s\S]*?```'), ' ')
        .replaceAll(RegExp(r'\[BUTTON\].*'), ' ')
        .replaceAll(RegExp(r'\|'), ', ')
        .replaceAll(RegExp(r'[-]{3,}'), ' ')
        .replaceAll(RegExp(r'[#*_`>]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  Future<void> speak(String text, {bool slow = false}) async {
    await init();
    final spoken = cleanMarkdownForSpeech(text);
    if (spoken.isEmpty) return;

    await _tts.stop();
    await _tts.setPitch(1.06);
    await _tts.setSpeechRate(slow ? 0.36 : 0.48);
    isSpeaking = true;
    onStateChanged?.call();
    await _tts.speak(spoken);
  }

  Future<void> stopSpeaking() async {
    await _tts.stop();
    isSpeaking = false;
    onStateChanged?.call();
  }

  void dispose() {
    _speech.cancel();
    _tts.stop();
  }
}
