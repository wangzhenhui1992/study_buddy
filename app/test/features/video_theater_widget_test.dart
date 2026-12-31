import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:study_buddy/app.dart';
import 'package:study_buddy/app_router.dart';
import 'package:study_buddy/content_engine/content_engine.dart';
import 'package:study_buddy/data/audio/audio_voice_service.dart';
import 'package:study_buddy/data/media/media.dart';
import 'package:study_buddy/domain/repositories/repositories.dart';
import 'package:study_buddy/features/play_session/hint_ladder_panel.dart';
import 'package:study_buddy/features/play_session/question_renderers/question_renderers.dart';
import 'package:study_buddy/features/providers/providers.dart';
import 'package:study_buddy/features/video_theater/video_theater.dart';

import 'test_harness.dart';

const _id = 'vid.g1s1.math.u01_add10_story';
const _question = 'q.g1s1.math.u01_kp02_001';
const _videoPath = 'assets/video/vid_g1s1_math_u01_add10.mp4';
const _vttPath = 'assets/subtitles/vid_g1s1_math_u01_add10.vtt';
const _captions = '''WEBVTT

00:00:00.000 --> 00:00:18.000
数数松果吧。

00:00:18.000 --> 00:00:53.000
一起合起来。
''';

/// Only the video payload changes. The real parser, bundled pack references,
/// session controller and transaction store are used on every route.
class _MovieAssets extends MemoryPackAssetSource {
  _MovieAssets({
    this.hasMovie = true,
    this.captions = _captions,
    this.fallback = true,
    this.withExtras = false,
    this.kind = PackLocationKind.builtinAsset,
  }) : super(const {});

  final bool hasMovie;
  final String? captions;
  final bool fallback;
  final bool withExtras;
  final PackLocationKind kind;
  final _starter = createSyncedStarterPackSource();

  @override
  PackLocationKind get locationKind => kind;

  @override
  Future<bool> exists(String packRelativePath) async {
    if (packRelativePath == _videoPath) return hasMovie;
    if (packRelativePath == _vttPath) return captions != null;
    return _starter.exists(packRelativePath);
  }

  @override
  Future<String> readString(String packRelativePath) async {
    if (packRelativePath == _vttPath) return captions!;
    final raw = await _starter.readString(packRelativePath);
    if (!packRelativePath.startsWith('videos/')) return raw;
    final data = jsonDecode(raw) as Map<String, dynamic>;
    final lessons = data['videos'] as List<dynamic>;
    final lesson = lessons.first as Map<String, dynamic>;
    lesson['production_status'] = 'verified';
    lesson['fallback_slideshow_ready'] = fallback;
    if (withExtras) {
      lessons.addAll([
        {
          ...lesson,
          'video_id': 'vid.hidden',
          'title': '隐藏的草稿',
          'production_status': 'draft_script',
        },
        {
          ...lesson,
          'video_id': 'vid.other',
          'title': '英文儿歌',
          'subject': 'english',
        },
      ]);
    }
    return jsonEncode(data);
  }
}

class _FailSaveOnce extends DelegatingGameStorageBundle {
  _FailSaveOnce(super.inner);
  int attempts = 0;

  @override
  Future<void> completePreviewTransaction(
    PreviewCompletionWriteRequest request, {
    Future<void> Function()? beforeCommitHook,
  }) async {
    if (++attempts == 1) throw StateError('injected failure');
    await super.completePreviewTransaction(
      request,
      beforeCommitHook: beforeCommitHook,
    );
  }
}

Finder _key(String id) => find.byKey(ValueKey(id));
final _answerA = _key('answer_opt_${_question}_A');
final _answerB = _key('answer_opt_${_question}_B');

Future<void> _tap(WidgetTester tester, Finder target) async {
  await tester.tap(target);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 350));
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
}

Future<ProviderContainer> _start(
  WidgetTester tester, {
  Size size = const Size(1024, 600),
  int grade = 1,
  RecordingAudioVoiceService? voice,
  FakeVideoPlaybackDriver? driver,
  GameStorageBundle? storage,
  int Function()? clock,
  PackAssetSource? assets,
  bool list = false,
}) async {
  setTabletViewport(tester, size: size);
  final db = storage ?? createMemoryDriftBundle();
  addTearDown(db.close);
  await seedCompletedOnboardingProfile(db, grade: grade);
  final overrides = buildTestOverrides(
    storage: db,
    clock: clock,
    packAssetSource: assets,
    voiceService: voice ?? RecordingAudioVoiceService(),
    videoPlaybackDriverFactory: () =>
        driver ?? (throw StateError('Unexpected movie driver')),
  );
  final container = ProviderContainer(overrides: overrides);
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: const StudyBuddyApp(),
    ),
  );
  await tester.pumpAndSettle();
  container
      .read(appRouterProvider)
      .go(list ? AppRoutes.videos : AppRoutes.video(_id));
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
  return container;
}

Future<void> _next(WidgetTester tester) => _tap(tester, _key('video_next_btn'));

void main() {
  for (final viewport in const [Size(1024, 600), Size(1280, 800)]) {
    testWidgets(
      'storyboard, hints, retry, rewards and watched badge at $viewport',
      (tester) async {
        final voice = RecordingAudioVoiceService();
        final container = await _start(
          tester,
          size: viewport,
          voice: voice,
          list: true,
        );
        expect(find.byType(VideoTheaterHubScreen), findsOneWidget);
        expect(_key('video_watched_$_id'), findsNothing);
        await _tap(tester, _key('video_card_$_id'));
        expect(find.byType(VideoLessonPlayerScreen), findsOneWidget);
        expect(_key('video_storyboard'), findsOneWidget);
        expect(find.text('一共有几颗松果？'), findsOneWidget);
        expect(find.text('tīng gù shi'), findsOneWidget);
        expect(voice.spokenScripts.last.text, startsWith('森林的早晨'));
        expect(voice.spokenPackLocations.last?.packId, 'sh-2026-g1s1-starter');
        expect(
          container.read(pacingNotifierProvider)?.isInActiveSession,
          isTrue,
        );
        for (final id in [
          'video_progress',
          'video_pinyin_btn',
          'video_play_pause_btn',
          'video_prev_btn',
          'video_next_btn',
          'video_replay_btn',
          'video_player_back_btn',
        ]) {
          final size = tester.getSize(_key(id));
          expect(size.width, greaterThanOrEqualTo(56), reason: id);
          expect(size.height, greaterThanOrEqualTo(56), reason: id);
        }
        await _tap(tester, _key('video_pinyin_btn'));
        expect(find.text('tīng gù shi'), findsNothing);
        await _tap(tester, _key('video_pinyin_btn'));
        await _tap(tester, _key('video_play_pause_btn'));
        expect(find.text('播放'), findsOneWidget);
        await tester.pump(const Duration(seconds: 22));
        expect(find.text('一共有几颗松果？'), findsOneWidget);
        final spoken = voice.spokenScripts.length;
        await _tap(tester, _key('video_replay_btn'));
        expect(voice.spokenScripts, hasLength(spoken + 1));
        await _next(tester);
        expect(find.text('合起来用加法（+）'), findsOneWidget);
        expect(voice.spokenScripts.last.text, startsWith('把原来的'));
        await _next(tester);
        expect(find.byType(QuestionInteractionPanel), findsOneWidget);
        expect(_key('video_pause_check'), findsOneWidget);
        expect(_key('video_next_btn'), findsNothing);
        await _tap(tester, _answerA);
        expect(find.textContaining('很接近啦'), findsOneWidget);
        expect(voice.playedSfx, contains(SfxCue.gentleRetry));
        await _tap(tester, _key('video_hint_btn'));
        expect(find.byType(HintLadderPanel), findsOneWidget);
        expect(_key('hint_ladder_step_1'), findsOneWidget);
        expect(_key('hint_ladder_step_2'), findsNothing);
        await _tap(tester, _key('video_hint_btn'));
        expect(_key('hint_ladder_step_2'), findsOneWidget);
        await _tap(tester, _answerB);
        expect(_key('video_pause_check'), findsNothing);
        expect(find.text('合起来，记大数，接着数！'), findsOneWidget);
        await _tap(tester, _key('video_prev_btn'));
        expect(find.text('轮到你来算一算！'), findsOneWidget);
        expect(_key('video_pause_check'), findsNothing);
        await _next(tester);
        await _next(tester);
        expect(_key('video_completion'), findsOneWidget);
        expect(find.text('星尘 +10'), findsOneWidget);
        expect(find.text('经验 +20'), findsOneWidget);
        final game = container.read(gameSessionControllerProvider).requireValue;
        expect(game.isVideoCompleted(_id), isTrue);
        expect(
          game.mistakes.where((m) => m.questionId == _question),
          hasLength(1),
        );
        expect(
          game.recentSessions.where((s) => s.scenarioType == 'video_lesson'),
          hasLength(1),
        );
        expect(game.recentSessions.first.hintsUsed, 2);
        await _tap(tester, _key('video_to_hub_btn'));
        expect(_key('video_watched_$_id'), findsOneWidget);
        expect(
          container.read(pacingNotifierProvider)?.isInActiveSession,
          isFalse,
        );
      },
    );

    testWidgets(
      'offline MP4, WebVTT, pause, seek, auto resume and finish at $viewport',
      (tester) async {
        final driver = FakeVideoPlaybackDriver();
        await _start(
          tester,
          size: viewport,
          assets: _MovieAssets(),
          driver: driver,
        );
        expect(_key('fake_video_playback_view'), findsOneWidget);
        expect(driver.initializedSource, isA<AssetVideoMediaSource>());
        expect(
          driver.initializedSource?.path,
          '$kBuiltinStarterPackRoot/$_videoPath',
        );
        expect(driver.currentState.isPlaying, isTrue);
        driver.emitPosition(const Duration(seconds: 12));
        await tester.pumpAndSettle();
        expect(find.text('数数松果吧。'), findsOneWidget);
        driver.emitPosition(const Duration(seconds: 30));
        await tester.pumpAndSettle();
        expect(find.text('一起合起来。'), findsOneWidget);
        await _tap(tester, _key('video_play_pause_btn'));
        expect(driver.currentState.isPlaying, isFalse);
        await _tap(tester, _key('video_replay_btn'));
        expect(driver.seekHistory.last, const Duration(seconds: 18));
        expect(driver.currentState.isPlaying, isTrue);
        driver.emitPosition(const Duration(seconds: 53));
        await tester.pumpAndSettle();
        expect(driver.currentState.isPlaying, isFalse);
        expect(_key('video_pause_check'), findsOneWidget);
        final plays = driver.playCallCount;
        await _tap(tester, _answerB);
        expect(driver.playCallCount, plays + 1);
        expect(_key('video_mp4'), findsOneWidget);
        await _tap(tester, _key('video_prev_btn'));
        expect(driver.seekHistory.last, const Duration(seconds: 18));
        driver.emitPosition(const Duration(seconds: 54));
        await tester.pumpAndSettle();
        expect(_key('video_pause_check'), findsNothing);
        driver.simulateCompleted();
        await tester.pumpAndSettle();
        expect(_key('video_completion'), findsOneWidget);
        await _tap(tester, _key('video_to_island_btn'));
        expect(driver.isDisposed, isTrue);
      },
    );
  }

  testWidgets(
    'filter by subject and guard hidden or uninstalled lesson links',
    (tester) async {
      final container = await _start(
        tester,
        list: true,
        assets: _MovieAssets(withExtras: true),
      );
      expect(find.text('隐藏的草稿'), findsNothing);
      expect(_key('video_card_$_id'), findsOneWidget);
      expect(_key('video_card_vid.other'), findsOneWidget);
      await _tap(tester, _key('video_filter_english'));
      expect(_key('video_card_$_id'), findsNothing);
      expect(_key('video_card_vid.other'), findsOneWidget);
      await _tap(tester, _key('video_filter_all'));
      expect(_key('video_card_$_id'), findsOneWidget);
      for (final id in ['vid.hidden', 'vid.removed']) {
        container.read(appRouterProvider).go(AppRoutes.video(id));
        await tester.pumpAndSettle();
        expect(find.textContaining('还没准备好'), findsOneWidget);
        expect(_key('video_storyboard'), findsNothing);
        expect(_key('video_mp4'), findsNothing);
        await _tap(tester, find.text('返回剧场'));
      }
    },
  );

  testWidgets(
    'Web pack bytes use local narration without creating an MP4 driver',
    (tester) async {
      final fake = FakeVideoPlaybackDriver();
      final voice = RecordingAudioVoiceService();
      await _start(
        tester,
        assets: _MovieAssets(kind: PackLocationKind.inMemoryBytes),
        driver: fake,
        voice: voice,
      );
      expect(fake.initializeCallCount, 0);
      expect(_key('video_fallback'), findsOneWidget);
      expect(voice.spokenPackLocations.last?.isInMemoryBytes, isTrue);
      expect(voice.spokenScripts.last.text, startsWith('森林的早晨'));
      await _tap(tester, _key('video_player_back_btn'));
    },
  );

  testWidgets(
    'scrubbing past a check defers it to the end even if the decoder then fails',
    (tester) async {
      final fake = FakeVideoPlaybackDriver();
      await _start(tester, assets: _MovieAssets(), driver: fake);
      final track = tester.getRect(_key('video_progress'));
      await tester.dragFrom(track.center, Offset(track.width * .42, 0));
      await tester.pumpAndSettle();
      expect(fake.seekHistory.single.inSeconds, greaterThan(77));
      expect(_key('video_pause_check'), findsNothing);
      fake.simulateCompleted();
      await tester.pumpAndSettle();
      expect(_key('video_pause_check'), findsOneWidget);
      await _tap(tester, _answerA);
      fake.simulateError('decoder went away');
      await tester.pumpAndSettle();
      expect(fake.isDisposed, isTrue);
      expect(_key('video_pause_check'), findsOneWidget);
      expect(_key('video_check_feedback'), findsOneWidget);
      await _tap(tester, _answerB);
      expect(_key('video_completion'), findsOneWidget);
    },
  );

  testWidgets(
    'missing MP4 plays the storyboard with optional pinyin for grade 3',
    (tester) async {
      final fake = FakeVideoPlaybackDriver();
      await _start(
        tester,
        grade: 3,
        assets: _MovieAssets(hasMovie: false),
        driver: fake,
      );
      expect(fake.initializeCallCount, 0);
      expect(_key('video_fallback'), findsOneWidget);
      expect(find.text('tīng gù shi'), findsNothing);
      await _tap(tester, _key('video_pinyin_btn'));
      expect(find.text('tīng gù shi'), findsOneWidget);
      await _tap(tester, _key('video_player_back_btn'));
    },
  );

  testWidgets('an MP4-only lesson fails safely if local media is absent', (
    tester,
  ) async {
    await _start(
      tester,
      assets: _MovieAssets(hasMovie: false, fallback: false),
    );
    expect(find.textContaining('还没准备好'), findsOneWidget);
    expect(_key('video_mp4'), findsNothing);
    expect(_key('video_storyboard'), findsNothing);
    await _tap(tester, find.text('返回剧场'));
  });

  testWidgets(
    'offline decoder initialization failure degrades without exposing raw errors',
    (tester) async {
      final fake = FakeVideoPlaybackDriver(
        failInitializeWith: StateError('decoder unavailable'),
      );
      await _start(tester, assets: _MovieAssets(), driver: fake);
      expect(fake.initializeCallCount, 1);
      expect(fake.isDisposed, isTrue);
      expect(find.textContaining('decoder unavailable'), findsNothing);
      expect(_key('video_fallback'), findsOneWidget);
      expect(_key('video_storyboard'), findsOneWidget);
      await _tap(tester, _key('video_player_back_btn'));
    },
  );

  testWidgets(
    'file playback, synthesized captions and runtime failure preserve the current scene',
    (tester) async {
      final fake = FakeVideoPlaybackDriver();
      final voice = RecordingAudioVoiceService();
      await _start(
        tester,
        assets: _MovieAssets(
          captions: null,
          kind: PackLocationKind.localDirectory,
        ),
        driver: fake,
        voice: voice,
      );
      expect(fake.initializedSource, isA<FileVideoMediaSource>());
      fake.emitPosition(const Duration(seconds: 29));
      await tester.pumpAndSettle();
      expect(find.textContaining('合起来用加法（+）'), findsOneWidget);
      fake.simulateError('decode');
      await tester.pumpAndSettle();
      expect(_key('video_fallback'), findsOneWidget);
      expect(fake.isDisposed, isTrue);
      expect(find.text('合起来用加法（+）'), findsOneWidget);
      expect(voice.spokenScripts.last.text, startsWith('把原来的'));
      await _tap(tester, _key('video_player_back_btn'));
    },
  );

  testWidgets(
    'eye rest pauses native playback and daily limit allows the lesson to finish',
    (tester) async {
      final fake = FakeVideoPlaybackDriver();
      final container = await _start(
        tester,
        assets: _MovieAssets(),
        driver: fake,
      );
      final pacing = container.read(pacingNotifierProvider.notifier);
      pacing.tick(elapsedSeconds: 1200);
      await tester.pumpAndSettle();
      expect(_key('pacing_eye_rest_overlay'), findsOneWidget);
      expect(fake.currentState.isPlaying, isFalse);
      await _tap(tester, _key('pacing_eye_rest_complete_btn'));
      expect(fake.currentState.isPlaying, isTrue);
      pacing.tick(elapsedSeconds: 1200);
      await tester.pumpAndSettle();
      expect(_key('pacing_graceful_finish_banner'), findsOneWidget);
      expect(_key('daily_completed_screen'), findsNothing);
      fake.simulateCompleted();
      await tester.pumpAndSettle();
      expect(_key('video_pause_check'), findsOneWidget);
      await _tap(tester, _answerB);
      expect(_key('video_completion'), findsOneWidget);
      await _tap(tester, _key('video_to_island_btn'));
      expect(_key('daily_completed_screen'), findsOneWidget);
      expect(fake.isDisposed, isTrue);
    },
  );

  testWidgets(
    'manual pause, eye break and one hour in background never inflate foreground time',
    (tester) async {
      var clock = 1700000000000;
      final container = await _start(tester, clock: () => clock);
      final pacing = container.read(pacingNotifierProvider.notifier);
      await tester.pump(const Duration(seconds: 3));
      await _tap(tester, _key('video_play_pause_btn'));
      pacing.tick(elapsedSeconds: 1200);
      await tester.pumpAndSettle();
      await tester.pump(const Duration(minutes: 1));
      await _tap(tester, _key('pacing_eye_rest_complete_btn'));
      expect(find.text('播放'), findsOneWidget);
      await tester.pump(const Duration(minutes: 2));
      await _tap(tester, _key('video_play_pause_btn'));
      await _next(tester);
      await _next(tester);
      expect(_key('video_pause_check'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();
      expect(container.read(pacingNotifierProvider)?.isPaused, isTrue);
      clock += const Duration(hours: 1).inMilliseconds;
      await tester.pump(const Duration(hours: 1));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      await _tap(tester, _answerB);
      await _next(tester);
      expect(_key('video_completion'), findsOneWidget);
      final game = container.read(gameSessionControllerProvider).requireValue;
      expect(game.recentSessions.first.durationSec, inInclusiveRange(8, 14));
    },
  );

  testWidgets(
    'automatic storyboard clocks and retry after atomic save failure yield a single reward',
    (tester) async {
      final storage = _FailSaveOnce(createMemoryDriftBundle());
      final container = await _start(tester, storage: storage);
      await tester.pump(const Duration(seconds: 18));
      await tester.pumpAndSettle();
      expect(find.text('合起来用加法（+）'), findsOneWidget);
      await tester.pump(const Duration(seconds: 35));
      await tester.pumpAndSettle();
      expect(_key('video_pause_check'), findsOneWidget);
      await _tap(tester, _answerB);
      await tester.pump(const Duration(seconds: 18));
      await tester.pumpAndSettle();
      expect(find.textContaining('进度还没有保存好'), findsOneWidget);
      expect(
        container
            .read(gameSessionControllerProvider)
            .requireValue
            .isVideoCompleted(_id),
        isFalse,
      );
      await _tap(tester, find.text('重试'));
      expect(_key('video_completion'), findsOneWidget);
      expect(storage.attempts, 2);
      final game = container.read(gameSessionControllerProvider).requireValue;
      expect(
        game.recentSessions.where((log) => log.scenarioType == 'video_lesson'),
        hasLength(1),
      );
      expect(game.profile!.stardust, 10);
    },
  );
}
