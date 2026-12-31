import 'dart:async';

import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';

import '../../content_engine/pack_asset_source.dart';
import '../../domain/pack_models/common_models.dart';
import 'audio_ducking_controller.dart';
import 'audio_voice_service.dart';
import 'offline_speech_native.dart'
    if (dart.library.js_interop) 'offline_speech_web.dart';

/// Thin driver interfaces allowing deterministic unit testing without native plugins.
abstract class LocalAssetAudioDriver {
  Future<void> playAsset(String assetPath);
  Future<void> playFile(String filePath);
  Future<void> stop();
  Future<void> dispose();
}

/// A data payload can never select an external host or a path on disk.
abstract interface class MemorySfxDriver implements LocalAssetAudioDriver {
  Future<void> playMemoryCue(UriData clip);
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

class JustAudioAssetDriver implements MemorySfxDriver {
  AudioPlayer? _player;
  int _generation = 0;

  AudioPlayer _ensurePlayer() => _player ??= AudioPlayer();

  @override
  Future<void> playAsset(String assetPath) =>
      _play((player) => player.setAsset(assetPath));

  @override
  Future<void> playFile(String filePath) =>
      _play((player) => player.setFilePath(filePath));

  @override
  Future<void> playMemoryCue(UriData clip) => _play(
    (player) => player.setAudioSource(ProgressiveAudioSource(clip.uri)),
  );

  Future<void> _play(Future<void> Function(AudioPlayer player) load) async {
    final generation = ++_generation;
    final player = _ensurePlayer();
    await player.stop();
    if (generation != _generation) return;
    await load(player);
    if (generation == _generation) await player.play();
  }

  @override
  Future<void> stop() async {
    _generation++;
    await _player?.stop();
  }

  @override
  Future<void> dispose() async {
    _generation++;
    final player = _player;
    _player = null;
    if (player != null) {
      await player.dispose();
    }
  }
}

class FlutterTtsOfflineDriver implements OfflineTtsDriver {
  final _speech = OfflineSpeech();
  Completer<void>? _interrupt;

  @override
  Future<void> speak({
    required String text,
    required String language,
    required double speechRate,
  }) async {
    final previous = _interrupt == null ? null : stop();
    final interrupt = Completer<void>();
    _interrupt = interrupt;
    bool current() => identical(_interrupt, interrupt);

    // Some engines omit the completion event on stop, failure or suspension.
    Future<void> waitFor(Future<void> work, Duration limit) async {
      await Future.any([work, interrupt.future]).timeout(limit);
      if (!current()) throw StateError('Speech interrupted');
    }

    try {
      const setup = Duration(seconds: 3);
      if (previous != null) await waitFor(previous, setup);
      await waitFor(_speech.prepare(language, speechRate, current), setup);
      final seconds = (text.runes.length ~/ 2 + 8).clamp(10, 90);
      await waitFor(_speech.speak(text), Duration(seconds: seconds));
    } catch (_) {
      if (current()) await stop();
      rethrow;
    } finally {
      if (current()) _interrupt = null;
    }
  }

  @override
  Future<void> stop() async {
    final interrupt = _interrupt;
    if (interrupt == null) return;
    _interrupt = null;
    interrupt.complete();
    try {
      await _speech.stop().timeout(const Duration(milliseconds: 600));
    } catch (_) {
      // Native speech can disappear while a page is being suspended.
    }
  }
}

/// Production dual-track offline voice service (`just_audio` -> `flutter_tts` -> silent fallback)
/// integrated with [AudioDuckingController] and a non-blocking dedicated SFX channel.
class AudioVoiceImpl implements AudioVoiceService {
  AudioVoiceImpl({
    LocalAssetAudioDriver? assetDriver,
    LocalAssetAudioDriver? sfxDriver,
    OfflineTtsDriver? ttsDriver,
    AssetExistsChecker? assetExists,
    this.fileExists,
    AudioDuckingController? duckingController,
    this.defaultPackRoot = kBuiltinStarterPackRoot,
  })  : _assetDriver = assetDriver ?? JustAudioAssetDriver(),
        _sfxDriver = sfxDriver ?? JustAudioAssetDriver(),
        _ttsDriver = ttsDriver ?? FlutterTtsOfflineDriver(),
        _assetExists = assetExists ?? bundledAssetLookup(rootBundle),
        _duckingController = duckingController ?? AudioDuckingController() {
    _duckingController.addSfxMuteListener(_muteSfx);
  }

  final LocalAssetAudioDriver _assetDriver;
  final LocalAssetAudioDriver _sfxDriver;
  final OfflineTtsDriver _ttsDriver;
  final AssetExistsChecker _assetExists;
  final AssetExistsChecker? fileExists;
  final AudioDuckingController _duckingController;
  final String defaultPackRoot;

  int _sfxGeneration = 0;
  final _memoryCues = Expando<Map<SfxCue, UriData?>>();
  bool _isSpeaking = false;
  bool _disposed = false;
  int _generation = 0;

  @override
  bool get isSpeaking => _isSpeaking;

  @override
  AudioDuckingController get duckingController => _duckingController;

  @override
  double get currentBgmVolume => _duckingController.currentBgmVolume;

  @override
  Future<VoicePlaybackResult> speak(
    VoiceScript script, {
    String? packRootPath,
    PackLocation? packLocation,
  }) async {
    final trimmed = script.text.trim();
    if (trimmed.isEmpty) {
      return const VoicePlaybackResult(
        channel: VoicePlaybackChannel.silentFallback,
        spokenText: '',
      );
    }

    final interrupted = VoicePlaybackResult(
      channel: VoicePlaybackChannel.silentFallback,
      spokenText: trimmed,
    );
    if (_disposed) return interrupted;
    final generation = ++_generation;
    await _stopDrivers();
    if (generation != _generation) return interrupted;
    _isSpeaking = true;
    _duckingController.beginVoice();

    try {
      // Track 1: Pre-generated offline audio (local external `.sbp` file or
      // bundled Flutter asset) if marked ready and present.
      if (script.hasReadyAudio) {
        final rawAudioPath = script.audioPath!;
        if (packLocation != null) {
          try {
            switch (packLocation.kind) {
              case PackLocationKind.localDirectory:
                final resolvedFilePath = packLocation.resolvePath(rawAudioPath);
                final exists = fileExists != null
                    ? await fileExists!(resolvedFilePath)
                    : await packLocation.exists(rawAudioPath);
                if (generation != _generation) return interrupted;
                if (exists) {
                  await _assetDriver.playFile(resolvedFilePath);
                  if (generation != _generation) return interrupted;
                  return VoicePlaybackResult(
                    channel: VoicePlaybackChannel.localFileAudio,
                    spokenText: trimmed,
                    resolvedAssetPath: resolvedFilePath,
                  );
                }
              case PackLocationKind.builtinAsset:
                final resolvedAssetPath =
                    packLocation.resolvePath(rawAudioPath);
                final exists = await _assetExists(resolvedAssetPath);
                if (generation != _generation) return interrupted;
                if (exists) {
                  await _assetDriver.playAsset(resolvedAssetPath);
                  if (generation != _generation) return interrupted;
                  return VoicePlaybackResult(
                    channel: VoicePlaybackChannel.assetAudio,
                    spokenText: trimmed,
                    resolvedAssetPath: resolvedAssetPath,
                  );
                }
              case PackLocationKind.inMemoryBytes:
                // Web / in-memory external packs have no local disk path for
                // `just_audio.setFilePath`; fall through cleanly to offline TTS.
                break;
            }
          } catch (_) {
            // Fall through cleanly to offline device TTS.
          }
        } else {
          final resolvedPath = _resolveAudioAssetPath(
            rawAudioPath,
            packRootPath ?? defaultPackRoot,
          );
          try {
            final exists = await _assetExists(resolvedPath);
            if (generation != _generation) return interrupted;
            if (exists) {
              await _assetDriver.playAsset(resolvedPath);
              if (generation != _generation) return interrupted;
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
      }

      // Track 2: Local device offline TTS with child-friendly speech rate.
      if (generation != _generation) return interrupted;
      try {
        await _ttsDriver.speak(
          text: trimmed,
          language: mapTtsLocale(script.locale),
          speechRate: mapSpeechRate(script.speed),
        );
        if (generation != _generation) return interrupted;
        return VoicePlaybackResult(
          channel: VoicePlaybackChannel.tts,
          spokenText: trimmed,
        );
      } catch (err) {
        // Track 3: Safe silent fallback so missing TTS engines never block UI.
        return VoicePlaybackResult(
          channel: VoicePlaybackChannel.silentFallback,
          spokenText: trimmed,
          errorMessage: err.toString(),
        );
      }
    } finally {
      // A cancelled utterance must not undo a newer utterance's ducking.
      if (generation == _generation) {
        _isSpeaking = false;
        _duckingController.endVoice();
      }
    }
  }

  void _muteSfx() {
    _sfxGeneration++;
    Future<void>.sync(_sfxDriver.stop).ignore();
  }

  /// Encode a short MP3 once per cue and loaded pack, just like just_audio's
  /// Web asset loader. The cache goes away when the pack is unloaded.
  UriData? _memoryCue(PackLocation pack, SfxCue cue, String relative) {
    final cache = _memoryCues[pack] ??= {};
    return cache.putIfAbsent(cue, () {
      final bytes = pack.tryReadBytesSync(relative, maxBytes: 128 * 1024);
      if (bytes == null || !_hasMp3Frame(bytes)) return null;
      return UriData.fromBytes(bytes, mimeType: 'audio/mpeg');
    });
  }

  // Skip an optional ID3 tag and check for an MPEG Layer III frame header.
  // The local decoder remains responsible for the entire track.
  static bool _hasMp3Frame(Uint8List data) {
    var offset = 0;
    if (data.length >= 10 &&
        data[0] == 0x49 && data[1] == 0x44 && data[2] == 0x33) {
      var size = 0;
      for (var i = 6; i < 10; i++) {
        if (data[i] >= 128) return false;
        size = (size << 7) | data[i];
      }
      offset = 10 + size;
    }
    return data.length >= offset + 4 &&
        data[offset] == 0xff &&
        (data[offset + 1] & 0xe6) == 0xe2 &&
        (data[offset + 1] & 0x18) != 0x08 &&
        (data[offset + 2] & 0x0c) != 0x0c &&
        (data[offset + 2] >> 4) != 0x0f;
  }

  /// Prefer the owning pack, then the app's common cues.
  @override
  Future<SfxPlaybackResult> playSfx(
    SfxCue cue, {
    String? packRootPath,
    PackLocation? packLocation,
  }) async {
    final generation = ++_sfxGeneration;
    bool current() =>
        !_disposed && generation == _sfxGeneration && _duckingController.sfxEnabled;

    final fileName = sfxAssetFileName(cue);
    final relative = 'assets/sfx/$fileName';
    final common = 'assets/sound/$fileName';
    String? failure;
    for (final bundled in [false, true]) {
      if (!current()) break;
      try {
        final file = !bundled && packLocation?.isLocalDirectory == true;
        final path = bundled
            ? common
            : packLocation?.resolvePath(relative) ??
                _resolveAudioAssetPath(relative, packRootPath ?? defaultPackRoot);
        if (!bundled && packLocation != null && packLocation.isInMemoryBytes) {
          final driver = _sfxDriver;
          if (driver is! MemorySfxDriver) continue;
          final clip = _memoryCue(packLocation, cue, relative);
          if (clip == null) continue;
          await driver.playMemoryCue(clip);
        } else {
          final exists = file
              ? await (fileExists?.call(path) ?? packLocation!.exists(relative))
              : await _assetExists(path);
          if (!current()) break;
          if (!exists) continue;
          if (file) {
            await _sfxDriver.playFile(path);
          } else {
            await _sfxDriver.playAsset(path);
          }
        }
        if (!current()) break;
        return SfxPlaybackResult(
          cue: cue,
          played: true,
          muted: false,
          resolvedAssetPath: path,
        );
      } catch (error) {
        // A corrupt pack cue must not prevent the common sound or the lesson.
        failure = error.toString();
      }
    }
    return SfxPlaybackResult(
      cue: cue,
      played: false,
      muted: !_duckingController.sfxEnabled,
      resolvedAssetPath: current() ? common : null,
      fallbackReason: current() ? failure ?? 'asset_missing' : null,
    );
  }

  @override
  void setAudioPreferences({bool? bgmEnabled, bool? sfxEnabled}) {
    _duckingController.syncPreferences(
      bgmEnabled: bgmEnabled,
      sfxEnabled: sfxEnabled,
    );
  }

  @override
  Future<void> stop() {
    _generation++;
    return _stopDrivers();
  }

  Future<void> _stopDrivers() async {
    _isSpeaking = false;
    _duckingController.resetVoice();
    Future<void> safely(Future<void> Function() stop) async {
      try {
        await stop().timeout(const Duration(seconds: 1));
      } catch (_) {
        // A broken platform channel must not block the other audio driver.
      }
    }
    await Future.wait([safely(_assetDriver.stop), safely(_ttsDriver.stop)]);
  }

  @override
  Future<void> dispose() async {
    _disposed = true;
    _duckingController.removeSfxMuteListener(_muteSfx);
    _muteSfx();
    await stop();
    try {
      await _assetDriver.dispose();
    } catch (_) {
      // Ignore disposal errors.
    }
    try {
      await _sfxDriver.dispose();
    } catch (_) {
      // Ignore disposal errors.
    }
  }

  static String sfxAssetFileName(SfxCue cue) {
    switch (cue) {
      case SfxCue.tap:
        return 'sfx_tap.mp3';
      case SfxCue.correct:
        return 'sfx_correct.mp3';
      case SfxCue.gentleRetry:
        return 'sfx_gentle_retry.mp3';
      case SfxCue.hint:
        return 'sfx_hint.mp3';
      case SfxCue.stageAdvance:
        return 'sfx_stage_advance.mp3';
      case SfxCue.beamHit:
        return 'sfx_beam_hit.mp3';
      case SfxCue.victory:
        return 'sfx_victory.mp3';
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
