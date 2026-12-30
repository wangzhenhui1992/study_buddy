import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:study_buddy/app.dart';
import 'package:study_buddy/data/audio/audio_voice_service.dart';

import 'test_harness.dart';

void main() {
  group('Task 7.1 - Full Offline E2E Journey & Cold-Restart SQLite Persistence',
      () {
    testWidgets(
      'onboarding -> 60s opening story -> island map -> forest bridge pre-story -> gentle retry + 3-star clear -> kill & cold restart retains all progress',
      (tester) async {
        setTabletViewport(tester, size: const Size(1024, 600));

        final tempDir =
            Directory.systemTemp.createTempSync('study_buddy_m1_e2e_');
        final sqliteFile = File('${tempDir.path}/study_buddy_e2e.sqlite');
        addTearDown(() {
          if (tempDir.existsSync()) {
            tempDir.deleteSync(recursive: true);
          }
        });

        // ===========================
        // SESSION 1: Fresh Cold Boot
        // ===========================
        final storage1 = createDiskDriftBundle(sqliteFile);
        final voice1 = RecordingAudioVoiceService();
        var clockMs = 1700000000000;

        await tester.pumpWidget(
          ProviderScope(
            key: const ValueKey<String>('session_1_scope'),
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

        // 1. Zero-account onboarding: pick preset nickname, grade 1, Mili Fox
        expect(find.text('1. 给自己取个冒险昵称'), findsOneWidget);
        await tester.tap(
          find.byKey(const ValueKey<String>('preset_nickname_星光小果')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey<String>('onboarding_companion_cmp.mili_fox')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey<String>('onboarding_start_adventure_btn')),
        );
        await tester.pumpAndSettle();

        // 2. 60s opening branching story -> collects Page 1 storybook card
        expect(find.text('你好！橡果森林岛'), findsOneWidget);
        await tester.tap(
          find.byKey(const ValueKey<String>('story_continue_btn')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey<String>('story_choice_ch_pat')),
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

        expect(find.text('新冒险绘本页已收藏！'), findsOneWidget);
        await tester.tap(
          find.byKey(const ValueKey<String>('storybook_modal_continue_btn')),
        );
        await tester.pumpAndSettle();

        // 3. Arrived at Acorn Forest Island map -> tap Forest Bridge
        expect(find.text('橡果森林岛'), findsOneWidget);
        expect(find.text('待解锁'), findsOneWidget);
        await tester.tap(
          find.byKey(
            const ValueKey<String>('map_node_dng.g1s1.math.u01_forest_bridge'),
          ),
        );
        await tester.pumpAndSettle();

        // 4. Pre-dungeon story (sty.g1s1.forest_bridge_pre)
        expect(find.text('点亮森林数字桥'), findsOneWidget);
        await tester.tap(
          find.byKey(const ValueKey<String>('story_choice_ch_ready_calm')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey<String>('story_continue_btn')),
        );
        await tester.pumpAndSettle();

        // 5. Run 1 of Forest Bridge: includes 1 deliberate wrong answer (gentle retry) + 3-plank clear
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

        // Q2: wrong A -> gentle encouragement -> retry correct B
        await tester.tap(
          find.byKey(
            const ValueKey<String>('answer_opt_q.g1s1.math.u01_kp02_001_A'),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('bridge_gentle_retry_banner')),
          findsOneWidget,
        );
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

        // Settlement 1 complete (+60 first_clear_xp, +20 stardust, unlocks successor)
        expect(find.text('+60 XP'), findsOneWidget);
        await tester.tap(
          find.byKey(const ValueKey<String>('settlement_continue_btn')),
        );
        await tester.pumpAndSettle();

        // 6. Run 2 of Forest Bridge (skips already-watched pre-story): 3/3 perfect -> upgrades to 3 stars!
        await tester.tap(
          find.byKey(
            const ValueKey<String>('map_node_dng.g1s1.math.u01_forest_bridge'),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('0/3 块木板'), findsOneWidget);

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

        // Settlement 2 complete (+25 repeat_clear_xp, +20 stardust, 3-star explorer hat)
        expect(find.text('+25 XP'), findsOneWidget);
        await tester.tap(
          find.byKey(const ValueKey<String>('settlement_continue_btn')),
        );
        await tester.pumpAndSettle();

        // ======================================================
        // SIMULATE KILL PROCESS & COLD RESTART ON SAME SQLITE DB
        // ======================================================
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
        await storage1.close();

        final storage2 = createDiskDriftBundle(sqliteFile);
        final voice2 = RecordingAudioVoiceService();
        addTearDown(storage2.close);

        await tester.pumpWidget(
          ProviderScope(
            key: const ValueKey<String>('session_2_cold_restart_scope'),
            overrides: buildTestOverrides(
              storage: storage2,
              voiceService: voice2,
              clock: () => clockMs + 60000,
            ),
            child: const StudyBuddyApp(),
          ),
        );
        await tester.pumpAndSettle();

        // Cold restart jumps straight to Acorn Forest Island map with all state intact!
        expect(find.text('橡果森林岛'), findsOneWidget);
        expect(find.text('星光小果'), findsOneWidget);
        expect(find.text('星尘 40'), findsOneWidget);
        expect(find.text('XP 85/100'), findsOneWidget);

        // Fog cleared on Forest Bridge & Pinecone Boss is unlocked!
        expect(
          find.byKey(
            const ValueKey<String>('map_fog_dng.g1s1.math.u01_forest_bridge'),
          ),
          findsNothing,
        );
        expect(find.text('待解锁'), findsNothing);

        // Direct SQLite verification: 3 stars, forging materials, mistake recorded, companion bond
        final persistedBridge = await storage2.dungeons.getDungeonProgress(
          'profile_primary',
          'dng.g1s1.math.u01_forest_bridge',
        );
        expect(persistedBridge?.bestStars, 3);
        expect(persistedBridge?.clearCount, 2);

        final persistedBoss = await storage2.dungeons.getDungeonProgress(
          'profile_primary',
          'dng.g1s1.math.u01_pinecone_boss',
        );
        expect(persistedBoss?.unlocked, isTrue);

        final wood = await storage2.companionInventory
            .getInventoryItem('profile_primary', 'rew.mat.acorn_wood');
        final ore = await storage2.companionInventory
            .getInventoryItem('profile_primary', 'rew.mat.star_ore');
        final hat = await storage2.companionInventory.getInventoryItem(
          'profile_primary',
          'rew.outfit.star_explorer_hat',
        );
        expect(wood?.quantity, greaterThanOrEqualTo(4));
        expect(ore?.quantity, greaterThanOrEqualTo(2));
        expect(hat?.quantity, 1);

        final mili = await storage2.companionInventory
            .getCompanion('profile_primary', 'cmp.mili_fox');
        // 15 (opening ch_pat) + 10 (pre ch_ready_calm) + 10 (run1) + 10 (run2) = 45
        expect(mili?.bondPoints, 45);

        final mistakes = await storage2.dungeons.listMistakes('profile_primary');
        expect(mistakes.length, 1);
        expect(mistakes.first.questionId, 'q.g1s1.math.u01_kp02_001');

        // Enter Secret Treehouse after cold restart -> collected storybook page retained!
        await tester.tap(
          find.byKey(const ValueKey<String>('island_treehouse_btn')),
        );
        await tester.pumpAndSettle();
        expect(find.text('秘密树屋'), findsOneWidget);
        expect(find.text('已收藏 1 页'), findsOneWidget);
        expect(find.textContaining('初遇小狐狸米粒'), findsOneWidget);
      },
    );
  });
}
