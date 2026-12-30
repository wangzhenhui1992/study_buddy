import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:study_buddy/content_engine/content_engine.dart';
import 'package:study_buddy/data/audio/audio_voice_service.dart';
import 'package:study_buddy/domain/models/models.dart';
import 'package:study_buddy/domain/pack_models/pack_models.dart';
import 'package:study_buddy/domain/repositories/repositories.dart';
import 'package:study_buddy/features/island_map/island_map_screen.dart';
import 'package:study_buddy/features/play_session/play_session.dart';
import 'package:study_buddy/features/shared/theme/theme.dart';
import 'package:study_buddy/features/story_theater/story_theater_screen.dart';

import 'test_harness.dart';

/// Delegating [GameStorageBundle] that throws once on `runSettlementTransaction`
/// to verify `PlaySessionScreen`'s `try / catch / finally` settlement recovery.
class _FailOnceSettlementStorageBundle implements GameStorageBundle {
  _FailOnceSettlementStorageBundle(this._inner);

  final GameStorageBundle _inner;
  int settlementAttempts = 0;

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
  Future<void> createProfileTransaction(CreateProfileRequest request) =>
      _inner.createProfileTransaction(request);

  @override
  Future<void> completeStoryTransaction(
    StoryCompletionWriteRequest request, {
    Future<void> Function()? beforeCommitHook,
  }) =>
      _inner.completeStoryTransaction(
        request,
        beforeCommitHook: beforeCommitHook,
      );

  @override
  Future<void> completePreviewTransaction(
    PreviewCompletionWriteRequest request, {
    Future<void> Function()? beforeCommitHook,
  }) =>
      _inner.completePreviewTransaction(
        request,
        beforeCommitHook: beforeCommitHook,
      );

  @override
  Future<void> runSettlementTransaction(
    DungeonSettlementWriteRequest request, {
    Future<void> Function()? beforeCommitHook,
  }) async {
    settlementAttempts += 1;
    if (settlementAttempts == 1) {
      throw StateError('Simulated local database busy during settlement');
    }
    await _inner.runSettlementTransaction(
      request,
      beforeCommitHook: beforeCommitHook,
    );
  }

  @override
  Future<void> close() => _inner.close();
}

void main() {
  group('Task 4.2 - Unified PlaySessionScreen, Boss Battle, Hint Ladder & Mist Cleared',
      () {
    testWidgets(
      'Pinecone King Boss battle absorbs 1st miss with leaf_shield, breaks 3 shields across fill/tf/step_by_step_guided, settles with victory story and collects Page 2 storybook',
      (tester) async {
        setTabletViewport(tester, size: const Size(1024, 600));
        final storage = createMemoryDriftBundle();
        final voice = RecordingAudioVoiceService();
        addTearDown(storage.close);

        await seedCompletedOnboardingProfile(storage);
        // Grant leaf_shield skill so BossBattleFsm starts with 1 leaf shield charge.
        await storage.companionInventory.addInventoryQuantity(
          profileId: 'profile_primary',
          rewardId: 'rew.skill.leaf_shield',
          category: 'skill',
          delta: 1,
          nowMs: 1700000001000,
        );

        final router = GoRouter(
          initialLocation: '/dungeon/dng.g1s1.math.u01_pinecone_boss',
          routes: <RouteBase>[
            GoRoute(
              path: '/dungeon/:dungeonId',
              builder: (_, state) => PlaySessionScreen(
                dungeonId: state.pathParameters['dungeonId']!,
                deterministicSeed: 7,
              ),
            ),
            GoRoute(
              path: '/story/:storyId',
              builder: (_, state) => StoryTheaterScreen(
                storyId: state.pathParameters['storyId']!,
                nextRoute: state.uri.queryParameters['next'],
              ),
            ),
            GoRoute(
              path: '/island',
              builder: (_, _) => const IslandMapScreen(),
            ),
          ],
        );
        addTearDown(router.dispose);

        await tester.pumpWidget(
          ProviderScope(
            overrides: buildTestOverrides(
              storage: storage,
              voiceService: voice,
            ),
            child: MaterialApp.router(
              theme: buildStudyBuddyTheme(),
              routerConfig: router,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Boss stage active with 3/3 shields & leaf shield badge
        expect(
          find.byKey(const ValueKey<String>('stage_boss_beam_battle')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('boss_leaf_shield_badge')),
          findsOneWidget,
        );
        expect(find.text('护盾 3/3'), findsOneWidget);
        expect(find.text('破盾 0/3'), findsOneWidget);

        // Q1: fill_blank_tiles (6 + ___ = 10) -> wrong T3 consumed by leaf_shield
        await tester.tap(
          find.byKey(
            const ValueKey<String>('fill_tile_q.g1s1.math.u01_kp01_001_T3'),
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

        expect(
          find.byKey(const ValueKey<String>('boss_leaf_shield_badge')),
          findsNothing,
        );
        expect(find.text('护盾 3/3'), findsOneWidget);
        expect(voice.playedSfx, contains(SfxCue.gentleRetry));

        // Q1 correct T4 -> fires starlight beam & breaks shield 3 -> 2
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

        expect(find.text('护盾 2/3'), findsOneWidget);
        expect(find.text('破盾 1/3'), findsOneWidget);
        expect(voice.playedSfx, contains(SfxCue.beamHit));

        await tester.tap(
          find.byKey(const ValueKey<String>('bridge_next_question_btn')),
        );
        await tester.pumpAndSettle();

        // Q2: true_false_visual (F) -> breaks shield 2 -> 1
        await tester.tap(
          find.byKey(
            const ValueKey<String>('answer_tf_q.g1s1.math.u01_kp02_003_F'),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('护盾 1/3'), findsOneWidget);
        expect(find.text('破盾 2/3'), findsOneWidget);

        await tester.tap(
          find.byKey(const ValueKey<String>('bridge_next_question_btn')),
        );
        await tester.pumpAndSettle();

        // Q3: step_by_step_guided (q.g1s1.math.u01_kp02_002)
        // Step 1 wrong option MINUS -> displays step_hint & gentle retry banner
        final step1Wrong = find.byKey(
          const ValueKey<String>(
            'guided_opt_q.g1s1.math.u01_kp02_002_0_MINUS',
          ),
        );
        await tester.ensureVisible(step1Wrong);
        await tester.tap(step1Wrong);
        await tester.pumpAndSettle();
        expect(
          find.byKey(
            const ValueKey<String>('guided_step_hint_q.g1s1.math.u01_kp02_002_0'),
          ),
          findsOneWidget,
        );

        // Step 1 correct PLUS -> locks Step 1, unlocks Step 2
        final step1Correct = find.byKey(
          const ValueKey<String>(
            'guided_opt_q.g1s1.math.u01_kp02_002_0_PLUS',
          ),
        );
        await tester.ensureVisible(step1Correct);
        await tester.tap(step1Correct);
        await tester.pumpAndSettle();
        expect(
          find.byKey(
            const ValueKey<String>('guided_step_done_q.g1s1.math.u01_kp02_002_0'),
          ),
          findsOneWidget,
        );

        // Step 2 correct N8 -> breaks final shield 1 -> 0!
        final step2Correct = find.byKey(
          const ValueKey<String>(
            'guided_opt_q.g1s1.math.u01_kp02_002_1_N8',
          ),
        );
        await tester.ensureVisible(step2Correct);
        await tester.tap(step2Correct);
        await tester.pumpAndSettle();

        expect(find.text('护盾 0/3'), findsOneWidget);
        expect(find.text('破盾 3/3'), findsOneWidget);
        expect(find.textContaining('鼓掌认输'), findsOneWidget);

        // Open Boss Chest -> Settlement -> Victory Story -> Collect Page 2
        final openChestBtn =
            find.byKey(const ValueKey<String>('bridge_next_question_btn'));
        await tester.ensureVisible(openChestBtn);
        await tester.tap(openChestBtn);
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey<String>('dungeon_settlement_card')),
          findsOneWidget,
        );
        expect(voice.playedSfx, contains(SfxCue.victory));
        expect(find.text('观看胜利故事'), findsOneWidget);

        await tester.tap(
          find.byKey(const ValueKey<String>('settlement_continue_btn')),
        );
        await tester.pumpAndSettle();
        expect(find.text('松果大王的新朋友'), findsOneWidget);

        await tester.tap(
          find.byKey(const ValueKey<String>('story_choice_ch_share_snack')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey<String>('story_continue_btn')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey<String>('story_continue_btn')),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey<String>('storybook_unlocked_modal')),
          findsOneWidget,
        );
        expect(find.textContaining('顽皮松果大王的掌声'), findsOneWidget);

        final storyProg = await storage.stories.getStoryProgress(
          'profile_primary',
          'sty.g1s1.pinecone_boss_victory',
        );
        expect(storyProg?.completed, isTrue);
        expect(storyProg?.storybookPageId, 'pg.g1s1.pinecone_king_friends');
      },
    );

    testWidgets(
      'HintLadderPanel unlocks strictly L1 -> L2 -> L3 via >=56dp bottom-right button, shows free L1 badge + pinyin + voice replay, and L1-only clear still awards 3 stars',
      (tester) async {
        setTabletViewport(tester, size: const Size(1024, 600));
        final storage = createMemoryDriftBundle();
        final voice = RecordingAudioVoiceService();
        addTearDown(storage.close);

        await seedCompletedOnboardingProfile(storage, grade: 1);

        final pack = await PackRepository(
          assetSource: createSyncedStarterPackSource(),
        ).loadBuiltinPack();
        final bossDungeon =
            pack.dungeonsById['dng.g1s1.math.u01_pinecone_boss']!;
        final guidedQ = pack.questionsById['q.g1s1.math.u01_kp02_002']!;

        await tester.pumpWidget(
          ProviderScope(
            overrides: buildTestOverrides(
              storage: storage,
              voiceService: voice,
            ),
            child: MaterialApp(
              theme: buildStudyBuddyTheme(),
              home: PlaySessionScreen(
                dungeonId: bossDungeon.dungeonId,
                overrideDungeon: bossDungeon,
                overrideQuestions: <QuestionItem>[guidedQ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final hintTrigger =
            find.byKey(const ValueKey<String>('hint_ladder_trigger_btn'));
        expect(hintTrigger, findsOneWidget);
        expect(
          tester.getSize(hintTrigger).height,
          greaterThanOrEqualTo(56),
        );

        // No hints visible before first tap
        expect(
          find.byKey(const ValueKey<String>('hint_ladder_step_1')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey<String>('hint_ladder_step_2')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey<String>('hint_ladder_step_3')),
          findsNothing,
        );

        // Tap 1 -> strictly unlocks L1 ONLY with free no-star-penalty badge & pinyin
        await tester.tap(hintTrigger);
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey<String>('hint_ladder_step_1')),
          findsOneWidget,
        );
        expect(find.text('L1 免费启发 · 不扣满星'), findsOneWidget);
        expect(
          find.byKey(const ValueKey<String>('hint_ladder_pinyin_1')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('hint_ladder_step_2')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey<String>('hint_ladder_step_3')),
          findsNothing,
        );
        expect(voice.playedSfx, contains(SfxCue.hint));
        expect(
          voice.spokenScripts.any((s) => s.text == guidedQ.hintLadder[0].voiceScript.text),
          isTrue,
        );

        // Replay L1 hint via >= 56dp speaker button
        final l1VoiceBtn =
            find.byKey(const ValueKey<String>('hint_ladder_voice_1'));
        expect(tester.getSize(l1VoiceBtn).height, greaterThanOrEqualTo(56));
        final spokenBefore = voice.spokenScripts.length;
        await tester.tap(l1VoiceBtn);
        await tester.pumpAndSettle();
        expect(voice.spokenScripts.length, greaterThan(spokenBefore));

        // Tap 2 -> unlocks L2 ONLY; L3 stays locked
        await tester.tap(hintTrigger);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('hint_ladder_step_2')),
          findsOneWidget,
        );
        expect(find.text('L2 方法拆解'), findsOneWidget);
        expect(
          find.byKey(const ValueKey<String>('hint_ladder_step_3')),
          findsNothing,
        );

        // Tap 3 -> unlocks L3
        await tester.tap(hintTrigger);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('hint_ladder_step_3')),
          findsOneWidget,
        );
        expect(find.text('L3 关键示范'), findsOneWidget);

        // Collapse and reopen panel cleanly
        await tester.tap(
          find.byKey(const ValueKey<String>('hint_ladder_collapse_btn')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('hint_ladder_panel')),
          findsNothing,
        );

        await tester.tap(hintTrigger);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('hint_ladder_panel')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'Unlocking free L1 hint only and answering correctly on first attempt still awards full 3 stars',
      (tester) async {
        setTabletViewport(tester, size: const Size(1024, 600));
        final storage = createMemoryDriftBundle();
        final voice = RecordingAudioVoiceService();
        addTearDown(storage.close);
        await seedCompletedOnboardingProfile(storage);

        final pack = await PackRepository(
          assetSource: createSyncedStarterPackSource(),
        ).loadBuiltinPack();
        final bridge = pack.dungeonsById['dng.g1s1.math.u01_forest_bridge']!;
        final qSingle = pack.questionsById['q.g1s1.math.u01_kp02_001']!;

        await tester.pumpWidget(
          ProviderScope(
            overrides: buildTestOverrides(
              storage: storage,
              voiceService: voice,
            ),
            child: MaterialApp(
              theme: buildStudyBuddyTheme(),
              home: PlaySessionScreen(
                dungeonId: bridge.dungeonId,
                overrideDungeon: bridge,
                overrideQuestions: <QuestionItem>[qSingle],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Unlock free L1 hint, then answer correctly on first attempt
        await tester.tap(
          find.byKey(const ValueKey<String>('hint_ladder_trigger_btn')),
        );
        await tester.pumpAndSettle();
        expect(find.text('L1 免费启发 · 不扣满星'), findsOneWidget);

        final optB = find.byKey(
          const ValueKey<String>('answer_opt_q.g1s1.math.u01_kp02_001_B'),
        );
        await tester.ensureVisible(optB);
        await tester.tap(optB);
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey<String>('bridge_next_question_btn')),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey<String>('dungeon_settlement_card')),
          findsOneWidget,
        );
        final persisted = await storage.dungeons.getDungeonProgress(
          'profile_primary',
          bridge.dungeonId,
        );
        expect(persisted?.bestStars, 3);
      },
    );

    testWidgets(
      'AdaptiveDirector invites free L1 hint + quick guide card after 2 consecutive wrong attempts and does not nag once unlocked',
      (tester) async {
        setTabletViewport(tester, size: const Size(1024, 600));
        final storage = createMemoryDriftBundle();
        final voice = RecordingAudioVoiceService();
        addTearDown(storage.close);

        await seedCompletedOnboardingProfile(storage);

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
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // 1st wrong answer (T3) -> director stays silent
        await tester.tap(
          find.byKey(
            const ValueKey<String>('fill_tile_q.g1s1.math.u01_kp01_001_T3'),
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
        expect(
          find.byKey(const ValueKey<String>('adaptive_director_bubble')),
          findsNothing,
        );

        // 2nd consecutive wrong answer (T5) -> AdaptiveDirector pops warm L1 invite bubble!
        await tester.tap(
          find.byKey(
            const ValueKey<String>('fill_tile_q.g1s1.math.u01_kp01_001_T5'),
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

        expect(
          find.byKey(const ValueKey<String>('adaptive_director_bubble')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('director_open_l1_hint_btn')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('director_open_material_btn')),
          findsOneWidget,
        );

        // Open recommended quick guide card preview cleanly
        await tester.tap(
          find.byKey(const ValueKey<String>('director_open_material_btn')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('quick_guide_preview_dialog')),
          findsOneWidget,
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('quick_guide_preview_close_btn')),
        );
        await tester.pumpAndSettle();

        // Tap direct L1 unlock on director bubble -> opens L1 & dismisses bubble
        await tester.tap(
          find.byKey(const ValueKey<String>('director_open_l1_hint_btn')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('adaptive_director_bubble')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey<String>('hint_ladder_step_1')),
          findsOneWidget,
        );
        expect(find.text('L1 免费启发 · 不扣满星'), findsOneWidget);

        // Another wrong answer after L1 unlocked -> director does not nag again
        final tileT3 = find.byKey(
          const ValueKey<String>('fill_tile_q.g1s1.math.u01_kp01_001_T3'),
        );
        await tester.ensureVisible(tileT3);
        await tester.tap(tileT3);
        await tester.pumpAndSettle();
        final submitBtn = find.byKey(
          const ValueKey<String>(
            'fill_blank_submit_btn_q.g1s1.math.u01_kp01_001',
          ),
        );
        await tester.ensureVisible(submitBtn);
        await tester.tap(submitBtn);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('adaptive_director_bubble')),
          findsNothing,
        );
      },
    );

    testWidgets(
      'Zero active mistakes shows warm "迷雾已全部清空！" celebration with >=56dp buttons and playable warmup on both Mist Valley and All-Mistakes Station at 1024x600',
      (tester) async {
        setTabletViewport(tester, size: const Size(1024, 600));
        final storage = createMemoryDriftBundle();
        final voice = RecordingAudioVoiceService();
        addTearDown(storage.close);

        await seedCompletedOnboardingProfile(storage);

        // 1. Dynamic mistake dungeon (magic_kitchen) with zero mistakes
        await tester.pumpWidget(
          ProviderScope(
            overrides: buildTestOverrides(
              storage: storage,
              voiceService: voice,
            ),
            child: MaterialApp(
              theme: buildStudyBuddyTheme(),
              home: const PlaySessionScreen(
                dungeonId: 'dng.g1s1.math.u01_mistake_mist',
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey<String>('mist_cleared_celebration_view')),
          findsOneWidget,
        );
        expect(find.text('迷雾已全部清空！'), findsOneWidget);

        final backBtn =
            find.byKey(const ValueKey<String>('mist_cleared_back_map_btn'));
        final warmupBtn =
            find.byKey(const ValueKey<String>('mist_cleared_warmup_btn'));
        expect(tester.getSize(backBtn).height, greaterThanOrEqualTo(56));
        expect(tester.getSize(warmupBtn).height, greaterThanOrEqualTo(56));

        // Tap warmup -> smoothly enters playable magic_kitchen stage!
        await tester.tap(warmupBtn);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('stage_magic_kitchen')),
          findsOneWidget,
        );

        // 2. Cross-subject all-mistakes station with zero mistakes
        await tester.pumpWidget(
          ProviderScope(
            overrides: buildTestOverrides(
              storage: storage,
              voiceService: voice,
            ),
            child: MaterialApp(
              theme: buildStudyBuddyTheme(),
              home: const PlaySessionScreen(isAllMistakesStation: true),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey<String>('mist_cleared_celebration_view')),
          findsOneWidget,
        );
        expect(find.text('迷雾已全部清空！'), findsOneWidget);
      },
    );

    testWidgets(
      'All-Mistakes Station (isAllMistakesStation: true) dynamically assembles cross-subject Chinese matching_pairs + Math mistakes cleanly at 1024x600',
      (tester) async {
        setTabletViewport(tester, size: const Size(1024, 600));
        final storage = createMemoryDriftBundle();
        final voice = RecordingAudioVoiceService();
        addTearDown(storage.close);

        await seedCompletedOnboardingProfile(storage);
        await storage.dungeons.upsertMistakeOnWrong(
          const MistakeRecord(
            profileId: 'profile_primary',
            questionId: 'q.g1s1.chinese.u01_kp01_001',
            kpId: 'sh54.g1.s1.chinese.u01.kp01',
            wrongAnswerJson: '{"L1":"R2"}',
            errorTags: <String>['similar_char_confusion'],
            srsStage: 0,
            nextReviewAt: 1699999000000,
            createdAt: 1699990000000,
          ),
        );
        await storage.dungeons.upsertMistakeOnWrong(
          const MistakeRecord(
            profileId: 'profile_primary',
            questionId: 'q.g1s1.math.u01_kp01_001',
            kpId: 'sh54.g1.s1.math.u01.kp01',
            wrongAnswerJson: '["T3"]',
            errorTags: <String>['counting_off_by_one'],
            srsStage: 0,
            nextReviewAt: 1699999500000,
            createdAt: 1699990000000,
          ),
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: buildTestOverrides(
              storage: storage,
              voiceService: voice,
            ),
            child: MaterialApp(
              theme: buildStudyBuddyTheme(),
              home: const PlaySessionScreen(isAllMistakesStation: true),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey<String>('stage_standard_adventure')),
          findsOneWidget,
        );
        expect(find.text('迷雾清扫 0/2'), findsOneWidget);
        expect(find.text('0/2 颗星'), findsOneWidget);
      },
    );

    testWidgets(
      'Settlement exception resets _isSettling in finally, displays gentle retry banner, and succeeds on retry tap',
      (tester) async {
        setTabletViewport(tester, size: const Size(1024, 600));
        final rawStorage = createMemoryDriftBundle();
        final flakyStorage = _FailOnceSettlementStorageBundle(rawStorage);
        final voice = RecordingAudioVoiceService();
        addTearDown(rawStorage.close);

        await seedCompletedOnboardingProfile(rawStorage);

        final pack = await PackRepository(
          assetSource: createSyncedStarterPackSource(),
        ).loadBuiltinPack();
        final bridge = pack.dungeonsById['dng.g1s1.math.u01_forest_bridge']!;
        final qTf = pack.questionsById['q.g1s1.math.u01_kp02_003']!;

        await tester.pumpWidget(
          ProviderScope(
            overrides: buildTestOverrides(
              storage: flakyStorage,
              voiceService: voice,
            ),
            child: MaterialApp(
              theme: buildStudyBuddyTheme(),
              home: PlaySessionScreen(
                dungeonId: bridge.dungeonId,
                overrideDungeon: bridge,
                overrideQuestions: <QuestionItem>[qTf],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Solve question -> tap settle (1st attempt throws!)
        await tester.tap(
          find.byKey(
            const ValueKey<String>('answer_tf_q.g1s1.math.u01_kp02_003_F'),
          ),
        );
        await tester.pumpAndSettle();

        final nextBtn =
            find.byKey(const ValueKey<String>('bridge_next_question_btn'));
        await tester.tap(nextBtn);
        await tester.pumpAndSettle();

        expect(flakyStorage.settlementAttempts, 1);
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

        // Wait past 300ms TactileGameButton submit debounce, then retry cleanly!
        await tester.pump(const Duration(milliseconds: 350));
        await tester.tap(nextBtn);
        await tester.pumpAndSettle();

        expect(flakyStorage.settlementAttempts, 2);
        expect(
          find.byKey(const ValueKey<String>('dungeon_settlement_card')),
          findsOneWidget,
        );
      },
    );
  });
}
