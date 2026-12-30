/// Authoritative pure-Dart compatibility matrix between playable dungeon
/// `game_mode.kind` wrappers and the 11 interactive question `gameplay_type`
/// templates.
///
/// MUST remain 100% aligned with `tools/content-kit/src/game-mode-compat.mjs`
/// and `content-spec/STORY_AND_GAME_MODE_SPEC.md`.
class GameModeCompat {
  const GameModeCompat._();

  /// All 11 child-friendly interactive question gameplay templates defined in
  /// `content-spec/schemas/question-item.schema.json`.
  static const List<String> allGameplayTypesList = <String>[
    'single_choice_visual',
    'multi_choice_visual',
    'true_false_visual',
    'matching_pairs',
    'sorting_buckets',
    'ordering_sequence',
    'fill_blank_tiles',
    'audio_listen_pick',
    'speak_repeat',
    'step_by_step_guided',
    'spot_and_tap',
  ];

  static const Set<String> allGameplayTypes = <String>{
    'single_choice_visual',
    'multi_choice_visual',
    'true_false_visual',
    'matching_pairs',
    'sorting_buckets',
    'ordering_sequence',
    'fill_blank_tiles',
    'audio_listen_pick',
    'speak_repeat',
    'step_by_step_guided',
    'spot_and_tap',
  };

  /// All 5 declarative light-game wrapper modes supported by the engine.
  static const Set<String> supportedGameModes = <String>{
    'bridge_builder',
    'magic_kitchen',
    'bubble_sorting',
    'boss_beam_battle',
    'treasure_hunt',
  };

  /// Canonical fallback identifier used by UI stage factories when a v1.0
  /// dungeon omits the optional `game_mode` object.
  static const String standardFallbackModeKind = 'standard_adventure';

  static const Map<String, Set<String>> matrix = <String, Set<String>>{
    'bridge_builder': <String>{
      'single_choice_visual',
      'true_false_visual',
      'fill_blank_tiles',
      'matching_pairs',
      'ordering_sequence',
    },
    'magic_kitchen': <String>{
      'fill_blank_tiles',
      'single_choice_visual',
      'multi_choice_visual',
      'true_false_visual',
      'sorting_buckets',
      'step_by_step_guided',
    },
    'bubble_sorting': <String>{
      'sorting_buckets',
      'matching_pairs',
      'audio_listen_pick',
      'speak_repeat',
      'true_false_visual',
    },
    'boss_beam_battle': allGameplayTypes,
    'treasure_hunt': <String>{
      'spot_and_tap',
      'single_choice_visual',
      'true_false_visual',
      'matching_pairs',
      'audio_listen_pick',
    },
  };

  /// Returns `true` if [gameplayType] is one of the 11 known interactive templates.
  static bool isGameplayTypeSupported(String gameplayType) =>
      allGameplayTypes.contains(gameplayType);

  /// Returns `true` if [gameModeKind] is one of the 5 registered M2 game shells.
  static bool isKnownGameMode(String? gameModeKind) =>
      gameModeKind != null && supportedGameModes.contains(gameModeKind);

  /// Returns `true` if [gameModeKind] is playable — either one of the 5
  /// registered shells OR `null` (v1.0 omitted `game_mode` standard fallback).
  static bool isPlayableOrLegacyMode(String? gameModeKind) =>
      gameModeKind == null || supportedGameModes.contains(gameModeKind);

  /// Returns the allowed gameplay types for [gameModeKind].
  /// When [gameModeKind] is `null` (v1.0 fallback stage), all 11 gameplay
  /// types are allowed. Unknown future modes return an empty set.
  static Set<String> allowedGameplayTypes(String? gameModeKind) {
    if (gameModeKind == null) {
      return allGameplayTypes;
    }
    return matrix[gameModeKind] ?? const <String>{};
  }

  /// Returns `true` when [gameplayType] is supported and compatible with
  /// [gameModeKind] (or the v1.0 standard fallback when [gameModeKind] is null).
  static bool isCompatible(String? gameModeKind, String gameplayType) {
    if (!isGameplayTypeSupported(gameplayType)) {
      return false;
    }
    if (gameModeKind == null) {
      return true;
    }
    final allowed = matrix[gameModeKind];
    if (allowed == null) {
      return false;
    }
    return allowed.contains(gameplayType);
  }
}
