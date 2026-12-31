/// Pure-Dart Audio Ducking & audio preference state machine (zero Flutter imports).
///
/// Behavior:
/// - Normal BGM target volume: `1.0`
/// - Active voice speech / English listening ducked BGM volume: `0.25`
/// - Muted BGM (`bgmEnabled == false`): `0.0` at all times
typedef BgmVolumeListener = void Function(double volume);

/// Immutable snapshot of current audio ducking and mute preferences.
class AudioDuckingState {
  const AudioDuckingState({
    required this.bgmEnabled,
    required this.sfxEnabled,
    required this.isVoiceActive,
    required this.targetBgmVolume,
  });

  final bool bgmEnabled;
  final bool sfxEnabled;
  final bool isVoiceActive;
  final double targetBgmVolume;

  bool get isDucked => bgmEnabled && isVoiceActive;

  AudioDuckingState copyWith({
    bool? bgmEnabled,
    bool? sfxEnabled,
    bool? isVoiceActive,
    double? targetBgmVolume,
  }) {
    return AudioDuckingState(
      bgmEnabled: bgmEnabled ?? this.bgmEnabled,
      sfxEnabled: sfxEnabled ?? this.sfxEnabled,
      isVoiceActive: isVoiceActive ?? this.isVoiceActive,
      targetBgmVolume: targetBgmVolume ?? this.targetBgmVolume,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AudioDuckingState &&
          bgmEnabled == other.bgmEnabled &&
          sfxEnabled == other.sfxEnabled &&
          isVoiceActive == other.isVoiceActive &&
          targetBgmVolume == other.targetBgmVolume;

  @override
  int get hashCode =>
      Object.hash(bgmEnabled, sfxEnabled, isVoiceActive, targetBgmVolume);
}

/// Deterministic, reference-counted BGM ducking controller.
class AudioDuckingController {
  AudioDuckingController({
    bool bgmEnabled = true,
    bool sfxEnabled = true,
    this.normalBgmVolume = kNormalBgmVolume,
    this.duckedBgmVolume = kDuckedBgmVolume,
    BgmVolumeListener? onBgmVolumeChanged,
  }) : _state = AudioDuckingState(
          bgmEnabled: bgmEnabled,
          sfxEnabled: sfxEnabled,
          isVoiceActive: false,
          targetBgmVolume: bgmEnabled ? normalBgmVolume : kMutedVolume,
        ) {
    if (onBgmVolumeChanged != null) {
      _listeners.add(onBgmVolumeChanged);
    }
  }

  static const double kNormalBgmVolume = 1.0;
  static const double kDuckedBgmVolume = 0.25;
  static const double kMutedVolume = 0.0;
  static const Duration kDefaultRestoreDuration = Duration(milliseconds: 150);

  final double normalBgmVolume;
  final double duckedBgmVolume;

  final List<BgmVolumeListener> _listeners = <BgmVolumeListener>[];
  final _sfxMuteListeners = <void Function()>{};
  AudioDuckingState _state;
  int _activeVoiceCount = 0;

  bool get bgmEnabled => _state.bgmEnabled;
  bool get sfxEnabled => _state.sfxEnabled;
  bool get isVoiceActive => _state.isVoiceActive;
  bool get isDucked => _state.isDucked;
  double get currentBgmVolume => _state.targetBgmVolume;
  AudioDuckingState get state => _state;

  void addVolumeListener(BgmVolumeListener listener) {
    if (!_listeners.contains(listener)) {
      _listeners.add(listener);
    }
  }

  void removeVolumeListener(BgmVolumeListener listener) {
    _listeners.remove(listener);
  }

  /// Marks a voice narration clip as active and ducks BGM to `0.25` (or `0.0` if muted).
  double beginVoice() {
    _activeVoiceCount += 1;
    return _recalculateAndNotify();
  }

  /// Marks a voice narration clip as finished and restores BGM to `1.0` once
  /// all active clips complete (or keeps `0.0` if muted).
  double endVoice() {
    if (_activeVoiceCount > 0) {
      _activeVoiceCount -= 1;
    }
    return _recalculateAndNotify();
  }

  /// Force-clears all active voice counts (e.g. on explicit `stop()` or `dispose()`).
  double resetVoice() {
    _activeVoiceCount = 0;
    return _recalculateAndNotify();
  }

  /// Toggles BGM output; when `false`, volume stays `0.0` regardless of speech state.
  double setBgmEnabled(bool enabled) {
    _state = _state.copyWith(bgmEnabled: enabled);
    return _recalculateAndNotify();
  }

  void addSfxMuteListener(void Function() listener) =>
      _sfxMuteListeners.add(listener);

  void removeSfxMuteListener(void Function() listener) =>
      _sfxMuteListeners.remove(listener);

  /// Stop a cue already playing or loading, including after a settings restore.
  void setSfxEnabled(bool enabled) {
    if (enabled == _state.sfxEnabled) return;
    _state = _state.copyWith(sfxEnabled: enabled);
    if (!enabled) {
      for (final stop in _sfxMuteListeners.toList()) {
        stop();
      }
    }
  }

  /// Batch-syncs audio mute preferences (e.g. from `ParentSettingsRecord`).
  double syncPreferences({bool? bgmEnabled, bool? sfxEnabled}) {
    if (sfxEnabled != null) setSfxEnabled(sfxEnabled);
    _state = _state.copyWith(bgmEnabled: bgmEnabled);
    return _recalculateAndNotify();
  }

  /// Runs [action] while BGM is ducked, guaranteeing restoration in `finally`
  /// even if [action] throws an exception.
  Future<T> runWithVoiceDucking<T>(Future<T> Function() action) async {
    beginVoice();
    try {
      return await action();
    } finally {
      endVoice();
    }
  }

  double _computeTargetVolume(bool voiceActive) {
    if (!_state.bgmEnabled) {
      return kMutedVolume;
    }
    return voiceActive ? duckedBgmVolume : normalBgmVolume;
  }

  double _recalculateAndNotify() {
    final prevVolume = _state.targetBgmVolume;
    final voiceActive = _activeVoiceCount > 0;
    final nextVolume = _computeTargetVolume(voiceActive);
    _state = _state.copyWith(
      isVoiceActive: voiceActive,
      targetBgmVolume: nextVolume,
    );
    if (nextVolume != prevVolume) {
      for (final listener in List<BgmVolumeListener>.from(_listeners)) {
        listener(nextVolume);
      }
    }
    return nextVolume;
  }
}
