import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:study_buddy/content_engine/content_engine.dart';
import 'package:study_buddy/data/media/media.dart';
import 'package:study_buddy/data/media/video_player_driver_io.dart'
    as io_factory;
import 'package:study_buddy/data/media/video_player_driver_web.dart'
    as web_factory;
import 'package:study_buddy/domain/pack_models/pack_models.dart';
import 'package:study_buddy/domain/video/video.dart';
import 'package:video_player/video_player.dart';

Map<String, String> _readSyncedStarterPackFiles() {
  final rootDir = Directory('assets/packs/sh-2026-g1s1-starter');
  expect(rootDir.existsSync(), isTrue);
  final files = <String, String>{};
  for (final entity in rootDir.listSync(recursive: true).whereType<File>()) {
    final relative = entity.path
        .substring(rootDir.path.length + 1)
        .replaceAll(r'\', '/');
    files[relative] = entity.readAsStringSync();
  }
  return files;
}

void main() {
  group('VideoMediaSource offline-only contract', () {
    test('accepts local asset & file paths and rejects empty or scheme URIs',
        () {
      const asset = VideoMediaSource.asset(
        'assets/packs/sh-2026-g1s1-starter/assets/video/demo.mp4',
      );
      const file = VideoMediaSource.file(
        '/data/user/0/study_buddy/installed_packs/pack_a/assets/video/demo.mp4',
      );

      expect(asset, isA<AssetVideoMediaSource>());
      expect(file, isA<FileVideoMediaSource>());
      expect(asset.path, contains('demo.mp4'));
      expect(file.path, contains('installed_packs'));
      expect(asset.validateOfflinePath, returnsNormally);
      expect(file.validateOfflinePath, returnsNormally);

      expect(
        () => const VideoMediaSource.asset('   ').validateOfflinePath(),
        throwsArgumentError,
      );
      expect(
        () => const VideoMediaSource.file('bad\u0000path.mp4')
            .validateOfflinePath(),
        throwsArgumentError,
      );
      expect(
        () => const VideoMediaSource.asset('rtsp://evil.example/stream.mp4')
            .validateOfflinePath(),
        throwsArgumentError,
      );
      expect(
        () => const VideoMediaSource.file('ftp://evil.example/video.mp4')
            .validateOfflinePath(),
        throwsArgumentError,
      );
    });
  });

  group('FakeVideoPlaybackDriver transport, streams & FSM integration', () {
    test(
        'drives offline MP4 play/pause/seek/volume/position streams and coordinates pause_check pause & resume with VideoLessonSessionFsm',
        () async {
      final repo = PackRepository(
        assetSource: MemoryPackAssetSource(_readSyncedStarterPackFiles()),
      );
      final pack = await repo.loadBuiltinPack();
      final starter = pack.videosById['vid.g1s1.math.u01_add10_story']!;
      final verified = VideoLesson(
        videoId: starter.videoId,
        title: starter.title,
        grade: starter.grade,
        semester: starter.semester,
        subject: starter.subject,
        kpIds: starter.kpIds,
        scenarios: starter.scenarios,
        productionStatus: 'verified',
        targetDurationSec: starter.targetDurationSec,
        aspectRatio: starter.aspectRatio,
        styleGuide: starter.styleGuide,
        mediaOutput: starter.mediaOutput,
        fallbackSlideshowReady: true,
        scenes: starter.scenes,
      );

      const fsm = VideoLessonSessionFsm();
      final driver = FakeVideoPlaybackDriver(
        duration: const Duration(seconds: 95),
      );
      addTearDown(driver.dispose);

      final recordedPositions = <Duration>[];
      final recordedStatuses = <VideoDriverStatus>[];
      final posSub = driver.positionStream.listen(recordedPositions.add);
      final stateSub =
          driver.stateStream.listen((s) => recordedStatuses.add(s.status));
      addTearDown(posSub.cancel);
      addTearDown(stateSub.cancel);

      var session = fsm.start(
        lesson: verified,
        localMp4Available: true,
        startInLoading: true,
        startedAtMs: 10000,
      );
      expect(session.isLoading, isTrue);

      await driver.initialize(
        const VideoMediaSource.file('/tmp/offline_pack/add10.mp4'),
      );
      expect(driver.initializeCallCount, 1);
      expect(driver.initializedSource, isA<FileVideoMediaSource>());
      expect(driver.currentState.status, VideoDriverStatus.ready);
      expect(driver.currentState.duration, const Duration(seconds: 95));

      session = fsm.markDriverReady(
        session,
        mediaDurationMs: driver.currentState.duration.inMilliseconds,
      );
      await driver.play();
      expect(driver.playCallCount, 1);
      expect(driver.currentState.isPlaying, isTrue);

      // Simulate progress: 12s -> 30s -> 53s (hits sc03 pause_check!).
      driver.emitPosition(const Duration(seconds: 12));
      session = fsm.onPositionUpdated(session, 12000);
      expect(session.currentScene.sceneId, 'sc01');

      driver.advanceBy(const Duration(seconds: 18)); // 30s
      session = fsm.onPositionUpdated(
        session,
        driver.currentState.position.inMilliseconds,
      );
      expect(session.currentScene.sceneId, 'sc02');

      driver.advanceBy(const Duration(seconds: 23)); // 53s -> pause_check!
      session = fsm.onPositionUpdated(
        session,
        driver.currentState.position.inMilliseconds,
      );
      expect(session.isPausedForCheck, isTrue);
      await driver.pause();
      expect(driver.pauseCallCount, 1);
      expect(driver.currentState.status, VideoDriverStatus.paused);

      // Complete pause_check and resume MP4!
      session = fsm.completePauseCheck(session, 'sc03');
      expect(session.isPlaying, isTrue);
      await driver.play();
      expect(driver.playCallCount, 2);

      // Volume & seek clamping.
      await driver.setVolume(1.5);
      expect(driver.currentState.volume, 1.0);
      await driver.setVolume(0.25);
      expect(driver.currentState.volume, 0.25);
      expect(driver.volumeHistory, <double>[1.0, 0.25]);

      await driver.seekTo(const Duration(seconds: 77));
      expect(driver.seekCallCount, 1);
      expect(driver.currentState.position, const Duration(seconds: 77));
      session = fsm.seekTo(session, 77000);
      expect(session.currentScene.sceneId, 'sc04');

      // Simulate completion at 95s.
      driver.simulateCompleted();
      expect(driver.currentState.isCompleted, isTrue);
      session = fsm.onPlaybackEnded(session, nowMs: 105000);
      expect(session.isCompleted, isTrue);
      expect(session.completionResult!.pauseCheckCorrectCount, 1);

      // Let broadcast stream microtasks flush.
      await Future<void>.delayed(Duration.zero);
      expect(
        recordedPositions,
        containsAllInOrder(<Duration>[
          Duration.zero,
          const Duration(seconds: 12),
          const Duration(seconds: 30),
          const Duration(seconds: 53),
          const Duration(seconds: 77),
          const Duration(seconds: 95),
        ]),
      );
      expect(
        recordedStatuses,
        containsAllInOrder(<VideoDriverStatus>[
          VideoDriverStatus.initializing,
          VideoDriverStatus.ready,
          VideoDriverStatus.playing,
          VideoDriverStatus.paused,
          VideoDriverStatus.playing,
          VideoDriverStatus.completed,
        ]),
      );

      // Dispose is idempotent.
      await driver.dispose();
      await driver.dispose();
      expect(driver.disposeCallCount, 1);
      expect(driver.isDisposed, isTrue);
    });

    test(
        'initialization failure cleanly triggers automatic storyboard slideshow fallback',
        () async {
      final repo = PackRepository(
        assetSource: MemoryPackAssetSource(_readSyncedStarterPackFiles()),
      );
      final pack = await repo.loadBuiltinPack();
      final starter = pack.videosById['vid.g1s1.math.u01_add10_story']!;
      final verified = VideoLesson(
        videoId: starter.videoId,
        title: starter.title,
        grade: starter.grade,
        semester: starter.semester,
        subject: starter.subject,
        kpIds: starter.kpIds,
        scenarios: starter.scenarios,
        productionStatus: 'verified',
        targetDurationSec: starter.targetDurationSec,
        aspectRatio: starter.aspectRatio,
        styleGuide: starter.styleGuide,
        mediaOutput: starter.mediaOutput,
        fallbackSlideshowReady: true,
        scenes: starter.scenes,
      );

      const fsm = VideoLessonSessionFsm();
      final failingDriver = FakeVideoPlaybackDriver(
        failInitializeWith: StateError('Simulated Media3 codec decode error'),
      );
      addTearDown(failingDriver.dispose);

      var session = fsm.start(
        lesson: verified,
        localMp4Available: true,
        startInLoading: true,
      );
      expect(session.playbackMode, VideoPlaybackMode.offlineMp4);

      try {
        await failingDriver.initialize(
          const VideoMediaSource.asset('assets/video/demo.mp4'),
        );
        fail('Expected FakeVideoPlaybackDriver.initialize to throw');
      } catch (_) {
        session = fsm.fallbackToStoryboard(session);
      }

      expect(failingDriver.currentState.hasError, isTrue);
      expect(
        failingDriver.currentState.errorMessage,
        contains('Simulated Media3 codec decode error'),
      );
      expect(session.playbackMode, VideoPlaybackMode.storyboardSlideshow);
      expect(session.degradedFromMp4, isTrue);
      expect(session.isPlaying, isTrue);
      expect(session.currentScene.sceneId, 'sc01');
    });

    testWidgets('FakeVideoPlaybackDriver.buildVideoView renders cleanly',
        (tester) async {
      final driver = FakeVideoPlaybackDriver();
      addTearDown(driver.dispose);

      await driver.initialize(
        const VideoMediaSource.asset('assets/video/sample.mp4'),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: Builder(builder: driver.buildVideoView),
            ),
          ),
        ),
      );

      expect(
        find.byKey(const ValueKey<String>('fake_video_playback_view')),
        findsOneWidget,
      );
      expect(find.text('assets/video/sample.mp4'), findsOneWidget);
    });
  });

  group('Platform factories (IO & Web) and VideoPlayerPlaybackDriver safety',
      () {
    test(
        'IO factory builds asset & existing-file VideoPlayerController and rejects missing local files',
        () async {
      final assetController = io_factory.createPlatformVideoPlayerController(
        const VideoMediaSource.asset('assets/video/test_lesson.mp4'),
      );
      expect(assetController.dataSourceType, DataSourceType.asset);
      expect(assetController.dataSource, 'assets/video/test_lesson.mp4');
      await assetController.dispose();

      final tempDir =
          Directory.systemTemp.createTempSync('study_buddy_video_driver_');
      addTearDown(() {
        if (tempDir.existsSync()) {
          tempDir.deleteSync(recursive: true);
        }
      });

      final missingPath = '${tempDir.path}/does_not_exist.mp4';
      expect(
        () => io_factory.createPlatformVideoPlayerController(
          VideoMediaSource.file(missingPath),
        ),
        throwsA(isA<FileSystemException>()),
      );

      final localFile = File('${tempDir.path}/offline_lesson.mp4')
        ..writeAsBytesSync(const <int>[0, 0, 0, 24]);
      final fileController = io_factory.createPlatformVideoPlayerController(
        VideoMediaSource.file(localFile.path),
      );
      expect(fileController.dataSourceType, DataSourceType.file);
      expect(fileController.dataSource, contains('offline_lesson.mp4'));
      await fileController.dispose();
    });

    test(
        'Web factory builds asset VideoPlayerController, throws UnsupportedError for local file sources, and has zero dart:io imports',
        () async {
      final assetController = web_factory.createPlatformVideoPlayerController(
        const VideoMediaSource.asset('assets/video/web_lesson.mp4'),
      );
      expect(assetController.dataSourceType, DataSourceType.asset);
      expect(assetController.dataSource, 'assets/video/web_lesson.mp4');
      await assetController.dispose();

      expect(
        () => web_factory.createPlatformVideoPlayerController(
          const VideoMediaSource.file('/installed_packs/p1/video.mp4'),
        ),
        throwsUnsupportedError,
      );

      // Verify zero dart:io imports or exports in the Web factory source file.
      final webDriverFile = File('lib/data/media/video_player_driver_web.dart');
      expect(webDriverFile.existsSync(), isTrue);
      final webSource = webDriverFile.readAsStringSync();
      expect(
        RegExp(r'''^\s*(import|export)\s+['"]dart:io['"]''', multiLine: true)
            .hasMatch(webSource),
        isFalse,
      );
    });

    test(
        'VideoPlayerPlaybackDriver transitions cleanly to error state and disposes safely when factory throws',
        () async {
      final driver = VideoPlayerPlaybackDriver(
        controllerFactory: (_) =>
            throw UnsupportedError('Simulated web local file unsupported'),
      );

      final statuses = <VideoDriverStatus>[];
      final sub = driver.stateStream.listen((s) => statuses.add(s.status));
      addTearDown(sub.cancel);

      await expectLater(
        driver.initialize(
          const VideoMediaSource.file('/offline/demo.mp4'),
        ),
        throwsUnsupportedError,
      );

      expect(driver.currentState.status, VideoDriverStatus.error);
      expect(
        driver.currentState.errorMessage,
        contains('Simulated web local file unsupported'),
      );

      await Future<void>.delayed(Duration.zero);
      expect(
        statuses,
        containsAllInOrder(<VideoDriverStatus>[
          VideoDriverStatus.initializing,
          VideoDriverStatus.error,
        ]),
      );

      await driver.dispose();
      expect(driver.currentState.status, VideoDriverStatus.disposed);
      await expectLater(
        driver.initialize(const VideoMediaSource.asset('assets/v.mp4')),
        throwsStateError,
      );
    });
  });
}
