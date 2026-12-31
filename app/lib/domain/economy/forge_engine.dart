import '../models/domain_entities.dart';
import '../pack_models/gamification_models.dart';
import '../pack_models/shop_forge_models.dart';
import '../repositories/game_storage_bundle.dart';

/// Thrown when a forge configuration or recipe violates a hard child-safety
/// invariant (such as `guaranteed_success != true`, negative costs, or
/// unsupported recipe types).
class ForgeSafetyException implements Exception {
  const ForgeSafetyException(this.message, {this.recipeId});

  final String message;
  final String? recipeId;

  @override
  String toString() => recipeId == null
      ? 'ForgeSafetyException: $message'
      : 'ForgeSafetyException ($recipeId): $message';
}

/// Reason why a [ForgeRecipe] cannot currently be executed.
enum ForgeBlockReason {
  none,
  unknownOutputReward,
  alreadyOwned,
  targetNotOwned,
  invalidUpgradeTarget,
  alreadyMaxLevel,
  alreadyAtOrAboveTargetLevel,
  levelTooLow,
  insufficientStardust,
  insufficientMaterials,
}

/// Immutable per-ingredient inventory check for a [ForgeRecipe].
class ForgeIngredientStatus {
  const ForgeIngredientStatus({
    required this.rewardId,
    required this.requiredQty,
    required this.ownedQty,
  });

  final String rewardId;
  final int requiredQty;
  final int ownedQty;

  int get missingQty => ownedQty >= requiredQty ? 0 : requiredQty - ownedQty;
  bool get isSatisfied => ownedQty >= requiredQty;
}

/// Immutable validated execution plan produced by [ForgeEngine] that converts
/// directly to a [ForgeTransactionRequest] for atomic persistence.
class ForgeCraftPlan {
  const ForgeCraftPlan({
    required this.recipeId,
    required this.recipeType,
    required this.stardustCost,
    required this.consumedIngredients,
    required this.outputRewardId,
    required this.outputCategory,
    required this.outputQuantity,
    this.targetUpgradeLevel,
    required this.hammerTaps,
  });

  final String recipeId;
  final String recipeType;
  final int stardustCost;
  final Map<String, int> consumedIngredients;
  final String outputRewardId;
  final String outputCategory;
  final int outputQuantity;
  final int? targetUpgradeLevel;
  final int hammerTaps;

  /// Converts this validated plan into an atomic storage transaction request.
  ForgeTransactionRequest toTransactionRequest({
    required String profileId,
    required int nowMs,
  }) {
    return ForgeTransactionRequest(
      profileId: profileId,
      recipeId: recipeId,
      recipeType: recipeType,
      stardustCost: stardustCost,
      consumedIngredients: consumedIngredients,
      outputRewardId: outputRewardId,
      outputCategory: outputCategory,
      outputQuantity: outputQuantity,
      targetUpgradeLevel: targetUpgradeLevel,
      nowMs: nowMs,
    );
  }
}

/// Immutable evaluation result for a single [ForgeRecipe].
class ForgeEvaluation {
  const ForgeEvaluation({
    required this.recipe,
    required this.outputReward,
    required this.canExecute,
    required this.blockReason,
    required this.friendlyMessage,
    required this.stardustShortfall,
    required this.ingredientStatuses,
    required this.missingIngredients,
    this.currentUpgradeLevel,
    this.targetUpgradeLevel,
    this.plan,
  });

  final ForgeRecipe recipe;
  final RewardItem? outputReward;
  final bool canExecute;
  final ForgeBlockReason blockReason;
  final String friendlyMessage;
  final int stardustShortfall;
  final List<ForgeIngredientStatus> ingredientStatuses;
  final Map<String, int> missingIngredients;
  final int? currentUpgradeLevel;
  final int? targetUpgradeLevel;
  final ForgeCraftPlan? plan;
}

/// Immutable output of pure-Dart [ForgeEngine.execute], carrying both the
/// storage [transactionRequest] and updated in-memory copies for headless
/// simulation and unit testing.
class ForgeExecutionResult {
  const ForgeExecutionResult({
    required this.succeeded,
    required this.evaluation,
    required this.updatedProfile,
    required this.updatedInventoryByRewardId,
    this.plan,
    this.transactionRequest,
  });

  final bool succeeded;
  final ForgeEvaluation evaluation;
  final ChildProfile updatedProfile;
  final Map<String, InventoryItemRecord> updatedInventoryByRewardId;
  final ForgeCraftPlan? plan;
  final ForgeTransactionRequest? transactionRequest;
}

/// Pure-Dart 100%-guaranteed-success Starlight Forge engine supporting
/// `craft`, `upgrade`, and `synthesize` modes aligned with
/// `content-spec/schemas/shop-forge.schema.json#forge`.
///
/// Hard child-safety invariant:
/// - Every recipe MUST declare `guaranteed_success == true`; any non-compliant
///   recipe immediately throws [ForgeSafetyException] with zero mutation.
class ForgeEngine {
  const ForgeEngine();

  static const Set<String> kSupportedRecipeTypes = <String>{
    'craft',
    'upgrade',
    'synthesize',
  };

  /// Durable unique reward categories that should not be crafted twice once
  /// owned (prevents children from accidentally wasting materials).
  static const Set<String> kUniqueDurableCategories = <String>{
    'equipment',
    'room_decor',
    'outfit',
    'badge',
    'title',
    'skill',
  };

  static const int kDefaultHammerTaps = 3;

  /// Validates the entire declarative [ForgeConfig] against child-safety rules.
  void validateForgeConfig(ForgeConfig forge) {
    if (forge.hammerTaps < 1) {
      throw ForgeSafetyException(
        'Invalid hammer_taps (${forge.hammerTaps}); must be >= 1',
      );
    }
    for (final recipe in forge.recipes) {
      assertRecipeSafe(recipe);
    }
  }

  /// Hard child-safety guard verifying a single [ForgeRecipe].
  void assertRecipeSafe(ForgeRecipe recipe) {
    if (!recipe.guaranteedSuccess) {
      throw ForgeSafetyException(
        'Child-safety violation: forge recipe must have guaranteed_success == true '
        '(zero failure/breaking allowed).',
        recipeId: recipe.recipeId,
      );
    }
    if (!kSupportedRecipeTypes.contains(recipe.recipeType)) {
      throw ForgeSafetyException(
        'Unsupported forge recipe_type "${recipe.recipeType}".',
        recipeId: recipe.recipeId,
      );
    }
    if (recipe.stardustCost < 0) {
      throw ForgeSafetyException(
        'Invalid negative stardust_cost (${recipe.stardustCost}).',
        recipeId: recipe.recipeId,
      );
    }
    if (recipe.ingredients.isEmpty) {
      throw ForgeSafetyException(
        'Forge recipe must declare at least 1 ingredient.',
        recipeId: recipe.recipeId,
      );
    }
    for (final ingredient in recipe.ingredients) {
      if (ingredient.quantity <= 0) {
        throw ForgeSafetyException(
          'Invalid non-positive ingredient quantity (${ingredient.quantity}) '
          'for ${ingredient.rewardId}.',
          recipeId: recipe.recipeId,
        );
      }
    }
    if (recipe.output.quantity <= 0) {
      throw ForgeSafetyException(
        'Invalid non-positive output quantity (${recipe.output.quantity}).',
        recipeId: recipe.recipeId,
      );
    }
  }

  /// Evaluates all recipes in [forge] after validating config safety.
  List<ForgeEvaluation> evaluateAll({
    required ForgeConfig forge,
    required ChildProfile profile,
    required Map<String, InventoryItemRecord> inventoryByRewardId,
    required Map<String, RewardItem> rewardsById,
  }) {
    validateForgeConfig(forge);
    return List<ForgeEvaluation>.unmodifiable(
      forge.recipes.map(
        (recipe) => evaluate(
          recipe: recipe,
          profile: profile,
          inventoryByRewardId: inventoryByRewardId,
          rewardsById: rewardsById,
          hammerTaps: forge.hammerTaps,
        ),
      ),
    );
  }

  /// Evaluates whether [recipe] can currently be crafted, upgraded, or
  /// synthesized, returning a [ForgeCraftPlan] when executable.
  ///
  /// Throws [ForgeSafetyException] immediately if [recipe] violates child-safety
  /// invariants (`guaranteed_success != true`, negative cost, etc.).
  ForgeEvaluation evaluate({
    required ForgeRecipe recipe,
    required ChildProfile profile,
    required Map<String, InventoryItemRecord> inventoryByRewardId,
    required Map<String, RewardItem> rewardsById,
    int hammerTaps = kDefaultHammerTaps,
  }) {
    assertRecipeSafe(recipe);

    final outputReward = rewardsById[recipe.output.rewardId];
    final existingOutput = inventoryByRewardId[recipe.output.rewardId];
    final ownedOutputQty = existingOutput?.quantity ?? 0;

    // Aggregate required ingredients (handles duplicate reward_id entries safely).
    final requiredIngredients = <String, int>{};
    for (final ing in recipe.ingredients) {
      requiredIngredients[ing.rewardId] =
          (requiredIngredients[ing.rewardId] ?? 0) + ing.quantity;
    }

    final ingredientStatuses = <ForgeIngredientStatus>[];
    final missingIngredients = <String, int>{};
    for (final entry in requiredIngredients.entries) {
      final owned = inventoryByRewardId[entry.key]?.quantity ?? 0;
      final status = ForgeIngredientStatus(
        rewardId: entry.key,
        requiredQty: entry.value,
        ownedQty: owned,
      );
      ingredientStatuses.add(status);
      if (!status.isSatisfied) {
        missingIngredients[entry.key] = status.missingQty;
      }
    }

    final currentStardust = profile.stardust < 0 ? 0 : profile.stardust;
    final stardustShortfall = currentStardust >= recipe.stardustCost
        ? 0
        : recipe.stardustCost - currentStardust;

    final int? currentUpgradeLevel =
        ownedOutputQty > 0 ? existingOutput!.upgradeLevel : null;
    final int? targetUpgradeLevel =
        recipe.recipeType == 'upgrade' ? recipe.output.targetLevel : null;

    ForgeBlockReason blockReason = ForgeBlockReason.none;
    String friendlyMessage = '材料齐全，敲锤 100% 必定成功！';

    if (outputReward == null) {
      blockReason = ForgeBlockReason.unknownOutputReward;
      friendlyMessage = '配方产出物品暂未在当前内容包中登记。';
    } else if (recipe.recipeType == 'craft') {
      if (kUniqueDurableCategories.contains(outputReward.category) &&
          ownedOutputQty > 0) {
        blockReason = ForgeBlockReason.alreadyOwned;
        friendlyMessage = '你已经拥有「${outputReward.name}」啦，不用重复锻造哦！';
      }
    } else if (recipe.recipeType == 'upgrade') {
      final equipConfig = outputReward.equipmentConfig;
      final maxLv = equipConfig?.maxUpgradeLevel ?? 0;
      if (outputReward.category != 'equipment' ||
          equipConfig == null ||
          targetUpgradeLevel == null ||
          targetUpgradeLevel < 2 ||
          targetUpgradeLevel > maxLv) {
        blockReason = ForgeBlockReason.invalidUpgradeTarget;
        friendlyMessage = '这件装备的升星目标等级暂不可用。';
      } else if (ownedOutputQty <= 0) {
        blockReason = ForgeBlockReason.targetNotOwned;
        friendlyMessage = '先打造出「${outputReward.name}」，再来给它升星吧！';
      } else if (existingOutput!.upgradeLevel >= maxLv) {
        blockReason = ForgeBlockReason.alreadyMaxLevel;
        friendlyMessage = '「${outputReward.name}」已经满星 Lv.$maxLv 啦！';
      } else if (existingOutput.upgradeLevel >= targetUpgradeLevel) {
        blockReason = ForgeBlockReason.alreadyAtOrAboveTargetLevel;
        friendlyMessage =
            '「${outputReward.name}」已经达到 Lv.${existingOutput.upgradeLevel} 啦！';
      }
    }

    // Level gate & resource checks (only if no structural/ownership blocker).
    if (blockReason == ForgeBlockReason.none) {
      final minLevel = recipe.unlockLevel;
      if (minLevel != null && profile.level < minLevel) {
        blockReason = ForgeBlockReason.levelTooLow;
        friendlyMessage = '冒险家达到 Lv.$minLevel 即可解锁这个配方！';
      } else if (missingIngredients.isNotEmpty) {
        blockReason = ForgeBlockReason.insufficientMaterials;
        friendlyMessage = '锻造材料还差一点点，去闯关就能轻松收集到！';
      } else if (stardustShortfall > 0) {
        blockReason = ForgeBlockReason.insufficientStardust;
        friendlyMessage = '还需要 $stardustShortfall 颗学习星尘就能打造啦！';
      }
    }

    final canExecute = blockReason == ForgeBlockReason.none;
    final ForgeCraftPlan? plan = canExecute
        ? ForgeCraftPlan(
            recipeId: recipe.recipeId,
            recipeType: recipe.recipeType,
            stardustCost: recipe.stardustCost,
            consumedIngredients:
                Map<String, int>.unmodifiable(requiredIngredients),
            outputRewardId: recipe.output.rewardId,
            outputCategory: outputReward!.category,
            outputQuantity: recipe.output.quantity,
            targetUpgradeLevel: targetUpgradeLevel,
            hammerTaps: hammerTaps < 1 ? kDefaultHammerTaps : hammerTaps,
          )
        : null;

    return ForgeEvaluation(
      recipe: recipe,
      outputReward: outputReward,
      canExecute: canExecute,
      blockReason: blockReason,
      friendlyMessage: friendlyMessage,
      stardustShortfall: stardustShortfall,
      ingredientStatuses:
          List<ForgeIngredientStatus>.unmodifiable(ingredientStatuses),
      missingIngredients: Map<String, int>.unmodifiable(missingIngredients),
      currentUpgradeLevel: currentUpgradeLevel,
      targetUpgradeLevel: targetUpgradeLevel,
      plan: plan,
    );
  }

  /// Evaluates [recipe] and, if executable, produces a [ForgeTransactionRequest]
  /// plus immutably updated in-memory copies of [profile] and
  /// [inventoryByRewardId]. If blocked, deducts nothing and returns unchanged
  /// snapshots. Throws [ForgeSafetyException] on unsafe recipes.
  ForgeExecutionResult execute({
    required ForgeRecipe recipe,
    required ChildProfile profile,
    required Map<String, InventoryItemRecord> inventoryByRewardId,
    required Map<String, RewardItem> rewardsById,
    required int nowMs,
    int hammerTaps = kDefaultHammerTaps,
  }) {
    final evaluation = evaluate(
      recipe: recipe,
      profile: profile,
      inventoryByRewardId: inventoryByRewardId,
      rewardsById: rewardsById,
      hammerTaps: hammerTaps,
    );
    if (!evaluation.canExecute || evaluation.plan == null) {
      return ForgeExecutionResult(
        succeeded: false,
        evaluation: evaluation,
        updatedProfile: profile,
        updatedInventoryByRewardId:
            Map<String, InventoryItemRecord>.unmodifiable(inventoryByRewardId),
      );
    }

    final plan = evaluation.plan!;
    final txRequest = plan.toTransactionRequest(
      profileId: profile.id,
      nowMs: nowMs,
    );

    final updatedProfile = profile.copyWith(
      stardust: profile.stardust - plan.stardustCost,
      updatedAt: nowMs,
    );

    final nextInventory = Map<String, InventoryItemRecord>.from(
      inventoryByRewardId,
    );
    for (final entry in plan.consumedIngredients.entries) {
      final prev = nextInventory[entry.key]!;
      nextInventory[entry.key] = prev.copyWith(
        quantity: prev.quantity - entry.value,
        updatedAt: nowMs,
      );
    }

    if (plan.recipeType == 'upgrade') {
      final existing = nextInventory[plan.outputRewardId]!;
      nextInventory[plan.outputRewardId] = existing.copyWith(
        upgradeLevel: plan.targetUpgradeLevel!,
        updatedAt: nowMs,
      );
    } else {
      final existing = nextInventory[plan.outputRewardId];
      if (existing != null) {
        nextInventory[plan.outputRewardId] = existing.copyWith(
          quantity: existing.quantity + plan.outputQuantity,
          updatedAt: nowMs,
        );
      } else {
        nextInventory[plan.outputRewardId] = InventoryItemRecord(
          profileId: profile.id,
          rewardId: plan.outputRewardId,
          category: plan.outputCategory,
          quantity: plan.outputQuantity,
          upgradeLevel: 1,
          unlockedAt: nowMs,
          updatedAt: nowMs,
        );
      }
    }

    return ForgeExecutionResult(
      succeeded: true,
      evaluation: evaluation,
      updatedProfile: updatedProfile,
      updatedInventoryByRewardId:
          Map<String, InventoryItemRecord>.unmodifiable(nextInventory),
      plan: plan,
      transactionRequest: txRequest,
    );
  }
}
