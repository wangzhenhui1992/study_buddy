import '../models/domain_entities.dart';
import '../pack_models/gamification_models.dart';

class AvatarXpUpdate {
  const AvatarXpUpdate({
    required this.profile,
    required this.appliedXp,
    required this.previousLevel,
    required this.newLevel,
    required this.previousStage,
    required this.newStage,
    required this.xpToNextLevel,
  });

  final ChildProfile profile;
  final int appliedXp;
  final int previousLevel;
  final int newLevel;
  final GrowthStage? previousStage;
  final GrowthStage? newStage;
  final int xpToNextLevel;

  int get levelsGained => newLevel - previousLevel;
  bool get leveledUp => levelsGained > 0;
  bool get stageChanged => previousStage?.stageId != newStage?.stageId;
}

class CompanionBondUpdate {
  const CompanionBondUpdate({
    required this.state,
    required this.appliedBondDelta,
    required this.previousStage,
    required this.newStage,
    required this.currentEvolution,
  });

  final CompanionStateRecord state;
  final int appliedBondDelta;
  final int previousStage;
  final int newStage;
  final CompanionEvolutionStage? currentEvolution;

  bool get evolved => newStage > previousStage;
}

/// Pure-Dart, non-punitive avatar & companion growth engine.
///
/// Key child-safe invariants:
/// - XP curve: `xpToNextLevel(L) = 100 + (L - 1) * 40`
/// - XP, stardust, material quantities, and companion bond NEVER go negative.
/// - Avatar level and companion bond/evolution stage NEVER downgrade.
class AvatarGrowthCalculator {
  const AvatarGrowthCalculator();

  /// Required XP to advance from [level] to `level + 1`.
  int xpToNextLevel(int level) {
    final safeLevel = level < 1 ? 1 : level;
    return 100 + (safeLevel - 1) * 40;
  }

  /// Resolves the declarative [GrowthStage] matching [level].
  GrowthStage? stageForLevel(int level, List<GrowthStage> stages) {
    if (stages.isEmpty) {
      return null;
    }
    final safeLevel = level < 1 ? 1 : level;
    for (final stage in stages) {
      if (safeLevel >= stage.minLevel && safeLevel <= stage.maxLevel) {
        return stage;
      }
    }
    final sorted = List<GrowthStage>.from(stages)
      ..sort((a, b) => a.minLevel.compareTo(b.minLevel));
    if (safeLevel < sorted.first.minLevel) {
      return sorted.first;
    }
    return sorted.last;
  }

  /// Applies [xpDelta] immutably, supporting multi-level jumps and clamping
  /// negative deltas to `0`.
  AvatarXpUpdate applyXp({
    required ChildProfile profile,
    required int xpDelta,
    required List<GrowthStage> growthStages,
    int? nowMs,
  }) {
    final effectiveDelta = xpDelta < 0 ? 0 : xpDelta;
    final previousLevel = profile.level < 1 ? 1 : profile.level;
    final previousStage = stageForLevel(previousLevel, growthStages);

    var level = previousLevel;
    var xp = (profile.xp < 0 ? 0 : profile.xp) + effectiveDelta;

    while (xp >= xpToNextLevel(level)) {
      xp -= xpToNextLevel(level);
      level += 1;
    }

    final updatedProfile = profile.copyWith(
      level: level,
      xp: xp,
      updatedAt: nowMs ?? profile.updatedAt,
    );

    return AvatarXpUpdate(
      profile: updatedProfile,
      appliedXp: effectiveDelta,
      previousLevel: previousLevel,
      newLevel: level,
      previousStage: previousStage,
      newStage: stageForLevel(level, growthStages),
      xpToNextLevel: xpToNextLevel(level),
    );
  }

  /// Applies a stardust balance change immutably, clamping final balance >= 0.
  ChildProfile applyStardust({
    required ChildProfile profile,
    required int delta,
    int? nowMs,
  }) {
    final current = profile.stardust < 0 ? 0 : profile.stardust;
    final nextBalance = current + delta;
    return profile.copyWith(
      stardust: nextBalance < 0 ? 0 : nextBalance,
      updatedAt: nowMs ?? profile.updatedAt,
    );
  }

  /// Applies an inventory/material quantity change immutably, clamping >= 0.
  InventoryItemRecord applyItemQuantity({
    required InventoryItemRecord item,
    required int delta,
    int? nowMs,
  }) {
    final current = item.quantity < 0 ? 0 : item.quantity;
    final nextQty = current + delta;
    return item.copyWith(
      quantity: nextQty < 0 ? 0 : nextQty,
      updatedAt: nowMs ?? item.updatedAt,
    );
  }

  /// Resolves the highest [CompanionEvolutionStage] unlocked by [bondPoints].
  CompanionEvolutionStage? evolutionStageForBond({
    required int bondPoints,
    required List<CompanionEvolutionStage> evolutionStages,
  }) {
    if (evolutionStages.isEmpty) {
      return null;
    }
    final safeBond = bondPoints < 0 ? 0 : bondPoints;
    final sorted = List<CompanionEvolutionStage>.from(evolutionStages)
      ..sort((a, b) => a.minBondPoints.compareTo(b.minBondPoints));

    CompanionEvolutionStage matched = sorted.first;
    for (final stage in sorted) {
      if (safeBond >= stage.minBondPoints) {
        matched = stage;
      }
    }
    return matched;
  }

  /// Applies [bondDelta] to a companion immutably. Negative deltas are clamped
  /// to `0` and evolution stages never regress.
  CompanionBondUpdate applyCompanionBond({
    required CompanionStateRecord state,
    required int bondDelta,
    required CompanionDefinition companion,
    int? nowMs,
  }) {
    final effectiveDelta = bondDelta < 0 ? 0 : bondDelta;
    final currentBond = state.bondPoints < 0 ? 0 : state.bondPoints;
    final newBond = currentBond + effectiveDelta;
    final previousStage = state.evolutionStage < 1 ? 1 : state.evolutionStage;

    final evo = evolutionStageForBond(
      bondPoints: newBond,
      evolutionStages: companion.evolutionStages,
    );
    final candidateStage = evo?.stage ?? previousStage;
    final finalStage =
        candidateStage < previousStage ? previousStage : candidateStage;

    final updated = state.copyWith(
      bondPoints: newBond,
      evolutionStage: finalStage,
      updatedAt: nowMs ?? state.updatedAt,
    );

    return CompanionBondUpdate(
      state: updated,
      appliedBondDelta: effectiveDelta,
      previousStage: previousStage,
      newStage: finalStage,
      currentEvolution: evo,
    );
  }
}
