import '../../domain/pack_models/common_models.dart';

enum VoicePlaybackChannel {
  assetAudio,
  tts,
  silentFallback,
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

/// Dual-track offline voice service contract:
/// 1. Prefer bundled offline audio assets (`just_audio`) when `audioStatus == 'ready'`
/// 2. Fall back to offline device TTS (`flutter_tts`)
/// 3. Never crash or block child interaction if TTS/audio plugins are unavailable.
abstract class AudioVoiceService {
  bool get isSpeaking;

  Future<VoicePlaybackResult> speak(
    VoiceScript script, {
    String? packRootPath,
  });

  Future<void> stop();

  Future<void> dispose();
}

/// Safe silent implementation useful in headless tests or muted scenarios.
class RecordingAudioVoiceService implements AudioVoiceService {
  final List<VoiceScript> spokenScripts = <VoiceScript>[];
  int stopCount = 0;
  bool _speaking = false;

  @override
  bool get isSpeaking => _speaking;

  @override
  Future<VoicePlaybackResult> speak(
    VoiceScript script, {
    String? packRootPath,
  }) async {
    _speaking = true;
    spokenScripts.add(script);
    _speaking = false;
    return VoicePlaybackResult(
      channel: VoicePlaybackChannel.silentFallback,
      spokenText: script.text,
    );
  }

  @override
  Future<void> stop() async {
    stopCount += 1;
    _speaking = false;
  }

  @override
  Future<void> dispose() async {
    _speaking = false;
  }
}
