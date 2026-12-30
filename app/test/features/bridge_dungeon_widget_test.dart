import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:study_buddy/app.dart';
import 'package:study_buddy/content_engine/content_engine.dart';
import 'package:study_buddy/data/audio/audio_voice_service.dart';
import 'package:study_buddy/domain/pack_models/pack_models.dart';
import 'package:study_buddy/features/bridge_dungeon/bridge_dungeon_screen.dart';
import 'package:study_buddy/features/shared/theme/theme.dart';

import 'test_harness.dart';

void main() {
  group('Task 6.2 - Magic Bridge Stage & 4 M1 Gameplay Types', () {
    testWidgets(
      'forest bridge triggers pre-story, builds 3 rainbow planks across fill_blank_tiles / single_choice_visual / true_false_visual with gentle retry',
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
            child: const StudyBuddyApp(),
          ),
        );
        await tester.pumpAndSettle();

        // Tap Forest Bridge on island map -> triggers pre-dungeon story sty.g1s1.forest_bridge_pre
        await tester.tap(
          find.byKey(
            const ValueKey<String>('map_node_dng.g1s1.math.u01_forest_bridge'),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('点亮森林数字桥'), findsOneWidget);

        // Complete pre-dungeon story -> enters Magic Bridge stage
        await tester.tap(
          find.byKey(const ValueKey<String>('story_choice_ch_ready_calm')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey<String>('story_continue_btn')),
        );
        await tester.pumpAndSettle();

        expect(find.text('0/3 块木板'), findsOneWidget);

        // Q1: fill_blank_tiles (6 + ___ = 10)
        // Verify >= 72dp tile card height, test tap -> undo -> re-tap T4 -> submit
        final tileT3 = find.byKey(
          const ValueKey<String>('fill_tile_q.g1s1.math.u01_kp01_001_T3'),
        );
        final tileT4 = find.byKey(
          const ValueKey<String>('fill_tile_q.g1s1.math.u01_kp01_001_T4'),
        );
        expect(tester.getSize(tileT4).height, greaterThanOrEqualTo(72));

        await tester.tap(tileT3);
        await tester.pumpAndSettle();
        // Tap filled slot to clear
        await tester.tap(
          find.byKey(
            const ValueKey<String>(
              'fill_blank_slot_q.g1s1.math.u01_kp01_001_0',
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('？'), findsOneWidget);

        // Select correct tile T4 and confirm plank
        await tester.tap(tileT4);
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(
            const ValueKey<String>(
              'fill_blank_submit_btn_q.g1s1.math.u01_kp01_001',
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('1/3 块木板'), findsOneWidget);
        expect(
          find.byKey(const ValueKey<String>('bridge_correct_feedback_banner')),
          findsOneWidget,
        );

        // Advance to Q2: single_choice_visual (4 + 3 = 7)
        await tester.tap(
          find.byKey(const ValueKey<String>('bridge_next_question_btn')),
        );
        await tester.pumpAndSettle();

        final optA = find.byKey(
          const ValueKey<String>('answer_opt_q.g1s1.math.u01_kp02_001_A'),
        );
        final optB = find.byKey(
          const ValueKey<String>('answer_opt_q.g1s1.math.u01_kp02_001_B'),
        );
        expect(tester.getSize(optA).height, greaterThanOrEqualTo(72));

        // Submit wrong answer A -> gentle encourage feedback from error_diagnosis
        await tester.tap(optA);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('bridge_gentle_retry_banner')),
          findsOneWidget,
        );
        expect(find.textContaining('很接近啦'), findsOneWidget);
        expect(find.text('1/3 块木板'), findsOneWidget);

        // Retry with correct option B -> plank 2 built!
        await tester.tap(optB);
        await tester.pumpAndSettle();
        expect(find.text('2/3 块木板'), findsOneWidget);

        // Advance to Q3: true_false_visual (6 + 2 = 9 -> F)
        await tester.tap(
          find.byKey(const ValueKey<String>('bridge_next_question_btn')),
        );
        await tester.pumpAndSettle();

        final optF = find.byKey(
          const ValueKey<String>('answer_tf_q.g1s1.math.u01_kp02_003_F'),
        );
        expect(tester.getSize(optF).height, greaterThanOrEqualTo(72));
        await tester.tap(optF);
        await tester.pumpAndSettle();
        expect(find.text('3/3 块木板'), findsOneWidget);

        // Open chest -> enters settlement card
        await tester.tap(
          find.byKey(const ValueKey<String>('bridge_next_question_btn')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('dungeon_settlement_card')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'renders audio_listen_pick English question with central listen button, gentle retry on B, and success on A',
      (tester) async {
        setTabletViewport(tester, size: const Size(1024, 600));
        final storage = createMemoryDriftBundle();
        final voice = RecordingAudioVoiceService();
        addTearDown(storage.close);

        await seedCompletedOnboardingProfile(storage);

        final pack = await PackRepository(
          assetSource: createSyncedStarterPackSource(),
        ).loadBuiltinPack();
        final baseDungeon =
            pack.dungeonsById['dng.g1s1.math.u01_forest_bridge']!;
        final englishQuestion =
            pack.questionsById['q.g1s1.english.u01_kp01_001']!;

        await tester.pumpWidget(
          ProviderScope(
            overrides: buildTestOverrides(
              storage: storage,
              voiceService: voice,
            ),
            child: MaterialApp(
              theme: buildStudyBuddyTheme(),
              home: BridgeDungeonScreen(
                dungeonId: baseDungeon.dungeonId,
                overrideDungeon: baseDungeon,
                overrideQuestions: <QuestionItem>[englishQuestion],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Tap central audio listen button -> plays "Good morning!"
        final listenBtn = find.byKey(
          const ValueKey<String>(
            'audio_listen_play_btn_q.g1s1.english.u01_kp01_001',
          ),
        );
        expect(listenBtn, findsOneWidget);
        expect(tester.getSize(listenBtn).height, greaterThanOrEqualTo(56));

        await tester.tap(listenBtn);
        await tester.pumpAndSettle();
        expect(
          voice.spokenScripts.any((s) => s.text == 'Good morning!'),
          isTrue,
        );

        // Wrong option B -> matches error_diagnosis kid_feedback
        await tester.tap(
          find.byKey(
            const ValueKey<String>(
              'answer_opt_q.g1s1.english.u01_kp01_001_B',
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.textContaining('Good night'), findsOneWidget);

        // Correct option A -> plank built!
        await tester.tap(
          find.byKey(
            const ValueKey<String>(
              'answer_opt_q.g1s1.english.u01_kp01_001_A',
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('1/1 块木板'), findsOneWidget);
        expect(find.textContaining('早上好'), findsOneWidget);
      },
    );
  });
}
