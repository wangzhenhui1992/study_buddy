import 'package:flutter_test/flutter_test.dart';
import 'package:study_buddy/content_engine/content_engine.dart';
import 'package:study_buddy/domain/dungeon/dungeon.dart';
import 'package:study_buddy/domain/pack_models/pack_models.dart';

const _voice = VoiceScript(
  text: '测试语音',
  locale: 'zh-CN',
  speed: 'slow',
  audioStatus: 'tts_only',
);

QuestionItem _buildFixtureQuestion({
  required String id,
  required String gameplayType,
  required QuestionInteraction interaction,
  required Object? answerValue,
  List<ErrorDiagnosis> diagnoses = const <ErrorDiagnosis>[],
}) {
  return QuestionItem(
    questionId: id,
    kpIds: const <String>['sh54.g1.s1.math.u01.kp01'],
    grade: 1,
    semester: 's1',
    subject: 'math',
    scenarios: const <String>['consolidation'],
    gameplayType: gameplayType,
    difficulty: 1,
    cognitiveLevel: 'apply',
    estimatedSeconds: 30,
    prompt: const QuestionPrompt(text: '测试题目', voiceScript: _voice),
    interaction: interaction,
    answer: QuestionAnswer(
      value: answerValue,
      explanationForKid: '太棒啦，完全正确！',
      explanationVoice: _voice,
    ),
    hintLadder: const <HintStep>[],
    errorDiagnosis: diagnoses,
    rewards: const QuestionRewards(baseXp: 15, masteryWeight: 1.0),
    tags: const <String>['测试'],
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const evaluator = QuestionEvaluator();
  late LoadedContentPack pack;

  setUpAll(() async {
    final repo = PackRepository(assetSource: FlutterPackAssetSource());
    pack = await repo.loadBuiltinPack();
  });

  group('QuestionEvaluator - all 11 interactive gameplay types', () {
    test('reports all 11 gameplay types supported and rejects unknown future types',
        () {
      expect(kSupportedGameplayTypes, hasLength(11));
      for (final type in GameModeCompat.allGameplayTypes) {
        expect(evaluator.isGameplayTypeSupported(type), isTrue);
      }
      expect(evaluator.isGameplayTypeSupported('future_vr_quiz'), isFalse);

      final unknown = _buildFixtureQuestion(
        id: 'q.unknown',
        gameplayType: 'future_vr_quiz',
        interaction: const QuestionInteraction(),
        answerValue: 'A',
      );
      expect(() => evaluator.evaluate(unknown, 'A'), throwsUnsupportedError);
    });

    test('1-4. M1 baseline types: single_choice, true_false, audio_listen_pick, fill_blank_tiles',
        () {
      final qSingle = pack.questionsById['q.g1s1.math.u01_kp02_001']!;
      expect(evaluator.evaluate(qSingle, 'B').isCorrect, isTrue);
      expect(
        evaluator.evaluate(qSingle, 'A').matchedDiagnosis?.errorTag,
        'counting_off_by_one',
      );

      final qTf = pack.questionsById['q.g1s1.math.u01_kp02_003']!;
      expect(evaluator.evaluate(qTf, 'F').isCorrect, isTrue);
      expect(evaluator.evaluate(qTf, false).isCorrect, isTrue);
      expect(evaluator.evaluate(qTf, 'T').isCorrect, isFalse);

      final qAudio = pack.questionsById['q.g1s1.english.u01_kp01_001']!;
      expect(evaluator.evaluate(qAudio, 'A').isCorrect, isTrue);
      expect(
        evaluator.evaluate(qAudio, 'B').matchedDiagnosis?.errorTag,
        'sound_meaning_mismatch',
      );

      final qFill = pack.questionsById['q.g1s1.math.u01_kp01_001']!;
      expect(evaluator.evaluate(qFill, const <String>['T4']).isCorrect, isTrue);
      expect(
        evaluator.evaluate(qFill, const <String>['T5']).matchedDiagnosis?.errorTag,
        'make_ten_split_error',
      );
    });

    test('5. multi_choice_visual compares unordered option sets and matches distractor diagnosis',
        () {
      final qMulti = _buildFixtureQuestion(
        id: 'q.test.multi',
        gameplayType: 'multi_choice_visual',
        interaction: const QuestionInteraction(
          options: <ChoiceOption>[
            ChoiceOption(id: 'A', label: '2 + 8'),
            ChoiceOption(id: 'B', label: '3 + 6'),
            ChoiceOption(id: 'C', label: '4 + 6'),
            ChoiceOption(id: 'D', label: '5 + 4'),
          ],
        ),
        answerValue: const <String>['A', 'C'],
        diagnoses: const <ErrorDiagnosis>[
          ErrorDiagnosis(
            errorTag: 'make_ten_distractor_b',
            triggerValue: 'B',
            misconception: '把 3+6=9 当成 10',
            kidFeedback: '3 加 6 等于 9，离 10 还差 1 哦！',
            remediationTip: '再数一遍 3 + 6',
          ),
          ErrorDiagnosis(
            errorTag: 'incomplete_multi_choice',
            misconception: '漏选或错选了凑十算式',
            kidFeedback: '还有另一张卡片也等于 10 呢！',
            remediationTip: '逐一检查每个算式',
          ),
        ],
      );

      // Reversed order MUST be evaluated as correct.
      final rightReversed = evaluator.evaluate(qMulti, const <String>['C', 'A']);
      expect(rightReversed.isCorrect, isTrue);

      // Duplicate entries in submission normalize cleanly.
      final rightDup = evaluator.evaluate(qMulti, const <String>['A', 'C', 'A']);
      expect(rightDup.isCorrect, isTrue);

      // Partial selection fails and falls back to generic diagnosis.
      final partial = evaluator.evaluate(qMulti, const <String>['A']);
      expect(partial.isCorrect, isFalse);
      expect(partial.matchedDiagnosis?.errorTag, 'incomplete_multi_choice');

      // Distractor B triggers specific diagnosis.
      final wrongB = evaluator.evaluate(qMulti, const <String>['A', 'B']);
      expect(wrongB.isCorrect, isFalse);
      expect(wrongB.matchedDiagnosis?.errorTag, 'make_ten_distractor_b');
    });

    test('6. matching_pairs validates starter pack Chinese pictograph pairs', () {
      final qMatch = pack.questionsById['q.g1s1.chinese.u01_kp01_001']!;
      expect(qMatch.gameplayType, 'matching_pairs');

      final right = evaluator.evaluate(qMatch, const <String, String>{
        'L1': 'R1',
        'L2': 'R2',
        'L3': 'R3',
        'L4': 'R4',
      });
      expect(right.isCorrect, isTrue);
      expect(right.feedbackText, contains('全连对啦'));

      // Swapped 日/月 fails and returns similar_char_confusion diagnosis.
      final swapped = evaluator.evaluate(qMatch, const <String, String>{
        'L1': 'R2',
        'L2': 'R1',
        'L3': 'R3',
        'L4': 'R4',
      });
      expect(swapped.isCorrect, isFalse);
      expect(swapped.matchedDiagnosis?.errorTag, 'similar_char_confusion');

      // Incomplete pair map fails cleanly.
      final incomplete = evaluator.evaluate(qMatch, const <String, String>{
        'L1': 'R1',
        'L2': 'R2',
      });
      expect(incomplete.isCorrect, isFalse);
    });

    test('7. sorting_buckets validates starter pack Shanghai waste sorting', () {
      final qSort = pack.questionsById['q.g1s1.literacy.u01_kp01_001']!;
      expect(qSort.gameplayType, 'sorting_buckets');

      final right = evaluator.evaluate(qSort, const <String, String>{
        'it_banana': 'wet_waste',
        'it_bottle': 'recyclable',
        'it_box': 'recyclable',
        'it_apple': 'wet_waste',
      });
      expect(right.isCorrect, isTrue);
      expect(right.feedbackText, contains('环保小卫士'));

      final wrong = evaluator.evaluate(qSort, const <String, String>{
        'it_banana': 'recyclable',
        'it_bottle': 'recyclable',
        'it_box': 'recyclable',
        'it_apple': 'wet_waste',
      });
      expect(wrong.isCorrect, isFalse);
      expect(wrong.matchedDiagnosis?.errorTag, 'category_boundary_error');
      expect(
        wrong.matchedDiagnosis?.recommendedMaterialId,
        'mat.g1s1.literacy.u01_sorting_story',
      );
    });

    test('8. ordering_sequence enforces exact item order', () {
      final qOrder = _buildFixtureQuestion(
        id: 'q.test.order',
        gameplayType: 'ordering_sequence',
        interaction: const QuestionInteraction(
          sequenceItems: <SequenceItem>[
            SequenceItem(itemId: 'S1', label: '2'),
            SequenceItem(itemId: 'S2', label: '5'),
            SequenceItem(itemId: 'S3', label: '7'),
            SequenceItem(itemId: 'S4', label: '9'),
          ],
        ),
        answerValue: const <String>['S1', 'S2', 'S3', 'S4'],
        diagnoses: const <ErrorDiagnosis>[
          ErrorDiagnosis(
            errorTag: 'reverse_order_error',
            triggerValue: <String>['S4', 'S3', 'S2', 'S1'],
            misconception: '从大到小排反了',
            kidFeedback: '哈哈，你排成从大到小啦，这次要从小到大哦！',
            remediationTip: '先找最小的数字放在最前面',
          ),
          ErrorDiagnosis(
            errorTag: 'sequence_order_error',
            misconception: '相邻两个数字顺序放反',
            kidFeedback: '再比一比相邻的两个数字谁更小哦！',
            remediationTip: '逐对比较大小',
          ),
        ],
      );

      expect(
        evaluator.evaluate(qOrder, const <String>['S1', 'S2', 'S3', 'S4']).isCorrect,
        isTrue,
      );

      final reversed = evaluator.evaluate(
        qOrder,
        const <String>['S4', 'S3', 'S2', 'S1'],
      );
      expect(reversed.isCorrect, isFalse);
      expect(reversed.matchedDiagnosis?.errorTag, 'reverse_order_error');

      final partialSwap = evaluator.evaluate(
        qOrder,
        const <String>['S1', 'S3', 'S2', 'S4'],
      );
      expect(partialSwap.isCorrect, isFalse);
      expect(partialSwap.matchedDiagnosis?.errorTag, 'sequence_order_error');
    });

    test('9. step_by_step_guided evaluates both full array and individual steps with starter pack duck problem',
        () {
      final qStep = pack.questionsById['q.g1s1.math.u01_kp02_002']!;
      expect(qStep.gameplayType, 'step_by_step_guided');

      // Single-step evaluation: Step 0 wrong ("MINUS") -> triggers word_problem_relation_error + stepHint
      final step0Wrong = evaluator.evaluateGuidedStep(
        qStep,
        stepIndex: 0,
        selectedOptionId: 'MINUS',
      );
      expect(step0Wrong.isCorrect, isFalse);
      expect(step0Wrong.isLastStep, isFalse);
      expect(step0Wrong.stepId, 'step1');
      expect(step0Wrong.stepHint, contains('又游来了小鸭'));
      expect(
        step0Wrong.matchedDiagnosis?.errorTag,
        'word_problem_relation_error',
      );
      expect(step0Wrong.feedbackText, contains('又游来'));

      // Step 0 right ("PLUS")
      final step0Right = evaluator.evaluateGuidedStep(
        qStep,
        stepIndex: 0,
        selectedOptionId: 'PLUS',
      );
      expect(step0Right.isCorrect, isTrue);
      expect(step0Right.isLastStep, isFalse);

      // Step 1 wrong ("N7") -> triggers counting_off_by_one
      final step1Wrong = evaluator.evaluateGuidedStep(
        qStep,
        stepIndex: 1,
        selectedOptionId: 'N7',
      );
      expect(step1Wrong.isCorrect, isFalse);
      expect(step1Wrong.isLastStep, isTrue);
      expect(step1Wrong.matchedDiagnosis?.errorTag, 'counting_off_by_one');

      // Step 1 right ("N8")
      final step1Right = evaluator.evaluateGuidedStep(
        qStep,
        stepIndex: 1,
        selectedOptionId: 'N8',
      );
      expect(step1Right.isCorrect, isTrue);
      expect(step1Right.isLastStep, isTrue);

      // Full ordered array evaluation also matches per-step trigger diagnoses.
      expect(
        evaluator.evaluate(qStep, const <String>['PLUS', 'N8']).isCorrect,
        isTrue,
      );
      final fullWrong1 = evaluator.evaluate(qStep, const <String>['MINUS', 'N8']);
      expect(fullWrong1.isCorrect, isFalse);
      expect(
        fullWrong1.matchedDiagnosis?.errorTag,
        'word_problem_relation_error',
      );
      final fullWrong2 = evaluator.evaluate(qStep, const <String>['PLUS', 'N7']);
      expect(fullWrong2.isCorrect, isFalse);
      expect(fullWrong2.matchedDiagnosis?.errorTag, 'counting_off_by_one');
    });

    test('10. spot_and_tap validates unordered hotspot sets and percentage coordinate hit testing',
        () {
      final qSpot = _buildFixtureQuestion(
        id: 'q.test.spot',
        gameplayType: 'spot_and_tap',
        interaction: const QuestionInteraction(
          hotspots: <TapHotspot>[
            TapHotspot(
              hotspotId: 'hs_sun',
              label: '太阳',
              xPct: 20,
              yPct: 25,
              radiusPct: 12,
            ),
            TapHotspot(
              hotspotId: 'hs_moon',
              label: '月亮',
              xPct: 75,
              yPct: 30,
              radiusPct: 10,
            ),
            TapHotspot(
              hotspotId: 'hs_star',
              label: '星星',
              xPct: 50,
              yPct: 70,
              radiusPct: 10,
            ),
          ],
        ),
        answerValue: const <String>['hs_sun', 'hs_star'],
        diagnoses: const <ErrorDiagnosis>[
          ErrorDiagnosis(
            errorTag: 'wrong_hotspot_moon',
            triggerValue: 'hs_moon',
            misconception: '错点了月亮',
            kidFeedback: '月亮在晚上才出来，再找找闪闪发亮的伙伴吧！',
            remediationTip: '仔细观察天空里的图案',
          ),
        ],
      );

      // Coordinate hit-test inside radius succeeds; outside returns null.
      expect(
        evaluator.hitTestHotspot(qSpot, tapXPct: 25, tapYPct: 25)?.hotspotId,
        'hs_sun',
      );
      expect(
        evaluator.hitTestHotspot(qSpot, tapXPct: 95, tapYPct: 95),
        isNull,
      );

      // Unordered set comparison passes.
      expect(
        evaluator.evaluate(qSpot, const <String>['hs_star', 'hs_sun']).isCorrect,
        isTrue,
      );

      // Selecting distractor hs_moon matches diagnosis.
      final wrongSpot =
          evaluator.evaluate(qSpot, const <String>['hs_sun', 'hs_moon']);
      expect(wrongSpot.isCorrect, isFalse);
      expect(wrongSpot.matchedDiagnosis?.errorTag, 'wrong_hotspot_moon');
    });

    test('11. speak_repeat evaluates offline self-assessment confirmation deterministically',
        () {
      final qSpeak = pack.questionsById['q.g1s1.english.u01_kp01_002']!;
      expect(qSpeak.gameplayType, 'speak_repeat');

      // Confirmed via bool, non-empty string, or map.
      expect(evaluator.evaluate(qSpeak, true).isCorrect, isTrue);
      expect(evaluator.evaluate(qSpeak, 'Hello! I am Mimi.').isCorrect, isTrue);
      expect(evaluator.evaluate(qSpeak, 'confirmed').isCorrect, isTrue);
      expect(
        evaluator.evaluate(qSpeak, const <String, Object>{'confirmed': true})
            .isCorrect,
        isTrue,
      );

      // Unconfirmed / empty gives gentle encouraging retry feedback.
      final notYet = evaluator.evaluate(qSpeak, false);
      expect(notYet.isCorrect, isFalse);
      expect(notYet.matchedDiagnosis?.errorTag, 'sound_meaning_mismatch');
      expect(notYet.feedbackText, contains('大胆开口'));

      expect(evaluator.evaluate(qSpeak, '').isCorrect, isFalse);
      expect(evaluator.evaluate(qSpeak, '   ').isCorrect, isFalse);
      expect(evaluator.evaluate(qSpeak, null).isCorrect, isFalse);
    });
  });
}
