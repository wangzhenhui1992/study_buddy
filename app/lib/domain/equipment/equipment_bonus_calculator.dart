import '../models/domain_entities.dart';
import '../pack_models/gamification_models.dart';

/// Alias matching `design.md` Decision 3 naming while keeping
/// [EquipmentBonusSummary] as the primary type.
typedef EffectiveEquipmentBonuses = EquipmentBonusSummary;

/// Immutable, globally capped summary of effective equipment, skill, and active
/// companion bonuses computed by [EquipmentBonusCalculator].
///
/// Child-safety & balance invariants (global hard caps):
/// - `freeL1Hint` in `0..1`
/// - `bossShieldPlusOne` in `0..1`
/// - `mistakeXpBoost` in `0.0..0.25`
/// - `stardustBonus` in `0.0..0.25`
/// - `companionBondBoost` in `0.0..0.25`
/// - `comboSparkleVisual` in `0..3`
/// - Zero equipment (`EquipmentBonusSummary.zero`) always allows fair 3-star clears.
class EquipmentBonusSummary {
  const EquipmentBonusSummary({
    this.freeL1Hint = 0,
    this.bossShieldPlusOne = 0,
    this.mistakeXpBoost = 0.0,
    this.stardustBonus = 0.0,
    this.companionBondBoost = 0.0,
    this.comboSparkleVisual = 0,
    this.materialDropBoost = false,
    this.slowVoiceEcho = false,
    this.equippedRewardIdsBySlot = const <String, String>{},
    this.activePetSkillCode,
  });

  static const EquipmentBonusSummary zero = EquipmentBonusSummary();

  final int freeL1Hint;
  final int bossShieldPlusOne;
  final double mistakeXpBoost;
  final double stardustBonus;
  final double companionBondBoost;
  final int comboSparkleVisual;
  final bool materialDropBoost;
  final bool slowVoiceEcho;

  /// Active equipped reward IDs keyed by slot (`head`, `cloak`, `weapon_tool`,
  /// `backpack`, and `pet_gear`).
  final Map<String, String> equippedRewardIdsBySlot;

  /// Active companion's declarative `pet_skill.skill_code`, if any.
  final String? activePetSkillCode;

  bool get hasFreeL1Hint => freeL1Hint > 0;
  bool get hasBossShield => bossShieldPlusOne > 0;
  bool get hasAnyBonus =>
      freeL1Hint > 0 ||
      bossShieldPlusOne > 0 ||
      mistakeXpBoost > 0 ||
      stardustBonus > 0 ||
      companionBondBoost > 0 ||
      comboSparkleVisual > 0 ||
      materialDropBoost ||
      slowVoiceEcho;

  /// Applies clamped [stardustBonus] to dungeon clear stardust.
  int applyStardustBonus(int baseStardust) {
    if (baseStardust <= 0) {
      return 0;
    }
    final safeBoost = _clampPercent(stardustBonus);
    return (baseStardust * (1.0 + safeBoost)).round();
  }

  /// Applies clamped [mistakeXpBoost] to mistake-clearing dungeon XP.
  int applyMistakeXpBonus(int baseXp) {
    if (baseXp <= 0) {
      return 0;
    }
    final safeBoost = _clampPercent(mistakeXpBoost);
    return (baseXp * (1.0 + safeBoost)).round();
  }

  /// Applies clamped [companionBondBoost] to companion bond gains (dungeon clear
  /// or treehouse feeding).
  int applyCompanionBondBonus(int baseBond) {
    if (baseBond <= 0) {
      return 0;
    }
    final safeBoost = _clampPercent(companionBondBoost);
    return (baseBond * (1.0 + safeBoost)).round();
  }

  /// Computes bond gain when feeding a snack in the treehouse
  /// (favorite snack base `+25`, other snack base `+15`, scaled by
  /// [companionBondBoost]).
  int computeSnackBondGain({required bool isFavorite}) {
    final baseBond = isFavorite
        ? EquipmentBonusCalculator.kFavoriteSnackBaseBond
        : EquipmentBonusCalculator.kNormalSnackBaseBond;
    return applyCompanionBondBonus(baseBond);
  }

  EquipmentBonusSummary copyWith({
    int? freeL1Hint,
    int? bossShieldPlusOne,
    double? mistakeXpBoost,
    double? stardustBonus,
    double? companionBondBoost,
    int? comboSparkleVisual,
    bool? materialDropBoost,
    bool? slowVoiceEcho,
    Map<String, String>? equippedRewardIdsBySlot,
    String? activePetSkillCode,
    bool clearActivePetSkillCode = false,
  }) {
    return EquipmentBonusSummary(
      freeL1Hint: freeL1Hint ?? this.freeL1Hint,
      bossShieldPlusOne: bossShieldPlusOne ?? this.bossShieldPlusOne,
      mistakeXpBoost: mistakeXpBoost ?? this.mistakeXpBoost,
      stardustBonus: stardustBonus ?? this.stardustBonus,
      companionBondBoost: companionBondBoost ?? this.companionBondBoost,
      comboSparkleVisual: comboSparkleVisual ?? this.comboSparkleVisual,
      materialDropBoost: materialDropBoost ?? this.materialDropBoost,
      slowVoiceEcho: slowVoiceEcho ?? this.slowVoiceEcho,
      equippedRewardIdsBySlot: equippedRewardIdsBySlot == null
          ? this.equippedRewardIdsBySlot
          : Map<String, String>.unmodifiable(equippedRewardIdsBySlot),
      activePetSkillCode: clearActivePetSkillCode
          ? null
          : (activePetSkillCode ?? this.activePetSkillCode),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is EquipmentBonusSummary &&
          freeL1Hint == other.freeL1Hint &&
          bossShieldPlusOne == other.bossShieldPlusOne &&
          mistakeXpBoost == other.mistakeXpBoost &&
          stardustBonus == other.stardustBonus &&
          companionBondBoost == other.companionBondBoost &&
          comboSparkleVisual == other.comboSparkleVisual &&
          materialDropBoost == other.materialDropBoost &&
          slowVoiceEcho == other.slowVoiceEcho &&
          activePetSkillCode == other.activePetSkillCode &&
          _mapEquals(equippedRewardIdsBySlot, other.equippedRewardIdsBySlot);

  @override
  int get hashCode => Object.hash(
        freeL1Hint,
        bossShieldPlusOne,
        mistakeXpBoost,
        stardustBonus,
        companionBondBoost,
        comboSparkleVisual,
        materialDropBoost,
        slowVoiceEcho,
        activePetSkillCode,
        Object.hashAllUnordered(
          equippedRewardIdsBySlot.entries.map((e) => Object.hash(e.key, e.value)),
        ),
      );

  @override
  String toString() => 'EquipmentBonusSummary('
      'freeL1Hint: $freeL1Hint, '
      'bossShieldPlusOne: $bossShieldPlusOne, '
      'mistakeXpBoost: $mistakeXpBoost, '
      'stardustBonus: $stardustBonus, '
      'companionBondBoost: $companionBondBoost, '
      'comboSparkleVisual: $comboSparkleVisual, '
      'materialDropBoost: $materialDropBoost, '
      'slowVoiceEcho: $slowVoiceEcho, '
      'equippedSlots: $equippedRewardIdsBySlot, '
      'activePetSkillCode: $activePetSkillCode)';
}

/// Pure-Dart aggregator computing effective learning-helper bonuses across:
/// 1. 4 hero equipment slots (`head`, `cloak`, `weapon_tool`, `backpack`)
///    persisted in `inventory_items.equipped_slot`.
/// 2. 1 active companion slot (`pet_gear`) persisted solely in
///    `companion_states.equipped_pet_gear_id`.
/// 3. Gentle upgrade-level scaling (`+0.02` per level above Lv.1 for percentage
///    bonuses, `+1` per level above Lv.1 for `combo_sparkle_visual`).
/// 4. Owned `skill` items in inventory (e.g. `rew.skill.leaf_shield`).
/// 5. Active companion's declarative `pet_skill`.
///
/// All totals are strictly clamped to global non-pay-to-win caps so equipment
/// never breaks balance and zero equipment always remains 100% 3-star clearable.
class EquipmentBonusCalculator {
  const EquipmentBonusCalculator();

  static const int kMaxFreeL1Hint = 1;
  static const int kMaxBossShieldPlusOne = 1;
  static const double kMaxMistakeXpBoost = 0.25;
  static const double kMaxStardustBonus = 0.25;
  static const double kMaxCompanionBondBoost = 0.25;
  static const int kMaxComboSparkleVisual = 3;

  static const double kUpgradePercentStep = 0.02;
  static const int kUpgradeSparkleStep = 1;
  static const double kSkillMistakeXpDefaultBoost = 0.20;

  static const int kFavoriteSnackBaseBond = 25;
  static const int kNormalSnackBaseBond = 15;

  static const Set<String> kHeroEquipmentSlots = <String>{
    'head',
    'cloak',
    'weapon_tool',
    'backpack',
  };
  static const String kPetGearSlot = 'pet_gear';
  static const Set<String> kAllEquipmentSlots = <String>{
    'head',
    'cloak',
    'weapon_tool',
    'backpack',
    'pet_gear',
  };

  /// Computes globally capped effective bonuses from current inventory, active
  /// companion state/definition, and declarative reward catalog.
  EquipmentBonusSummary compute({
    required List<InventoryItemRecord> inventory,
    required Map<String, RewardItem> rewardsById,
    CompanionStateRecord? activeCompanionState,
    CompanionDefinition? activeCompanionDefinition,
  }) {
    final inventoryByRewardId = <String, InventoryItemRecord>{};
    for (final item in inventory) {
      inventoryByRewardId[item.rewardId] = item;
    }

    var freeL1Hint = 0;
    var bossShieldPlusOne = 0;
    var mistakeXpBoost = 0.0;
    var stardustBonus = 0.0;
    var companionBondBoost = 0.0;
    var comboSparkleVisual = 0;
    var materialDropBoost = false;
    var slowVoiceEcho = false;

    void applyEquipmentStatBonuses(
      EquipmentConfig config,
      int rawUpgradeLevel,
    ) {
      final maxLv = config.maxUpgradeLevel < 1 ? 1 : config.maxUpgradeLevel;
      final clampedLevel = rawUpgradeLevel.clamp(1, maxLv);
      final extraLevels = clampedLevel - 1;

      for (final bonus in config.statBonuses) {
        if (bonus.value <= 0) {
          continue;
        }
        switch (bonus.code) {
          case 'free_l1_hint':
            freeL1Hint += bonus.value.round();
            break;
          case 'boss_shield_plus_one':
            bossShieldPlusOne += bonus.value.round();
            break;
          case 'mistake_xp_boost':
            mistakeXpBoost += bonus.value + (extraLevels * kUpgradePercentStep);
            break;
          case 'stardust_bonus':
            stardustBonus += bonus.value + (extraLevels * kUpgradePercentStep);
            break;
          case 'companion_bond_boost':
            companionBondBoost +=
                bonus.value + (extraLevels * kUpgradePercentStep);
            break;
          case 'combo_sparkle_visual':
            comboSparkleVisual +=
                bonus.value.round() + (extraLevels * kUpgradeSparkleStep);
            break;
          default:
            break;
        }
      }
    }

    // 1) Resolve 4 hero equipment slots strictly from `inventory_items.equipped_slot`
    //    (at most 1 active item per hero slot; `pet_gear` is intentionally ignored here).
    final selectedHeroBySlot = <String, InventoryItemRecord>{};
    for (final item in inventory) {
      if (item.quantity <= 0) {
        continue;
      }
      final slot = item.equippedSlot;
      if (slot == null || !kHeroEquipmentSlots.contains(slot)) {
        continue;
      }
      final reward = rewardsById[item.rewardId];
      final config = reward?.equipmentConfig;
      if (reward == null ||
          reward.category != 'equipment' ||
          config == null ||
          config.slot != slot) {
        continue;
      }
      final existing = selectedHeroBySlot[slot];
      if (existing == null ||
          item.updatedAt > existing.updatedAt ||
          (item.updatedAt == existing.updatedAt &&
              item.rewardId.compareTo(existing.rewardId) < 0)) {
        selectedHeroBySlot[slot] = item;
      }
    }

    final equippedSlots = <String, String>{};
    for (final entry in selectedHeroBySlot.entries) {
      final reward = rewardsById[entry.value.rewardId]!;
      equippedSlots[entry.key] = entry.value.rewardId;
      applyEquipmentStatBonuses(
        reward.equipmentConfig!,
        entry.value.upgradeLevel,
      );
    }

    // 2) Resolve active companion's `pet_gear` strictly from
    //    `companion_states.equipped_pet_gear_id`.
    final petGearId = activeCompanionState?.equippedPetGearId;
    final companionAllowsPetGear = activeCompanionDefinition == null ||
        activeCompanionDefinition.allowedGearSlot == null ||
        activeCompanionDefinition.allowedGearSlot == kPetGearSlot;
    if (petGearId != null && companionAllowsPetGear) {
      final petGearInv = inventoryByRewardId[petGearId];
      final petGearReward = rewardsById[petGearId];
      final petGearConfig = petGearReward?.equipmentConfig;
      if (petGearInv != null &&
          petGearInv.quantity > 0 &&
          petGearReward != null &&
          petGearReward.category == 'equipment' &&
          petGearConfig != null &&
          petGearConfig.slot == kPetGearSlot) {
        equippedSlots[kPetGearSlot] = petGearId;
        applyEquipmentStatBonuses(petGearConfig, petGearInv.upgradeLevel);
      }
    }

    // 3) Apply owned `skill` rewards (e.g. `rew.skill.leaf_shield`).
    for (final item in inventory) {
      if (item.quantity <= 0) {
        continue;
      }
      final reward = rewardsById[item.rewardId];
      final skillEffect = reward?.skillEffect;
      if (reward == null || reward.category != 'skill' || skillEffect == null) {
        continue;
      }
      switch (skillEffect.effectCode) {
        case 'free_l1_hint':
          freeL1Hint += skillEffect.usesPerDungeon;
          break;
        case 'boss_shield_plus_one':
          bossShieldPlusOne += skillEffect.usesPerDungeon;
          break;
        case 'mistake_xp_boost':
          mistakeXpBoost += kSkillMistakeXpDefaultBoost;
          break;
        default:
          break;
      }
    }

    // 4) Apply active companion's declarative `pet_skill`.
    final petSkillCode = activeCompanionDefinition?.petSkill?.skillCode;
    switch (petSkillCode) {
      case 'material_drop_boost':
        materialDropBoost = true;
        break;
      case 'free_l1_hint':
        freeL1Hint += 1;
        break;
      case 'slow_voice_echo':
        slowVoiceEcho = true;
        break;
      case 'boss_shield_plus_one':
        bossShieldPlusOne += 1;
        break;
      default:
        break;
    }

    return EquipmentBonusSummary(
      freeL1Hint: freeL1Hint.clamp(0, kMaxFreeL1Hint),
      bossShieldPlusOne: bossShieldPlusOne.clamp(0, kMaxBossShieldPlusOne),
      mistakeXpBoost: _clampPercent(mistakeXpBoost, max: kMaxMistakeXpBoost),
      stardustBonus: _clampPercent(stardustBonus, max: kMaxStardustBonus),
      companionBondBoost:
          _clampPercent(companionBondBoost, max: kMaxCompanionBondBoost),
      comboSparkleVisual: comboSparkleVisual.clamp(0, kMaxComboSparkleVisual),
      materialDropBoost: materialDropBoost,
      slowVoiceEcho: slowVoiceEcho,
      equippedRewardIdsBySlot: Map<String, String>.unmodifiable(equippedSlots),
      activePetSkillCode: petSkillCode,
    );
  }

  /// Computes a single equipment item's effective stats at [upgradeLevel] for
  /// forge upgrade preview or treehouse slot inspection.
  EquipmentBonusSummary computeItemPreview({
    required RewardItem reward,
    int upgradeLevel = 1,
  }) {
    final config = reward.equipmentConfig;
    if (reward.category != 'equipment' || config == null) {
      return EquipmentBonusSummary.zero;
    }
    final isPetGear = config.slot == kPetGearSlot;
    final dummyInv = InventoryItemRecord(
      profileId: '_preview_',
      rewardId: reward.rewardId,
      category: reward.category,
      quantity: 1,
      upgradeLevel: upgradeLevel,
      equippedSlot: isPetGear ? null : config.slot,
      unlockedAt: 0,
      updatedAt: 0,
    );
    final dummyComp = isPetGear
        ? CompanionStateRecord(
            profileId: '_preview_',
            companionId: '_preview_',
            equippedPetGearId: reward.rewardId,
            unlockedAt: 0,
            updatedAt: 0,
          )
        : null;
    return compute(
      inventory: <InventoryItemRecord>[dummyInv],
      rewardsById: <String, RewardItem>{reward.rewardId: reward},
      activeCompanionState: dummyComp,
    );
  }
}

double _clampPercent(double value, {double max = 0.25}) {
  if (value <= 0.0) {
    return 0.0;
  }
  final clamped = value > max ? max : value;
  return (clamped * 10000).round() / 10000.0;
}

bool _mapEquals<K, V>(Map<K, V> a, Map<K, V> b) {
  if (a.length != b.length) {
    return false;
  }
  for (final entry in a.entries) {
    if (!b.containsKey(entry.key) || b[entry.key] != entry.value) {
      return false;
    }
  }
  return true;
}
