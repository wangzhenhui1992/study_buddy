import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:study_buddy/content_engine/content_engine.dart';
import 'package:study_buddy/domain/dungeon/dungeon.dart';
import 'package:study_buddy/domain/models/models.dart';
import 'package:study_buddy/domain/pack_models/pack_models.dart';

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

  group('QuestionEvaluator (4 M1 gameplay types)', () {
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

    test('throws UnsupportedError for M2 gameplay types', () {
      final qMatch = pack.questionsById['q.g1s1.chinese.u01_kp01_001']!;
      expect(
        () => evaluator.evaluate(qMatch, const <String, String>{}),
        throwsUnsupportedError,
      );
    });
  });

  group('PlaySessionFsm (forest bridge clear, retry, repeat, mastery)', () {
    test(
        'first clear 3/3 (even with L1 hint) awards 3 stars, first_clear_xp, drops, boost, and kp_mastery',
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

      // Request L1 hint on Q1: must NOT penalize 3-star rating.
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

      // Answer Q2 correctly.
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

      // kp_mastery updates: kp01 (+15.0 * 1.0 = 15.0), kp02 (+15.0*1.0 + 15.0*1.1 = 31.5).
      final kp01 = settlement.updatedKpMastery['sh54.g1.s1.math.u01.kp01']!;
      final kp02 = settlement.updatedKpMastery['sh54.g1.s1.math.u01.kp02']!;
      expect(kp01.masteryScore, closeTo(15.0, 0.001));
      expect(kp01.attempts, 1);
      expect(kp01.correctCount, 1);
      expect(kp02.masteryScore, closeTo(31.5, 0.001));
      expect(kp02.attempts, 2);
      expect(kp02.correctCount, 2);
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

    test('detects playable bridge_builder vs M2 upcoming nodes without hardcoding',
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

      final bossCap = capabilityChecker.checkSupport(
        boss,
        pack.questionsForDungeon(boss.dungeonId),
      );
      expect(bossCap.isPlayable, isFalse);
      expect(bossCap.reason, DungeonUnsupportedReason.unsupportedGameMode);
      expect(bossCap.previewMessage, isNotEmpty);

      final mistCap = capabilityChecker.checkSupport(mist, const <QuestionItem>[]);
      expect(mistCap.isPlayable, isFalse);
      expect(mistCap.reason, DungeonUnsupportedReason.dynamicChallengeSource);

      final greenCap = capabilityChecker.checkSupport(
        green,
        pack.questionsForDungeon(green.dungeonId),
      );
      expect(greenCap.isPlayable, isFalse);
      expect(greenCap.reason, DungeonUnsupportedReason.unsupportedGameMode);
    });
  });
}
