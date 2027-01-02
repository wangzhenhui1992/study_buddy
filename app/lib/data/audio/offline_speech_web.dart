import 'dart:async';
import 'dart:js_interop';

import 'offline_speech_locale.dart';

@JS('globalThis.speechSynthesis')
external _Synthesis? get _synthesis;

extension type _Synthesis(JSObject _) implements JSObject {
  external JSArray<_Voice> getVoices();
  external void speak(_Utterance utterance);
  external void cancel();
}

extension type _Voice(JSObject _) implements JSObject {
  external String get lang;
  external bool? get localService;
}

@JS('SpeechSynthesisUtterance')
extension type _Utterance._(JSObject _) implements JSObject {
  external _Utterance(String text);
  external set lang(String language);
  external set rate(double value);
  external set pitch(double value);
  external _Voice? voice;
  external set onend(JSFunction callback);
  external set onerror(JSFunction callback);
}

/// flutter_tts on Web omits localService and reselects by name. Bind the
/// browser's verified voice object directly, even for identical voice names.
class OfflineSpeech {
  _Voice? _voice;
  double _rate = 1;
  Completer<void>? _playing;

  Future<void> prepare(
    String language,
    double rate,
    bool Function() current,
  ) async {
    _voice = null;
    final voices = _synthesis?.getVoices().toDart;
    if (voices != null) {
      int? best;
      for (final voice in voices) {
        final rank = speechLocaleRank(voice.lang, language);
        if (voice.localService == true &&
            rank != null &&
            (best == null || rank < best)) {
          best = rank;
          _voice = voice;
          _rate = rate * 2;
        }
      }
      if (_voice != null) return;
    }
    // Some browsers publish voices after initial page load. Recheck on the
    // next narration or replay instead of speaking through a remote default.
    throw StateError('No verified offline voice');
  }

  Future<void> speak(String text) async {
    final voice = _voice!;
    final utterance = _Utterance(text)
      ..lang = voice.lang
      ..rate = _rate
      ..pitch = 1.05
      ..voice = voice;
    if (utterance.voice?.localService != true) {
      throw StateError('Cannot select local voice');
    }
    final done = Completer<void>();
    _playing = done;
    utterance.onend = ((JSAny? _) {
      if (!done.isCompleted) done.complete();
    }).toJS;
    utterance.onerror = ((JSAny? _) {
      if (!done.isCompleted) {
        done.completeError(StateError('Local speech failed'));
      }
    }).toJS;
    try {
      _synthesis!.speak(utterance);
      await done.future;
    } finally {
      if (identical(_playing, done)) _playing = null;
    }
  }

  Future<void> stop() async {
    final pending = _playing;
    _playing = null;
    _voice = null;
    if (pending == null || pending.isCompleted) return;
    pending.complete();
    _synthesis?.cancel();
  }
}
