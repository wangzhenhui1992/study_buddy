import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:study_buddy/content_engine/content_engine.dart';
import 'package:study_buddy/domain/dungeon/dungeon.dart';
import 'package:study_buddy/domain/models/models.dart';
import 'package:study_buddy/domain/pack_models/pack_models.dart';
import 'package:study_buddy/domain/srs/srs.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const evaluator = QuestionEvaluator();
  const fsm = PlaySessionFsm();
  const unlockEvaluator = DungeonUnlockEvaluator();
  const capabilityChecker = DungeonCapabilityChecker();

  late LoadedContentPack pack;

  setUpAll(() async {
    final repo = PackRepository(assetSource: FlutterPackAssetSource());
    pack = await repo.loadBuiltinPack();
  });

  group('QuestionEvaluator (starter pack + unknown future guard)', () {
    test('evaluates fill_blank_tiles and matches error_diagnosis triggers', () {
      final q = pack.questionsById['q.g1s1.math.u01_kp01_001']!;
      expect(q.gameplayType, 'fill_blank_tiles');

      final wrong1 = evaluator.evaluate(q, const <String>['T3']);
      expect(wrong1.isCorrect, isFalse);
      expect(wrong1.matchedDiagnosis?.errorTag, 'counting_off_by_one');
      expect(wrong1.feedbackText, contains('6 加 3 只到 9'));

      final wrong2 = evaluator.evaluate(q, const <String>['T5']);
      expect(wrong2.isCorrect, isFalse);
      expect(wrong2.matchedDiagnosis?.errorTag, 'make_ten_split_error');

      final correct = evaluator.evaluate(q, const <String>['T4']);
      expect(correct.isCorrect, isTrue);
      expect(correct.feedbackText, q.answer.explanationForKid);
    });

    test('evaluates single_choice_visual & true_false_visual', () {
      final qChoice = pack.questionsById['q.g1s1.math.u01_kp02_001']!;
      final wrongChoice = evaluator.evaluate(qChoice, 'A');
      expect(wrongChoice.isCorrect, isFalse);
      expect(wrongChoice.matchedDiagnosis?.errorTag, 'counting_off_by_one');
      expect(evaluator.evaluate(qChoice, 'B').isCorrect, isTrue);

      final qTf = pack.questionsById['q.g1s1.math.u01_kp02_003']!;
      final wrongTf = evaluator.evaluate(qTf, 'T');
      expect(wrongTf.isCorrect, isFalse);
      expect(wrongTf.matchedDiagnosis?.errorTag, 'counting_off_by_one');
      expect(evaluator.evaluate(qTf, 'F').isCorrect, isTrue);
    });

    test('evaluates audio_listen_pick (English) and matches trigger_value "B"',
        () {
      final qAudio = pack.questionsById['q.g1s1.english.u01_kp01_001']!;
      expect(qAudio.gameplayType, 'audio_listen_pick');

      final wrong = evaluator.evaluate(qAudio, 'B');
      expect(wrong.isCorrect, isFalse);
      expect(wrong.matchedDiagnosis?.errorTag, 'sound_meaning_mismatch');
      expect(wrong.feedbackText, contains('Good night'));

      final correct = evaluator.evaluate(qAudio, 'A');
      expect(correct.isCorrect, isTrue);
      expect(correct.feedbackText, contains('Good morning'));
    });

    test('evaluates matching_pairs, sorting_buckets, step_by_step_guided, and speak_repeat from starter pack',
        () {
      final qMatch = pack.questionsById['q.g1s1.chinese.u01_kp01_001']!;
      expect(
        evaluator.evaluate(qMatch, const <String, String>{
          'L1': 'R1',
          'L2': 'R2',
          'L3': 'R3',
          'L4': 'R4',
        }).isCorrect,
        isTrue,
      );

      final qSort = pack.questionsById['q.g1s1.literacy.u01_kp01_001']!;
      expect(
        evaluator.evaluate(qSort, const <String, String>{
          'it_banana': 'wet_waste',
          'it_bottle': 'recyclable',
          'it_box': 'recyclable',
          'it_apple': 'wet_waste',
        }).isCorrect,
        isTrue,
      );

      final qStep = pack.questionsById['q.g1s1.math.u01_kp02_002']!;
      expect(
        evaluator.evaluate(qStep, const <String>['PLUS', 'N8']).isCorrect,
        isTrue,
      );

      final qSpeak = pack.questionsById['q.g1s1.english.u01_kp01_002']!;
      expect(evaluator.evaluate(qSpeak, true).isCorrect, isTrue);
    });

    test('throws UnsupportedError only for unregistered future gameplay types',
        () {
      const voice = VoiceScript(
        text: '测试',
        locale: 'zh-CN',
        speed: 'slow',
        audioStatus: 'tts_only',
      );
      const futureQuestion = QuestionItem(
        questionId: 'q.future.vr',
        kpIds: <String>['sh54.g1.s1.math.u01.kp01'],
        grade: 1,
        semester: 's1',
        subject: 'math',
        scenarios: <String>['consolidation'],
        gameplayType: 'future_vr_hologram',
        difficulty: 1,
        cognitiveLevel: 'apply',
        estimatedSeconds: 30,
        prompt: QuestionPrompt(text: '未来题', voiceScript: voice),
        interaction: QuestionInteraction(),
        answer: QuestionAnswer(
          value: 'A',
          explanationForKid: '好',
          explanationVoice: voice,
        ),
        hintLadder: <HintStep>[],
        errorDiagnosis: <ErrorDiagnosis>[],
        rewards: QuestionRewards(baseXp: 15, masteryWeight: 1.0),
        tags: <String>['测试'],
      );
      expect(
        () => evaluator.evaluate(futureQuestion, 'A'),
        throwsUnsupportedError,
      );
    });
  });

  group('PlaySessionFsm (forest bridge, hints, director, Boss, mistake SRS)',
      () {
    test(
        'first clear 3/3 (with L1 hint on Q1) awards 3 stars, applies 0.95 L1 mastery coeff, drops, boost, and kp_mastery',
        () {
      final bridge = pack.dungeonsById['dng.g1s1.math.u01_forest_bridge']!;
      final questions = pack.questionsForDungeon(bridge.dungeonId);

      var state = fsm.start(
        dungeon: bridge,
        questions: questions,
        previousClearCount: 0,
        activeCompanionHasMaterialBoost: true,
        startedAtMs: 10000,
      );
      expect(state.totalQuestions, 3);
      expect(state.planksBuiltCount, 0);
      expect(state.isBossBattle, isFalse);

      // Request L1 hint on Q1: MUST NOT penalize 3-star rating.
      state = fsm.requestHint(state);
      expect(state.revealedHintLevel, 1);
      expect(state.activeHint?.revealsFinalAnswer, isFalse);
      expect(state.companionExpression, CompanionExpression.thinking);

      // Answer Q1 correctly.
      state = fsm.submitAnswer(state, const <String>['T4']);
      expect(state.phase, PlaySessionPhase.feedbackCorrect);
      expect(state.planksBuiltCount, 1);
      state = fsm.advanceAfterCorrect(
        state,
        profileId: 'p1',
        existingMasteryByKpId: const <String, KpMasteryRecord>{},
        nowMs: 25000,
      );

      // Answer Q2 correctly without hints.
      state = fsm.submitAnswer(state, 'B');
      expect(state.planksBuiltCount, 2);
      state = fsm.advanceAfterCorrect(
        state,
        profileId: 'p1',
        existingMasteryByKpId: const <String, KpMasteryRecord>{},
        nowMs: 40000,
      );

      // Answer Q3 correctly and settle with deterministic Random(42).
      state = fsm.submitAnswer(state, 'F');
      expect(state.planksBuiltCount, 3);
      state = fsm.advanceAfterCorrect(
        state,
        profileId: 'p1',
        existingMasteryByKpId: const <String, KpMasteryRecord>{},
        nowMs: 70000,
        random: Random(42),
      );

      expect(state.isCompleted, isTrue);
      final settlement = state.settlement!;
      expect(settlement.isFirstClear, isTrue);
      expect(settlement.starsEarned, 3);
      expect(settlement.firstAttemptCorrectCount, 3);
      expect(settlement.hintsUsedTotal, 1);
      expect(settlement.xpEarned, 60);
      expect(settlement.stardustEarned, 20);
      expect(settlement.companionBondEarned, 10);
      expect(settlement.durationSec, 60);
      expect(settlement.recordedMistakes, isEmpty);
      expect(settlement.mistakeSrsUpdates, isEmpty);

      // Guaranteed + 3-star bonus drops.
      expect(settlement.itemDrops['rew.pet_snack.honey_pinecone'], 1);
      expect(settlement.itemDrops['rew.badge.first_clear'], 1);
      expect(settlement.itemDrops['rew.outfit.star_explorer_hat'], 1);

      // Material drops within bounds (+1 boost on first material rew.mat.acorn_wood).
      expect(
        settlement.itemDrops['rew.mat.acorn_wood'],
        inInclusiveRange(3, 4),
      );
      expect(
        settlement.itemDrops['rew.mat.star_ore'],
        inInclusiveRange(1, 2),
      );

      // kp_mastery updates:
      // kp01 used L1 hint -> +15.0 * 1.0 * 0.95 = 14.25
      // kp02 no hints -> +15.0*1.0 + 15.0*1.1 = 31.5
      final kp01 = settlement.updatedKpMastery['sh54.g1.s1.math.u01.kp01']!;
      final kp02 = settlement.updatedKpMastery['sh54.g1.s1.math.u01.kp02']!;
      expect(kp01.masteryScore, closeTo(14.25, 0.001));
      expect(kp01.attempts, 1);
      expect(kp01.correctCount, 1);
      expect(kp02.masteryScore, closeTo(31.5, 0.001));
      expect(kp02.attempts, 2);
      expect(kp02.correctCount, 2);
    });

    test(
        'L2 hint applies 0.70 mastery coefficient while consecutive 2 wrongs trigger AdaptiveDirector L1 invite',
        () {
      final bridge = pack.dungeonsById['dng.g1s1.math.u01_forest_bridge']!;
      final questions = pack.questionsForDungeon(bridge.dungeonId);

      var state = fsm.start(
        dungeon: bridge,
        questions: questions,
        previousClearCount: 0,
        startedAtMs: 1000,
      );

      // 1st wrong on Q1 -> director silent
      state = fsm.submitAnswer(state, const <String>['T3']);
      expect(state.consecutiveWrongOnCurrentQuestion, 1);
      expect(state.directorSuggestion.hasSuggestion, isFalse);

      // 2nd wrong on Q1 -> director invites free L1 hint + recommends preview material
      state = fsm.submitAnswer(state, const <String>['T5']);
      expect(state.consecutiveWrongOnCurrentQuestion, 2);
      expect(
        state.directorSuggestion.action,
        AdaptiveDirectorAction.inviteL1Hint,
      );
      expect(
        state.directorSuggestion.recommendedMaterialId,
        'mat.g1s1.math.u01_add10_preview',
      );

      // Unlocking L1 clears director bubble; unlocking L2 escalates hint level to 2
      state = fsm.requestHint(state);
      expect(state.revealedHintLevel, 1);
      expect(state.directorSuggestion.hasSuggestion, isFalse);
      state = fsm.requestHint(state);
      expect(state.revealedHintLevel, 2);
      expect(state.revealedHints, hasLength(2));

      // Solve Q1, Q2, Q3
      state = fsm.submitAnswer(state, const <String>['T4']);
      state = fsm.advanceAfterCorrect(
        state,
        profileId: 'p1',
        existingMasteryByKpId: const <String, KpMasteryRecord>{},
        nowMs: 2000,
      );
      state = fsm.submitAnswer(state, 'B');
      state = fsm.advanceAfterCorrect(
        state,
        profileId: 'p1',
        existingMasteryByKpId: const <String, KpMasteryRecord>{},
        nowMs: 3000,
      );
      state = fsm.submitAnswer(state, 'F');
      state = fsm.advanceAfterCorrect(
        state,
        profileId: 'p1',
        existingMasteryByKpId: const <String, KpMasteryRecord>{},
        nowMs: 4000,
        random: Random(11),
      );

      // Q1 retried + solved with L2 hint: 6.0 * 1.0 * 0.70 = 4.2
      final settlement = state.settlement!;
      expect(
        settlement.updatedKpMastery['sh54.g1.s1.math.u01.kp01']!.masteryScore,
        closeTo(4.2, 0.001),
      );
      // Recorded SRS mistake has stage=0, +1 day, and both merged error tags!
      expect(settlement.mistakeSrsUpdates, hasLength(1));
      final srsNew = settlement.mistakeSrsUpdates.first;
      expect(srsNew.questionId, 'q.g1s1.math.u01_kp01_001');
      expect(srsNew.srsStage, 0);
      expect(srsNew.nextReviewAt, 4000 + SrsScheduler.kMsPerDay);
      expect(
        srsNew.errorTags,
        containsAll(<String>['counting_off_by_one', 'make_ten_split_error']),
      );
    });

    test(
        'gentle retry lets child complete with >=1 star, records mistake, and awards repeat_clear_xp on replay',
        () {
      final bridge = pack.dungeonsById['dng.g1s1.math.u01_forest_bridge']!;
      final questions = pack.questionsForDungeon(bridge.dungeonId);

      var state = fsm.start(
        dungeon: bridge,
        questions: questions,
        previousClearCount: 1, // Replay!
        startedAtMs: 5000,
      );

      // Q1 right
      state = fsm.submitAnswer(state, const <String>['T4']);
      state = fsm.advanceAfterCorrect(
        state,
        profileId: 'p1',
        existingMasteryByKpId: const <String, KpMasteryRecord>{},
        nowMs: 10000,
      );

      // Q2 wrong first ("A"), then retry ("B")
      state = fsm.submitAnswer(state, 'A');
      expect(state.phase, PlaySessionPhase.feedbackRetry);
      expect(state.companionExpression, CompanionExpression.encourage);
      expect(state.lastEvaluation?.isCorrect, isFalse);
      expect(state.planksBuiltCount, 1);

      state = fsm.submitAnswer(state, 'B');
      expect(state.phase, PlaySessionPhase.feedbackCorrect);
      expect(state.planksBuiltCount, 2);
      state = fsm.advanceAfterCorrect(
        state,
        profileId: 'p1',
        existingMasteryByKpId: const <String, KpMasteryRecord>{},
        nowMs: 20000,
      );

      // Q3 right
      state = fsm.submitAnswer(state, 'F');
      state = fsm.advanceAfterCorrect(
        state,
        profileId: 'p1',
        existingMasteryByKpId: const <String, KpMasteryRecord>{},
        nowMs: 30000,
        random: Random(7),
      );

      final settlement = state.settlement!;
      expect(settlement.isFirstClear, isFalse);
      expect(settlement.xpEarned, 25); // repeat_clear_xp
      expect(settlement.firstAttemptCorrectCount, 2);
      expect(settlement.starsEarned, 1); // 2/3 = 0.666 < 0.75 -> guaranteed 1 star
      expect(
        settlement.itemDrops.containsKey('rew.outfit.star_explorer_hat'),
        isFalse,
      );
      expect(settlement.recordedMistakes, hasLength(1));
      expect(
        settlement.recordedMistakes.first.questionId,
        'q.g1s1.math.u01_kp02_001',
      );
      expect(
        settlement.recordedMistakes.first.errorTags,
        contains('counting_off_by_one'),
      );

      // Q2 corrected (+6 * 1.0) + Q3 first-try (+15 * 1.1) = 22.5
      final kp02 = settlement.updatedKpMastery['sh54.g1.s1.math.u01.kp02']!;
      expect(kp02.masteryScore, closeTo(22.5, 0.001));
    });

    test(
        'Pinecone King Boss battle coordinates BossBattleFsm, leaf_shield, step_by_step_guided, and victoryStoryId',
        () {
      final boss = pack.dungeonsById['dng.g1s1.math.u01_pinecone_boss']!;
      final questions = pack.questionsForDungeon(boss.dungeonId);
      expect(questions, hasLength(3));
      expect(questions[2].gameplayType, 'step_by_step_guided');

      var state = fsm.start(
        dungeon: boss,
        questions: questions,
        previousClearCount: 0,
        hasLeafShieldSkill: true,
        startedAtMs: 1000,
      );
      expect(state.isBossBattle, isTrue);
      expect(state.bossState!.remainingShieldPoints, 3);
      expect(state.bossState!.leafShieldCharges, 1);

      // Q1 right -> breaks shield 1
      state = fsm.submitAnswer(state, const <String>['T4']);
      expect(state.bossState!.remainingShieldPoints, 2);
      expect(state.bossState!.starlightBeamCount, 1);
      state = fsm.advanceAfterCorrect(
        state,
        profileId: 'p1',
        existingMasteryByKpId: const <String, KpMasteryRecord>{},
        nowMs: 2000,
      );

      // Q2 right -> breaks shield 2
      state = fsm.submitAnswer(state, 'F');
      expect(state.bossState!.remainingShieldPoints, 1);
      expect(state.bossState!.starlightBeamCount, 2);
      state = fsm.advanceAfterCorrect(
        state,
        profileId: 'p1',
        existingMasteryByKpId: const <String, KpMasteryRecord>{},
        nowMs: 3000,
      );

      // Q3 (step_by_step_guided): Step 0 wrong "MINUS" -> leaf_shield absorbs with 0 heart loss!
      state = fsm.submitGuidedStep(
        state,
        stepIndex: 0,
        selectedOptionId: 'MINUS',
      );
      expect(state.phase, PlaySessionPhase.feedbackRetry);
      expect(state.bossState!.leafShieldCharges, 0);
      expect(state.bossState!.remainingHearts, 3);
      expect(
        state.lastGuidedStepEvaluation?.matchedDiagnosis?.errorTag,
        'word_problem_relation_error',
      );

      // Step 0 fixed "PLUS" -> locks step 0, stays presenting for step 1
      state = fsm.submitGuidedStep(
        state,
        stepIndex: 0,
        selectedOptionId: 'PLUS',
      );
      expect(state.phase, PlaySessionPhase.presenting);
      expect(state.currentGuidedStepAnswers, <String>['PLUS']);

      // Step 1 right "N8" -> solves Q3 & defeats Boss!
      state = fsm.submitGuidedStep(
        state,
        stepIndex: 1,
        selectedOptionId: 'N8',
      );
      expect(state.phase, PlaySessionPhase.feedbackCorrect);
      expect(state.bossState!.isDefeated, isTrue);
      expect(state.bossState!.remainingShieldPoints, 0);
      expect(state.bossState!.starlightBeamCount, 3);
      expect(state.bossState!.bossExpression, BossExpression.applauding);

      state = fsm.advanceAfterCorrect(
        state,
        profileId: 'p1',
        existingMasteryByKpId: const <String, KpMasteryRecord>{},
        nowMs: 5000,
        random: Random(3),
      );
      expect(state.isCompleted, isTrue);
      expect(state.settlement!.victoryStoryId, 'sty.g1s1.pinecone_boss_victory');
      expect(state.settlement!.firstAttemptCorrectCount, 2); // Q3 missed step 0 once
      expect(state.settlement!.mistakeSrsUpdates, hasLength(1));
      expect(
        state.settlement!.mistakeSrsUpdates.first.errorTags,
        contains('word_problem_relation_error'),
      );
    });

    test(
        'mistake dungeon first-try clear significantly boosts kp_mastery and promotes SRS stages (+3d)',
        () {
      const dayMs = SrsScheduler.kMsPerDay;
      const nowMs = 100 * dayMs;
      final mistDungeon = pack.dungeonsById['dng.g1s1.math.u01_mistake_mist']!;
      final q1 = pack.questionsById['q.g1s1.math.u01_kp01_001']!;
      final q2 = pack.questionsById['q.g1s1.math.u01_kp02_001']!;

      final existingMistakes = <String, MistakeRecord>{
        q1.questionId: const MistakeRecord(
          id: 10,
          profileId: 'p1',
          questionId: 'q.g1s1.math.u01_kp01_001',
          kpId: 'sh54.g1.s1.math.u01.kp01',
          wrongAnswerJson: '["T3"]',
          errorTags: <String>['counting_off_by_one'],
          srsStage: 0,
          nextReviewAt: nowMs - 1000,
          createdAt: nowMs - dayMs,
        ),
        q2.questionId: const MistakeRecord(
          id: 11,
          profileId: 'p1',
          questionId: 'q.g1s1.math.u01_kp02_001',
          kpId: 'sh54.g1.s1.math.u01.kp02',
          wrongAnswerJson: '"A"',
          errorTags: <String>['counting_off_by_one'],
          srsStage: 4,
          nextReviewAt: nowMs - 1000,
          createdAt: nowMs - 60 * dayMs,
        ),
      };

      var state = fsm.start(
        dungeon: mistDungeon,
        questions: <QuestionItem>[q1, q2],
        previousClearCount: 0,
        activeMistakesByQuestionId: existingMistakes,
        startedAtMs: nowMs - 5000,
      );
      expect(state.isMistakeReviewSession, isTrue);

      // First-try clear Q1 & Q2
      state = fsm.submitAnswer(state, const <String>['T4']);
      state = fsm.advanceAfterCorrect(
        state,
        profileId: 'p1',
        existingMasteryByKpId: const <String, KpMasteryRecord>{},
        nowMs: nowMs - 2000,
      );
      state = fsm.submitAnswer(state, 'B');
      state = fsm.advanceAfterCorrect(
        state,
        profileId: 'p1',
        existingMasteryByKpId: const <String, KpMasteryRecord>{},
        nowMs: nowMs,
        random: Random(5),
      );

      final settlement = state.settlement!;
      expect(settlement.starsEarned, 3);
      // Significant mastery boost (+20.0 > normal +15.0 and >> retry +6.0)
      expect(
        settlement.updatedKpMastery['sh54.g1.s1.math.u01.kp01']!.masteryScore,
        closeTo(20.0, 0.001),
      );
      expect(
        settlement.updatedKpMastery['sh54.g1.s1.math.u01.kp02']!.masteryScore,
        closeTo(20.0, 0.001),
      );

      // SRS updates: Q1 promoted 0 -> 1 (+3 days), Q2 promoted 4 -> 5 (resolved!)
      expect(settlement.mistakeSrsUpdates, hasLength(2));
      final upd1 = settlement.mistakeSrsUpdates
          .firstWhere((m) => m.questionId == q1.questionId);
      final upd2 = settlement.mistakeSrsUpdates
          .firstWhere((m) => m.questionId == q2.questionId);

      expect(upd1.id, 10);
      expect(upd1.srsStage, 1);
      expect(upd1.nextReviewAt, nowMs + 3 * dayMs);
      expect(upd1.resolvedAt, isNull);

      expect(upd2.id, 11);
      expect(upd2.srsStage, 5);
      expect(upd2.resolvedAt, nowMs);
    });
  });

  group('DungeonUnlockEvaluator & DungeonCapabilityChecker', () {
    test('evaluates unlock rules dynamically from pack data', () {
      final bridge = pack.dungeonsById['dng.g1s1.math.u01_forest_bridge']!;
      final boss = pack.dungeonsById['dng.g1s1.math.u01_pinecone_boss']!;

      final bridgeStatus = unlockEvaluator.evaluate(
        dungeon: bridge,
        progressByDungeonId: const <String, DungeonProgressRecord>{},
        playerLevel: 1,
      );
      expect(bridgeStatus.isUnlocked, isTrue);

      final bossLocked = unlockEvaluator.evaluate(
        dungeon: boss,
        progressByDungeonId: const <String, DungeonProgressRecord>{},
        playerLevel: 1,
      );
      expect(bossLocked.isUnlocked, isFalse);
      expect(
        bossLocked.missingRequiredDungeonIds,
        <String>['dng.g1s1.math.u01_forest_bridge'],
      );

      final bossUnlocked = unlockEvaluator.evaluate(
        dungeon: boss,
        progressByDungeonId: <String, DungeonProgressRecord>{
          'dng.g1s1.math.u01_forest_bridge': const DungeonProgressRecord(
            profileId: 'p1',
            dungeonId: 'dng.g1s1.math.u01_forest_bridge',
            bestStars: 1,
            clearCount: 1,
            unlocked: true,
          ),
        },
        playerLevel: 1,
      );
      expect(bossUnlocked.isUnlocked, isTrue);
    });

    test('all 4 starter pack dungeons are playable in M2 without hardcoding',
        () {
      final bridge = pack.dungeonsById['dng.g1s1.math.u01_forest_bridge']!;
      final boss = pack.dungeonsById['dng.g1s1.math.u01_pinecone_boss']!;
      final mist = pack.dungeonsById['dng.g1s1.math.u01_mistake_mist']!;
      final green = pack.dungeonsById['dng.g1s1.literacy.u01_green_island']!;

      expect(
        capabilityChecker
            .checkSupport(bridge, pack.questionsForDungeon(bridge.dungeonId))
            .isPlayable,
        isTrue,
      );
      expect(
        capabilityChecker
            .checkSupport(boss, pack.questionsForDungeon(boss.dungeonId))
            .isPlayable,
        isTrue,
      );
      expect(
        capabilityChecker.checkSupport(mist, const <QuestionItem>[]).isPlayable,
        isTrue,
      );
      expect(
        capabilityChecker
            .checkSupport(green, pack.questionsForDungeon(green.dungeonId))
            .isPlayable,
        isTrue,
      );
    });
  });
}
