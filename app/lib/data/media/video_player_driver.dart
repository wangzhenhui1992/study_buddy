import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

import 'video_media_source.dart';
import 'video_playback_driver.dart';
import 'video_player_driver_io.dart'
    if (dart.library.js_interop) 'video_player_driver_web.dart'
    as platform_factory;

/// Factory callback creating an offline-only [VideoPlayerController].
typedef VideoPlayerControllerFactory = VideoPlayerController Function(
  VideoMediaSource source,
);

/// Production [VideoPlaybackDriver] backed by Flutter's official `video_player`
/// plugin (Media3 / ExoPlayer hardware decoder on Android), strictly locked to
/// local offline [VideoMediaSource] inputs.
class VideoPlayerPlaybackDriver implements VideoPlaybackDriver {
  VideoPlayerPlaybackDriver({
    VideoPlayerControllerFactory? controllerFactory,
  }) : _controllerFactory =
            controllerFactory ?? platform_factory.createPlatformVideoPlayerController;

  final VideoPlayerControllerFactory _controllerFactory;
  final StreamController<Duration> _positionController =
      StreamController<Duration>.broadcast();
  final StreamController<VideoPlaybackState> _stateController =
      StreamController<VideoPlaybackState>.broadcast();

  VideoPlayerController? _controller;
  Completer<void>? _cancelInitialization;
  int _generation = 0;
  VideoPlaybackState _state = const VideoPlaybackState();
  Duration? _lastEmittedPosition;
  bool _disposed = false;

  @override
  VideoPlaybackState get currentState => _state;

  @override
  Stream<Duration> get positionStream => _positionController.stream;

  @override
  Stream<VideoPlaybackState> get stateStream => _stateController.stream;

  void _emitState(VideoPlaybackState next, {bool forceEmitPosition = false}) {
    if (_disposed && next.status != VideoDriverStatus.disposed) {
      return;
    }
    final changed = next != _state;
    _state = next;
    if (changed && !_stateController.isClosed) {
      _stateController.add(next);
    }
    if ((forceEmitPosition || _lastEmittedPosition != next.position) &&
        !_positionController.isClosed) {
      _lastEmittedPosition = next.position;
      _positionController.add(next.position);
    }
  }

  @override
  Future<void> initialize(VideoMediaSource source) async {
    if (_disposed) {
      throw StateError('VideoPlayerPlaybackDriver has already been disposed');
    }

    source.validateOfflinePath();
    final generation = ++_generation;
    await _disposeActiveController();
    if (_disposed || generation != _generation) return;

    _emitState(
      _state.copyWith(
        status: VideoDriverStatus.initializing,
        clearErrorMessage: true,
      ),
    );

    try {
      // Keep ownership even before the first decoded frame. A platform that
      // never finishes initialize still needs to receive dispose on exit.
      final candidate = _controller = _controllerFactory(source);
      final cancelled = _cancelInitialization = Completer<void>();
      await Future.any<void>([candidate.initialize(), cancelled.future]);
      if (_disposed || generation != _generation) return;
      _cancelInitialization = null;

      final value = candidate.value;
      if (value.hasError) {
        throw StateError(
          value.errorDescription ?? 'Offline video decoder initialization failed',
        );
      }
      candidate.addListener(_handleControllerUpdate);
      _lastEmittedPosition = null;

      _emitState(
        VideoPlaybackState(
          status: VideoDriverStatus.ready,
          position: value.position,
          duration: value.duration,
          volume: value.volume,
          aspectRatio: _safeAspectRatio(value.aspectRatio),
          isBuffering: value.isBuffering,
        ),
        forceEmitPosition: true,
      );
    } catch (error) {
      if (_disposed || generation != _generation) return;
      // A failed platform creation can leave native disposal waiting for an
      // ID indefinitely. Do not block the caller's storyboard on this.
      unawaited(_disposeActiveController());
      _emitState(
        _state.copyWith(
          status: VideoDriverStatus.error,
          errorMessage: error.toString(),
        ),
      );
      rethrow;
    }
  }

  void _handleControllerUpdate() {
    final controller = _controller;
    if (_disposed || controller == null) {
      return;
    }
    final value = controller.value;

    final VideoDriverStatus nextStatus;
    if (value.hasError) {
      nextStatus = VideoDriverStatus.error;
    } else if (!value.isInitialized) {
      nextStatus = VideoDriverStatus.initializing;
    } else if (value.isPlaying) {
      nextStatus = VideoDriverStatus.playing;
    } else if (value.duration > Duration.zero &&
        value.position >= value.duration) {
      nextStatus = VideoDriverStatus.completed;
    } else if (_state.status == VideoDriverStatus.ready &&
        value.position == Duration.zero) {
      nextStatus = VideoDriverStatus.ready;
    } else {
      nextStatus = VideoDriverStatus.paused;
    }

    _emitState(
      VideoPlaybackState(
        status: nextStatus,
        position: value.position,
        duration: value.duration,
        volume: value.volume,
        aspectRatio: _safeAspectRatio(value.aspectRatio),
        isBuffering: value.isBuffering,
        errorMessage: value.errorDescription,
      ),
    );
  }

  @override
  Future<void> play() async {
    final controller = _controller;
    if (_disposed || controller == null || !controller.value.isInitialized) {
      return;
    }
    await controller.play();
  }

  @override
  Future<void> pause() async {
    final controller = _controller;
    if (_disposed || controller == null || !controller.value.isInitialized) {
      return;
    }
    await controller.pause();
  }

  @override
  Future<void> seekTo(Duration position) async {
    final controller = _controller;
    if (_disposed || controller == null || !controller.value.isInitialized) {
      return;
    }
    final duration = controller.value.duration;
    var clamped = position < Duration.zero ? Duration.zero : position;
    if (duration > Duration.zero && clamped > duration) {
      clamped = duration;
    }
    await controller.seekTo(clamped);
  }

  @override
  Future<void> setVolume(double volume) async {
    final controller = _controller;
    final clamped = volume.clamp(0.0, 1.0);
    if (_disposed || controller == null || !controller.value.isInitialized) {
      if (!_disposed) {
        _emitState(_state.copyWith(volume: clamped));
      }
      return;
    }
    await controller.setVolume(clamped);
  }

  @override
  Widget buildVideoView(BuildContext context) {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) {
      return const AspectRatio(
        aspectRatio: 16 / 9,
        child: ColoredBox(color: Color(0xFF1F2B24)),
      );
    }
    return AspectRatio(
      aspectRatio: _safeAspectRatio(controller.value.aspectRatio),
      child: VideoPlayer(controller),
    );
  }

  @override
  Future<void> dispose() async {
    if (_disposed) {
      return;
    }
    _disposed = true;
    final release = _disposeActiveController();
    _state = _state.copyWith(status: VideoDriverStatus.disposed);
    if (!_stateController.isClosed) {
      _stateController.add(_state);
      await _stateController.close();
    }
    if (!_positionController.isClosed) {
      await _positionController.close();
    }
    await release;
  }

  Future<void> _disposeActiveController() async {
    _cancelInitialization?.complete();
    _cancelInitialization = null;
    final existing = _controller;
    _controller = null;
    if (existing != null) {
      existing.removeListener(_handleControllerUpdate);
      try {
        await existing.dispose();
      } catch (_) {
        // The platform may already have released a failed decoder.
      }
    }
  }

  static double _safeAspectRatio(double raw) {
    if (raw.isNaN || raw.isInfinite || raw <= 0) {
      return 16 / 9;
    }
    return raw;
  }
}

/// Creates the default cross-platform offline [VideoPlaybackDriver].
VideoPlaybackDriver createDefaultVideoPlaybackDriver() =>
    VideoPlayerPlaybackDriver();

/// Named alias for the production `video_player`-backed offline driver factory.
VideoPlaybackDriver createVideoPlayerPlaybackDriver() =>
    VideoPlayerPlaybackDriver();
