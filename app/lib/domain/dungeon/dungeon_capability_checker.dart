import '../pack_models/pack_models.dart';
import 'game_mode_compat.dart';

/// Game mode shells playable in M2 (all 5 light-game wrappers).
const Set<String> kSupportedGameModes = GameModeCompat.supportedGameModes;

/// Challenge source modes supported by the M2 dungeon engine.
const Set<String> kSupportedChallengeSourceModes = <String>{
  'fixed_questions',
  'dynamic_mistakes',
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
    this.usesStandardFallback = false,
    this.unsupportedGameplayTypes = const <String>[],
    this.previewMessage,
  });

  final bool isPlayable;
  final DungeonUnsupportedReason? reason;
  final String? gameModeKind;

  /// True when a v1.0 dungeon omits `game_mode` and runs on the standard
  /// adventure fallback stage.
  final bool usesStandardFallback;
  final List<String> unsupportedGameplayTypes;
  final String? previewMessage;
}

/// Pure-Dart data-driven capability detector determining whether a declarative
/// [Dungeon] can be played by the current engine or should show a gentle
/// upcoming-mode teaser for unknown future extension modes.
class DungeonCapabilityChecker {
  const DungeonCapabilityChecker();

  DungeonCapabilityResult checkSupport(
    Dungeon dungeon,
    List<QuestionItem> resolvedQuestions,
  ) {
    final sourceMode = dungeon.challengeSource.mode;
    if (!kSupportedChallengeSourceModes.contains(sourceMode)) {
      return DungeonCapabilityResult(
        isPlayable: false,
        reason: DungeonUnsupportedReason.dynamicChallengeSource,
        gameModeKind: dungeon.gameMode?.kind,
        previewMessage:
            '这片特别的动态冒险挑战正在悄悄准备中，很快就能和伙伴一起出发，先去试试已经开放的关卡吧！',
      );
    }

    final modeKind = dungeon.gameMode?.kind;
    if (!GameModeCompat.isPlayableOrLegacyMode(modeKind)) {
      return DungeonCapabilityResult(
        isPlayable: false,
        reason: DungeonUnsupportedReason.unsupportedGameMode,
        gameModeKind: modeKind,
        previewMessage:
            '这片新玩法舞台正在精心布置中，很快就能和伙伴一起挑战，先去试试已经亮起的冒险入口吧！',
      );
    }

    // `fixed_questions` requires at least 1 resolved question; `dynamic_mistakes`
    // assembles questions dynamically at session start (and gracefully shows a
    // "mist cleared" celebration when zero active mistakes exist).
    if (sourceMode == 'fixed_questions' && resolvedQuestions.isEmpty) {
      return DungeonCapabilityResult(
        isPlayable: false,
        reason: DungeonUnsupportedReason.emptyQuestions,
        gameModeKind: modeKind,
        usesStandardFallback: modeKind == null,
        previewMessage: '这里的小谜题还在准备中，先去别的景点探索吧！',
      );
    }

    final unsupportedTypes = <String>[
      for (final q in resolvedQuestions)
        if (!GameModeCompat.isGameplayTypeSupported(q.gameplayType))
          q.gameplayType,
    ];
    if (unsupportedTypes.isNotEmpty) {
      return DungeonCapabilityResult(
        isPlayable: false,
        reason: DungeonUnsupportedReason.unsupportedQuestionType,
        gameModeKind: modeKind,
        usesStandardFallback: modeKind == null,
        unsupportedGameplayTypes:
            List<String>.unmodifiable(unsupportedTypes.toSet()),
        previewMessage:
            '这关藏着更多新互动小游戏，马上就会和大家见面，先去已经开放的关卡大显身手吧！',
      );
    }

    return DungeonCapabilityResult(
      isPlayable: true,
      gameModeKind: modeKind,
      usesStandardFallback: modeKind == null,
    );
  }
}
