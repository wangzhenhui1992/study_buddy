import 'package:collection/collection.dart';

import '../pack_models/question_models.dart';

/// Offline deterministic director actions — strictly rule-based with zero
/// network calls and zero free-form chat LLM.
enum AdaptiveDirectorAction {
  none,
  inviteL1Hint,
}

/// Immutable companion coaching suggestion produced by [AdaptiveDirector].
class AdaptiveDirectorSuggestion {
  const AdaptiveDirectorSuggestion({
    required this.action,
    this.message,
    this.recommendedMaterialId,
    this.shouldHighlightHintButton = false,
  });

  static const AdaptiveDirectorSuggestion none = AdaptiveDirectorSuggestion(
    action: AdaptiveDirectorAction.none,
  );

  final AdaptiveDirectorAction action;
  final String? message;
  final String? recommendedMaterialId;
  final bool shouldHighlightHintButton;

  bool get hasSuggestion => action != AdaptiveDirectorAction.none;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AdaptiveDirectorSuggestion &&
          action == other.action &&
          message == other.message &&
          recommendedMaterialId == other.recommendedMaterialId &&
          shouldHighlightHintButton == other.shouldHighlightHintButton;

  @override
  int get hashCode => Object.hash(
        action,
        message,
        recommendedMaterialId,
        shouldHighlightHintButton,
      );
}

/// 100% offline deterministic rule engine that watches repeated struggles on
/// the current question and gently invites the child to open the free L1 hint
/// (plus an optional recommended preview guide material) without interrupting
/// focus prematurely.
class AdaptiveDirector {
  const AdaptiveDirector({
    this.consecutiveWrongThreshold = kDefaultConsecutiveWrongThreshold,
  });

  static const int kDefaultConsecutiveWrongThreshold = 2;

  static const String kDefaultInviteMessage =
      '这道小题有点调皮呢！要不要点开伙伴的免费 L1 方向启发？完全不扣满星哦！';

  static const String kInviteWithMaterialMessage =
      '这道小题有点调皮呢！可以先看免费 L1 方向启发（不扣满星），也可以回看 1 分钟导学卡哦！';

  final int consecutiveWrongThreshold;

  AdaptiveDirectorSuggestion evaluate({
    required QuestionItem question,
    required int consecutiveWrongCount,
    required int revealedHintLevel,
    ErrorDiagnosis? lastDiagnosis,
  }) {
    if (consecutiveWrongCount < consecutiveWrongThreshold) {
      return AdaptiveDirectorSuggestion.none;
    }

    // Do not interrupt again once the child has already unlocked a hint.
    if (revealedHintLevel > 0) {
      return AdaptiveDirectorSuggestion.none;
    }

    // Only invite L1 hint when the question actually provides a hint ladder.
    if (question.hintLadder.isEmpty) {
      return AdaptiveDirectorSuggestion.none;
    }

    final materialId = lastDiagnosis?.recommendedMaterialId ??
        question.errorDiagnosis
            .firstWhereOrNull((d) => d.recommendedMaterialId != null)
            ?.recommendedMaterialId;

    return AdaptiveDirectorSuggestion(
      action: AdaptiveDirectorAction.inviteL1Hint,
      message: materialId != null
          ? kInviteWithMaterialMessage
          : kDefaultInviteMessage,
      recommendedMaterialId: materialId,
      shouldHighlightHintButton: true,
    );
  }
}
