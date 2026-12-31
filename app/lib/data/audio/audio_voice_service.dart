import '../../content_engine/pack_asset_source.dart';
import '../../domain/pack_models/common_models.dart';
import 'audio_ducking_controller.dart';

enum VoicePlaybackChannel {
  assetAudio,
  localFileAudio,
  tts,
  silentFallback,
}

/// Gentle, child-friendly interactive sound-effect cues.
enum SfxCue {
  tap,
  correct,
  gentleRetry,
  hint,
  stageAdvance,
  beamHit,
  victory,
}

class VoicePlaybackResult {
  const VoicePlaybackResult({
    required this.channel,
    required this.spokenText,
    this.resolvedAssetPath,
    this.errorMessage,
  });

  final VoicePlaybackChannel channel;
  final String spokenText;
  final String? resolvedAssetPath;
  final String? errorMessage;
}

class SfxPlaybackResult {
  const SfxPlaybackResult({
    required this.cue,
    required this.played,
    required this.muted,
    this.resolvedAssetPath,
    this.fallbackReason,
  });

  final SfxCue cue;
  final bool played;
  final bool muted;
  final String? resolvedAssetPath;
  final String? fallbackReason;
}

/// Dual-track offline voice + SFX service contract:
/// 1. Prefer bundled offline audio assets or extracted local `.sbp` audio files
///    (`just_audio`) when `audioStatus == 'ready'`
/// 2. Fall back to offline device TTS (`flutter_tts`)
/// 3. Automatically duck BGM via [AudioDuckingController] during speech and
///    restore in `finally`
/// 4. Play gentle interactive [SfxCue] cues safely without blocking UI or
///    interrupting active voice narration.
abstract class AudioVoiceService {
  bool get isSpeaking;

  AudioDuckingController get duckingController;

  double get currentBgmVolume;

  Future<VoicePlaybackResult> speak(
    VoiceScript script, {
    String? packRootPath,
    PackLocation? packLocation,
  });

  Future<SfxPlaybackResult> playSfx(
    SfxCue cue, {
    String? packRootPath,
    PackLocation? packLocation,
  });

  void setAudioPreferences({
    bool? bgmEnabled,
    bool? sfxEnabled,
  });

  Future<void> stop();

  Future<void> dispose();
}

/// Safe silent implementation useful in headless tests or muted scenarios.
class RecordingAudioVoiceService implements AudioVoiceService {
  RecordingAudioVoiceService({
    AudioDuckingController? duckingController,
  }) : duckingController = duckingController ?? AudioDuckingController();

  @override
  final AudioDuckingController duckingController;

  final List<VoiceScript> spokenScripts = <VoiceScript>[];
  final List<PackLocation?> spokenPackLocations = <PackLocation?>[];
  final List<SfxCue> playedSfx = <SfxCue>[];
  final List<PackLocation?> playedSfxPackLocations = <PackLocation?>[];
  final List<double> bgmVolumesDuringSpeak = <double>[];
  int stopCount = 0;
  bool _speaking = false;

  @override
  bool get isSpeaking => _speaking;

  @override
  double get currentBgmVolume => duckingController.currentBgmVolume;

  @override
  Future<VoicePlaybackResult> speak(
    VoiceScript script, {
    String? packRootPath,
    PackLocation? packLocation,
  }) async {
    _speaking = true;
    duckingController.beginVoice();
    try {
      bgmVolumesDuringSpeak.add(duckingController.currentBgmVolume);
      spokenScripts.add(script);
      spokenPackLocations.add(packLocation);
      return VoicePlaybackResult(
        channel: VoicePlaybackChannel.silentFallback,
        spokenText: script.text,
      );
    } finally {
      _speaking = false;
      duckingController.endVoice();
    }
  }

  @override
  Future<SfxPlaybackResult> playSfx(
    SfxCue cue, {
    String? packRootPath,
    PackLocation? packLocation,
  }) async {
    if (!duckingController.sfxEnabled) {
      return SfxPlaybackResult(
        cue: cue,
        played: false,
        muted: true,
      );
    }
    playedSfx.add(cue);
    playedSfxPackLocations.add(packLocation);
    return SfxPlaybackResult(
      cue: cue,
      played: true,
      muted: false,
    );
  }

  @override
  void setAudioPreferences({bool? bgmEnabled, bool? sfxEnabled}) {
    duckingController.syncPreferences(
      bgmEnabled: bgmEnabled,
      sfxEnabled: sfxEnabled,
    );
  }

  @override
  Future<void> stop() async {
    stopCount += 1;
    _speaking = false;
    duckingController.resetVoice();
  }

  @override
  Future<void> dispose() async {
    _speaking = false;
    duckingController.resetVoice();
  }
}
