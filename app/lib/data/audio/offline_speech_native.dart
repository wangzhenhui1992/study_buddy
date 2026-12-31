import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

import 'offline_speech_locale.dart';

/// Android's voice metadata uses String values, including "0" for local
/// speech and tab-separated feature flags. Do not fall back to a default voice.
class OfflineSpeech {
  FlutterTts? _tts;

  Map<String, String> _selectVoice(Object? voices, String language) {
    if (voices is List) {
      final entries = voices.whereType<Map>().toList();
      for (final voice in entries) {
        final name = voice['name'];
        final locale = voice['locale'];
        final network = voice['network_required'];
        final features = voice['features'];
        if (name is! String ||
            name.trim().isEmpty ||
            locale is! String ||
            !matchesSpeechLocale(locale, language) ||
            (network != '0' && network != 0) ||
            features is! String ||
            features.toLowerCase().contains('notinstalled') ||
            features.toLowerCase().contains('networktts')) {
          continue;
        }
        // The plugin looks up the first match by name and locale only.
        if (entries.any(
          (other) =>
              !identical(other, voice) &&
              other['name'] == name &&
              other['locale'] == locale,
        )) {
          continue;
        }
        return {'name': name, 'locale': locale};
      }
    }
    throw StateError('No verified offline voice');
  }

  Future<void> prepare(
    String language,
    double rate,
    bool Function() current,
  ) async {
    if (defaultTargetPlatform != TargetPlatform.android) {
      throw UnsupportedError('Offline speech unavailable');
    }
    final tts = _tts ??= FlutterTts();
    final voice = _selectVoice(await tts.getVoices, language);
    if (!current()) return;
    if (await tts.isLanguageInstalled(voice['locale']!) != true) {
      throw StateError('Local language data unavailable');
    }
    if (!current()) return;
    if (await tts.awaitSpeakCompletion(true) != 1) {
      throw StateError('Speech completion unavailable');
    }
    if (!current()) return;
    await tts.setSpeechRate(rate);
    if (!current()) return;
    await tts.setVolume(1.0);
    if (!current()) return;
    await tts.setPitch(1.05);
    if (!current()) return;
    // setLanguage would reset the explicit voice to the locale's default.
    if (await tts.setVoice(voice) != 1) {
      throw StateError('Cannot select local voice');
    }
  }

  Future<void> speak(String text) async {
    final tts = _tts!;
    // Android reports errors via a callback without resolving speak().
    final error = Completer<void>();
    tts.setErrorHandler((_) {
      if (!error.isCompleted) {
        error.completeError(StateError('Local speech failed'));
      }
    });
    await Future.any([
      error.future,
      tts.speak(text).then<void>((result) {
        if (result != 1) throw StateError('Local speech interrupted');
      }),
    ]);
  }

  Future<void> stop() async {
    await _tts?.stop();
  }
}
