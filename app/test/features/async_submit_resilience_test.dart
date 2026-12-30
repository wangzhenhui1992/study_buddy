import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:study_buddy/app.dart';
import 'package:study_buddy/data/audio/audio_voice_service.dart';
import 'package:study_buddy/domain/models/models.dart';
import 'package:study_buddy/domain/repositories/repositories.dart';
import 'package:study_buddy/features/play_session/play_session.dart';
import 'package:study_buddy/features/preview_guide/preview_guide.dart';
import 'package:study_buddy/features/shared/theme/theme.dart';

import 'test_harness.dart';

/// Delegating [GameStorageBundle] that injects configurable one-shot (or N-shot)
/// persistence failures before succeeding on subsequent retries.
class _FailOnceGameStorageBundle implements GameStorageBundle {
  _FailOnceGameStorageBundle(
    this._inner, {
    this.failCreateProfileRemaining = 0,
    this.failCompleteStoryRemaining = 0,
    this.failCompletePreviewRemaining = 0,
    this.failSettlementRemaining = 0,
  });

  final GameStorageBundle _inner;

  int failCreateProfileRemaining;
  int failCompleteStoryRemaining;
  int failCompletePreviewRemaining;
  int failSettlementRemaining;

  int createProfileCalls = 0;
  int completeStoryCalls = 0;
  int completePreviewCalls = 0;
  int settlementCalls = 0;

  @override
  ProfileRepository get profiles => _inner.profiles;

  @override
  CompanionInventoryRepository get companionInventory =>
      _inner.companionInventory;

  @override
  StoryProgressRepository get stories => _inner.stories;

  @override
  DungeonProgressRepository get dungeons => _inner.dungeons;

  @override
  SessionLogRepository get sessions => _inner.sessions;

  @override
  Future<void> createProfileTransaction(CreateProfileRequest request) async {
    createProfileCalls += 1;
    if (failCreateProfileRemaining > 0) {
      failCreateProfileRemaining -= 1;
      throw StateError('Simulated transient createProfile failure');
    }
    return _inner.createProfileTransaction(request);
  }

  @override
  Future<void> completeStoryTransaction(
    StoryCompletionWriteRequest request, {
    Future<void> Function()? beforeCommitHook,
  }) async {
    completeStoryCalls += 1;
    if (failCompleteStoryRemaining > 0) {
      failCompleteStoryRemaining -= 1;
      throw StateError('Simulated transient completeStory failure');
    }
    return _inner.completeStoryTransaction(
      request,
      beforeCommitHook: beforeCommitHook,
    );
  }

  @override
  Future<void> completePreviewTransaction(
    PreviewCompletionWriteRequest request, {
    Future<void> Function()? beforeCommitHook,
  }) async {
    completePreviewCalls += 1;
    if (failCompletePreviewRemaining > 0) {
      failCompletePreviewRemaining -= 1;
      throw StateError('Simulated transient completePreview failure');
    }
    return _inner.completePreviewTransaction(
      request,
      beforeCommitHook: beforeCommitHook,
    );
  }

  @override
  Future<void> runSettlementTransaction(
    DungeonSettlementWriteRequest request, {
    Future<void> Function()? beforeCommitHook,
  }) async {
    settlementCalls += 1;
    if (failSettlementRemaining > 0) {
      failSettlementRemaining -= 1;
      throw StateError('Simulated transient runSettlement failure');
    }
    return _inner.runSettlementTransaction(
      request,
      beforeCommitHook: beforeCommitHook,
    );
  }

  @override
  Future<void> close() => _inner.close();
}

void main() {
  group('Task 6.1 - Async Submit Resilience & Non-Stuck Retry Flows', () {
    testWidgets(
      'OnboardingScreen resets loading, displays gentle retry banner, and succeeds on second tap',
      (tester) async {
        setTabletViewport(tester, size: const Size(1024, 600));
        final inner = createMemoryDriftBundle();
        final storage = _FailOnceGameStorageBundle(
          inner,
          failCreateProfileRemaining: 1,
        );
        final voice = RecordingAudioVoiceService();
        addTearDown(storage.close);

        await tester.pumpWidget(
          ProviderScope(
            overrides: buildTestOverrides(
              storage: storage,
              voiceService: voice,
            ),
            child: const StudyBuddyApp(),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('1. 给自己取个冒险昵称'), findsOneWidget);
        await tester.tap(
          find.byKey(const ValueKey<String>('preset_nickname_星光小果')),
        );
        await tester.pumpAndSettle();

        // First submit fails transiently
        final startBtnFinder = find.byKey(
          const ValueKey<String>('onboarding_start_adventure_btn'),
        );
        await tester.tap(startBtnFinder);
        await tester.pumpAndSettle();

        expect(storage.createProfileCalls, 1);
        expect(
          find.byKey(const ValueKey<String>('onboarding_submit_error_banner')),
          findsOneWidget,
        );
        expect(find.text('开启冒险'), findsOneWidget);
        expect(find.text('正在准备树叶小船……'), findsNothing);
        expect(
          tester.widget<TactileGameButton>(startBtnFinder).onPressed,
          isNotNull,
        );
        expect(voice.playedSfx, contains(SfxCue.gentleRetry));

        // Wait past 300ms debounce and retry -> succeeds!
        await tester.pump(const Duration(milliseconds: 350));
        await tester.tap(startBtnFinder);
        await tester.pumpAndSettle();

        expect(storage.createProfileCalls, 2);
        expect(find.text('你好！橡果森林岛'), findsOneWidget);
        final savedProfile = await storage.profiles.getPrimaryProfile();
        expect(savedProfile?.nickname, '星光小果');
      },
    );

    testWidgets(
      'StoryTheaterScreen resets loading, displays gentle retry banner, and collects storybook page on retry',
      (tester) async {
        setTabletViewport(tester, size: const Size(1024, 600));
        final inner = createMemoryDriftBundle();
        const nowMs = 1700000000000;
        await inner.createProfileTransaction(
          const CreateProfileRequest(
            profile: ChildProfile(
              id: 'profile_primary',
              nickname: '星光小果',
              avatarId: 'avatar_leaf',
              grade: 1,
              semester: 's1',
              level: 1,
              xp: 0,
              stardust: 0,
              activeCompanionId: 'cmp.mili_fox',
              onboardingCompleted: false,
              createdAt: nowMs,
              updatedAt: nowMs,
            ),
            starterCompanion: CompanionStateRecord(
              profileId: 'profile_primary',
              companionId: 'cmp.mili_fox',
              bondPoints: 0,
              evolutionStage: 1,
              unlockedAt: nowMs,
              updatedAt: nowMs,
            ),
            initialSettings: ParentSettingsRecord(
              profileId: 'profile_primary',
              enabledGrades: <int>[1],
              updatedAt: nowMs,
            ),
          ),
        );

        final storage = _FailOnceGameStorageBundle(
          inner,
          failCompleteStoryRemaining: 1,
        );
        final voice = RecordingAudioVoiceService();
        addTearDown(storage.close);

        await tester.pumpWidget(
          ProviderScope(
            overrides: buildTestOverrides(
              storage: storage,
              voiceService: voice,
            ),
            child: const StudyBuddyApp(),
          ),
        );
        await tester.pumpAndSettle();

        // Advance to ending node open_04
        expect(find.text('你好！橡果森林岛'), findsOneWidget);
        final continueBtnFinder =
            find.byKey(const ValueKey<String>('story_continue_btn'));

        await tester.tap(continueBtnFinder);
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey<String>('story_choice_ch_pat')),
        );
        await tester.pumpAndSettle();
        await tester.pump(const Duration(milliseconds: 350));
        await tester.tap(continueBtnFinder);
        await tester.pumpAndSettle();

        expect(find.text('完成故事'), findsOneWidget);

        // First completion tap fails transiently
        await tester.pump(const Duration(milliseconds: 350));
        await tester.tap(continueBtnFinder);
        await tester.pumpAndSettle();

        expect(storage.completeStoryCalls, 1);
        expect(
          find.byKey(const ValueKey<String>('story_save_error_banner')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('storybook_unlocked_modal')),
          findsNothing,
        );
        expect(find.text('完成故事'), findsOneWidget);
        expect(find.text('正在保存故事…'), findsNothing);
        expect(
          tester.widget<TactileGameButton>(continueBtnFinder).onPressed,
          isNotNull,
        );
        expect(voice.playedSfx, contains(SfxCue.gentleRetry));

        // Retry after debounce -> saves story & shows Page 1 storybook modal!
        await tester.pump(const Duration(milliseconds: 350));
        await tester.tap(continueBtnFinder);
        await tester.pumpAndSettle();

        expect(storage.completeStoryCalls, 2);
        expect(
          find.byKey(const ValueKey<String>('storybook_unlocked_modal')),
          findsOneWidget,
        );
        expect(find.text('新冒险绘本页已收藏！'), findsOneWidget);
        final savedStories =
            await storage.stories.listStoryProgress('profile_primary');
        expect(
          savedStories.any(
            (s) =>
                s.storyId == 'sty.g1s1.acorn_opening' &&
                s.completed &&
                s.storybookPageId == 'pg.g1s1.acorn_arrival',
          ),
          isTrue,
        );
      },
    );

    testWidgets(
      'PlaySessionScreen resets settling state on error, shows gentle banner, and settles cleanly on retry',
      (tester) async {
        setTabletViewport(tester, size: const Size(1024, 600));
        final inner = createMemoryDriftBundle();
        await seedCompletedOnboardingProfile(inner);

        final storage = _FailOnceGameStorageBundle(
          inner,
          failSettlementRemaining: 1,
        );
        final voice = RecordingAudioVoiceService();
        addTearDown(storage.close);

        await tester.pumpWidget(
          ProviderScope(
            overrides: buildTestOverrides(
              storage: storage,
              voiceService: voice,
            ),
            child: MaterialApp(
              theme: buildStudyBuddyTheme(),
              home: const PlaySessionScreen(
                dungeonId: 'dng.g1s1.math.u01_forest_bridge',
                deterministicSeed: 7,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final nextBtnFinder =
            find.byKey(const ValueKey<String>('bridge_next_question_btn'));

        // Q1: fill_blank_tiles -> T4
        await tester.tap(
          find.byKey(
            const ValueKey<String>('fill_tile_q.g1s1.math.u01_kp01_001_T4'),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(
            const ValueKey<String>(
              'fill_blank_submit_btn_q.g1s1.math.u01_kp01_001',
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(nextBtnFinder);
        await tester.pumpAndSettle();

        // Q2: single_choice_visual -> B
        await tester.tap(
          find.byKey(
            const ValueKey<String>('answer_opt_q.g1s1.math.u01_kp02_001_B'),
          ),
        );
        await tester.pumpAndSettle();
        await tester.pump(const Duration(milliseconds: 350));
        await tester.tap(nextBtnFinder);
        await tester.pumpAndSettle();

        // Q3: true_false_visual -> F
        await tester.tap(
          find.byKey(
            const ValueKey<String>('answer_tf_q.g1s1.math.u01_kp02_003_F'),
          ),
        );
        await tester.pumpAndSettle();

        // First settlement tap fails transiently
        await tester.pump(const Duration(milliseconds: 350));
        await tester.tap(nextBtnFinder);
        await tester.pumpAndSettle();

        expect(storage.settlementCalls, 1);
        expect(
          find.byKey(
            const ValueKey<String>('play_session_settlement_error_banner'),
          ),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('dungeon_settlement_card')),
          findsNothing,
        );
        expect(find.text('正在保存收获…'), findsNothing);
        expect(find.text('打开对岸宝箱'), findsOneWidget);
        expect(
          tester.widget<TactileGameButton>(nextBtnFinder).onPressed,
          isNotNull,
        );
        expect(voice.playedSfx, contains(SfxCue.gentleRetry));

        // Retry after debounce -> settles cleanly!
        await tester.pump(const Duration(milliseconds: 350));
        await tester.tap(nextBtnFinder);
        await tester.pumpAndSettle();

        expect(storage.settlementCalls, 2);
        expect(
          find.byKey(const ValueKey<String>('dungeon_settlement_card')),
          findsOneWidget,
        );
        expect(find.text('+60 XP'), findsOneWidget);
        final savedBridge = await storage.dungeons.getDungeonProgress(
          'profile_primary',
          'dng.g1s1.math.u01_forest_bridge',
        );
        expect(savedBridge?.bestStars, 3);
        expect(savedBridge?.clearCount, 1);
      },
    );

    testWidgets(
      'PreviewGuideScreen resets completing state on error, shows gentle banner, and completes on retry',
      (tester) async {
        setTabletViewport(tester, size: const Size(1024, 600));
        final inner = createMemoryDriftBundle();
        await seedCompletedOnboardingProfile(inner);

        final storage = _FailOnceGameStorageBundle(
          inner,
          failCompletePreviewRemaining: 1,
        );
        final voice = RecordingAudioVoiceService();
        addTearDown(storage.close);

        await tester.pumpWidget(
          ProviderScope(
            overrides: buildTestOverrides(
              storage: storage,
              voiceService: voice,
            ),
            child: MaterialApp(
              theme: buildStudyBuddyTheme(),
              home: const PreviewGuideScreen(
                materialId: 'mat.g1s1.math.u01_add10_preview',
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Slide 1 -> Slide 2 -> Quick Check 1
        final slideNextBtn =
            find.byKey(const ValueKey<String>('preview_next_slide_btn'));
        await tester.tap(slideNextBtn);
        await tester.pumpAndSettle();
        await tester.tap(slideNextBtn);
        await tester.pumpAndSettle();

        // Quick Check 1: T4
        await tester.tap(
          find.byKey(
            const ValueKey<String>('fill_tile_q.g1s1.math.u01_kp01_001_T4'),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(
            const ValueKey<String>(
              'fill_blank_submit_btn_q.g1s1.math.u01_kp01_001',
            ),
          ),
        );
        await tester.pumpAndSettle();

        final qcNextBtn =
            find.byKey(const ValueKey<String>('preview_qc_next_btn'));
        await tester.tap(qcNextBtn);
        await tester.pumpAndSettle();

        // Quick Check 2: B
        await tester.tap(
          find.byKey(
            const ValueKey<String>('answer_opt_q.g1s1.math.u01_kp02_001_B'),
          ),
        );
        await tester.pumpAndSettle();

        // First complete tap fails transiently
        await tester.tap(qcNextBtn);
        await tester.pumpAndSettle();

        expect(storage.completePreviewCalls, 1);
        expect(
          find.byKey(const ValueKey<String>('preview_complete_error_banner')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('preview_completion_view')),
          findsNothing,
        );
        expect(find.text('正在保存收获…'), findsNothing);
        expect(find.text('完成侦察领奖励'), findsOneWidget);
        expect(
          tester.widget<TactileGameButton>(qcNextBtn).onPressed,
          isNotNull,
        );
        expect(voice.playedSfx, contains(SfxCue.gentleRetry));

        // Retry tap -> succeeds and persists preview session log!
        await tester.pump(const Duration(milliseconds: 350));
        await tester.tap(qcNextBtn);
        await tester.pumpAndSettle();

        expect(storage.completePreviewCalls, 2);
        expect(
          find.byKey(const ValueKey<String>('preview_completion_view')),
          findsOneWidget,
        );
        expect(find.text('预习侦察大成功！'), findsOneWidget);
        final logs = await storage.sessions.listSessionLogs('profile_primary');
        expect(
          logs.any(
            (l) =>
                l.scenarioType == 'preview' &&
                l.dungeonId == 'mat.g1s1.math.u01_add10_preview',
          ),
          isTrue,
        );
      },
    );
  });
}
