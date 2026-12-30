import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:study_buddy/domain/dungeon/dungeon.dart';
import 'package:study_buddy/domain/pack_models/pack_models.dart';
import 'package:study_buddy/features/play_session/question_renderers/question_renderers.dart';
import 'package:study_buddy/features/shared/theme/theme.dart';

import 'test_harness.dart';

VoiceScript _voice(String text) => VoiceScript(
      text: text,
      locale: 'zh-CN',
      speed: 'slow',
      audioStatus: 'tts_only',
    );

QuestionItem _buildSixTileFillBlank() {
  return QuestionItem(
    questionId: 'q.test.fill_six_tiles',
    kpIds: const <String>['kp.test.01'],
    grade: 1,
    semester: 's1',
    subject: 'math',
    scenarios: const <String>['consolidation'],
    gameplayType: 'fill_blank_tiles',
    difficulty: 1,
    cognitiveLevel: 'understand',
    estimatedSeconds: 30,
    prompt: QuestionPrompt(
      text: '点选两张数字卡片完成凑十：___ + ___ = 10',
      voiceScript: _voice('选两张数字卡片凑成十'),
    ),
    interaction: const QuestionInteraction(
      templateText: '___ + ___ = 10',
      tileBank: <ChoiceOption>[
        ChoiceOption(id: 'T1', label: '1'),
        ChoiceOption(id: 'T2', label: '2'),
        ChoiceOption(id: 'T3', label: '3'),
        ChoiceOption(id: 'T4', label: '4'),
        ChoiceOption(id: 'T6', label: '6'),
        ChoiceOption(id: 'T9', label: '9'),
      ],
    ),
    answer: QuestionAnswer(
      value: const <String>['T4', 'T6'],
      explanationForKid: '4 加 6 等于 10！',
      explanationVoice: _voice('4 加 6 等于 10'),
    ),
    hintLadder: const <HintStep>[],
    errorDiagnosis: const <ErrorDiagnosis>[],
    rewards: const QuestionRewards(baseXp: 15, masteryWeight: 1.0),
    tags: const <String>['测试'],
  );
}

QuestionItem _buildFiveOptionMultiChoice() {
  return QuestionItem(
    questionId: 'q.test.multi_five',
    kpIds: const <String>['kp.test.02'],
    grade: 1,
    semester: 's1',
    subject: 'math',
    scenarios: const <String>['consolidation'],
    gameplayType: 'multi_choice_visual',
    difficulty: 1,
    cognitiveLevel: 'understand',
    estimatedSeconds: 30,
    prompt: QuestionPrompt(
      text: '选出所有结果等于 10 的算式！',
      voiceScript: _voice('选出所有等于十的算式'),
    ),
    interaction: const QuestionInteraction(
      options: <ChoiceOption>[
        ChoiceOption(id: 'A', label: '3 + 7'),
        ChoiceOption(id: 'B', label: '4 + 5'),
        ChoiceOption(id: 'C', label: '8 + 2'),
        ChoiceOption(id: 'D', label: '6 + 3'),
        ChoiceOption(id: 'E', label: '5 + 5'),
      ],
    ),
    answer: QuestionAnswer(
      value: const <String>['A', 'C', 'E'],
      explanationForKid: '3+7、8+2、5+5 都等于 10！',
      explanationVoice: _voice('都等于十'),
    ),
    hintLadder: const <HintStep>[],
    errorDiagnosis: const <ErrorDiagnosis>[],
    rewards: const QuestionRewards(baseXp: 20, masteryWeight: 1.0),
    tags: const <String>['测试'],
  );
}

QuestionItem _buildFourItemOrdering() {
  return QuestionItem(
    questionId: 'q.test.order_four',
    kpIds: const <String>['kp.test.03'],
    grade: 1,
    semester: 's1',
    subject: 'math',
    scenarios: const <String>['consolidation'],
    gameplayType: 'ordering_sequence',
    difficulty: 1,
    cognitiveLevel: 'apply',
    estimatedSeconds: 40,
    prompt: QuestionPrompt(
      text: '把数字从小到大排成一列小火车！',
      voiceScript: _voice('把数字从小到大排好'),
    ),
    interaction: const QuestionInteraction(
      sequenceItems: <SequenceItem>[
        SequenceItem(itemId: 'S9', label: '9'),
        SequenceItem(itemId: 'S2', label: '2'),
        SequenceItem(itemId: 'S7', label: '7'),
        SequenceItem(itemId: 'S4', label: '4'),
      ],
    ),
    answer: QuestionAnswer(
      value: const <String>['S2', 'S4', 'S7', 'S9'],
      explanationForKid: '2 < 4 < 7 < 9，排队真整齐！',
      explanationVoice: _voice('排队真整齐'),
    ),
    hintLadder: const <HintStep>[],
    errorDiagnosis: const <ErrorDiagnosis>[],
    rewards: const QuestionRewards(baseXp: 20, masteryWeight: 1.0),
    tags: const <String>['测试'],
  );
}

void main() {
  const evaluator = QuestionEvaluator();

  group('Task 3.1 - Responsive Wrap, Multi-Choice & Ordering Renderers', () {
    testWidgets(
      '6-tile fill_blank_tiles renders cleanly at 1024x600 with >=72dp tiles and zero overflow',
      (tester) async {
        setTabletViewport(tester, size: const Size(1024, 600));
        final q = _buildSixTileFillBlank();
        Object? submitted;

        await tester.pumpWidget(
          MaterialApp(
            theme: buildStudyBuddyTheme(),
            home: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: QuestionInteractionPanel(
                  question: q,
                  packRootPath: 'assets/packs/sh-2026-g1s1-starter',
                  showPinyin: true,
                  isLockedCorrect: false,
                  lastSubmittedAnswer: null,
                  lastWasWrong: false,
                  retryShakeNonce: 0,
                  onSubmitAnswer: (ans) => submitted = ans,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        for (final tile in q.interaction.tileBank) {
          final tileFinder =
              find.byKey(ValueKey<String>('fill_tile_${q.questionId}_${tile.id}'));
          expect(tileFinder, findsOneWidget);
          expect(tester.getSize(tileFinder).height, greaterThanOrEqualTo(72));
        }

        // Fill T4 and T6 and submit
        await tester.tap(
          find.byKey(ValueKey<String>('fill_tile_${q.questionId}_T4')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(ValueKey<String>('fill_tile_${q.questionId}_T6')),
        );
        await tester.pumpAndSettle();

        final submitBtn =
            find.byKey(ValueKey<String>('fill_blank_submit_btn_${q.questionId}'));
        expect(tester.getSize(submitBtn).height, greaterThanOrEqualTo(56));
        await tester.tap(submitBtn);
        await tester.pumpAndSettle();

        expect(submitted, equals(const <String>['T4', 'T6']));
        expect(evaluator.evaluate(q, submitted).isCorrect, isTrue);
      },
    );

    testWidgets(
      '5-option multi_choice_visual supports toggle, confirm submit, >=72dp cards & zero overflow at 1024x600',
      (tester) async {
        setTabletViewport(tester, size: const Size(1024, 600));
        final q = _buildFiveOptionMultiChoice();
        Object? submitted;

        await tester.pumpWidget(
          MaterialApp(
            theme: buildStudyBuddyTheme(),
            home: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: QuestionInteractionPanel(
                  question: q,
                  packRootPath: 'assets/packs/sh-2026-g1s1-starter',
                  showPinyin: true,
                  isLockedCorrect: false,
                  lastSubmittedAnswer: null,
                  lastWasWrong: false,
                  retryShakeNonce: 0,
                  onSubmitAnswer: (ans) => submitted = ans,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        for (final opt in q.interaction.options) {
          final finder =
              find.byKey(ValueKey<String>('multi_opt_${q.questionId}_${opt.id}'));
          expect(finder, findsOneWidget);
          expect(tester.getSize(finder).height, greaterThanOrEqualTo(72));
        }

        // Select E, B, A, deselect B, select C -> submit [A, C, E]
        await tester.tap(find.byKey(ValueKey<String>('multi_opt_${q.questionId}_E')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(ValueKey<String>('multi_opt_${q.questionId}_B')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(ValueKey<String>('multi_opt_${q.questionId}_A')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(ValueKey<String>('multi_opt_${q.questionId}_B')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(ValueKey<String>('multi_opt_${q.questionId}_C')));
        await tester.pumpAndSettle();

        final submitBtn =
            find.byKey(ValueKey<String>('multi_submit_btn_${q.questionId}'));
        expect(tester.getSize(submitBtn).height, greaterThanOrEqualTo(56));
        await tester.tap(submitBtn);
        await tester.pumpAndSettle();

        expect(submitted, equals(const <String>['A', 'C', 'E']));
        expect(evaluator.evaluate(q, submitted).isCorrect, isTrue);
      },
    );

    testWidgets(
      '4-item ordering_sequence supports tap-to-order, slot undo, arrow swap, >=72dp cards & zero overflow at 1024x600',
      (tester) async {
        setTabletViewport(tester, size: const Size(1024, 600));
        final q = _buildFourItemOrdering();
        Object? submitted;

        await tester.pumpWidget(
          MaterialApp(
            theme: buildStudyBuddyTheme(),
            home: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: QuestionInteractionPanel(
                  question: q,
                  packRootPath: 'assets/packs/sh-2026-g1s1-starter',
                  showPinyin: true,
                  isLockedCorrect: false,
                  lastSubmittedAnswer: null,
                  lastWasWrong: false,
                  retryShakeNonce: 0,
                  onSubmitAnswer: (ans) => submitted = ans,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        for (final item in q.interaction.sequenceItems) {
          final finder = find.byKey(
            ValueKey<String>('order_item_${q.questionId}_${item.itemId}'),
          );
          expect(finder, findsOneWidget);
          expect(tester.getSize(finder).height, greaterThanOrEqualTo(72));
        }

        // Place S4 first, undo slot 0, then place S2, S7, S4, S9 and nudge S4 left
        await tester.tap(find.byKey(ValueKey<String>('order_item_${q.questionId}_S4')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(ValueKey<String>('order_slot_${q.questionId}_0')));
        await tester.pumpAndSettle();
        expect(find.text('空位 1'), findsOneWidget);

        await tester.tap(find.byKey(ValueKey<String>('order_item_${q.questionId}_S2')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(ValueKey<String>('order_item_${q.questionId}_S7')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(ValueKey<String>('order_item_${q.questionId}_S4')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(ValueKey<String>('order_item_${q.questionId}_S9')));
        await tester.pumpAndSettle();

        // Swap index 2 (S4) left to index 1 so sequence becomes [S2, S4, S7, S9]
        await tester.tap(
          find.byKey(ValueKey<String>('order_move_left_${q.questionId}_2')),
        );
        await tester.pumpAndSettle();

        final submitBtn =
            find.byKey(ValueKey<String>('order_submit_btn_${q.questionId}'));
        expect(tester.getSize(submitBtn).height, greaterThanOrEqualTo(56));
        await tester.tap(submitBtn);
        await tester.pumpAndSettle();

        expect(submitted, equals(const <String>['S2', 'S4', 'S7', 'S9']));
        expect(evaluator.evaluate(q, submitted).isCorrect, isTrue);
      },
    );
  });
}
