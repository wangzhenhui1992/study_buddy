import 'common_models.dart';

class UnlockRule {
  const UnlockRule({
    required this.mode,
    this.requiredDungeonIds = const <String>[],
    this.minStarsPerDungeon,
    this.minLevel,
    this.localStartMmdd,
    this.localEndMmdd,
  });

  final String mode;
  final List<String> requiredDungeonIds;
  final int? minStarsPerDungeon;
  final int? minLevel;
  final String? localStartMmdd;
  final String? localEndMmdd;

  factory UnlockRule.fromJson(Map<String, dynamic> json) {
    return UnlockRule(
      mode: readRequiredString(json, 'mode'),
      requiredDungeonIds: readOptionalStringList(json, 'required_dungeon_ids'),
      minStarsPerDungeon: readOptionalInt(json, 'min_stars_per_dungeon'),
      minLevel: readOptionalInt(json, 'min_level'),
      localStartMmdd: readOptionalString(json, 'local_start_mmdd'),
      localEndMmdd: readOptionalString(json, 'local_end_mmdd'),
    );
  }
}

class ChallengeSource {
  const ChallengeSource({
    required this.mode,
    this.questionIds = const <String>[],
    this.minQuestions,
    this.maxQuestions,
    this.difficultyRange = const <int>[],
  });

  final String mode;
  final List<String> questionIds;
  final int? minQuestions;
  final int? maxQuestions;
  final List<int> difficultyRange;

  factory ChallengeSource.fromJson(Map<String, dynamic> json) {
    return ChallengeSource(
      mode: readRequiredString(json, 'mode'),
      questionIds: readOptionalStringList(json, 'question_ids'),
      minQuestions: readOptionalInt(json, 'min_questions'),
      maxQuestions: readOptionalInt(json, 'max_questions'),
      difficultyRange: readOptionalIntList(json, 'difficulty_range'),
    );
  }
}

class BossConfig {
  const BossConfig({
    required this.bossName,
    required this.bossVisual,
    required this.shieldPoints,
    required this.helperSkillAllowed,
  });

  final String bossName;
  final MediaRef bossVisual;
  final int shieldPoints;
  final bool helperSkillAllowed;

  factory BossConfig.fromJson(Map<String, dynamic> json) {
    return BossConfig(
      bossName: readRequiredString(json, 'boss_name'),
      bossVisual: MediaRef.fromJson(readRequiredMap(json, 'boss_visual')),
      shieldPoints: readRequiredInt(json, 'shield_points'),
      helperSkillAllowed: readRequiredBool(json, 'helper_skill_allowed'),
    );
  }
}

class StarRules {
  const StarRules({
    required this.oneStarMinAccuracy,
    required this.twoStarMinAccuracy,
    required this.threeStarMinAccuracy,
    required this.hintL1Penalty,
  });

  final double oneStarMinAccuracy;
  final double twoStarMinAccuracy;
  final double threeStarMinAccuracy;
  final bool hintL1Penalty;

  factory StarRules.fromJson(Map<String, dynamic> json) {
    return StarRules(
      oneStarMinAccuracy: readRequiredDouble(json, 'one_star_min_accuracy'),
      twoStarMinAccuracy: readRequiredDouble(json, 'two_star_min_accuracy'),
      threeStarMinAccuracy: readRequiredDouble(json, 'three_star_min_accuracy'),
      hintL1Penalty: readRequiredBool(json, 'hint_l1_penalty'),
    );
  }
}

class MaterialDropRule {
  const MaterialDropRule({
    required this.rewardId,
    required this.minQty,
    required this.maxQty,
  });

  final String rewardId;
  final int minQty;
  final int maxQty;

  factory MaterialDropRule.fromJson(Map<String, dynamic> json) {
    return MaterialDropRule(
      rewardId: readRequiredString(json, 'reward_id'),
      minQty: readRequiredInt(json, 'min_qty'),
      maxQty: readRequiredInt(json, 'max_qty'),
    );
  }
}

class DungeonRewards {
  const DungeonRewards({
    required this.firstClearXp,
    required this.repeatClearXp,
    required this.stardust,
    required this.guaranteedDrops,
    this.threeStarBonusDrops = const <String>[],
    this.materialDrops = const <MaterialDropRule>[],
  });

  final int firstClearXp;
  final int repeatClearXp;
  final int stardust;
  final List<String> guaranteedDrops;
  final List<String> threeStarBonusDrops;
  final List<MaterialDropRule> materialDrops;

  factory DungeonRewards.fromJson(Map<String, dynamic> json) {
    return DungeonRewards(
      firstClearXp: readRequiredInt(json, 'first_clear_xp'),
      repeatClearXp: readRequiredInt(json, 'repeat_clear_xp'),
      stardust: readRequiredInt(json, 'stardust'),
      guaranteedDrops: readRequiredStringList(json, 'guaranteed_drops'),
      threeStarBonusDrops:
          readOptionalStringList(json, 'three_star_bonus_drops'),
      materialDrops: List<MaterialDropRule>.unmodifiable(
        readOptionalMapList(json, 'material_drops')
            .map(MaterialDropRule.fromJson),
      ),
    );
  }
}

class GameModeConfig {
  const GameModeConfig({
    required this.kind,
    required this.arenaTheme,
    this.visualProp,
  });

  final String kind;
  final String arenaTheme;
  final MediaRef? visualProp;

  factory GameModeConfig.fromJson(Map<String, dynamic> json) {
    final propMap = readOptionalMap(json, 'visual_prop');
    return GameModeConfig(
      kind: readRequiredString(json, 'kind'),
      arenaTheme: readRequiredString(json, 'arena_theme'),
      visualProp: propMap == null ? null : MediaRef.fromJson(propMap),
    );
  }
}

class MapNode {
  const MapNode({
    required this.islandId,
    required this.xPct,
    required this.yPct,
    this.fogRadiusPct,
    this.icon,
    this.connectedDungeonIds = const <String>[],
  });

  final String islandId;
  final double xPct;
  final double yPct;
  final double? fogRadiusPct;
  final MediaRef? icon;
  final List<String> connectedDungeonIds;

  factory MapNode.fromJson(Map<String, dynamic> json) {
    final iconMap = readOptionalMap(json, 'icon');
    return MapNode(
      islandId: readRequiredString(json, 'island_id'),
      xPct: readRequiredDouble(json, 'x_pct'),
      yPct: readRequiredDouble(json, 'y_pct'),
      fogRadiusPct: readOptionalDouble(json, 'fog_radius_pct'),
      icon: iconMap == null ? null : MediaRef.fromJson(iconMap),
      connectedDungeonIds:
          readOptionalStringList(json, 'connected_dungeon_ids'),
    );
  }
}

class StoryTriggers {
  const StoryTriggers({
    this.beforeStoryId,
    this.victoryStoryId,
  });

  final String? beforeStoryId;
  final String? victoryStoryId;

  factory StoryTriggers.fromJson(Map<String, dynamic> json) {
    return StoryTriggers(
      beforeStoryId: readOptionalString(json, 'before_story_id'),
      victoryStoryId: readOptionalString(json, 'victory_story_id'),
    );
  }
}

class CompanionDialogue {
  const CompanionDialogue({
    required this.intro,
    required this.midCheer,
    required this.victory,
    required this.gentleRetry,
  });

  final VoiceScript intro;
  final VoiceScript midCheer;
  final VoiceScript victory;
  final VoiceScript gentleRetry;

  factory CompanionDialogue.fromJson(Map<String, dynamic> json) {
    return CompanionDialogue(
      intro: VoiceScript.fromJson(readRequiredMap(json, 'intro')),
      midCheer: VoiceScript.fromJson(readRequiredMap(json, 'mid_cheer')),
      victory: VoiceScript.fromJson(readRequiredMap(json, 'victory')),
      gentleRetry: VoiceScript.fromJson(readRequiredMap(json, 'gentle_retry')),
    );
  }
}

class Dungeon {
  const Dungeon({
    required this.dungeonId,
    required this.dungeonType,
    required this.title,
    required this.storyTheme,
    required this.grade,
    required this.semester,
    required this.subject,
    this.literacyDomain,
    this.unitId,
    required this.kpIds,
    required this.unlockRule,
    required this.recommendedMinutes,
    this.previewMaterialIds = const <String>[],
    this.videoIds = const <String>[],
    required this.challengeSource,
    this.bossConfig,
    required this.starRules,
    required this.rewards,
    this.gameMode,
    this.mapNode,
    this.storyTriggers,
    required this.companionDialogue,
  });

  final String dungeonId;
  final String dungeonType;
  final String title;
  final String storyTheme;
  final int grade;
  final String semester;
  final String subject;
  final String? literacyDomain;
  final String? unitId;
  final List<String> kpIds;
  final UnlockRule unlockRule;
  final int recommendedMinutes;
  final List<String> previewMaterialIds;
  final List<String> videoIds;
  final ChallengeSource challengeSource;
  final BossConfig? bossConfig;
  final StarRules starRules;
  final DungeonRewards rewards;
  final GameModeConfig? gameMode;
  final MapNode? mapNode;
  final StoryTriggers? storyTriggers;
  final CompanionDialogue companionDialogue;

  factory Dungeon.fromJson(Map<String, dynamic> json) {
    final bossMap = readOptionalMap(json, 'boss_config');
    final modeMap = readOptionalMap(json, 'game_mode');
    final nodeMap = readOptionalMap(json, 'map_node');
    final triggersMap = readOptionalMap(json, 'story_triggers');
    return Dungeon(
      dungeonId: readRequiredString(json, 'dungeon_id'),
      dungeonType: readRequiredString(json, 'dungeon_type'),
      title: readRequiredString(json, 'title'),
      storyTheme: readRequiredString(json, 'story_theme'),
      grade: readRequiredInt(json, 'grade'),
      semester: readRequiredString(json, 'semester'),
      subject: readRequiredString(json, 'subject'),
      literacyDomain: readOptionalString(json, 'literacy_domain'),
      unitId: readOptionalString(json, 'unit_id'),
      kpIds: readRequiredStringList(json, 'kp_ids'),
      unlockRule: UnlockRule.fromJson(readRequiredMap(json, 'unlock_rule')),
      recommendedMinutes: readRequiredInt(json, 'recommended_minutes'),
      previewMaterialIds: readOptionalStringList(json, 'preview_material_ids'),
      videoIds: readOptionalStringList(json, 'video_ids'),
      challengeSource:
          ChallengeSource.fromJson(readRequiredMap(json, 'challenge_source')),
      bossConfig: bossMap == null ? null : BossConfig.fromJson(bossMap),
      starRules: StarRules.fromJson(readRequiredMap(json, 'star_rules')),
      rewards: DungeonRewards.fromJson(readRequiredMap(json, 'rewards')),
      gameMode: modeMap == null ? null : GameModeConfig.fromJson(modeMap),
      mapNode: nodeMap == null ? null : MapNode.fromJson(nodeMap),
      storyTriggers:
          triggersMap == null ? null : StoryTriggers.fromJson(triggersMap),
      companionDialogue: CompanionDialogue.fromJson(
        readRequiredMap(json, 'companion_dialogue'),
      ),
    );
  }
}

class DungeonsDocument {
  const DungeonsDocument({
    required this.schemaVersion,
    required this.packId,
    required this.dungeons,
  });

  final String schemaVersion;
  final String packId;
  final List<Dungeon> dungeons;

  factory DungeonsDocument.fromJson(Map<String, dynamic> json) {
    return DungeonsDocument(
      schemaVersion: readRequiredString(json, 'schema_version'),
      packId: readRequiredString(json, 'pack_id'),
      dungeons: List<Dungeon>.unmodifiable(
        readRequiredMapList(json, 'dungeons').map(Dungeon.fromJson),
      ),
    );
  }
}
