// Voice-to-text using the phone's own speech recognition (Google on Android, Apple on iOS).
// One recognizer is shared by the whole app; whichever field started listening gets the words.
import 'package:flutter/foundation.dart';
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

typedef WordsCallback = void Function(String words, bool isFinal);

class Dictation extends ChangeNotifier {
  Dictation._();
  static final Dictation instance = Dictation._();

  final SpeechToText _speech = SpeechToText();
  bool _initialized = false;
  bool _available = false;

  /// Which field is listening right now, or null.
  Object? owner;
  WordsCallback? _onWords;
  VoidCallback? _onDone;
  String? error;
  /// The field the last error belongs to, so only that field shows it.
  Object? errorOwner;

  bool isListeningFor(Object field) => owner == field;

  Future<bool> _init() async {
    if (_initialized) return _available;
    _initialized = true;
    try {
      _available = await _speech.initialize(onError: _handleError, onStatus: _handleStatus);
    } catch (_) {
      _available = false;
    }
    return _available;
  }

  /// Starts listening for [field]. Tapping again (or another field's mic) stops it.
  Future<void> toggle(Object field, {required WordsCallback onWords, VoidCallback? onDone}) async {
    if (owner == field) return stop();
    if (owner != null) await stop();
    error = null;
    errorOwner = null;
    if (!await _init()) {
      error = "Voice input can't start because the app doesn't have microphone or speech recognition permission. Allow both for Many Hands in your phone's Settings, then tap the mic again.";
      errorOwner = field;
      notifyListeners();
      return;
    }
    owner = field;
    _onWords = onWords;
    _onDone = onDone;
    notifyListeners();
    await _speech.listen(
      onResult: _handleResult,
      listenOptions: SpeechListenOptions(
        partialResults: true,
        cancelOnError: true,
        listenMode: ListenMode.dictation,
        pauseFor: const Duration(seconds: 3),
        listenFor: const Duration(seconds: 60),
      ),
    );
  }

  Future<void> stop() async {
    await _speech.stop();
    _finish();
  }

  void _handleResult(SpeechRecognitionResult result) {
    _onWords?.call(result.recognizedWords, result.finalResult);
    if (result.finalResult) _finish();
  }

  void _handleStatus(String status) {
    if (status == SpeechToText.doneStatus || status == SpeechToText.notListeningStatus) {
      // Give a last final result a moment to arrive before letting go of the field.
      Future.delayed(const Duration(milliseconds: 400), () {
        if (!_speech.isListening) _finish();
      });
    }
  }

  void _handleError(SpeechRecognitionError e) {
    const messages = {
      'error_no_match': "Couldn't make out any words. Tap the mic and speak a little slower, closer to the phone.",
      'error_speech_timeout': "Didn't hear any speech. Tap the mic and start speaking right away.",
      'error_network': 'Voice input needs the internet, and this phone is offline. Reconnect, then tap the mic again.',
      'error_network_timeout': 'Voice input needs the internet, and the connection timed out. Check your connection, then tap the mic again.',
      'error_audio_error': "The phone's microphone isn't working or is in use by another app. Close other apps using it, then tap the mic again.",
      'error_speech_recognizer_disabled': 'Speech recognition is turned off on this iPhone. Turn on Siri & Dictation in Settings, then tap the mic again.',
      'error_permission': "The app isn't allowed to use the microphone. Allow microphone access for Many Hands in your phone's Settings, then tap the mic again.",
      'error_insufficient_permissions': "The app isn't allowed to use the microphone. Allow microphone access for Many Hands in your phone's Settings, then tap the mic again.",
      'error_busy': 'Speech recognition is busy with another app. Wait a moment, then tap the mic again.',
      'error_server': "The phone's speech service had a problem. Wait a moment and tap the mic again, or type instead.",
    };
    error = messages[e.errorMsg] ?? 'Voice input stopped unexpectedly (${e.errorMsg}). Tap the mic to try again, or type instead.';
    errorOwner = owner;
    _finish();
  }

  void _finish() {
    if (owner == null) return;
    final done = _onDone;
    owner = null;
    _onWords = null;
    _onDone = null;
    notifyListeners();
    done?.call();
  }
}
