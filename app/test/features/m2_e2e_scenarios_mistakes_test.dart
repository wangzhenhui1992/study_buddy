import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:study_buddy/app.dart';
import 'package:study_buddy/data/audio/audio_voice_service.dart';

import 'test_harness.dart';

void main() {
  group('Task 6.2 - M2 Full Offline E2E Scenarios, SRS Mistakes & Cold Restart',
      () {
    Future<void> tapKey(
      WidgetTester tester,
      String key, {
      bool waitDebounce = false,
      bool ensureVisible = true,
    }) async {
      if (waitDebounce) {
        await tester.pump(const Duration(milliseconds: 350));
      }
      final finder = find.byKey(ValueKey<String>(key));
      expect(finder, findsOneWidget, reason: 'Expected widget key "$key"');
      if (ensureVisible) {
        await tester.ensureVisible(finder);
        await tester.pumpAndSettle();
      }
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    testWidgets(
      'onboarding -> preview guide -> forest bridge (2x wrong -> AdaptiveDirector L1 hint -> clear) -> pinecone boss + victory story page 2 -> mistake mist valley SRS promotion -> green island bubble sorting -> cold SQLite restart retains 100% progress',
      (tester) async {
        setTabletViewport(tester, size: const Size(1024, 600));

        final tempDir =
            Directory.systemTemp.createTempSync('study_buddy_m2_e2e_');
        final sqliteFile = File('${tempDir.path}/study_buddy_m2_e2e.sqlite');
        addTearDown(() {
          if (tempDir.existsSync()) {
            tempDir.deleteSync(recursive: true);
          }
        });

        // ============================================================
        // SESSION 1: Complete M2 Full Learning Loop on Real Disk SQLite
        // ============================================================
        final storage1 = createDiskDriftBundle(sqliteFile);
        final voice1 = RecordingAudioVoiceService();
        var clockMs = 1700000000000;

        await tester.pumpWidget(
          ProviderScope(
            key: const ValueKey<String>('m2_session_1_scope'),
            overrides: buildTestOverrides(
              storage: storage1,
              voiceService: voice1,
              clock: () {
                clockMs += 1000;
                return clockMs;
              },
            ),
            child: const StudyBuddyApp(),
          ),
        );
        await tester.pumpAndSettle();

        // ------------------------------------------------------------
        // 1. Create Grade 1 Explorer & Complete Opening Story Theater
        // ------------------------------------------------------------
        expect(find.text('1. 给自己取个冒险昵称'), findsOneWidget);
        await tapKey(tester, 'preset_nickname_星光小果');
        await tapKey(tester, 'onboarding_grade_1');
        await tapKey(tester, 'onboarding_companion_cmp.mili_fox');
        await tapKey(tester, 'onboarding_start_adventure_btn');

        expect(find.text('你好！橡果森林岛'), findsOneWidget);
        await tapKey(tester, 'story_continue_btn');
        await tapKey(tester, 'story_choice_ch_pat');
        await tapKey(tester, 'story_continue_btn', waitDebounce: true);
        await tapKey(tester, 'story_continue_btn', waitDebounce: true);

        expect(find.text('新冒险绘本页已收藏！'), findsOneWidget);
        await tapKey(tester, 'storybook_modal_continue_btn');

        // Arrived on Acorn Forest Island map
        expect(find.text('橡果森林岛'), findsOneWidget);
        expect(find.text('待解锁'), findsOneWidget);

        // ------------------------------------------------------------
        // 2. Preview Guide (`mat.g1s1.math.u01_add10_preview`) + Micro-Quiz
        // ------------------------------------------------------------
        await tapKey(tester, 'island_dock_preview_btn');
        expect(find.text('预习侦察 · 绘本导学卡'), findsOneWidget);
        await tapKey(tester, 'preview_open_mat.g1s1.math.u01_add10_preview');

        // Slide 1 (`s01`, count_tap interactive action)
        expect(find.text('10 颗松果装两篮'), findsOneWidget);
        await tapKey(tester, 'preview_action_btn_s01');
        expect(
          find.byKey(const ValueKey<String>('preview_action_feedback_s01')),
          findsOneWidget,
        );
        await tapKey(tester, 'preview_next_slide_btn');

        // Slide 2 (`s02`, tap_reveal interactive action)
        expect(find.text('“又来了”就是加法'), findsOneWidget);
        await tapKey(tester, 'preview_action_btn_s02');
        expect(
          find.byKey(const ValueKey<String>('preview_action_feedback_s02')),
          findsOneWidget,
        );
        await tapKey(tester, 'preview_next_slide_btn');

        // Quick Check 1 (`q.g1s1.math.u01_kp01_001` -> T4)
        expect(
          find.byKey(const ValueKey<String>('preview_quick_check_card')),
          findsOneWidget,
        );
        await tapKey(tester, 'fill_tile_q.g1s1.math.u01_kp01_001_T4');
        await tapKey(tester, 'fill_blank_submit_btn_q.g1s1.math.u01_kp01_001');
        await tapKey(tester, 'preview_qc_next_btn');

        // Quick Check 2 (`q.g1s1.math.u01_kp02_001` -> B)
        await tapKey(tester, 'answer_opt_q.g1s1.math.u01_kp02_001_B');
        await tapKey(tester, 'preview_qc_next_btn');

        // Preview completion celebration -> +20 XP, +10 stardust -> one-tap jump to Forest Bridge!
        expect(
          find.byKey(const ValueKey<String>('preview_completion_view')),
          findsOneWidget,
        );
        expect(find.text('预习侦察大成功！'), findsOneWidget);
        expect(find.text('+20 XP'), findsOneWidget);
        expect(find.text('+10 星尘'), findsOneWidget);
        await tapKey(tester, 'preview_go_dungeon_btn');

        // ------------------------------------------------------------
        // 3. Forest Bridge (`bridge_builder`):
        //    Deliberately miss Q2 twice -> AdaptiveDirector free L1 invite ->
        //    Open L1 hint -> Solve all 3 -> Records mistake & unlocks Boss!
        // ------------------------------------------------------------
        expect(find.text('点亮森林数字桥'), findsOneWidget);
        await tapKey(tester, 'story_choice_ch_ready_calm');
        await tapKey(tester, 'story_continue_btn', waitDebounce: true);

        expect(
          find.byKey(const ValueKey<String>('stage_bridge_builder')),
          findsOneWidget,
        );
        expect(find.text('0/3 块木板'), findsOneWidget);

        // Q1: fill_blank_tiles -> T4 (first-try correct)
        await tapKey(tester, 'fill_tile_q.g1s1.math.u01_kp01_001_T4');
        await tapKey(tester, 'fill_blank_submit_btn_q.g1s1.math.u01_kp01_001');
        await tapKey(tester, 'bridge_next_question_btn');

        // Q2: single_choice_visual (`q.g1s1.math.u01_kp02_001`) -> wrong twice!
        await tapKey(tester, 'answer_opt_q.g1s1.math.u01_kp02_001_A');
        expect(
          find.byKey(const ValueKey<String>('bridge_gentle_retry_banner')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('adaptive_director_bubble')),
          findsNothing,
        );

        await tapKey(
          tester,
          'answer_opt_q.g1s1.math.u01_kp02_001_C',
          waitDebounce: true,
        );
        // 2 consecutive wrong attempts -> AdaptiveDirector invites free L1 hint!
        expect(
          find.byKey(const ValueKey<String>('adaptive_director_bubble')),
          findsOneWidget,
        );
        await tapKey(tester, 'director_open_l1_hint_btn');
        expect(
          find.byKey(const ValueKey<String>('hint_ladder_panel')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('hint_ladder_step_1')),
          findsOneWidget,
        );
        expect(find.textContaining('L1 免费启发'), findsOneWidget);

        // Now solve Q2 correctly (B)
        await tapKey(
          tester,
          'answer_opt_q.g1s1.math.u01_kp02_001_B',
          waitDebounce: true,
        );
        await tapKey(tester, 'bridge_next_question_btn', waitDebounce: true);

        // Q3: true_false_visual (`q.g1s1.math.u01_kp02_003`) -> F
        await tapKey(tester, 'answer_tf_q.g1s1.math.u01_kp02_003_F');
        await tapKey(tester, 'bridge_next_question_btn', waitDebounce: true);

        // Bridge settlement: +60 XP (total 80), +20 stardust (total 30), unlocks Pinecone Boss
        expect(find.text('+60 XP'), findsOneWidget);
        expect(
          find.byKey(const ValueKey<String>('settlement_unlocked_banner')),
          findsOneWidget,
        );
        await tapKey(tester, 'settlement_continue_btn');

        // Back on Island Map: Boss unlocked & Mistake Station badge shows 1
        expect(find.text('橡果森林岛'), findsOneWidget);
        expect(find.text('待解锁'), findsNothing);
        expect(
          find.byKey(const ValueKey<String>('island_dock_mistakes_badge')),
          findsOneWidget,
        );
        expect(find.text('1'), findsOneWidget);

        final mistakesAfterBridge =
            await storage1.dungeons.listMistakes('profile_primary');
        expect(mistakesAfterBridge.length, 1);
        expect(mistakesAfterBridge.first.questionId, 'q.g1s1.math.u01_kp02_001');
        expect(mistakesAfterBridge.first.srsStage, 0);

        // ------------------------------------------------------------
        // 4. Pinecone King Boss Battle (`boss_beam_battle`) +
        //    Victory Story (`sty.g1s1.pinecone_boss_victory`) -> Page 2 Storybook
        // ------------------------------------------------------------
        await tapKey(tester, 'map_node_dng.g1s1.math.u01_pinecone_boss');
        expect(find.text('破盾 0/3'), findsOneWidget);

        // Boss Q1: `q.g1s1.math.u01_kp01_001` -> T4
        await tapKey(tester, 'fill_tile_q.g1s1.math.u01_kp01_001_T4');
        await tapKey(tester, 'fill_blank_submit_btn_q.g1s1.math.u01_kp01_001');
        expect(find.text('破盾 1/3'), findsOneWidget);
        await tapKey(tester, 'bridge_next_question_btn');

        // Boss Q2: `q.g1s1.math.u01_kp02_003` -> F
        await tapKey(tester, 'answer_tf_q.g1s1.math.u01_kp02_003_F');
        expect(find.text('破盾 2/3'), findsOneWidget);
        await tapKey(tester, 'bridge_next_question_btn', waitDebounce: true);

        // Boss Q3: `q.g1s1.math.u01_kp02_002` (`step_by_step_guided`: PLUS -> N8)
        await tapKey(tester, 'guided_opt_q.g1s1.math.u01_kp02_002_0_PLUS');
        expect(
          find.byKey(
            const ValueKey<String>(
              'guided_step_done_q.g1s1.math.u01_kp02_002_0',
            ),
          ),
          findsOneWidget,
        );
        await tapKey(tester, 'guided_opt_q.g1s1.math.u01_kp02_002_1_N8');
        expect(find.text('破盾 3/3'), findsOneWidget);
        await tapKey(tester, 'bridge_next_question_btn', waitDebounce: true);

        // Boss settlement: +90 XP (80+90=170 -> Lv.2 70/140), +35 stardust (total 65), victory story CTA
        expect(find.text('+90 XP'), findsOneWidget);
        expect(
          find.byKey(const ValueKey<String>('settlement_level_up_badge')),
          findsOneWidget,
        );
        expect(find.text('观看胜利故事'), findsOneWidget);
        await tapKey(tester, 'settlement_continue_btn');

        // Boss Victory Story (`sty.g1s1.pinecone_boss_victory`) -> Page 2 Storybook
        expect(find.text('松果大王的新朋友'), findsOneWidget);
        await tapKey(tester, 'story_choice_ch_share_snack');
        await tapKey(tester, 'story_continue_btn', waitDebounce: true);
        await tapKey(tester, 'story_continue_btn', waitDebounce: true);

        expect(find.text('新冒险绘本页已收藏！'), findsOneWidget);
        expect(find.textContaining('顽皮松果大王的掌声'), findsOneWidget);
        await tapKey(tester, 'storybook_modal_continue_btn');
        expect(find.text('橡果森林岛'), findsOneWidget);

        // Capture KP02 mastery right before clearing Mistake Mist Valley
        final masteryBeforeMist = (await storage1.dungeons
                .getKpMasteryMap('profile_primary'))['sh54.g1.s1.math.u01.kp02']!
            .masteryScore;

        // ------------------------------------------------------------
        // 5. Mistake Mist Valley (`magic_kitchen`, `dynamic_mistakes`):
        //    Auto-assembles `q.g1s1.math.u01_kp02_001` -> clears -> promotes SRS & boosts mastery!
        // ------------------------------------------------------------
        await tapKey(tester, 'map_node_dng.g1s1.math.u01_mistake_mist');
        expect(find.text('0/1 勺果酱'), findsOneWidget);

        await tapKey(tester, 'answer_opt_q.g1s1.math.u01_kp02_001_B');
        expect(find.text('1/1 勺果酱'), findsOneWidget);
        await tapKey(tester, 'bridge_next_question_btn');

        // Mist Valley settlement: +70 XP (Lv.2 70+70=140 -> Lv.3 0/180), +25 stardust (total 90)
        expect(find.text('+70 XP'), findsOneWidget);
        expect(
          find.byKey(const ValueKey<String>('settlement_level_up_badge')),
          findsOneWidget,
        );
        await tapKey(tester, 'settlement_continue_btn');
        expect(find.text('橡果森林岛'), findsOneWidget);

        final masteryAfterMist = (await storage1.dungeons
                .getKpMasteryMap('profile_primary'))['sh54.g1.s1.math.u01.kp02']!
            .masteryScore;
        expect(masteryAfterMist, greaterThan(masteryBeforeMist));

        // ------------------------------------------------------------
        // 6. Green Island (`bubble_sorting` + `sorting_buckets`):
        //    Sort all 4 items into wet_waste / recyclable & clear!
        // ------------------------------------------------------------
        await tapKey(tester, 'map_node_dng.g1s1.literacy.u01_green_island');
        expect(find.text('0/1 个泡泡'), findsOneWidget);

        await tapKey(
          tester,
          'sort_item_q.g1s1.literacy.u01_kp01_001_it_banana',
        );
        await tapKey(
          tester,
          'sort_bucket_q.g1s1.literacy.u01_kp01_001_wet_waste',
        );

        await tapKey(
          tester,
          'sort_item_q.g1s1.literacy.u01_kp01_001_it_bottle',
        );
        await tapKey(
          tester,
          'sort_bucket_q.g1s1.literacy.u01_kp01_001_recyclable',
        );

        await tapKey(
          tester,
          'sort_item_q.g1s1.literacy.u01_kp01_001_it_box',
        );
        await tapKey(
          tester,
          'sort_bucket_q.g1s1.literacy.u01_kp01_001_recyclable',
        );

        await tapKey(
          tester,
          'sort_item_q.g1s1.literacy.u01_kp01_001_it_apple',
        );
        await tapKey(
          tester,
          'sort_bucket_q.g1s1.literacy.u01_kp01_001_wet_waste',
        );

        await tapKey(
          tester,
          'sort_submit_btn_q.g1s1.literacy.u01_kp01_001',
        );
        expect(find.text('1/1 个泡泡'), findsOneWidget);
        await tapKey(tester, 'bridge_next_question_btn');

        // Green Island settlement: +50 XP (Lv.3 50/180), +20 stardust (total 110)
        expect(find.text('+50 XP'), findsOneWidget);
        await tapKey(tester, 'settlement_continue_btn');
        expect(find.text('橡果森林岛'), findsOneWidget);

        // Snapshot exact material & SRS state before simulated kill
        final preRestartWood = (await storage1.companionInventory
                .getInventoryItem('profile_primary', 'rew.mat.acorn_wood'))
            ?.quantity;
        final preRestartOre = (await storage1.companionInventory
                .getInventoryItem('profile_primary', 'rew.mat.star_ore'))
            ?.quantity;
        final preRestartMistake =
            (await storage1.dungeons.listMistakes('profile_primary')).single;
        expect(preRestartMistake.srsStage, 1);

        // ============================================================
        // 7. SIMULATE PROCESS KILL & COLD RESTART ON SAME DISK SQLITE
        // ============================================================
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
        await storage1.close();

        final storage2 = createDiskDriftBundle(sqliteFile);
        final voice2 = RecordingAudioVoiceService();
        addTearDown(storage2.close);

        await tester.pumpWidget(
          ProviderScope(
            key: const ValueKey<String>('m2_session_2_cold_restart_scope'),
            overrides: buildTestOverrides(
              storage: storage2,
              voiceService: voice2,
              clock: () => clockMs + 60000,
            ),
            child: const StudyBuddyApp(),
          ),
        );
        await tester.pumpAndSettle();

        // Island Map HUD reflects exact persisted Level / XP / Stardust & cleared fog!
        expect(find.text('橡果森林岛'), findsOneWidget);
        expect(find.text('星光小果'), findsOneWidget);
        expect(find.textContaining('Lv.3'), findsOneWidget);
        expect(find.text('XP 50/180'), findsOneWidget);
        expect(find.text('星尘 110'), findsOneWidget);

        for (final dungeonId in const <String>[
          'dng.g1s1.math.u01_forest_bridge',
          'dng.g1s1.math.u01_pinecone_boss',
          'dng.g1s1.math.u01_mistake_mist',
          'dng.g1s1.literacy.u01_green_island',
        ]) {
          expect(
            find.byKey(ValueKey<String>('map_fog_$dungeonId')),
            findsNothing,
            reason: 'Fog should stay cleared for $dungeonId after cold restart',
          );
        }

        // Direct SQLite verification:
        // (a) Profile Level, XP, Stardust
        final persistedProfile = await storage2.profiles.getPrimaryProfile();
        expect(persistedProfile?.level, 3);
        expect(persistedProfile?.xp, 50);
        expect(persistedProfile?.stardust, 110);

        // (b) Preview record in session_logs
        final persistedLogs =
            await storage2.sessions.listSessionLogs('profile_primary');
        expect(
          persistedLogs.any(
            (l) =>
                l.scenarioType == 'preview' &&
                l.dungeonId == 'mat.g1s1.math.u01_add10_preview' &&
                l.correctCount == 2 &&
                l.totalCount == 2,
          ),
          isTrue,
        );

        // (c) Boss clear progress & Page 2 storybook story completion
        final persistedBoss = await storage2.dungeons.getDungeonProgress(
          'profile_primary',
          'dng.g1s1.math.u01_pinecone_boss',
        );
        expect(persistedBoss?.unlocked, isTrue);
        expect(persistedBoss?.bestStars, 3);
        expect(persistedBoss?.clearCount, 1);

        final persistedStories =
            await storage2.stories.listStoryProgress('profile_primary');
        expect(
          persistedStories.any(
            (s) =>
                s.storyId == 'sty.g1s1.pinecone_boss_victory' &&
                s.completed &&
                s.storybookPageId == 'pg.g1s1.pinecone_king_friends',
          ),
          isTrue,
        );

        // (d) Mistake SRS stage promoted to 1 (+3 days) & KP02 mastery preserved
        final persistedMistakes =
            await storage2.dungeons.listMistakes('profile_primary');
        expect(persistedMistakes.length, 1);
        final persistedMistake = persistedMistakes.single;
        expect(persistedMistake.questionId, 'q.g1s1.math.u01_kp02_001');
        expect(persistedMistake.srsStage, 1);
        expect(persistedMistake.resolvedAt, isNull);
        expect(
          persistedMistake.nextReviewAt,
          preRestartMistake.nextReviewAt,
        );
        expect(persistedMistake.errorTags, contains('counting_off_by_one'));

        final persistedMastery =
            await storage2.dungeons.getKpMasteryMap('profile_primary');
        expect(
          persistedMastery['sh54.g1.s1.math.u01.kp02']?.masteryScore,
          closeTo(masteryAfterMist, 0.001),
        );
        expect(
          persistedMastery['sh54.g1.s1.math.u01.kp02']!.masteryScore,
          greaterThan(masteryBeforeMist),
        );

        // (e) Green Island clear stars & rewards
        final persistedGreen = await storage2.dungeons.getDungeonProgress(
          'profile_primary',
          'dng.g1s1.literacy.u01_green_island',
        );
        expect(persistedGreen?.bestStars, 3);
        expect(persistedGreen?.clearCount, 1);

        final persistedGuardianBadge = await storage2.companionInventory
            .getInventoryItem('profile_primary', 'rew.badge.green_guardian');
        expect(persistedGuardianBadge?.quantity, 1);

        // (f) Forging materials & boss drops preserved identically
        final persistedWood = await storage2.companionInventory
            .getInventoryItem('profile_primary', 'rew.mat.acorn_wood');
        final persistedOre = await storage2.companionInventory
            .getInventoryItem('profile_primary', 'rew.mat.star_ore');
        final persistedLeafShield = await storage2.companionInventory
            .getInventoryItem('profile_primary', 'rew.skill.leaf_shield');
        expect(persistedWood?.quantity, preRestartWood);
        expect(persistedWood?.quantity, greaterThanOrEqualTo(5));
        expect(persistedOre?.quantity, preRestartOre);
        expect(persistedOre?.quantity, greaterThanOrEqualTo(4));
        expect(persistedLeafShield?.quantity, 1);

        // (g) UI check after cold restart: Preview Hub remembers "已侦察" badge!
        await tapKey(tester, 'island_dock_preview_btn');
        expect(
          find.byKey(
            const ValueKey<String>(
              'preview_done_badge_mat.g1s1.math.u01_add10_preview',
            ),
          ),
          findsOneWidget,
        );
        await tapKey(tester, 'preview_hub_back_map_btn');

        // (h) UI check after cold restart: Secret Treehouse shows BOTH Page 1 & Page 2 storybook cards!
        await tapKey(tester, 'island_treehouse_btn');
        expect(find.text('秘密树屋'), findsOneWidget);
        expect(find.text('已收藏 2 页'), findsOneWidget);
        expect(find.textContaining('初遇小狐狸米粒'), findsOneWidget);
        expect(find.textContaining('顽皮松果大王的掌声'), findsOneWidget);
      },
    );
  });
}
