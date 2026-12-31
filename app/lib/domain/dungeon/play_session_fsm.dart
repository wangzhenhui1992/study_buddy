import 'dart:convert';
import 'dart:math';

import '../equipment/equipment_bonus_calculator.dart';
import '../models/domain_entities.dart';
import '../pack_models/pack_models.dart';
import '../srs/srs_scheduler.dart';
import 'adaptive_director.dart';
import 'boss_battle_fsm.dart';
import 'question_evaluator.dart';

enum PlaySessionPhase {
  presenting,
  feedbackCorrect,
  feedbackRetry,
  completed,
}

/// Immutable per-question attempt trace inside a play session.
class QuestionAttemptRecord {
  const QuestionAttemptRecord({
    required this.questionId,
    required this.kpIds,
    required this.masteryWeight,
    this.attemptCount = 0,
    this.firstAttemptCorrect = false,
    this.solved = false,
    this.wrongAnswers = const <Object?>[],
    this.matchedErrorTags = const <String>[],
    this.hintsUsedCount = 0,
    this.maxHintLevelUsed = 0,
    this.freeL1HintProtected = false,
  });

  final String questionId;
  final List<String> kpIds;
  final double masteryWeight;
  final int attemptCount;
  final bool firstAttemptCorrect;
  final bool solved;
  final List<Object?> wrongAnswers;
  final List<String> matchedErrorTags;
  final int hintsUsedCount;
  final int maxHintLevelUsed;

  /// True when the first L1 hint on this question was protected by an equipped
  /// `free_l1_hint` item or companion skill (preserving 1.0 mastery retention).
  final bool freeL1HintProtected;

  QuestionAttemptRecord copyWith({
    int? attemptCount,
    bool? firstAttemptCorrect,
    bool? solved,
    List<Object?>? wrongAnswers,
    List<String>? matchedErrorTags,
    int? hintsUsedCount,
    int? maxHintLevelUsed,
    bool? freeL1HintProtected,
  }) {
    return QuestionAttemptRecord(
      questionId: questionId,
      kpIds: kpIds,
      masteryWeight: masteryWeight,
      attemptCount: attemptCount ?? this.attemptCount,
      firstAttemptCorrect: firstAttemptCorrect ?? this.firstAttemptCorrect,
      solved: solved ?? this.solved,
      wrongAnswers: wrongAnswers == null
          ? this.wrongAnswers
          : List<Object?>.unmodifiable(wrongAnswers),
      matchedErrorTags: matchedErrorTags == null
          ? this.matchedErrorTags
          : List<String>.unmodifiable(matchedErrorTags),
      hintsUsedCount: hintsUsedCount ?? this.hintsUsedCount,
      maxHintLevelUsed: maxHintLevelUsed ?? this.maxHintLevelUsed,
      freeL1HintProtected: freeL1HintProtected ?? this.freeL1HintProtected,
    );
  }
}

/// Captures an initial wrong attempt for `mistake_records` persistence.
class MistakeDraft {
  const MistakeDraft({
    required this.questionId,
    required this.kpId,
    required this.wrongAnswerJson,
    required this.errorTags,
  });

  final String questionId;
  final String kpId;
  final String wrongAnswerJson;
  final List<String> errorTags;
}

/// Immutable settlement payload calculated when a dungeon session completes.
class DungeonSettlementResult {
  const DungeonSettlementResult({
    required this.dungeonId,
    required this.isFirstClear,
    required this.starsEarned,
    required this.firstAttemptCorrectCount,
    required this.totalQuestions,
    required this.firstAttemptAccuracy,
    required this.hintsUsedTotal,
    required this.xpEarned,
    required this.stardustEarned,
    required this.companionBondEarned,
    required this.itemDrops,
    required this.updatedKpMastery,
    required this.recordedMistakes,
    this.mistakeSrsUpdates = const <MistakeRecord>[],
    required this.durationSec,
    required this.victoryStoryId,
    this.appliedBonuses = EquipmentBonusSummary.zero,
  });

  final String dungeonId;
  final bool isFirstClear;
  final int starsEarned;
  final int firstAttemptCorrectCount;
  final int totalQuestions;
  final double firstAttemptAccuracy;
  final int hintsUsedTotal;
  final int xpEarned;
  final int stardustEarned;
  final int companionBondEarned;

  /// Map of `reward_id -> quantity` (guaranteed drops, 3-star bonus drops, and rolled materials).
  final Map<String, int> itemDrops;

  /// Updated [KpMasteryRecord] entries keyed by `kp_id`.
  final Map<String, KpMasteryRecord> updatedKpMastery;

  /// Initial mistake drafts recorded during the session.
  final List<MistakeDraft> recordedMistakes;

  /// Full SRS-scheduled [MistakeRecord] upserts/updates (new stage-0 mistakes,
  /// promoted review stages `+1/+3/+7/+14/+30 -> resolved`, or stage-0 resets).
  final List<MistakeRecord> mistakeSrsUpdates;
  final int durationSec;
  final String? victoryStoryId;

  /// Globally capped equipment & pet skill bonuses applied to this settlement.
  final EquipmentBonusSummary appliedBonuses;
}

/// Immutable snapshot of an active or completed dungeon play session.
class PlaySessionState {
  const PlaySessionState({
    required this.dungeon,
    required this.questions,
    required this.previousClearCount,
    required this.activeCompanionHasMaterialBoost,
    required this.startedAtMs,
    required this.currentIndex,
    required this.phase,
    required this.attemptsByQuestionId,
    this.activeMistakesByQuestionId = const <String, MistakeRecord>{},
    this.equipmentBonuses = EquipmentBonusSummary.zero,
    this.freeL1HintsRemaining = 0,
    this.lastEvaluation,
    this.lastGuidedStepEvaluation,
    this.currentGuidedStepAnswers = const <String>[],
    this.revealedHintLevel = 0,
    this.consecutiveWrongOnCurrentQuestion = 0,
    this.directorSuggestion = AdaptiveDirectorSuggestion.none,
    this.bossState,
    this.settlement,
  });

  final Dungeon dungeon;
  final List<QuestionItem> questions;
  final int previousClearCount;
  final bool activeCompanionHasMaterialBoost;
  final int startedAtMs;
  final int currentIndex;
  final PlaySessionPhase phase;
  final Map<String, QuestionAttemptRecord> attemptsByQuestionId;
  final Map<String, MistakeRecord> activeMistakesByQuestionId;
  final EquipmentBonusSummary equipmentBonuses;
  final int freeL1HintsRemaining;
  final AnswerEvaluation? lastEvaluation;
  final GuidedStepEvaluation? lastGuidedStepEvaluation;
  final List<String> currentGuidedStepAnswers;
  final int revealedHintLevel;
  final int consecutiveWrongOnCurrentQuestion;
  final AdaptiveDirectorSuggestion directorSuggestion;
  final BossBattleState? bossState;
  final DungeonSettlementResult? settlement;

  int get totalQuestions => questions.length;
  QuestionItem get currentQuestion => questions[currentIndex];
  bool get isCompleted => phase == PlaySessionPhase.completed;
  bool get isBossBattle => bossState != null;
  int get comboSparkleVisualLevel => equipmentBonuses.comboSparkleVisual;
  bool get hasFreeL1HintGuardAvailable => freeL1HintsRemaining > 0;
  bool get isCurrentQuestionFreeL1Protected =>
      attemptsByQuestionId[currentQuestion.questionId]?.freeL1HintProtected ??
      false;

  bool get isMistakeReviewSession =>
      dungeon.dungeonType == 'mistake_dungeon_template' ||
      dungeon.challengeSource.mode == 'dynamic_mistakes';

  int get planksBuiltCount =>
      attemptsByQuestionId.values.where((a) => a.solved).length;

  /// Semantic alias for non-bridge game modes (kitchen, bubbles, boss, treasure).
  int get solvedCount => planksBuiltCount;

  double get progressFraction =>
      totalQuestions == 0 ? 0.0 : planksBuiltCount / totalQuestions;

  HintStep? get activeHint {
    if (revealedHintLevel <= 0) {
      return null;
    }
    for (final hint in currentQuestion.hintLadder) {
      if (hint.level == revealedHintLevel) {
        return hint;
      }
    }
    return null;
  }

  /// All hints revealed so far for the current question (`1..revealedHintLevel`).
  List<HintStep> get revealedHints {
    if (revealedHintLevel <= 0) {
      return const <HintStep>[];
    }
    final hints = currentQuestion.hintLadder
        .where((h) => h.level <= revealedHintLevel)
        .toList()
      ..sort((a, b) => a.level.compareTo(b.level));
    return List<HintStep>.unmodifiable(hints);
  }

  /// Whether at least one higher-level hint remains in `currentQuestion.hintLadder`.
  bool get hasMoreHints =>
      currentQuestion.hintLadder.any((h) => h.level > revealedHintLevel);

  CompanionExpression get companionExpression {
    switch (phase) {
      case PlaySessionPhase.presenting:
        return revealedHintLevel > 0
            ? CompanionExpression.thinking
            : CompanionExpression.curious;
      case PlaySessionPhase.feedbackCorrect:
        return planksBuiltCount == totalQuestions
            ? CompanionExpression.celebrate
            : CompanionExpression.happy;
      case PlaySessionPhase.feedbackRetry:
        return CompanionExpression.encourage;
      case PlaySessionPhase.completed:
        return CompanionExpression.celebrate;
    }
  }
}

/// Pure-Dart dungeon play session state machine & settlement calculator
/// integrating all 11 gameplay types, [BossBattleFsm], [AdaptiveDirector],
/// hint-ladder mastery coefficients, and [SrsScheduler].
class PlaySessionFsm {
  const PlaySessionFsm({
    this.evaluator = const QuestionEvaluator(),
    this.bossBattleFsm = const BossBattleFsm(),
    this.adaptiveDirector = const AdaptiveDirector(),
    this.srsScheduler = const SrsScheduler(),
  });

  static const int kDungeonClearBondBonus = 10;

  /// Mastery gain base deltas aligned with `docs/GAME_DESIGN_AND_PRODUCTION.md`.
  static const double kNormalFirstTryMasteryDelta = 15.0;
  static const double kNormalRetryMasteryDelta = 6.0;
  static const double kMistakeClearFirstTryMasteryDelta = 20.0;
  static const double kMistakeClearRetryMasteryDelta = 8.0;
  static const double kUnsolvedMasteryDelta = -8.0;

  /// Hint-ladder mastery retention coefficients:
  /// - Independent (`0`): `1.0`
  /// - L1 free hint (`1`): `1.0` when protected by `free_l1_hint` equipment/pet
  ///   bonus, otherwise `0.95` (almost zero deduction, ZERO 3-star penalty)
  /// - L2/L3 hints (`>=2`): `0.70`
  static double hintMasteryCoefficient(
    int maxHintLevelUsed, {
    bool freeL1Protected = false,
  }) {
    if (maxHintLevelUsed <= 0) {
      return 1.0;
    }
    if (maxHintLevelUsed == 1) {
      return freeL1Protected ? 1.0 : 0.95;
    }
    return 0.70;
  }

  final QuestionEvaluator evaluator;
  final BossBattleFsm bossBattleFsm;
  final AdaptiveDirector adaptiveDirector;
  final SrsScheduler srsScheduler;

  PlaySessionState start({
    required Dungeon dungeon,
    required List<QuestionItem> questions,
    required int previousClearCount,
    bool activeCompanionHasMaterialBoost = false,
    bool hasLeafShieldSkill = false,
    EquipmentBonusSummary equipmentBonuses = EquipmentBonusSummary.zero,
    int bossMaxHearts = BossBattleFsm.kDefaultMaxHearts,
    Map<String, MistakeRecord> activeMistakesByQuestionId =
        const <String, MistakeRecord>{},
    int startedAtMs = 0,
  }) {
    if (questions.isEmpty) {
      throw ArgumentError.value(
        questions,
        'questions',
        'Dungeon session requires at least 1 question',
      );
    }

    final attempts = <String, QuestionAttemptRecord>{
      for (final q in questions)
        q.questionId: QuestionAttemptRecord(
          questionId: q.questionId,
          kpIds: q.kpIds,
          masteryWeight: q.rewards.masteryWeight,
        ),
    };

    BossBattleState? initialBoss;
    if (dungeon.bossConfig != null) {
      initialBoss = bossBattleFsm.start(
        bossConfig: dungeon.bossConfig!,
        hasLeafShieldSkill: hasLeafShieldSkill,
        equipmentBonuses: equipmentBonuses,
        maxHearts: bossMaxHearts,
      );
    } else if (dungeon.gameMode?.kind == 'boss_beam_battle') {
      initialBoss = bossBattleFsm.start(
        bossConfig: BossConfig(
          bossName: dungeon.title,
          bossVisual: const MediaRef(
            path: 'assets/images/boss_default.webp',
            altText: '趣味守关大王',
            status: 'planned',
          ),
          shieldPoints: questions.length,
          helperSkillAllowed: true,
        ),
        hasLeafShieldSkill: hasLeafShieldSkill,
        equipmentBonuses: equipmentBonuses,
        maxHearts: bossMaxHearts,
      );
    }

    final effectiveMaterialBoost =
        activeCompanionHasMaterialBoost || equipmentBonuses.materialDropBoost;
    final initialFreeL1Hints = equipmentBonuses.freeL1Hint
        .clamp(0, EquipmentBonusCalculator.kMaxFreeL1Hint);

    return PlaySessionState(
      dungeon: dungeon,
      questions: List<QuestionItem>.unmodifiable(questions),
      previousClearCount: previousClearCount < 0 ? 0 : previousClearCount,
      activeCompanionHasMaterialBoost: effectiveMaterialBoost,
      startedAtMs: startedAtMs,
      currentIndex: 0,
      phase: PlaySessionPhase.presenting,
      attemptsByQuestionId:
          Map<String, QuestionAttemptRecord>.unmodifiable(attempts),
      activeMistakesByQuestionId:
          Map<String, MistakeRecord>.unmodifiable(activeMistakesByQuestionId),
      equipmentBonuses: equipmentBonuses,
      freeL1HintsRemaining: initialFreeL1Hints,
      bossState: initialBoss,
    );
  }

  /// Evaluates a submitted answer for the current question immutably.
  /// Wrong answers gently enter `feedbackRetry` so the child can try again,
  /// updating [BossBattleFsm] and [AdaptiveDirector] automatically.
  PlaySessionState submitAnswer(PlaySessionState state, Object? submittedAnswer) {
    if (state.isCompleted || state.phase == PlaySessionPhase.feedbackCorrect) {
      return state;
    }

    final question = state.currentQuestion;
    final evaluation = evaluator.evaluate(question, submittedAnswer);
    final prevRecord = state.attemptsByQuestionId[question.questionId]!;
    final nextAttemptCount = prevRecord.attemptCount + 1;
    final isFirstAttempt = prevRecord.attemptCount == 0;

    final updatedRecord = evaluation.isCorrect
        ? prevRecord.copyWith(
            attemptCount: nextAttemptCount,
            firstAttemptCorrect:
                isFirstAttempt ? true : prevRecord.firstAttemptCorrect,
            solved: true,
          )
        : prevRecord.copyWith(
            attemptCount: nextAttemptCount,
            firstAttemptCorrect:
                isFirstAttempt ? false : prevRecord.firstAttemptCorrect,
            wrongAnswers: <Object?>[
              ...prevRecord.wrongAnswers,
              evaluation.submittedAnswer,
            ],
            matchedErrorTags: evaluation.matchedDiagnosis == null
                ? prevRecord.matchedErrorTags
                : <String>{
                    ...prevRecord.matchedErrorTags,
                    evaluation.matchedDiagnosis!.errorTag,
                  }.toList(),
          );

    final updatedMap = Map<String, QuestionAttemptRecord>.from(
      state.attemptsByQuestionId,
    )..[question.questionId] = updatedRecord;

    final nextBossState = state.bossState == null
        ? null
        : (evaluation.isCorrect
            ? bossBattleFsm.onCorrectAnswer(state.bossState!)
            : bossBattleFsm.onWrongAnswer(state.bossState!));

    final nextConsecutiveWrong =
        evaluation.isCorrect ? 0 : state.consecutiveWrongOnCurrentQuestion + 1;
    final nextSuggestion = evaluation.isCorrect
        ? AdaptiveDirectorSuggestion.none
        : adaptiveDirector.evaluate(
            question: question,
            consecutiveWrongCount: nextConsecutiveWrong,
            revealedHintLevel: state.revealedHintLevel,
            lastDiagnosis: evaluation.matchedDiagnosis,
          );

    return PlaySessionState(
      dungeon: state.dungeon,
      questions: state.questions,
      previousClearCount: state.previousClearCount,
      activeCompanionHasMaterialBoost: state.activeCompanionHasMaterialBoost,
      startedAtMs: state.startedAtMs,
      currentIndex: state.currentIndex,
      phase: evaluation.isCorrect
          ? PlaySessionPhase.feedbackCorrect
          : PlaySessionPhase.feedbackRetry,
      attemptsByQuestionId:
          Map<String, QuestionAttemptRecord>.unmodifiable(updatedMap),
      activeMistakesByQuestionId: state.activeMistakesByQuestionId,
      equipmentBonuses: state.equipmentBonuses,
      freeL1HintsRemaining: state.freeL1HintsRemaining,
      lastEvaluation: evaluation,
      lastGuidedStepEvaluation: null,
      currentGuidedStepAnswers: state.currentGuidedStepAnswers,
      revealedHintLevel: state.revealedHintLevel,
      consecutiveWrongOnCurrentQuestion: nextConsecutiveWrong,
      directorSuggestion: nextSuggestion,
      bossState: nextBossState,
    );
  }

  /// Evaluates a single step inside a `step_by_step_guided` question without
  /// resetting already-locked prior steps. When the final step succeeds,
  /// completes the question via [submitAnswer] preserving attempt accuracy.
  PlaySessionState submitGuidedStep(
    PlaySessionState state, {
    required int stepIndex,
    required String selectedOptionId,
  }) {
    if (state.isCompleted || state.phase == PlaySessionPhase.feedbackCorrect) {
      return state;
    }

    final question = state.currentQuestion;
    final stepEval = evaluator.evaluateGuidedStep(
      question,
      stepIndex: stepIndex,
      selectedOptionId: selectedOptionId,
    );

    if (!stepEval.isCorrect) {
      final prevRecord = state.attemptsByQuestionId[question.questionId]!;
      final nextAttemptCount = prevRecord.attemptCount + 1;
      final isFirstAttempt = prevRecord.attemptCount == 0;
      final updatedRecord = prevRecord.copyWith(
        attemptCount: nextAttemptCount,
        firstAttemptCorrect:
            isFirstAttempt ? false : prevRecord.firstAttemptCorrect,
        wrongAnswers: <Object?>[
          ...prevRecord.wrongAnswers,
          stepEval.submittedOptionId,
        ],
        matchedErrorTags: stepEval.matchedDiagnosis == null
            ? prevRecord.matchedErrorTags
            : <String>{
                ...prevRecord.matchedErrorTags,
                stepEval.matchedDiagnosis!.errorTag,
              }.toList(),
      );
      final updatedMap = Map<String, QuestionAttemptRecord>.from(
        state.attemptsByQuestionId,
      )..[question.questionId] = updatedRecord;

      final nextBossState = state.bossState == null
          ? null
          : bossBattleFsm.onWrongAnswer(state.bossState!);
      final nextConsecutiveWrong = state.consecutiveWrongOnCurrentQuestion + 1;
      final nextSuggestion = adaptiveDirector.evaluate(
        question: question,
        consecutiveWrongCount: nextConsecutiveWrong,
        revealedHintLevel: state.revealedHintLevel,
        lastDiagnosis: stepEval.matchedDiagnosis,
      );

      return PlaySessionState(
        dungeon: state.dungeon,
        questions: state.questions,
        previousClearCount: state.previousClearCount,
        activeCompanionHasMaterialBoost: state.activeCompanionHasMaterialBoost,
        startedAtMs: state.startedAtMs,
        currentIndex: state.currentIndex,
        phase: PlaySessionPhase.feedbackRetry,
        attemptsByQuestionId:
            Map<String, QuestionAttemptRecord>.unmodifiable(updatedMap),
        activeMistakesByQuestionId: state.activeMistakesByQuestionId,
        equipmentBonuses: state.equipmentBonuses,
        freeL1HintsRemaining: state.freeL1HintsRemaining,
        lastEvaluation: AnswerEvaluation(
          questionId: question.questionId,
          isCorrect: false,
          submittedAnswer: stepEval.submittedOptionId,
          feedbackText: stepEval.feedbackText,
          feedbackVoice: stepEval.feedbackVoice,
          matchedDiagnosis: stepEval.matchedDiagnosis,
        ),
        lastGuidedStepEvaluation: stepEval,
        currentGuidedStepAnswers: state.currentGuidedStepAnswers,
        revealedHintLevel: state.revealedHintLevel,
        consecutiveWrongOnCurrentQuestion: nextConsecutiveWrong,
        directorSuggestion: nextSuggestion,
        bossState: nextBossState,
      );
    }

    // Lock the solved step without resetting earlier steps.
    final nextStepAnswers = List<String>.from(state.currentGuidedStepAnswers);
    if (stepIndex < nextStepAnswers.length) {
      nextStepAnswers[stepIndex] = stepEval.submittedOptionId;
    } else {
      nextStepAnswers.add(stepEval.submittedOptionId);
    }
    final frozenStepAnswers = List<String>.unmodifiable(nextStepAnswers);

    if (!stepEval.isLastStep) {
      return PlaySessionState(
        dungeon: state.dungeon,
        questions: state.questions,
        previousClearCount: state.previousClearCount,
        activeCompanionHasMaterialBoost: state.activeCompanionHasMaterialBoost,
        startedAtMs: state.startedAtMs,
        currentIndex: state.currentIndex,
        phase: PlaySessionPhase.presenting,
        attemptsByQuestionId: state.attemptsByQuestionId,
        activeMistakesByQuestionId: state.activeMistakesByQuestionId,
        equipmentBonuses: state.equipmentBonuses,
        freeL1HintsRemaining: state.freeL1HintsRemaining,
        lastEvaluation: null,
        lastGuidedStepEvaluation: stepEval,
        currentGuidedStepAnswers: frozenStepAnswers,
        revealedHintLevel: state.revealedHintLevel,
        consecutiveWrongOnCurrentQuestion: 0,
        directorSuggestion: AdaptiveDirectorSuggestion.none,
        bossState: state.bossState,
      );
    }

    // Final step solved -> submit full ordered step array cleanly.
    final stateWithLockedSteps = PlaySessionState(
      dungeon: state.dungeon,
      questions: state.questions,
      previousClearCount: state.previousClearCount,
      activeCompanionHasMaterialBoost: state.activeCompanionHasMaterialBoost,
      startedAtMs: state.startedAtMs,
      currentIndex: state.currentIndex,
      phase: PlaySessionPhase.presenting,
      attemptsByQuestionId: state.attemptsByQuestionId,
      activeMistakesByQuestionId: state.activeMistakesByQuestionId,
      equipmentBonuses: state.equipmentBonuses,
      freeL1HintsRemaining: state.freeL1HintsRemaining,
      lastEvaluation: state.lastEvaluation,
      lastGuidedStepEvaluation: stepEval,
      currentGuidedStepAnswers: frozenStepAnswers,
      revealedHintLevel: state.revealedHintLevel,
      consecutiveWrongOnCurrentQuestion: 0,
      directorSuggestion: AdaptiveDirectorSuggestion.none,
      bossState: state.bossState,
    );
    return submitAnswer(stateWithLockedSteps, frozenStepAnswers);
  }

  /// Reveals the next hint step in `currentQuestion.hintLadder` strictly in
  /// L1 -> L2 -> L3 order. L1 hints NEVER penalize 3-star ratings.
  PlaySessionState requestHint(PlaySessionState state) {
    if (state.isCompleted || state.phase == PlaySessionPhase.feedbackCorrect) {
      return state;
    }

    final question = state.currentQuestion;
    if (question.hintLadder.isEmpty) {
      return state;
    }

    final sortedHints = List<HintStep>.from(question.hintLadder)
      ..sort((a, b) => a.level.compareTo(b.level));
    HintStep? nextHint;
    for (final hint in sortedHints) {
      if (hint.level > state.revealedHintLevel) {
        nextHint = hint;
        break;
      }
    }
    if (nextHint == null) {
      return state;
    }

    final prevRecord = state.attemptsByQuestionId[question.questionId]!;
    final shouldApplyFreeL1Guard = nextHint.level == 1 &&
        state.freeL1HintsRemaining > 0 &&
        !prevRecord.freeL1HintProtected;
    final nextFreeL1Remaining = shouldApplyFreeL1Guard
        ? state.freeL1HintsRemaining - 1
        : state.freeL1HintsRemaining;

    final updatedRecord = prevRecord.copyWith(
      hintsUsedCount: prevRecord.hintsUsedCount + 1,
      maxHintLevelUsed: nextHint.level > prevRecord.maxHintLevelUsed
          ? nextHint.level
          : prevRecord.maxHintLevelUsed,
      freeL1HintProtected:
          prevRecord.freeL1HintProtected || shouldApplyFreeL1Guard,
    );
    final updatedMap = Map<String, QuestionAttemptRecord>.from(
      state.attemptsByQuestionId,
    )..[question.questionId] = updatedRecord;

    return PlaySessionState(
      dungeon: state.dungeon,
      questions: state.questions,
      previousClearCount: state.previousClearCount,
      activeCompanionHasMaterialBoost: state.activeCompanionHasMaterialBoost,
      startedAtMs: state.startedAtMs,
      currentIndex: state.currentIndex,
      phase: PlaySessionPhase.presenting,
      attemptsByQuestionId:
          Map<String, QuestionAttemptRecord>.unmodifiable(updatedMap),
      activeMistakesByQuestionId: state.activeMistakesByQuestionId,
      equipmentBonuses: state.equipmentBonuses,
      freeL1HintsRemaining: nextFreeL1Remaining,
      lastEvaluation: state.lastEvaluation,
      lastGuidedStepEvaluation: state.lastGuidedStepEvaluation,
      currentGuidedStepAnswers: state.currentGuidedStepAnswers,
      revealedHintLevel: nextHint.level,
      consecutiveWrongOnCurrentQuestion:
          state.consecutiveWrongOnCurrentQuestion,
      directorSuggestion: AdaptiveDirectorSuggestion.none,
      bossState: state.bossState,
    );
  }

  /// Dismisses the active companion L1 hint invitation bubble without revealing a hint.
  PlaySessionState dismissDirectorSuggestion(PlaySessionState state) {
    if (!state.directorSuggestion.hasSuggestion) {
      return state;
    }
    return PlaySessionState(
      dungeon: state.dungeon,
      questions: state.questions,
      previousClearCount: state.previousClearCount,
      activeCompanionHasMaterialBoost: state.activeCompanionHasMaterialBoost,
      startedAtMs: state.startedAtMs,
      currentIndex: state.currentIndex,
      phase: state.phase,
      attemptsByQuestionId: state.attemptsByQuestionId,
      activeMistakesByQuestionId: state.activeMistakesByQuestionId,
      equipmentBonuses: state.equipmentBonuses,
      freeL1HintsRemaining: state.freeL1HintsRemaining,
      lastEvaluation: state.lastEvaluation,
      lastGuidedStepEvaluation: state.lastGuidedStepEvaluation,
      currentGuidedStepAnswers: state.currentGuidedStepAnswers,
      revealedHintLevel: state.revealedHintLevel,
      consecutiveWrongOnCurrentQuestion:
          state.consecutiveWrongOnCurrentQuestion,
      directorSuggestion: AdaptiveDirectorSuggestion.none,
      bossState: state.bossState,
      settlement: state.settlement,
    );
  }

  /// Moves from `feedbackCorrect` to either the next question or final settlement.
  PlaySessionState advanceAfterCorrect(
    PlaySessionState state, {
    required String profileId,
    required Map<String, KpMasteryRecord> existingMasteryByKpId,
    Map<String, MistakeRecord>? existingMistakesByQuestionId,
    int? nowMs,
    Random? random,
  }) {
    if (state.phase != PlaySessionPhase.feedbackCorrect) {
      return state;
    }

    final nextIndex = state.currentIndex + 1;
    if (nextIndex < state.totalQuestions) {
      return PlaySessionState(
        dungeon: state.dungeon,
        questions: state.questions,
        previousClearCount: state.previousClearCount,
        activeCompanionHasMaterialBoost: state.activeCompanionHasMaterialBoost,
        startedAtMs: state.startedAtMs,
        currentIndex: nextIndex,
        phase: PlaySessionPhase.presenting,
        attemptsByQuestionId: state.attemptsByQuestionId,
        activeMistakesByQuestionId: state.activeMistakesByQuestionId,
        equipmentBonuses: state.equipmentBonuses,
        freeL1HintsRemaining: state.freeL1HintsRemaining,
        bossState: state.bossState,
      );
    }

    final settlement = calculateSettlement(
      state: state,
      profileId: profileId,
      existingMasteryByKpId: existingMasteryByKpId,
      existingMistakesByQuestionId:
          existingMistakesByQuestionId ?? state.activeMistakesByQuestionId,
      nowMs: nowMs ?? state.startedAtMs,
      random: random,
    );

    return PlaySessionState(
      dungeon: state.dungeon,
      questions: state.questions,
      previousClearCount: state.previousClearCount,
      activeCompanionHasMaterialBoost: state.activeCompanionHasMaterialBoost,
      startedAtMs: state.startedAtMs,
      currentIndex: state.currentIndex,
      phase: PlaySessionPhase.completed,
      attemptsByQuestionId: state.attemptsByQuestionId,
      activeMistakesByQuestionId: state.activeMistakesByQuestionId,
      equipmentBonuses: state.equipmentBonuses,
      freeL1HintsRemaining: state.freeL1HintsRemaining,
      lastEvaluation: state.lastEvaluation,
      lastGuidedStepEvaluation: state.lastGuidedStepEvaluation,
      currentGuidedStepAnswers: state.currentGuidedStepAnswers,
      revealedHintLevel: state.revealedHintLevel,
      consecutiveWrongOnCurrentQuestion: 0,
      directorSuggestion: AdaptiveDirectorSuggestion.none,
      bossState: state.bossState,
      settlement: settlement,
    );
  }

  /// Calculates final stars, XP, stardust, item/material drops, mastery updates
  /// (with hint-ladder coefficient & mistake-clearing bonus), recorded mistake
  /// drafts, and SRS updates (`mistakeSrsUpdates`) deterministically.
  DungeonSettlementResult calculateSettlement({
    required PlaySessionState state,
    required String profileId,
    required Map<String, KpMasteryRecord> existingMasteryByKpId,
    Map<String, MistakeRecord>? existingMistakesByQuestionId,
    required int nowMs,
    Random? random,
  }) {
    final rng = random ?? Random(nowMs);
    final total = state.totalQuestions;
    var firstCorrect = 0;
    var hintsUsedTotal = 0;
    final mistakes = <MistakeDraft>[];
    final mistakeSrsUpdates = <MistakeRecord>[];
    final activeMistakes =
        existingMistakesByQuestionId ?? state.activeMistakesByQuestionId;
    final isMistakeReview = state.isMistakeReviewSession;

    final workingMastery = Map<String, KpMasteryRecord>.from(
      existingMasteryByKpId,
    );

    for (final question in state.questions) {
      final attempt = state.attemptsByQuestionId[question.questionId]!;
      if (attempt.firstAttemptCorrect) {
        firstCorrect += 1;
      }
      hintsUsedTotal += attempt.hintsUsedCount;

      final hintCoeff = hintMasteryCoefficient(
        attempt.maxHintLevelUsed,
        freeL1Protected: attempt.freeL1HintProtected,
      );
      final double masteryDelta;
      if (attempt.firstAttemptCorrect) {
        final base = isMistakeReview
            ? kMistakeClearFirstTryMasteryDelta
            : kNormalFirstTryMasteryDelta;
        masteryDelta = base * attempt.masteryWeight * hintCoeff;
      } else if (attempt.solved) {
        final base = isMistakeReview
            ? kMistakeClearRetryMasteryDelta
            : kNormalRetryMasteryDelta;
        masteryDelta = base * attempt.masteryWeight * hintCoeff;
      } else {
        masteryDelta = kUnsolvedMasteryDelta;
      }

      for (final kpId in question.kpIds) {
        final prev = workingMastery[kpId] ??
            KpMasteryRecord(
              profileId: profileId,
              kpId: kpId,
              masteryScore: 0.0,
              attempts: 0,
              correctCount: 0,
              lastPracticedAt: nowMs,
            );
        final nextScore = (prev.masteryScore + masteryDelta).clamp(0.0, 100.0);
        workingMastery[kpId] = prev.copyWith(
          masteryScore: nextScore,
          attempts: prev.attempts + 1,
          correctCount: prev.correctCount + (attempt.firstAttemptCorrect ? 1 : 0),
          lastPracticedAt: nowMs,
        );
      }

      final existingMistake = activeMistakes[question.questionId];

      if (!attempt.firstAttemptCorrect && attempt.wrongAnswers.isNotEmpty) {
        final wrongJson = jsonEncode(attempt.wrongAnswers.first);
        for (final kpId in question.kpIds) {
          mistakes.add(
            MistakeDraft(
              questionId: question.questionId,
              kpId: kpId,
              wrongAnswerJson: wrongJson,
              errorTags: attempt.matchedErrorTags,
            ),
          );
        }

        if (existingMistake != null) {
          mistakeSrsUpdates.add(
            srsScheduler.onReviewWrong(
              existing: existingMistake,
              wrongAnswerJson: wrongJson,
              newErrorTags: attempt.matchedErrorTags,
              nowMs: nowMs,
            ),
          );
        } else {
          final primaryKpId =
              question.kpIds.isNotEmpty ? question.kpIds.first : '';
          mistakeSrsUpdates.add(
            srsScheduler.createOnWrong(
              profileId: profileId,
              questionId: question.questionId,
              kpId: primaryKpId,
              wrongAnswerJson: wrongJson,
              errorTags: attempt.matchedErrorTags,
              nowMs: nowMs,
            ),
          );
        }
      } else if (attempt.firstAttemptCorrect &&
          isMistakeReview &&
          existingMistake != null &&
          !srsScheduler.isResolved(existingMistake)) {
        mistakeSrsUpdates.add(
          srsScheduler.onReviewCorrect(
            existing: existingMistake,
            nowMs: nowMs,
          ),
        );
      }
    }

    final accuracy = total == 0 ? 0.0 : firstCorrect / total;
    final starsEarned = _computeStars(
      accuracy: accuracy,
      starRules: state.dungeon.starRules,
    );

    final isFirstClear = state.previousClearCount == 0;
    final bonuses = state.equipmentBonuses;
    final rewards = state.dungeon.rewards;
    final baseXp = isFirstClear ? rewards.firstClearXp : rewards.repeatClearXp;
    final xpEarned =
        isMistakeReview ? bonuses.applyMistakeXpBonus(baseXp) : baseXp;
    final stardustEarned = bonuses.applyStardustBonus(rewards.stardust);
    final companionBondEarned =
        bonuses.applyCompanionBondBonus(kDungeonClearBondBonus);
    final hasMaterialBoost =
        state.activeCompanionHasMaterialBoost || bonuses.materialDropBoost;

    final drops = <String, int>{};
    void addDrop(String rewardId, int qty) {
      if (qty <= 0) {
        return;
      }
      drops[rewardId] = (drops[rewardId] ?? 0) + qty;
    }

    for (final rewardId in rewards.guaranteedDrops) {
      addDrop(rewardId, 1);
    }
    if (starsEarned == 3) {
      for (final rewardId in rewards.threeStarBonusDrops) {
        addDrop(rewardId, 1);
      }
    }
    for (var i = 0; i < rewards.materialDrops.length; i++) {
      final rule = rewards.materialDrops[i];
      final span = rule.maxQty - rule.minQty;
      var qty = rule.minQty + (span > 0 ? rng.nextInt(span + 1) : 0);
      if (i == 0 && hasMaterialBoost) {
        qty += 1;
      }
      addDrop(rule.rewardId, qty);
    }

    final touchedKpIds = <String>{
      for (final q in state.questions) ...q.kpIds,
    };
    final updatedKpMastery = <String, KpMasteryRecord>{
      for (final kpId in touchedKpIds) kpId: workingMastery[kpId]!,
    };

    final elapsedMs = nowMs - state.startedAtMs;
    final durationSec = elapsedMs <= 0 ? 1 : (elapsedMs / 1000).ceil();

    return DungeonSettlementResult(
      dungeonId: state.dungeon.dungeonId,
      isFirstClear: isFirstClear,
      starsEarned: starsEarned,
      firstAttemptCorrectCount: firstCorrect,
      totalQuestions: total,
      firstAttemptAccuracy: accuracy,
      hintsUsedTotal: hintsUsedTotal,
      xpEarned: xpEarned,
      stardustEarned: stardustEarned,
      companionBondEarned: companionBondEarned,
      itemDrops: Map<String, int>.unmodifiable(drops),
      updatedKpMastery: Map<String, KpMasteryRecord>.unmodifiable(
        updatedKpMastery,
      ),
      recordedMistakes: List<MistakeDraft>.unmodifiable(mistakes),
      mistakeSrsUpdates: List<MistakeRecord>.unmodifiable(mistakeSrsUpdates),
      durationSec: durationSec,
      victoryStoryId: state.dungeon.storyTriggers?.victoryStoryId,
      appliedBonuses: bonuses,
    );
  }

  int _computeStars({
    required double accuracy,
    required StarRules starRules,
  }) {
    if (accuracy >= starRules.threeStarMinAccuracy) {
      return 3;
    }
    if (accuracy >= starRules.twoStarMinAccuracy) {
      return 2;
    }
    // Non-punitive child-safe guarantee: completing all questions earns at least 1 star.
    return 1;
  }
}
