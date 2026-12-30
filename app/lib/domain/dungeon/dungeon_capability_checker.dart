import '../pack_models/pack_models.dart';
import 'question_evaluator.dart';

/// Game mode shells playable in M1.
const Set<String> kM1SupportedGameModes = <String>{
  'bridge_builder',
};

enum DungeonUnsupportedReason {
  unsupportedGameMode,
  dynamicChallengeSource,
  unsupportedQuestionType,
  emptyQuestions,
}

class DungeonCapabilityResult {
  const DungeonCapabilityResult({
    required this.isPlayable,
    this.reason,
    this.gameModeKind,
    this.unsupportedGameplayTypes = const <String>[],
    this.previewMessage,
  });

  final bool isPlayable;
  final DungeonUnsupportedReason? reason;
  final String? gameModeKind;
  final List<String> unsupportedGameplayTypes;
  final String? previewMessage;
}

/// Pure-Dart data-driven capability detector determining whether a declarative
/// [Dungeon] can be played in the current milestone or should show a gentle
/// upcoming-mode teaser.
class DungeonCapabilityChecker {
  const DungeonCapabilityChecker();

  DungeonCapabilityResult checkSupport(
    Dungeon dungeon,
    List<QuestionItem> resolvedQuestions,
  ) {
    if (dungeon.challengeSource.mode != 'fixed_questions') {
      return DungeonCapabilityResult(
        isPlayable: false,
        reason: DungeonUnsupportedReason.dynamicChallengeSource,
        gameModeKind: dungeon.gameMode?.kind,
        previewMessage:
            '这里的魔法厨房和错题迷雾正在悄悄搭建中，下一站冒险就会开放，我们先去修好彩虹桥吧！',
      );
    }

    final modeKind = dungeon.gameMode?.kind;
    if (modeKind == null || !kM1SupportedGameModes.contains(modeKind)) {
      return DungeonCapabilityResult(
        isPlayable: false,
        reason: DungeonUnsupportedReason.unsupportedGameMode,
        gameModeKind: modeKind,
        previewMessage:
            '这片新玩法舞台正在精心布置中，很快就能和伙伴一起挑战，先去试试已经亮起的冒险入口吧！',
      );
    }

    if (resolvedQuestions.isEmpty) {
      return DungeonCapabilityResult(
        isPlayable: false,
        reason: DungeonUnsupportedReason.emptyQuestions,
        gameModeKind: modeKind,
        previewMessage: '这里的小谜题还在准备中，先去别的景点探索吧！',
      );
    }

    final unsupportedTypes = <String>[
      for (final q in resolvedQuestions)
        if (!kM1SupportedGameplayTypes.contains(q.gameplayType))
          q.gameplayType,
    ];
    if (unsupportedTypes.isNotEmpty) {
      return DungeonCapabilityResult(
        isPlayable: false,
        reason: DungeonUnsupportedReason.unsupportedQuestionType,
        gameModeKind: modeKind,
        unsupportedGameplayTypes:
            List<String>.unmodifiable(unsupportedTypes.toSet()),
        previewMessage:
            '这关藏着更多互动小游戏，马上就会和大家见面，先去已经开放的关卡大显身手吧！',
      );
    }

    return DungeonCapabilityResult(
      isPlayable: true,
      gameModeKind: modeKind,
    );
  }
}
