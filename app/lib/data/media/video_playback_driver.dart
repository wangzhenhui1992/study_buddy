import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'video_media_source.dart';

/// Lifecycle & transport status emitted by a [VideoPlaybackDriver].
enum VideoDriverStatus {
  uninitialized,
  initializing,
  ready,
  playing,
  paused,
  completed,
  error,
  disposed,
}

/// Immutable playback snapshot emitted via [VideoPlaybackDriver.stateStream].
class VideoPlaybackState {
  const VideoPlaybackState({
    this.status = VideoDriverStatus.uninitialized,
    this.position = Duration.zero,
    this.duration = Duration.zero,
    this.volume = 1.0,
    this.aspectRatio = 16 / 9,
    this.isBuffering = false,
    this.errorMessage,
  });

  final VideoDriverStatus status;
  final Duration position;
  final Duration duration;
  final double volume;
  final double aspectRatio;
  final bool isBuffering;
  final String? errorMessage;

  bool get isInitialized =>
      status == VideoDriverStatus.ready ||
      status == VideoDriverStatus.playing ||
      status == VideoDriverStatus.paused ||
      status == VideoDriverStatus.completed;

  bool get isPlaying => status == VideoDriverStatus.playing;
  bool get isCompleted => status == VideoDriverStatus.completed;
  bool get hasError => status == VideoDriverStatus.error;

  VideoPlaybackState copyWith({
    VideoDriverStatus? status,
    Duration? position,
    Duration? duration,
    double? volume,
    double? aspectRatio,
    bool? isBuffering,
    String? errorMessage,
    bool clearErrorMessage = false,
  }) {
    return VideoPlaybackState(
      status: status ?? this.status,
      position: position ?? this.position,
      duration: duration ?? this.duration,
      volume: volume ?? this.volume,
      aspectRatio: aspectRatio ?? this.aspectRatio,
      isBuffering: isBuffering ?? this.isBuffering,
      errorMessage:
          clearErrorMessage ? null : (errorMessage ?? this.errorMessage),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is VideoPlaybackState &&
        other.status == status &&
        other.position == position &&
        other.duration == duration &&
        other.volume == volume &&
        other.aspectRatio == aspectRatio &&
        other.isBuffering == isBuffering &&
        other.errorMessage == errorMessage;
  }

  @override
  int get hashCode => Object.hash(
        status,
        position,
        duration,
        volume,
        aspectRatio,
        isBuffering,
        errorMessage,
      );

  @override
  String toString() =>
      'VideoPlaybackState(status: $status, pos: ${position.inMilliseconds}ms, '
      'dur: ${duration.inMilliseconds}ms, vol: $volume, error: $errorMessage)';
}

/// Thin testable abstraction over offline video playback so unit and widget
/// tests can deterministically drive positions, pauses, and decode errors
/// without requiring an Android emulator or native decoder.
abstract class VideoPlaybackDriver {
  VideoPlaybackState get currentState;

  Stream<Duration> get positionStream;

  Stream<VideoPlaybackState> get stateStream;

  Future<void> initialize(VideoMediaSource source);

  Future<void> play();

  Future<void> pause();

  Future<void> seekTo(Duration position);

  Future<void> setVolume(double volume);

  Widget buildVideoView(BuildContext context);

  Future<void> dispose();
}

/// Deterministic in-memory test double for [VideoPlaybackDriver].
///
/// Supports simulating timeline progression ([emitPosition], [advanceBy]),
/// initialization failures ([failInitializeWith] / [failOnFileSource]) to verify
/// automatic storyboard slideshow degradation, and full command history logging.
class FakeVideoPlaybackDriver implements VideoPlaybackDriver {
  FakeVideoPlaybackDriver({
    this.duration = const Duration(seconds: 95),
    this.aspectRatio = 16 / 9,
    this.failInitializeWith,
    this.failOnFileSource = false,
    this.videoViewBuilder,
  });

  final Duration duration;
  final double aspectRatio;
  Object? failInitializeWith;
  bool failOnFileSource;
  final WidgetBuilder? videoViewBuilder;

  final StreamController<Duration> _positionController =
      StreamController<Duration>.broadcast();
  final StreamController<VideoPlaybackState> _stateController =
      StreamController<VideoPlaybackState>.broadcast();

  VideoPlaybackState _state = const VideoPlaybackState();

  VideoMediaSource? initializedSource;
  int initializeCallCount = 0;
  int playCallCount = 0;
  int pauseCallCount = 0;
  int seekCallCount = 0;
  int disposeCallCount = 0;
  final List<Duration> seekHistory = <Duration>[];
  final List<double> volumeHistory = <double>[];

  bool get isDisposed => _state.status == VideoDriverStatus.disposed;

  @override
  VideoPlaybackState get currentState => _state;

  @override
  Stream<Duration> get positionStream => _positionController.stream;

  @override
  Stream<VideoPlaybackState> get stateStream => _stateController.stream;

  void _emitState(VideoPlaybackState next, {bool emitPosition = false}) {
    if (isDisposed && next.status != VideoDriverStatus.disposed) {
      return;
    }
    _state = next;
    if (!_stateController.isClosed) {
      _stateController.add(next);
    }
    if (emitPosition && !_positionController.isClosed) {
      _positionController.add(next.position);
    }
  }

  @override
  Future<void> initialize(VideoMediaSource source) async {
    if (isDisposed) {
      throw StateError('FakeVideoPlaybackDriver has already been disposed');
    }
    initializeCallCount += 1;
    initializedSource = source;
    source.validateOfflinePath();

    _emitState(
      _state.copyWith(
        status: VideoDriverStatus.initializing,
        clearErrorMessage: true,
      ),
    );

    if (failOnFileSource && source is FileVideoMediaSource) {
      final err = UnsupportedError(
        'Simulated unsupported file source on web: ${source.filePath}',
      );
      _emitState(
        _state.copyWith(
          status: VideoDriverStatus.error,
          errorMessage: err.toString(),
        ),
      );
      throw err;
    }

    final injectedError = failInitializeWith;
    if (injectedError != null) {
      _emitState(
        _state.copyWith(
          status: VideoDriverStatus.error,
          errorMessage: injectedError.toString(),
        ),
      );
      throw injectedError;
    }

    _emitState(
      VideoPlaybackState(
        status: VideoDriverStatus.ready,
        position: Duration.zero,
        duration: duration,
        volume: _state.volume,
        aspectRatio: aspectRatio > 0 ? aspectRatio : 16 / 9,
      ),
      emitPosition: true,
    );
  }

  @override
  Future<void> play() async {
    if (isDisposed || !_state.isInitialized) {
      return;
    }
    playCallCount += 1;
    _emitState(
      _state.copyWith(
        status: VideoDriverStatus.playing,
        clearErrorMessage: true,
      ),
    );
  }

  @override
  Future<void> pause() async {
    if (isDisposed || !_state.isInitialized) {
      return;
    }
    pauseCallCount += 1;
    _emitState(
      _state.copyWith(status: VideoDriverStatus.paused),
    );
  }

  @override
  Future<void> seekTo(Duration position) async {
    if (isDisposed || !_state.isInitialized) {
      return;
    }
    seekCallCount += 1;
    final clamped = _clampPosition(position);
    seekHistory.add(clamped);
    final reachedEnd = duration > Duration.zero && clamped >= duration;
    _emitState(
      _state.copyWith(
        position: clamped,
        status: reachedEnd ? VideoDriverStatus.completed : _state.status,
      ),
      emitPosition: true,
    );
  }

  @override
  Future<void> setVolume(double volume) async {
    if (isDisposed) {
      return;
    }
    final clamped = volume.clamp(0.0, 1.0);
    volumeHistory.add(clamped);
    _emitState(_state.copyWith(volume: clamped));
  }

  /// Deterministically pushes a simulated playback timestamp [position].
  void emitPosition(Duration position) {
    if (isDisposed || !_state.isInitialized) {
      return;
    }
    final clamped = _clampPosition(position);
    final reachedEnd = duration > Duration.zero && clamped >= duration;
    _emitState(
      _state.copyWith(
        position: clamped,
        status: reachedEnd ? VideoDriverStatus.completed : _state.status,
      ),
      emitPosition: true,
    );
  }

  /// Advances current playback position by [delta].
  void advanceBy(Duration delta) {
    emitPosition(_state.position + delta);
  }

  /// Simulates reaching the end of the offline video file.
  void simulateCompleted() {
    emitPosition(duration);
  }

  /// Simulates a mid-playback decoder error.
  void simulateError(String message) {
    if (isDisposed) {
      return;
    }
    _emitState(
      _state.copyWith(
        status: VideoDriverStatus.error,
        errorMessage: message,
      ),
    );
  }

  Duration _clampPosition(Duration raw) {
    if (raw < Duration.zero) {
      return Duration.zero;
    }
    if (duration > Duration.zero && raw > duration) {
      return duration;
    }
    return raw;
  }

  @override
  Widget buildVideoView(BuildContext context) {
    if (videoViewBuilder != null) {
      return videoViewBuilder!(context);
    }
    return AspectRatio(
      key: const ValueKey<String>('fake_video_playback_view'),
      aspectRatio: _state.aspectRatio > 0 ? _state.aspectRatio : 16 / 9,
      child: ColoredBox(
        color: const Color(0xFF1F2B24),
        child: Center(
          child: Text(
            initializedSource?.path ?? 'offline-video',
            style: const TextStyle(color: Color(0xFFFFF9EE), fontSize: 12),
          ),
        ),
      ),
    );
  }

  @override
  Future<void> dispose() async {
    if (isDisposed) {
      return;
    }
    disposeCallCount += 1;
    _state = _state.copyWith(status: VideoDriverStatus.disposed);
    if (!_stateController.isClosed) {
      _stateController.add(_state);
      await _stateController.close();
    }
    if (!_positionController.isClosed) {
      await _positionController.close();
    }
  }
}
