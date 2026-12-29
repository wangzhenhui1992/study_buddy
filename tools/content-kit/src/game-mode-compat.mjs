/**
 * Authoritative static compatibility matrix between playable dungeon game_mode
 * wrappers and the 11 interactive question gameplay_type templates.
 *
 * Single source of truth referenced by content-spec/STORY_AND_GAME_MODE_SPEC.md
 * and enforced by tools/content-kit/src/ref-checker.mjs.
 */
export const ALL_GAMEPLAY_TYPES = Object.freeze([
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
]);

export const GAME_MODE_COMPAT_MATRIX = Object.freeze({
  bridge_builder: Object.freeze(
    new Set([
      'single_choice_visual',
      'true_false_visual',
      'fill_blank_tiles',
      'matching_pairs',
      'ordering_sequence',
    ]),
  ),
  magic_kitchen: Object.freeze(
    new Set([
      'fill_blank_tiles',
      'single_choice_visual',
      'multi_choice_visual',
      'true_false_visual',
      'sorting_buckets',
      'step_by_step_guided',
    ]),
  ),
  bubble_sorting: Object.freeze(
    new Set([
      'sorting_buckets',
      'matching_pairs',
      'audio_listen_pick',
      'speak_repeat',
      'true_false_visual',
    ]),
  ),
  boss_beam_battle: Object.freeze(new Set(ALL_GAMEPLAY_TYPES)),
  treasure_hunt: Object.freeze(
    new Set([
      'spot_and_tap',
      'single_choice_visual',
      'true_false_visual',
      'matching_pairs',
      'audio_listen_pick',
    ]),
  ),
});

export function isGameplayCompatibleWithMode(gameModeKind, gameplayType) {
  const allowed = GAME_MODE_COMPAT_MATRIX[gameModeKind];
  if (!allowed) return false;
  return allowed.has(gameplayType);
}
