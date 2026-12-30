import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:study_buddy/app.dart';
import 'package:study_buddy/content_engine/content_engine.dart';
import 'package:study_buddy/data/audio/audio_voice_service.dart';
import 'package:study_buddy/domain/pack_models/pack_models.dart';
import 'package:study_buddy/features/bridge_dungeon/bridge_dungeon_screen.dart';
import 'package:study_buddy/features/island_map/island_map_screen.dart';
import 'package:study_buddy/features/shared/theme/theme.dart';
import 'package:study_buddy/features/story_theater/story_theater_screen.dart';

import 'test_harness.dart';

void main() {
  group('Task 6.3 - Settlement Screen, Drops, Fog Clear & Victory Story Handoff',
      () {
    testWidgets(
      '3-star first clear levels up, displays XP/stardust/drops/unlock banner, and clears fog on island map',
      (tester) async {
        setTabletViewport(tester, size: const Size(1280, 800));
        final storage = createMemoryDriftBundle();
        final voice = RecordingAudioVoiceService();
        addTearDown(storage.close);

        // Start at Lv.1 with 80 XP so +60 first_clear_xp levels up to Lv.2 (40 XP)!
        await seedCompletedOnboardingProfile(
          storage,
          nickname: '奇奇',
          level: 1,
          xp: 80,
          stardust: 10,
        );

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

        // Fog initially present on forest bridge
        expect(
          find.byKey(
            const ValueKey<String>(
              'map_fog_dng.g1s1.math.u01_forest_bridge',
            ),
          ),
          findsOneWidget,
        );

        // Enter forest bridge -> finish pre-story -> answer 3/3 correctly on first try
        await tester.tap(
          find.byKey(
            const ValueKey<String>('map_node_dng.g1s1.math.u01_forest_bridge'),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey<String>('story_choice_ch_ready_fast')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey<String>('story_continue_btn')),
        );
        await tester.pumpAndSettle();

        // Q1: T4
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
        await tester.tap(
          find.byKey(const ValueKey<String>('bridge_next_question_btn')),
        );
        await tester.pumpAndSettle();

        // Q2: B
        await tester.tap(
          find.byKey(
            const ValueKey<String>('answer_opt_q.g1s1.math.u01_kp02_001_B'),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey<String>('bridge_next_question_btn')),
        );
        await tester.pumpAndSettle();

        // Q3: F
        await tester.tap(
          find.byKey(
            const ValueKey<String>('answer_tf_q.g1s1.math.u01_kp02_003_F'),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey<String>('bridge_next_question_btn')),
        );
        await tester.pumpAndSettle();

        // Settlement assertions: 3 stars, Level Up to Lv.2, XP, Stardust, Materials, Unlock banner
        expect(
          find.byKey(const ValueKey<String>('dungeon_settlement_card')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('settlement_level_up_badge')),
          findsOneWidget,
        );
        expect(find.text('升级啦！冒险家 Lv.2'), findsOneWidget);
        expect(find.text('+60 XP'), findsOneWidget);
        expect(find.text('星尘 +20'), findsOneWidget);
        expect(find.text('伙伴亲密度 +10'), findsOneWidget);
        expect(
          find.byKey(
            const ValueKey<String>('settlement_drop_rew.mat.acorn_wood'),
          ),
          findsOneWidget,
        );
        expect(
          find.byKey(
            const ValueKey<String>('settlement_drop_rew.mat.star_ore'),
          ),
          findsOneWidget,
        );
        expect(
          find.byKey(
            const ValueKey<String>(
              'settlement_drop_rew.outfit.star_explorer_hat',
            ),
          ),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('settlement_unlocked_banner')),
          findsOneWidget,
        );
        expect(find.textContaining('顽皮松果大王的考场'), findsOneWidget);

        // Return to island map -> fog cleared on forest bridge & successor unlocked!
        await tester.tap(
          find.byKey(const ValueKey<String>('settlement_continue_btn')),
        );
        await tester.pumpAndSettle();

        expect(find.text('橡果森林岛'), findsOneWidget);
        expect(find.text('星尘 30'), findsOneWidget);
        expect(
          find.byKey(
            const ValueKey<String>(
              'map_fog_dng.g1s1.math.u01_forest_bridge',
            ),
          ),
          findsNothing,
        );
        expect(find.text('待解锁'), findsNothing);
      },
    );

    testWidgets(
      'dungeon with story_triggers.victory_story_id launches victory story theater and unlocks its storybook page',
      (tester) async {
        setTabletViewport(tester, size: const Size(1024, 600));
        final storage = createMemoryDriftBundle();
        final voice = RecordingAudioVoiceService();
        addTearDown(storage.close);

        await seedCompletedOnboardingProfile(storage);

        final pack = await PackRepository(
          assetSource: createSyncedStarterPackSource(),
        ).loadBuiltinPack();
        final bossDungeon =
            pack.dungeonsById['dng.g1s1.math.u01_pinecone_boss']!;
        final playableQuestion =
            pack.questionsById['q.g1s1.math.u01_kp02_003']!;

        final router = GoRouter(
          initialLocation: '/test_boss',
          routes: <RouteBase>[
            GoRoute(
              path: '/test_boss',
              builder: (_, _) => BridgeDungeonScreen(
                dungeonId: bossDungeon.dungeonId,
                overrideDungeon: bossDungeon,
                overrideQuestions: <QuestionItem>[playableQuestion],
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

        // Solve single question -> enter settlement with victory_story_id configured
        await tester.tap(
          find.byKey(
            const ValueKey<String>('answer_tf_q.g1s1.math.u01_kp02_003_F'),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey<String>('bridge_next_question_btn')),
        );
        await tester.pumpAndSettle();

        expect(find.text('观看胜利故事'), findsOneWidget);

        // Tap continue -> transitions directly into sty.g1s1.pinecone_boss_victory
        await tester.tap(
          find.byKey(const ValueKey<String>('settlement_continue_btn')),
        );
        await tester.pumpAndSettle();
        expect(find.text('松果大王的新朋友'), findsOneWidget);

        // Play through victory story branch -> unlocks Page 2 storybook card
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

        await tester.tap(
          find.byKey(const ValueKey<String>('storybook_modal_continue_btn')),
        );
        await tester.pumpAndSettle();
        expect(find.text('橡果森林岛'), findsOneWidget);

        // Verify victory storybook page persisted
        final storyProg = await storage.stories.getStoryProgress(
          'profile_primary',
          'sty.g1s1.pinecone_boss_victory',
        );
        expect(storyProg?.completed, isTrue);
        expect(storyProg?.storybookPageId, 'pg.g1s1.pinecone_king_friends');
      },
    );
  });
}
