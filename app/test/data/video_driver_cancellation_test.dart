import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:study_buddy/data/media/media.dart';
import 'package:video_player/video_player.dart';

class _PendingController extends VideoPlayerController {
  _PendingController() : super.asset('assets/video/pending.mp4');

  final opened = Completer<void>();
  final firstFrame = Completer<void>();
  int disposals = 0;

  @override
  Future<void> initialize() {
    opened.complete();
    return firstFrame.future;
  }

  @override
  Future<void> dispose() {
    disposals++;
    return super.dispose();
  }
}

void main() {
  const source = VideoMediaSource.asset('assets/video/pending.mp4');

  test('disposing during initialization frees the controller without waiting for a frame', () async {
    final controller = _PendingController();
    final driver = VideoPlayerPlaybackDriver(
      controllerFactory: (_) => controller,
    );
    final initialization = driver.initialize(source);
    await controller.opened.future;
    expect(driver.currentState.status, VideoDriverStatus.initializing);
    await driver.dispose();
    await initialization;
    expect(controller.disposals, 1);
    expect(controller.firstFrame.isCompleted, isFalse);
    controller.firstFrame.completeError(StateError('late decoder error'));
    await Future<void>.delayed(Duration.zero);
    expect(driver.currentState.status, VideoDriverStatus.disposed);
    await driver.dispose();
    expect(controller.disposals, 1);
  });

  test(
    'a new source owns the driver even if the old decoder succeeds late',
    () async {
      final first = _PendingController();
      final second = _PendingController();
      final controllers = [first, second];
      final driver = VideoPlayerPlaybackDriver(
        controllerFactory: (_) => controllers.removeAt(0),
      );
      final abandoned = driver.initialize(source);
      await first.opened.future;
      final active = driver.initialize(
        const VideoMediaSource.asset('assets/video/next.mp4'),
      );
      await second.opened.future;
      await abandoned;
      expect(first.disposals, 1);
      second.value = const VideoPlayerValue(
        duration: Duration(seconds: 30),
        isInitialized: true,
      );
      second.firstFrame.complete();
      await active;
      first.firstFrame.complete();
      await Future<void>.delayed(Duration.zero);
      expect(driver.currentState.status, VideoDriverStatus.ready);
      expect(driver.currentState.duration, const Duration(seconds: 30));
      expect(second.disposals, 0);
      await driver.dispose();
      expect(second.disposals, 1);
      expect(first.disposals, 1);
    },
  );

  test('native failure releases the candidate exactly once', () async {
    final controller = _PendingController();
    final driver = VideoPlayerPlaybackDriver(
      controllerFactory: (_) => controller,
    );
    final initialization = driver.initialize(source);
    await controller.opened.future;
    controller.firstFrame.completeError(StateError('initialization failed'));
    await expectLater(initialization, throwsStateError);
    expect(driver.currentState.status, VideoDriverStatus.error);
    expect(controller.disposals, 1);
    await driver.dispose();
    expect(controller.disposals, 1);
  });
}
