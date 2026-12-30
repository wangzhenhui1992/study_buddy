import 'dart:convert';
import 'dart:math';

import '../models/domain_entities.dart';
import '../pack_models/pack_models.dart';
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

  QuestionAttemptRecord copyWith({
    int? attemptCount,
    bool? firstAttemptCorrect,
    bool? solved,
    List<Object?>? wrongAnswers,
    List<String>? matchedErrorTags,
    int? hintsUsedCount,
    int? maxHintLevelUsed,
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
    );
  }
}

/// Captures an initial wrong attempt for M1->M2 `mistake_records` persistence.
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
    required this.durationSec,
    required this.victoryStoryId,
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

  /// Initial mistakes recorded during the session (for SRS in M2).
  final List<MistakeDraft> recordedMistakes;
  final int durationSec;
  final String? victoryStoryId;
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
    this.lastEvaluation,
    this.revealedHintLevel = 0,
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
  final AnswerEvaluation? lastEvaluation;
  final int revealedHintLevel;
  final DungeonSettlementResult? settlement;

  int get totalQuestions => questions.length;
  QuestionItem get currentQuestion => questions[currentIndex];
  bool get isCompleted => phase == PlaySessionPhase.completed;

  int get planksBuiltCount =>
      attemptsByQuestionId.values.where((a) => a.solved).length;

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

/// Pure-Dart dungeon play session state machine & settlement calculator.
class PlaySessionFsm {
  const PlaySessionFsm({
    this.evaluator = const QuestionEvaluator(),
  });

  static const int kDungeonClearBondBonus = 10;

  final QuestionEvaluator evaluator;

  PlaySessionState start({
    required Dungeon dungeon,
    required List<QuestionItem> questions,
    required int previousClearCount,
    bool activeCompanionHasMaterialBoost = false,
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

    return PlaySessionState(
      dungeon: dungeon,
      questions: List<QuestionItem>.unmodifiable(questions),
      previousClearCount: previousClearCount < 0 ? 0 : previousClearCount,
      activeCompanionHasMaterialBoost: activeCompanionHasMaterialBoost,
      startedAtMs: startedAtMs,
      currentIndex: 0,
      phase: PlaySessionPhase.presenting,
      attemptsByQuestionId:
          Map<String, QuestionAttemptRecord>.unmodifiable(attempts),
    );
  }

  /// Evaluates a submitted answer for the current question immutably.
  /// Wrong answers gently enter `feedbackRetry` so the child can try again.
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
      lastEvaluation: evaluation,
      revealedHintLevel: state.revealedHintLevel,
    );
  }

  /// Reveals the next hint step in `currentQuestion.hintLadder`.
  /// L1 hints NEVER penalize 3-star ratings (`hint_l1_penalty == false`).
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
    final updatedRecord = prevRecord.copyWith(
      hintsUsedCount: prevRecord.hintsUsedCount + 1,
      maxHintLevelUsed: nextHint.level > prevRecord.maxHintLevelUsed
          ? nextHint.level
          : prevRecord.maxHintLevelUsed,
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
      lastEvaluation: state.lastEvaluation,
      revealedHintLevel: nextHint.level,
    );
  }

  /// Moves from `feedbackCorrect` to either the next question or final settlement.
  PlaySessionState advanceAfterCorrect(
    PlaySessionState state, {
    required String profileId,
    required Map<String, KpMasteryRecord> existingMasteryByKpId,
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
      );
    }

    final settlement = calculateSettlement(
      state: state,
      profileId: profileId,
      existingMasteryByKpId: existingMasteryByKpId,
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
      lastEvaluation: state.lastEvaluation,
      revealedHintLevel: state.revealedHintLevel,
      settlement: settlement,
    );
  }

  /// Calculates final stars, XP, stardust, item/material drops, mastery updates,
  /// and recorded mistakes deterministically.
  DungeonSettlementResult calculateSettlement({
    required PlaySessionState state,
    required String profileId,
    required Map<String, KpMasteryRecord> existingMasteryByKpId,
    required int nowMs,
    Random? random,
  }) {
    final rng = random ?? Random(nowMs);
    final total = state.totalQuestions;
    var firstCorrect = 0;
    var hintsUsedTotal = 0;
    final mistakes = <MistakeDraft>[];

    final workingMastery = Map<String, KpMasteryRecord>.from(
      existingMasteryByKpId,
    );

    for (final question in state.questions) {
      final attempt = state.attemptsByQuestionId[question.questionId]!;
      if (attempt.firstAttemptCorrect) {
        firstCorrect += 1;
      }
      hintsUsedTotal += attempt.hintsUsedCount;

      final double masteryDelta;
      if (attempt.firstAttemptCorrect) {
        masteryDelta = 15.0 * attempt.masteryWeight;
      } else if (attempt.solved) {
        masteryDelta = 6.0 * attempt.masteryWeight;
      } else {
        masteryDelta = -8.0;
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

      if (!attempt.firstAttemptCorrect && attempt.wrongAnswers.isNotEmpty) {
        for (final kpId in question.kpIds) {
          mistakes.add(
            MistakeDraft(
              questionId: question.questionId,
              kpId: kpId,
              wrongAnswerJson: jsonEncode(attempt.wrongAnswers.first),
              errorTags: attempt.matchedErrorTags,
            ),
          );
        }
      }
    }

    final accuracy = total == 0 ? 0.0 : firstCorrect / total;
    final starsEarned = _computeStars(
      accuracy: accuracy,
      starRules: state.dungeon.starRules,
    );

    final isFirstClear = state.previousClearCount == 0;
    final rewards = state.dungeon.rewards;
    final xpEarned =
        isFirstClear ? rewards.firstClearXp : rewards.repeatClearXp;
    final stardustEarned = rewards.stardust;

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
      if (i == 0 && state.activeCompanionHasMaterialBoost) {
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
      companionBondEarned: kDungeonClearBondBonus,
      itemDrops: Map<String, int>.unmodifiable(drops),
      updatedKpMastery: Map<String, KpMasteryRecord>.unmodifiable(
        updatedKpMastery,
      ),
      recordedMistakes: List<MistakeDraft>.unmodifiable(mistakes),
      durationSec: durationSec,
      victoryStoryId: state.dungeon.storyTriggers?.victoryStoryId,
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
