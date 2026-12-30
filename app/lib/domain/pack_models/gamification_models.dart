import 'common_models.dart';

class GrowthStage {
  const GrowthStage({
    required this.stageId,
    required this.title,
    required this.minLevel,
    required this.maxLevel,
    required this.description,
    required this.visual,
  });

  final String stageId;
  final String title;
  final int minLevel;
  final int maxLevel;
  final String description;
  final MediaRef visual;

  factory GrowthStage.fromJson(Map<String, dynamic> json) {
    return GrowthStage(
      stageId: readRequiredString(json, 'stage_id'),
      title: readRequiredString(json, 'title'),
      minLevel: readRequiredInt(json, 'min_level'),
      maxLevel: readRequiredInt(json, 'max_level'),
      description: readRequiredString(json, 'description'),
      visual: MediaRef.fromJson(readRequiredMap(json, 'visual')),
    );
  }
}

class CompanionEvolutionStage {
  const CompanionEvolutionStage({
    required this.stage,
    required this.title,
    required this.minBondPoints,
    required this.visual,
  });

  final int stage;
  final String title;
  final int minBondPoints;
  final MediaRef visual;

  factory CompanionEvolutionStage.fromJson(Map<String, dynamic> json) {
    return CompanionEvolutionStage(
      stage: readRequiredInt(json, 'stage'),
      title: readRequiredString(json, 'title'),
      minBondPoints: readRequiredInt(json, 'min_bond_points'),
      visual: MediaRef.fromJson(readRequiredMap(json, 'visual')),
    );
  }
}

class PetSkill {
  const PetSkill({
    required this.skillCode,
    required this.name,
    required this.description,
  });

  final String skillCode;
  final String name;
  final String description;

  factory PetSkill.fromJson(Map<String, dynamic> json) {
    return PetSkill(
      skillCode: readRequiredString(json, 'skill_code'),
      name: readRequiredString(json, 'name'),
      description: readRequiredString(json, 'description'),
    );
  }
}

class PetInteractions {
  const PetInteractions({
    required this.petTap,
    required this.feedSnack,
    required this.equipGear,
  });

  final VoiceScript petTap;
  final VoiceScript feedSnack;
  final VoiceScript equipGear;

  factory PetInteractions.fromJson(Map<String, dynamic> json) {
    return PetInteractions(
      petTap: VoiceScript.fromJson(readRequiredMap(json, 'pet_tap')),
      feedSnack: VoiceScript.fromJson(readRequiredMap(json, 'feed_snack')),
      equipGear: VoiceScript.fromJson(readRequiredMap(json, 'equip_gear')),
    );
  }
}

class CompanionDefinition {
  const CompanionDefinition({
    required this.companionId,
    required this.name,
    required this.species,
    required this.personality,
    required this.starterAvailable,
    required this.visual,
    required this.favoriteSnacks,
    required this.greetingVoice,
    this.evolutionStages = const <CompanionEvolutionStage>[],
    this.petSkill,
    this.allowedGearSlot,
    this.petInteractions,
  });

  final String companionId;
  final String name;
  final String species;
  final String personality;
  final bool starterAvailable;
  final MediaRef visual;
  final List<String> favoriteSnacks;
  final VoiceScript greetingVoice;
  final List<CompanionEvolutionStage> evolutionStages;
  final PetSkill? petSkill;
  final String? allowedGearSlot;
  final PetInteractions? petInteractions;

  factory CompanionDefinition.fromJson(Map<String, dynamic> json) {
    final skillMap = readOptionalMap(json, 'pet_skill');
    final interactionsMap = readOptionalMap(json, 'pet_interactions');
    return CompanionDefinition(
      companionId: readRequiredString(json, 'companion_id'),
      name: readRequiredString(json, 'name'),
      species: readRequiredString(json, 'species'),
      personality: readRequiredString(json, 'personality'),
      starterAvailable: readRequiredBool(json, 'starter_available'),
      visual: MediaRef.fromJson(readRequiredMap(json, 'visual')),
      favoriteSnacks: readRequiredStringList(json, 'favorite_snacks'),
      greetingVoice:
          VoiceScript.fromJson(readRequiredMap(json, 'greeting_voice')),
      evolutionStages: List<CompanionEvolutionStage>.unmodifiable(
        readOptionalMapList(json, 'evolution_stages')
            .map(CompanionEvolutionStage.fromJson),
      ),
      petSkill: skillMap == null ? null : PetSkill.fromJson(skillMap),
      allowedGearSlot: readOptionalString(json, 'allowed_gear_slot'),
      petInteractions: interactionsMap == null
          ? null
          : PetInteractions.fromJson(interactionsMap),
    );
  }
}

class SkillEffect {
  const SkillEffect({
    required this.effectCode,
    required this.usesPerDungeon,
  });

  final String effectCode;
  final int usesPerDungeon;

  factory SkillEffect.fromJson(Map<String, dynamic> json) {
    return SkillEffect(
      effectCode: readRequiredString(json, 'effect_code'),
      usesPerDungeon: readRequiredInt(json, 'uses_per_dungeon'),
    );
  }
}

class EquipmentStatBonus {
  const EquipmentStatBonus({
    required this.code,
    required this.value,
  });

  final String code;
  final double value;

  factory EquipmentStatBonus.fromJson(Map<String, dynamic> json) {
    return EquipmentStatBonus(
      code: readRequiredString(json, 'code'),
      value: readRequiredDouble(json, 'value'),
    );
  }
}

class EquipmentConfig {
  const EquipmentConfig({
    required this.slot,
    required this.rarity,
    required this.maxUpgradeLevel,
    required this.statBonuses,
  });

  final String slot;
  final String rarity;
  final int maxUpgradeLevel;
  final List<EquipmentStatBonus> statBonuses;

  factory EquipmentConfig.fromJson(Map<String, dynamic> json) {
    return EquipmentConfig(
      slot: readRequiredString(json, 'slot'),
      rarity: readRequiredString(json, 'rarity'),
      maxUpgradeLevel: readRequiredInt(json, 'max_upgrade_level'),
      statBonuses: List<EquipmentStatBonus>.unmodifiable(
        readRequiredMapList(json, 'stat_bonuses')
            .map(EquipmentStatBonus.fromJson),
      ),
    );
  }
}

class RewardItem {
  const RewardItem({
    required this.rewardId,
    required this.category,
    required this.name,
    required this.description,
    required this.unlockSource,
    this.stardustCost,
    this.skillEffect,
    this.equipmentConfig,
    this.treehouseSlot,
    required this.visual,
  });

  final String rewardId;
  final String category;
  final String name;
  final String description;
  final String unlockSource;
  final int? stardustCost;
  final SkillEffect? skillEffect;
  final EquipmentConfig? equipmentConfig;
  final String? treehouseSlot;
  final MediaRef visual;

  factory RewardItem.fromJson(Map<String, dynamic> json) {
    final skillMap = readOptionalMap(json, 'skill_effect');
    final equipMap = readOptionalMap(json, 'equipment_config');
    return RewardItem(
      rewardId: readRequiredString(json, 'reward_id'),
      category: readRequiredString(json, 'category'),
      name: readRequiredString(json, 'name'),
      description: readRequiredString(json, 'description'),
      unlockSource: readRequiredString(json, 'unlock_source'),
      stardustCost: readOptionalInt(json, 'stardust_cost'),
      skillEffect: skillMap == null ? null : SkillEffect.fromJson(skillMap),
      equipmentConfig:
          equipMap == null ? null : EquipmentConfig.fromJson(equipMap),
      treehouseSlot: readOptionalString(json, 'treehouse_slot'),
      visual: MediaRef.fromJson(readRequiredMap(json, 'visual')),
    );
  }
}

class QuestTemplate {
  const QuestTemplate({
    required this.templateId,
    required this.cadence,
    required this.title,
    required this.kidPrompt,
    required this.triggerScenario,
    this.subjectFilter,
    required this.targetCount,
    required this.xpReward,
    required this.stardustReward,
    this.bonusRewardId,
  });

  final String templateId;
  final String cadence;
  final String title;
  final VoiceScript kidPrompt;
  final String triggerScenario;
  final String? subjectFilter;
  final int targetCount;
  final int xpReward;
  final int stardustReward;
  final String? bonusRewardId;

  factory QuestTemplate.fromJson(Map<String, dynamic> json) {
    return QuestTemplate(
      templateId: readRequiredString(json, 'template_id'),
      cadence: readRequiredString(json, 'cadence'),
      title: readRequiredString(json, 'title'),
      kidPrompt: VoiceScript.fromJson(readRequiredMap(json, 'kid_prompt')),
      triggerScenario: readRequiredString(json, 'trigger_scenario'),
      subjectFilter: readOptionalString(json, 'subject_filter'),
      targetCount: readRequiredInt(json, 'target_count'),
      xpReward: readRequiredInt(json, 'xp_reward'),
      stardustReward: readRequiredInt(json, 'stardust_reward'),
      bonusRewardId: readOptionalString(json, 'bonus_reward_id'),
    );
  }
}

class GamificationCatalogDocument {
  const GamificationCatalogDocument({
    required this.schemaVersion,
    required this.packId,
    required this.growthStages,
    required this.companions,
    required this.rewards,
    required this.questTemplates,
  });

  final String schemaVersion;
  final String packId;
  final List<GrowthStage> growthStages;
  final List<CompanionDefinition> companions;
  final List<RewardItem> rewards;
  final List<QuestTemplate> questTemplates;

  factory GamificationCatalogDocument.fromJson(Map<String, dynamic> json) {
    return GamificationCatalogDocument(
      schemaVersion: readRequiredString(json, 'schema_version'),
      packId: readRequiredString(json, 'pack_id'),
      growthStages: List<GrowthStage>.unmodifiable(
        readRequiredMapList(json, 'growth_stages').map(GrowthStage.fromJson),
      ),
      companions: List<CompanionDefinition>.unmodifiable(
        readRequiredMapList(json, 'companions')
            .map(CompanionDefinition.fromJson),
      ),
      rewards: List<RewardItem>.unmodifiable(
        readRequiredMapList(json, 'rewards').map(RewardItem.fromJson),
      ),
      questTemplates: List<QuestTemplate>.unmodifiable(
        readRequiredMapList(json, 'quest_templates')
            .map(QuestTemplate.fromJson),
      ),
    );
  }
}
