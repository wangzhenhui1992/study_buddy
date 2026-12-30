import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:just_audio/just_audio.dart';

import '../../content_engine/pack_asset_source.dart';
import '../../domain/pack_models/common_models.dart';
import 'audio_voice_service.dart';

/// Thin driver interfaces allowing deterministic unit testing without native plugins.
abstract class LocalAssetAudioDriver {
  Future<void> playAsset(String assetPath);
  Future<void> stop();
  Future<void> dispose();
}

abstract class OfflineTtsDriver {
  Future<void> speak({
    required String text,
    required String language,
    required double speechRate,
  });
  Future<void> stop();
}

typedef AssetExistsChecker = Future<bool> Function(String assetPath);

class JustAudioAssetDriver implements LocalAssetAudioDriver {
  AudioPlayer? _player;

  AudioPlayer _ensurePlayer() => _player ??= AudioPlayer();

  @override
  Future<void> playAsset(String assetPath) async {
    final player = _ensurePlayer();
    await player.stop();
    await player.setAsset(assetPath);
    await player.play();
  }

  @override
  Future<void> stop() async {
    await _player?.stop();
  }

  @override
  Future<void> dispose() async {
    final player = _player;
    _player = null;
    if (player != null) {
      await player.dispose();
    }
  }
}

class FlutterTtsOfflineDriver implements OfflineTtsDriver {
  FlutterTts? _tts;

  FlutterTts _ensureTts() => _tts ??= FlutterTts();

  @override
  Future<void> speak({
    required String text,
    required String language,
    required double speechRate,
  }) async {
    final tts = _ensureTts();
    await tts.stop();
    await tts.setLanguage(language);
    await tts.setSpeechRate(speechRate);
    await tts.setVolume(1.0);
    await tts.setPitch(1.05);
    await tts.speak(text);
  }

  @override
  Future<void> stop() async {
    await _tts?.stop();
  }
}

Future<bool> _defaultAssetExists(String assetPath) async {
  try {
    await rootBundle.load(assetPath);
    return true;
  } catch (_) {
    return false;
  }
}

/// Production dual-track offline voice service (`just_audio` -> `flutter_tts` -> silent fallback).
class AudioVoiceImpl implements AudioVoiceService {
  AudioVoiceImpl({
    LocalAssetAudioDriver? assetDriver,
    OfflineTtsDriver? ttsDriver,
    AssetExistsChecker? assetExists,
    this.defaultPackRoot = kBuiltinStarterPackRoot,
  })  : _assetDriver = assetDriver ?? JustAudioAssetDriver(),
        _ttsDriver = ttsDriver ?? FlutterTtsOfflineDriver(),
        _assetExists = assetExists ?? _defaultAssetExists;

  final LocalAssetAudioDriver _assetDriver;
  final OfflineTtsDriver _ttsDriver;
  final AssetExistsChecker _assetExists;
  final String defaultPackRoot;

  bool _isSpeaking = false;

  @override
  bool get isSpeaking => _isSpeaking;

  @override
  Future<VoicePlaybackResult> speak(
    VoiceScript script, {
    String? packRootPath,
  }) async {
    final trimmed = script.text.trim();
    if (trimmed.isEmpty) {
      return const VoicePlaybackResult(
        channel: VoicePlaybackChannel.silentFallback,
        spokenText: '',
      );
    }

    await stop();
    _isSpeaking = true;

    // Track 1: Pre-generated bundled offline audio asset if marked ready and present.
    if (script.hasReadyAudio) {
      final resolvedPath = _resolveAudioAssetPath(
        script.audioPath!,
        packRootPath ?? defaultPackRoot,
      );
      try {
        final exists = await _assetExists(resolvedPath);
        if (exists) {
          await _assetDriver.playAsset(resolvedPath);
          _isSpeaking = false;
          return VoicePlaybackResult(
            channel: VoicePlaybackChannel.assetAudio,
            spokenText: trimmed,
            resolvedAssetPath: resolvedPath,
          );
        }
      } catch (_) {
        // Fall through cleanly to offline device TTS.
      }
    }

    // Track 2: Local device offline TTS with child-friendly speech rate.
    try {
      await _ttsDriver.speak(
        text: trimmed,
        language: mapTtsLocale(script.locale),
        speechRate: mapSpeechRate(script.speed),
      );
      _isSpeaking = false;
      return VoicePlaybackResult(
        channel: VoicePlaybackChannel.tts,
        spokenText: trimmed,
      );
    } catch (err) {
      // Track 3: Safe silent fallback so missing TTS engines never block UI.
      _isSpeaking = false;
      return VoicePlaybackResult(
        channel: VoicePlaybackChannel.silentFallback,
        spokenText: trimmed,
        errorMessage: err.toString(),
      );
    }
  }

  @override
  Future<void> stop() async {
    _isSpeaking = false;
    try {
      await _assetDriver.stop();
    } catch (_) {
      // Ignore platform audio errors on stop.
    }
    try {
      await _ttsDriver.stop();
    } catch (_) {
      // Ignore platform TTS errors on stop.
    }
  }

  @override
  Future<void> dispose() async {
    await stop();
    try {
      await _assetDriver.dispose();
    } catch (_) {
      // Ignore disposal errors.
    }
  }

  static String mapTtsLocale(String rawLocale) {
    switch (rawLocale) {
      case 'en-US':
        return 'en-US';
      case 'zh-CN':
      case 'zh-en':
      default:
        return 'zh-CN';
    }
  }

  static double mapSpeechRate(String rawSpeed) {
    return rawSpeed == 'slow' ? 0.42 : 0.50;
  }

  static String _resolveAudioAssetPath(String audioPath, String packRoot) {
    if (audioPath.startsWith('$packRoot/')) {
      return audioPath;
    }
    final clean = audioPath.startsWith('/') ? audioPath.substring(1) : audioPath;
    return '$packRoot/$clean';
  }
}
