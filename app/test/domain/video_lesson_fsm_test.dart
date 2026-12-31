import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:study_buddy/content_engine/content_engine.dart';
import 'package:study_buddy/domain/pack_models/pack_models.dart';
import 'package:study_buddy/domain/video/video.dart';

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

VideoLesson _cloneVideoLesson(
  VideoLesson base, {
  String? videoId,
  String? productionStatus,
  bool? fallbackSlideshowReady,
  String? videoPath,
  List<VideoScene>? scenes,
}) {
  return VideoLesson(
    videoId: videoId ?? base.videoId,
    title: base.title,
    grade: base.grade,
    semester: base.semester,
    subject: base.subject,
    literacyDomain: base.literacyDomain,
    kpIds: base.kpIds,
    scenarios: base.scenarios,
    productionStatus: productionStatus ?? base.productionStatus,
    targetDurationSec: base.targetDurationSec,
    aspectRatio: base.aspectRatio,
    styleGuide: base.styleGuide,
    mediaOutput: VideoMediaOutput(
      videoPath: videoPath ?? base.mediaOutput.videoPath,
      posterPath: base.mediaOutput.posterPath,
      subtitleVttPath: base.mediaOutput.subtitleVttPath,
      encodingProfile: base.mediaOutput.encodingProfile,
    ),
    fallbackSlideshowReady:
        fallbackSlideshowReady ?? base.fallbackSlideshowReady,
    scenes: scenes ?? base.scenes,
  );
}

void main() {
  const parser = WebVttParser();
  const fsm = VideoLessonSessionFsm();

  late LoadedContentPack starterPack;
  late VideoLesson starterVideo;

  setUpAll(() async {
    final repo = PackRepository(
      assetSource: MemoryPackAssetSource(_readSyncedStarterPackFiles()),
    );
    starterPack = await repo.loadBuiltinPack();
    starterVideo = starterPack.videosById['vid.g1s1.math.u01_add10_story']!;
  });

  group('WebVttParser', () {
    test(
        'parses UTF-8 BOM, headers, NOTE/STYLE blocks, HH:MM:SS.mmm & MM:SS.mmm, strips inline tags, and sorts chronologically',
        () {
      const rawVtt = '\uFEFFWEBVTT - 小狐狸米粒微课字幕\r\n'
          'Kind: captions\r\n'
          'Language: zh-CN\r\n'
          '\r\n'
          'NOTE 这是一条字幕注释，不应出现在字幕轨中\r\n'
          '\r\n'
          'STYLE\r\n'
          '::cue { color: white; }\r\n'
          '\r\n'
          'cue-2\r\n'
          '00:18.500 --> 00:53.000 align:center line:85%\r\n'
          '<v 米粒><b>合起来</b>用加法 &amp; <00:00:25.000>往后数 3 下！</v>\r\n'
          '\r\n'
          'cue-1\r\n'
          '00:00:00.000 --> 00:00:18.000\r\n'
          '<i>森林的早晨</i>，一共有几颗松果？\r\n'
          '第二行字幕 &lt;4 + 3&gt;\r\n'
          '\r\n'
          'bad-cue-reversed\r\n'
          '01:00.000 --> 00:55.000\r\n'
          '这条非法倒序时间应被忽略\r\n'
          '\r\n'
          'cue-3\r\n'
          '01:17.5 --> 01:35,25\r\n'
          '<c.highlight>合起来，记大数，接着数！</c>\r\n';

      final cues = parser.parse(rawVtt);
      expect(cues, hasLength(3));

      // Sorted chronologically despite cue-2 appearing before cue-1 in raw text.
      expect(cues[0].cueId, 'cue-1');
      expect(cues[0].startMs, 0);
      expect(cues[0].endMs, 18000);
      expect(cues[0].text, '森林的早晨，一共有几颗松果？\n第二行字幕 <4 + 3>');
      expect(cues[0].headline, isNull);

      expect(cues[1].cueId, 'cue-2');
      expect(cues[1].startMs, 18500);
      expect(cues[1].endMs, 53000);
      expect(cues[1].text, '合起来用加法 & 往后数 3 下！');

      expect(cues[2].cueId, 'cue-3');
      expect(cues[2].startMs, 77500);
      expect(cues[2].endMs, 95250);
      expect(cues[2].text, '合起来，记大数，接着数！');

      // Active cue lookup respects half-open [startMs, endMs) boundaries & gaps.
      expect(WebVttParser.findActiveCue(cues, 0)?.cueId, 'cue-1');
      expect(WebVttParser.findActiveCue(cues, 17999)?.cueId, 'cue-1');
      expect(WebVttParser.findActiveCue(cues, 18000), isNull); // in 500ms gap
      expect(WebVttParser.findActiveCue(cues, 30000)?.cueId, 'cue-2');
      expect(WebVttParser.findActiveCue(cues, 95250), isNull); // at end boundary
    });

    test(
        'synthesizes continuous subtitle track from starter VideoLesson scenes with onScreenText and narration',
        () {
      final cues = parser.synthesizeFromVideoLesson(starterVideo);
      expect(cues, hasLength(4));

      expect(cues[0].sceneId, 'sc01');
      expect(cues[0].startMs, 0);
      expect(cues[0].endMs, 18000);
      expect(cues[0].headline, '一共有几颗松果？');
      expect(cues[0].text, contains('篮子里原来有 4 颗松果'));
      expect(cues[0].combinedText, contains('一共有几颗松果？'));
      expect(cues[0].combinedText, contains('篮子里原来有 4 颗松果'));

      expect(cues[1].sceneId, 'sc02');
      expect(cues[1].startMs, 18000);
      expect(cues[1].endMs, 53000);
      expect(cues[1].headline, '合起来用加法（+）');

      expect(cues[2].sceneId, 'sc03');
      expect(cues[2].startMs, 53000);
      expect(cues[2].endMs, 77000);
      expect(cues[2].headline, '轮到你来算一算！');

      expect(cues[3].sceneId, 'sc04');
      expect(cues[3].startMs, 77000);
      expect(cues[3].endMs, 95000);
      expect(cues[3].headline, '合起来，记大数，接着数！');

      // Continuous coverage across the entire 0..94999 ms timeline.
      expect(WebVttParser.findActiveCue(cues, 0)?.sceneId, 'sc01');
      expect(WebVttParser.findActiveCue(cues, 18000)?.sceneId, 'sc02');
      expect(WebVttParser.findActiveCue(cues, 53000)?.sceneId, 'sc03');
      expect(WebVttParser.findActiveCue(cues, 94999)?.sceneId, 'sc04');
    });

    test('parseTimestampMs validates edge cases cleanly', () {
      expect(WebVttParser.parseTimestampMs('00:00.000'), 0);
      expect(WebVttParser.parseTimestampMs('01:02.345'), 62345);
      expect(WebVttParser.parseTimestampMs('01:02:03.4'), 3723400);
      expect(WebVttParser.parseTimestampMs('02:60.000'), isNull);
      expect(WebVttParser.parseTimestampMs('-00:05.000'), isNull);
      expect(WebVttParser.parseTimestampMs('invalid'), isNull);
    });
  });

  group('VideoLessonSessionFsm visibility & dual-mode selection', () {
    test('hides draft_script lessons and rejects starting them directly', () {
      final draft = _cloneVideoLesson(
        starterVideo,
        videoId: 'vid.g1s1.math.draft_only',
        productionStatus: 'draft_script',
      );
      final verified = _cloneVideoLesson(
        starterVideo,
        videoId: 'vid.g1s1.math.verified_demo',
        productionStatus: 'verified',
      );

      final visible = VideoLessonSessionFsm.filterPlayableLessons(
        <VideoLesson>[draft, starterVideo, verified],
      );
      expect(
        visible.map((v) => v.videoId),
        <String>['vid.g1s1.math.u01_add10_story', 'vid.g1s1.math.verified_demo'],
      );
      expect(VideoLessonSessionFsm.isVisibleToChildren(draft), isFalse);
      expect(draft.isDraftScript, isTrue);

      expect(
        () => fsm.start(lesson: draft, localMp4Available: true),
        throwsA(isA<VideoLessonUnavailableException>()),
      );
    });

    test(
        'selects offlineMp4 only when rendered/verified & localMp4Available, and degrades smoothly otherwise',
        () {
      // 1) Starter storyboard_ready -> storyboardSlideshow (not degraded).
      final storyboardState = fsm.start(
        lesson: starterVideo,
        localMp4Available: false,
      );
      expect(storyboardState.playbackMode, VideoPlaybackMode.storyboardSlideshow);
      expect(storyboardState.degradedFromMp4, isFalse);
      expect(storyboardState.subtitlesSynthesized, isTrue);
      expect(storyboardState.phase, VideoSessionPhase.playing);

      // Even if someone passes localMp4Available=true for storyboard_ready, status rules apply.
      final storyboardEvenWithFlag = fsm.start(
        lesson: starterVideo,
        localMp4Available: true,
      );
      expect(
        storyboardEvenWithFlag.playbackMode,
        VideoPlaybackMode.storyboardSlideshow,
      );

      // 2) verified + localMp4Available=true -> offlineMp4.
      final verifiedLesson = _cloneVideoLesson(
        starterVideo,
        productionStatus: 'verified',
        fallbackSlideshowReady: true,
      );
      final mp4State = fsm.start(
        lesson: verifiedLesson,
        localMp4Available: true,
        startInLoading: true,
      );
      expect(mp4State.playbackMode, VideoPlaybackMode.offlineMp4);
      expect(mp4State.degradedFromMp4, isFalse);
      expect(mp4State.isLoading, isTrue);

      // Runtime driver ready -> playing.
      final readyState = fsm.markDriverReady(
        mp4State,
        mediaDurationMs: 96000,
      );
      expect(readyState.isPlaying, isTrue);
      expect(readyState.totalDurationMs, 96000);

      // Runtime decode failure -> fallbackToStoryboard degrades seamlessly!
      final degradedOnError = fsm.fallbackToStoryboard(
        mp4State,
        reason: '测试模拟解码失败',
      );
      expect(
        degradedOnError.playbackMode,
        VideoPlaybackMode.storyboardSlideshow,
      );
      expect(degradedOnError.degradedFromMp4, isTrue);
      expect(degradedOnError.fallbackReason, '测试模拟解码失败');
      expect(degradedOnError.isPlaying, isTrue);

      // 3) verified + localMp4Available=false + fallbackSlideshowReady=true -> degraded storyboard.
      final missingMp4Fallback = fsm.start(
        lesson: verifiedLesson,
        localMp4Available: false,
      );
      expect(
        missingMp4Fallback.playbackMode,
        VideoPlaybackMode.storyboardSlideshow,
      );
      expect(missingMp4Fallback.degradedFromMp4, isTrue);
      expect(missingMp4Fallback.fallbackReason, isNotNull);

      // 4) verified + localMp4Available=false + fallbackSlideshowReady=false -> throws.
      final noFallback = _cloneVideoLesson(
        starterVideo,
        productionStatus: 'rendered',
        fallbackSlideshowReady: false,
      );
      expect(
        () => fsm.start(lesson: noFallback, localMp4Available: false),
        throwsA(isA<VideoLessonUnavailableException>()),
      );
    });
  });

  group('VideoLessonSessionFsm storyboard walkthrough & pause_check', () {
    test(
        'walks starter video sc01 -> sc02 -> sc03 pause_check (wrong + right) -> sc04 -> settlement cleanly without immutability leaks',
        () {
      final s0 = fsm.start(
        lesson: starterVideo,
        localMp4Available: false,
        startedAtMs: 1000000,
      );
      expect(s0.currentSceneIndex, 0);
      expect(s0.currentScene.sceneId, 'sc01');
      expect(s0.currentSubtitle?.headline, '一共有几颗松果？');
      expect(s0.isPlaying, isTrue);

      // Pause / resume toggle works on normal scenes.
      final s0Paused = fsm.togglePlayPause(s0);
      expect(s0Paused.isPaused, isTrue);
      expect(s0.isPlaying, isTrue); // immutability check!
      final s0Resumed = fsm.togglePlayPause(s0Paused);
      expect(s0Resumed.isPlaying, isTrue);

      // sc01 -> sc02
      final s1 = fsm.nextScene(fsm.onPositionUpdated(s0Resumed, 3500));
      expect(s1.currentSceneIndex, 1);
      expect(s1.currentScene.sceneId, 'sc02');
      expect(s1.positionMs, 18000);
      expect(s1.isPausedForCheck, isFalse);

      // sc02 -> sc03 (pause_check!)
      final s2 = fsm.nextScene(s1);
      expect(s2.currentSceneIndex, 2);
      expect(s2.currentScene.sceneId, 'sc03');
      expect(s2.positionMs, 53000);
      expect(s2.phase, VideoSessionPhase.awaitingPauseCheck);
      expect(s2.isPausedForCheck, isTrue);
      expect(s2.activePauseSceneId, 'sc03');
      expect(s2.activePauseQuestionId, 'q.g1s1.math.u01_kp02_001');

      // Cannot bypass pause_check via play(), nextScene(), or seekTo().
      expect(fsm.play(s2).isPausedForCheck, isTrue);
      expect(fsm.nextScene(s2).currentSceneIndex, 2);
      expect(fsm.seekTo(s2, 80000).isPausedForCheck, isTrue);

      // Wrong attempt recorded gently & deduplicated in mistakeDrafts.
      final s2Wrong1 = fsm.recordPauseCheckWrongAttempt(
        s2,
        sceneId: 'sc03',
        questionId: 'q.g1s1.math.u01_kp02_001',
        kpId: 'sh54.g1.s1.math.u01.kp02',
        wrongAnswerJson: '"A"',
        errorTags: const <String>['counting_off_by_one'],
      );
      final s2Wrong2 = fsm.recordPauseCheckWrongAttempt(
        s2Wrong1,
        sceneId: 'sc03',
        questionId: 'q.g1s1.math.u01_kp02_001',
        kpId: 'sh54.g1.s1.math.u01.kp02',
        wrongAnswerJson: '"C"',
        errorTags: const <String>['counting_off_by_one'],
      );
      expect(s2Wrong2.isPausedForCheck, isTrue);
      expect(s2Wrong2.pauseCheckAttempts, 2);
      expect(s2Wrong2.mistakeDrafts, hasLength(1));

      // Correct answer completes sc03 and auto-advances storyboard to sc04!
      final active = fsm.onInteractionTick(
        fsm.recordHintUnlocked(s2Wrong2),
        const Duration(milliseconds: 2500),
      );
      final s3 = fsm.completePauseCheck(active, 'sc03');
      expect(s3.isPausedForCheck, isFalse);
      expect(s3.isPlaying, isTrue);
      expect(s3.completedPauseSceneIds, contains('sc03'));
      expect(s3.currentSceneIndex, 3);
      expect(s3.currentScene.sceneId, 'sc04');
      expect(s3.positionMs, 77000);
      expect(s3.pauseCheckCorrectCount, 1);
      expect(s3.pauseCheckFirstTryCorrectCount, 0);
      expect(s3.pauseCheckAttempts, 3);

      // Going back to sc03 MUST NOT deadlock again!
      final backToSc03 = fsm.previousScene(s3);
      expect(backToSc03.currentSceneIndex, 2);
      expect(backToSc03.isPausedForCheck, isFalse);
      expect(backToSc03.isPlaying, isTrue);

      // Return to sc04 and finish lesson -> settlement emitted.
      final backToSc04 = fsm.nextScene(backToSc03);
      expect(backToSc04.currentSceneIndex, 3);
      final completed = fsm.nextScene(backToSc04, nowMs: 1095000);
      expect(completed.isCompleted, isTrue);
      final result = completed.completionResult;
      expect(result, isNotNull);
      expect(result!.videoId, 'vid.g1s1.math.u01_add10_story');
      expect(result.subject, 'math');
      expect(result.kpIds, <String>[
        'sh54.g1.s1.math.u01.kp01',
        'sh54.g1.s1.math.u01.kp02',
      ]);
      expect(result.kpId, 'sh54.g1.s1.math.u01.kp01');
      expect(result.xpEarned, VideoLessonSessionFsm.kDefaultExploreXp);
      expect(
        result.stardustEarned,
        VideoLessonSessionFsm.kDefaultExploreStardust,
      );
      expect(
        result.companionBondEarned,
        VideoLessonSessionFsm.kDefaultCompanionBond,
      );
      expect(
        result.kpMasteryBonus,
        VideoLessonSessionFsm.kDefaultKpMasteryBonus,
      );
      // 3.5s of playback + 2.5s of interactive work. Jumps, retries and
      // going back over the same scene never award extra nominal duration.
      expect(result.watchedDurationSec, 6);
      expect(result.hintsUsed, 1);
      expect(result.pauseCheckCorrectCount, 1);
      expect(result.pauseCheckTotalCount, 1);
      expect(result.pauseCheckFirstTryCorrectCount, 0);
      expect(result.mistakeDrafts, hasLength(1));
      expect(result.mistakeDrafts.first.questionId, 'q.g1s1.math.u01_kp02_001');
    });
  });

  group('VideoLessonSessionFsm offline MP4 timeline & anti-deadlock rules', () {
    const sampleVtt = '''WEBVTT

00:00.000 --> 00:18.000
一共有几颗松果？

00:18.000 --> 00:53.000
把 4 记在心里，再接着数 3 下！

00:53.000 --> 00:77.000
轮到你来算一算！

01:17.000 --> 01:35.000
合起来，记大数，接着数！
''';

    test(
        'pauses on crossing sc03 startSec, resumes cleanly without repeat lock on scrub/replay, and completes at end',
        () {
      final verifiedVideo = _cloneVideoLesson(
        starterVideo,
        productionStatus: 'verified',
      );
      var state = fsm.start(
        lesson: verifiedVideo,
        localMp4Available: true,
        rawSubtitleVtt: sampleVtt,
        startedAtMs: 500000,
      );
      expect(state.playbackMode, VideoPlaybackMode.offlineMp4);
      expect(state.subtitlesSynthesized, isFalse);

      // Advance to 12s -> sc01 + matching VTT cue.
      state = fsm.onPositionUpdated(state, 12000);
      expect(state.currentScene.sceneId, 'sc01');
      expect(state.currentSubtitle?.text, '一共有几颗松果？');
      expect(state.isPlaying, isTrue);

      // Advance to 30s -> sc02 + matching VTT cue.
      state = fsm.onPositionUpdated(state, 30000);
      expect(state.currentScene.sceneId, 'sc02');
      expect(state.currentSubtitle?.text, '把 4 记在心里，再接着数 3 下！');
      expect(state.isPlaying, isTrue);

      // Advance across 53s -> automatic pause_check!
      state = fsm.onPositionUpdated(state, 53000);
      expect(state.isPausedForCheck, isTrue);
      expect(state.activePauseSceneId, 'sc03');
      expect(state.activePauseQuestionId, 'q.g1s1.math.u01_kp02_001');

      // Complete pause check -> MP4 resumes playing from 53000ms.
      state = fsm.completePauseCheck(state, 'sc03');
      expect(state.isPlaying, isTrue);
      expect(state.isPausedForCheck, isFalse);
      expect(state.positionMs, 53000);
      expect(state.completedPauseSceneIds, contains('sc03'));

      // Continue through sc03 window and scrub back into sc03 -> NEVER locks again!
      state = fsm.onPositionUpdated(state, 60000);
      expect(state.isPlaying, isTrue);
      state = fsm.seekTo(state, 53000);
      expect(state.isPlaying, isTrue);
      expect(state.isPausedForCheck, isFalse);

      // Reach 95s -> completes cleanly with 1/1 first-try pause check.
      state = fsm.onPositionUpdated(state, 95000, nowMs: 595000);
      expect(state.isCompleted, isTrue);
      expect(state.completionResult!.pauseCheckCorrectCount, 1);
      expect(state.completionResult!.pauseCheckFirstTryCorrectCount, 1);
      expect(state.completionResult!.pauseCheckTotalCount, 1);
      expect(state.completionResult!.playbackMode, VideoPlaybackMode.offlineMp4);

      // Replaying preserves completedPauseSceneIds by default so rewatch never deadlocks.
      var replayed = fsm.restart(state, nowMs: 600000);
      expect(replayed.isPlaying, isTrue);
      expect(replayed.positionMs, 0);
      replayed = fsm.onPositionUpdated(replayed, 53000);
      expect(replayed.isPausedForCheck, isFalse);
      expect(replayed.isPlaying, isTrue);
    });

    test(
        'MP4 scrubbing past uncompleted pause_check still triggers it once right before completion',
        () {
      final verifiedVideo = _cloneVideoLesson(
        starterVideo,
        productionStatus: 'verified',
      );
      var state = fsm.start(
        lesson: verifiedVideo,
        localMp4Available: true,
        startedAtMs: 100000,
      );

      // Child scrubs from 10s straight over sc03 (53..77s) into sc04 (82s).
      state = fsm.onPositionUpdated(state, 10000);
      state = fsm.seekTo(state, 82000);
      expect(state.currentScene.sceneId, 'sc04');
      expect(state.isPlaying, isTrue);
      expect(state.completedPauseSceneIds, isEmpty);

      // Reaches end (95s) -> triggers skipped sc03 pause_check before finishing!
      state = fsm.onPositionUpdated(state, 95000, nowMs: 160000);
      expect(state.isCompleted, isFalse);
      expect(state.isPausedForCheck, isTrue);
      expect(state.activePauseSceneId, 'sc03');
      expect(state.pendingCompletionAfterPauseChecks, isTrue);

      // Once answered, immediately finalizes lesson completion!
      state = fsm.completePauseCheck(state, 'sc03', nowMs: 170000);
      expect(state.isCompleted, isTrue);
      expect(state.completionResult, isNotNull);
      expect(state.completionResult!.pauseCheckCorrectCount, 1);
      expect(state.completionResult!.pauseCheckTotalCount, 1);
    });

    test(
        'triggers multiple skipped pause_check scenes sequentially before finalizing MP4',
        () {
      final twoCheckScenes = <VideoScene>[
        starterVideo.scenes[0],
        VideoScene(
          sceneId: 'sc02',
          beatType: 'pause_check',
          startSec: 18,
          durationSec: 35,
          onScreenText: '第一道暂停小问',
          narration: starterVideo.scenes[1].narration,
          visualDirection: starterVideo.scenes[1].visualDirection,
          imageGenerationPrompt: starterVideo.scenes[1].imageGenerationPrompt,
          companionExpression: CompanionExpression.thinking,
          pauseQuestionId: 'q.g1s1.math.u01_kp01_001',
        ),
        starterVideo.scenes[2], // sc03 pause_check
        starterVideo.scenes[3], // sc04 summary
      ];
      final multiCheckLesson = _cloneVideoLesson(
        starterVideo,
        productionStatus: 'verified',
        scenes: twoCheckScenes,
      );

      var state = fsm.start(
        lesson: multiCheckLesson,
        localMp4Available: true,
        startedAtMs: 1000,
      );

      // Jump straight to sc04 and end playback.
      state = fsm.seekTo(state, 80000);
      state = fsm.onPlaybackEnded(state, nowMs: 50000);
      expect(state.isPausedForCheck, isTrue);
      expect(state.activePauseSceneId, 'sc02');

      state = fsm.completePauseCheck(state, 'sc02', nowMs: 55000);
      expect(state.isCompleted, isFalse);
      expect(state.isPausedForCheck, isTrue);
      expect(state.activePauseSceneId, 'sc03');

      state = fsm.completePauseCheck(state, 'sc03', nowMs: 60000);
      expect(state.isCompleted, isTrue);
      expect(state.completionResult!.pauseCheckCorrectCount, 2);
      expect(state.completionResult!.pauseCheckTotalCount, 2);
    });
  });
}
