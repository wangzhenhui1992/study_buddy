import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

import 'offline_speech_locale.dart';

/// Android's voice metadata uses String values, including "0" for local
/// speech and tab-separated feature flags. Do not fall back to a default voice.
class OfflineSpeech {
  FlutterTts? _tts;

  List<Map<String, String>> _candidates(Object? voices, String language) {
    if (voices is! List) return const [];
    final entries = voices.whereType<Map>();
    final counts = <(Object?, Object?), int>{};
    for (final voice in entries) {
      // Android selects the first matching (name, locale). An ambiguous pair
      // could select an uninstalled or network-only voice.
      final key = (voice['name'], voice['locale']);
      counts[key] = (counts[key] ?? 0) + 1;
    }
    final candidates = <Map<String, String>>[];
    for (final voice in entries) {
      final name = voice['name'];
      final locale = voice['locale'];
      final network = voice['network_required'];
      final features = voice['features'];
      if (name is! String ||
          name.trim().isEmpty ||
          locale is! String ||
          speechLocaleRank(locale, language) == null ||
          (network != '0' && network != 0) ||
          features is! String ||
          features.toLowerCase().contains('notinstalled') ||
          features.toLowerCase().contains('networktts') ||
          counts[(name, locale)] != 1) {
        continue;
      }
      candidates.add({'name': name, 'locale': locale});
    }
    int rank(Map<String, String> v) =>
        speechLocaleRank(v['locale']!, language)!;
    candidates.sort((a, b) => rank(a).compareTo(rank(b)));
    return candidates;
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
    final voices = _candidates(await tts.getVoices, language);
    var selected = false;
    for (final voice in voices) {
      if (!current()) return;
      try {
        final tag = voice['locale']!.replaceAll('_', '-');
        if (await tts.isLanguageInstalled(tag) != true) continue;
        if (!current()) return;
        // setLanguage would reset the verified voice to the system default.
        if (await tts.setVoice(voice) == 1) {
          selected = true;
          break;
        }
      } catch (_) {
        // A stale entry must not hide the next verified local candidate.
      }
    }
    if (!selected) throw StateError('No verified offline voice');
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
