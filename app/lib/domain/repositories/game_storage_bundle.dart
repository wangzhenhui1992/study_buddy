import '../models/domain_entities.dart';
import 'game_repositories.dart';

class CreateProfileRequest {
  const CreateProfileRequest({
    required this.profile,
    required this.starterCompanion,
    required this.initialSettings,
    this.initialDungeons = const <DungeonProgressRecord>[],
  });

  final ChildProfile profile;
  final CompanionStateRecord starterCompanion;
  final ParentSettingsRecord initialSettings;
  final List<DungeonProgressRecord> initialDungeons;
}

class StoryCompletionWriteRequest {
  const StoryCompletionWriteRequest({
    required this.profileId,
    required this.storyProgress,
    this.markOnboardingCompleted = false,
    this.updatedCompanion,
    this.rewardIds = const <String>[],
    this.rewardCategoryById = const <String, String>{},
    required this.nowMs,
  });

  final String profileId;
  final StoryProgressRecord storyProgress;
  final bool markOnboardingCompleted;
  final CompanionStateRecord? updatedCompanion;
  final List<String> rewardIds;
  final Map<String, String> rewardCategoryById;
  final int nowMs;
}

class DungeonSettlementWriteRequest {
  const DungeonSettlementWriteRequest({
    required this.updatedProfile,
    this.updatedCompanion,
    required this.dungeonProgress,
    this.newlyUnlockedDungeonIds = const <String>[],
    required this.kpMasteryUpdates,
    required this.itemDrops,
    required this.rewardCategoryById,
    required this.sessionLog,
    this.mistakes = const <MistakeRecord>[],
    this.mistakeUpdates = const <MistakeRecord>[],
    required this.nowMs,
  });

  final ChildProfile updatedProfile;
  final CompanionStateRecord? updatedCompanion;
  final DungeonProgressRecord dungeonProgress;
  final List<String> newlyUnlockedDungeonIds;
  final List<KpMasteryRecord> kpMasteryUpdates;
  final Map<String, int> itemDrops;
  final Map<String, String> rewardCategoryById;
  final SessionLogRecord sessionLog;

  /// Legacy/new stage-0 mistake inserts (deduplicated via `upsertMistakeOnWrong`).
  final List<MistakeRecord> mistakes;

  /// SRS-scheduled mistake upserts/updates (stage promotions, resolutions, resets,
  /// and newly recorded mistakes).
  final List<MistakeRecord> mistakeUpdates;
  final int nowMs;
}

class PreviewCompletionWriteRequest {
  const PreviewCompletionWriteRequest({
    required this.updatedProfile,
    this.checkin,
    this.updatedCompanion,
    this.kpMasteryUpdates = const <KpMasteryRecord>[],
    required this.sessionLog,
    this.mistakeUpdates = const <MistakeRecord>[],
    required this.nowMs,
  });

  final ChildProfile updatedProfile;
  final StreakCheckinWriteRequest? checkin;
  final CompanionStateRecord? updatedCompanion;
  final List<KpMasteryRecord> kpMasteryUpdates;
  final SessionLogRecord sessionLog;
  final List<MistakeRecord> mistakeUpdates;
  final int nowMs;
}

class FeedCompanionRequest {
  const FeedCompanionRequest({
    required this.profileId,
    required this.snackRewardId,
    this.snackQuantity = 1,
    required this.updatedCompanion,
    required this.nowMs,
  });

  final String profileId;
  final String snackRewardId;
  final int snackQuantity;
  final CompanionStateRecord updatedCompanion;
  final int nowMs;
}

class SwitchCompanionRequest {
  const SwitchCompanionRequest({
    required this.profileId,
    required this.companionId,
    this.initialCompanionState,
    required this.nowMs,
  });

  final String profileId;
  final String companionId;

  /// Optional starter state written when adopting a companion that is not yet
  /// present in `companion_states`. Existing companions retain their bond,
  /// evolution stage, and equipped pet gear untouched.
  final CompanionStateRecord? initialCompanionState;
  final int nowMs;
}

class EquipInventorySlotRequest {
  const EquipInventorySlotRequest({
    required this.profileId,
    required this.slot,
    this.rewardId,
    required this.nowMs,
  });

  final String profileId;

  /// Target slot in `inventory_items.equipped_slot`:
  /// hero equipment (`head`, `cloak`, `weapon_tool`, `backpack`), `outfit`,
  /// or treehouse decor (`wall_lantern`, `desk_prop`, `window_view`, `floor_rug`).
  /// Must NOT be `pet_gear` (use [EquipPetGearRequest] instead).
  final String slot;

  /// Item to equip in [slot], or `null` to unequip the slot.
  final String? rewardId;
  final int nowMs;
}

class EquipPetGearRequest {
  const EquipPetGearRequest({
    required this.profileId,
    required this.companionId,
    this.petGearRewardId,
    required this.nowMs,
  });

  final String profileId;
  final String companionId;

  /// `pet_gear` reward ID persisted solely in `companion_states.equipped_pet_gear_id`,
  /// or `null` to unequip.
  final String? petGearRewardId;
  final int nowMs;
}

class ForgeTransactionRequest {
  const ForgeTransactionRequest({
    required this.profileId,
    required this.recipeId,
    required this.recipeType,
    required this.stardustCost,
    required this.consumedIngredients,
    required this.outputRewardId,
    required this.outputCategory,
    this.outputQuantity = 1,
    this.targetUpgradeLevel,
    required this.nowMs,
  });

  final String profileId;
  final String recipeId;

  /// `craft`, `upgrade`, or `synthesize`.
  final String recipeType;
  final int stardustCost;
  final Map<String, int> consumedIngredients;
  final String outputRewardId;
  final String outputCategory;
  final int outputQuantity;
  final int? targetUpgradeLevel;
  final int nowMs;
}

class ShopPurchaseTransactionRequest {
  const ShopPurchaseTransactionRequest({
    required this.profileId,
    required this.weekKey,
    required this.shopItemId,
    required this.rewardId,
    required this.rewardCategory,
    required this.quantity,
    required this.stardustPrice,
    this.stockLimitPerWeek,
    required this.nowMs,
  });

  final String profileId;
  final String weekKey;
  final String shopItemId;
  final String rewardId;
  final String rewardCategory;
  final int quantity;
  final int stardustPrice;
  final int? stockLimitPerWeek;
  final int nowMs;
}

class QuestClaimWriteRequest {
  const QuestClaimWriteRequest({
    required this.profileId,
    required this.questId,
    required this.updatedProfile,
    this.bonusRewardId,
    this.bonusRewardCategory,
    this.bonusRewardQuantity = 1,
    required this.nowMs,
  });

  final String profileId;
  final String questId;
  final ChildProfile updatedProfile;
  final String? bonusRewardId;
  final String? bonusRewardCategory;
  final int bonusRewardQuantity;
  final int nowMs;
}

class StreakCheckinWriteRequest {
  const StreakCheckinWriteRequest({
    required this.profileId,
    required this.streakState,
    this.updatedProfile,
    this.milestoneRewardIds = const <String>[],
    this.rewardCategoryById = const <String, String>{},
    this.questUpdates = const <DailyQuestRecord>[],
    required this.nowMs,
  });

  final String profileId;
  final StreakStateRecord streakState;
  final ChildProfile? updatedProfile;
  final List<String> milestoneRewardIds;
  final Map<String, String> rewardCategoryById;
  final List<DailyQuestRecord> questUpdates;
  final int nowMs;
}

class SaveParentConfigRequest {
  const SaveParentConfigRequest({
    required this.settings,
    this.updatedProfile,
  });

  final ParentSettingsRecord settings;
  final ChildProfile? updatedProfile;
}

/// Unified storage bundle aggregating all 7 domain repositories and atomic
/// cross-table transactions (implemented by both Drift SQLite and WebLocalGameStore).
abstract class GameStorageBundle {
  ProfileRepository get profiles;
  CompanionInventoryRepository get companionInventory;
  StoryProgressRepository get stories;
  DungeonProgressRepository get dungeons;
  SessionLogRepository get sessions;
  ShopPurchaseRepository get shopPurchases;
  StreakPacingRepository get streakPacing;

  /// Commit the whole activity, including its daily/weekly quests and the
  /// refreshed snapshot, as a unit. Keep UI side effects outside [activity].
  Future<T> runActivityTransaction<T>(Future<T> Function() activity);

  Future<void> createProfileTransaction(CreateProfileRequest request);

  Future<void> completeStoryTransaction(
    StoryCompletionWriteRequest request, {
    Future<void> Function()? beforeCommitHook,
  });

  Future<void> completePreviewTransaction(
    PreviewCompletionWriteRequest request, {
    Future<void> Function()? beforeCommitHook,
  });

  Future<void> runSettlementTransaction(
    DungeonSettlementWriteRequest request, {
    Future<void> Function()? beforeCommitHook,
  });

  Future<void> feedCompanionTransaction(
    FeedCompanionRequest request, {
    Future<void> Function()? beforeCommitHook,
  });

  Future<void> switchCompanionTransaction(
    SwitchCompanionRequest request, {
    Future<void> Function()? beforeCommitHook,
  });

  Future<void> equipInventorySlotTransaction(
    EquipInventorySlotRequest request, {
    Future<void> Function()? beforeCommitHook,
  });

  Future<void> equipPetGearTransaction(
    EquipPetGearRequest request, {
    Future<void> Function()? beforeCommitHook,
  });

  Future<void> executeForgeTransaction(
    ForgeTransactionRequest request, {
    Future<void> Function()? beforeCommitHook,
  });

  Future<void> executeShopPurchaseTransaction(
    ShopPurchaseTransactionRequest request, {
    Future<void> Function()? beforeCommitHook,
  });

  Future<void> claimQuestRewardTransaction(
    QuestClaimWriteRequest request, {
    Future<void> Function()? beforeCommitHook,
  });

  Future<void> recordStreakCheckinTransaction(
    StreakCheckinWriteRequest request, {
    Future<void> Function()? beforeCommitHook,
  });

  Future<void> saveParentConfigTransaction(
    SaveParentConfigRequest request, {
    Future<void> Function()? beforeCommitHook,
  });

  Future<void> close();
}

/// Pure-Dart base decorator forwarding all [GameStorageBundle] calls to [inner].
/// Useful for test harnesses and fault-injection wrappers.
abstract class DelegatingGameStorageBundle implements GameStorageBundle {
  const DelegatingGameStorageBundle(this.inner);

  final GameStorageBundle inner;

  @override
  ProfileRepository get profiles => inner.profiles;

  @override
  CompanionInventoryRepository get companionInventory =>
      inner.companionInventory;

  @override
  StoryProgressRepository get stories => inner.stories;

  @override
  DungeonProgressRepository get dungeons => inner.dungeons;

  @override
  SessionLogRepository get sessions => inner.sessions;

  @override
  ShopPurchaseRepository get shopPurchases => inner.shopPurchases;

  @override
  StreakPacingRepository get streakPacing => inner.streakPacing;

  @override
  Future<T> runActivityTransaction<T>(Future<T> Function() activity) =>
      inner.runActivityTransaction(activity);

  @override
  Future<void> createProfileTransaction(CreateProfileRequest request) =>
      inner.createProfileTransaction(request);

  @override
  Future<void> completeStoryTransaction(
    StoryCompletionWriteRequest request, {
    Future<void> Function()? beforeCommitHook,
  }) =>
      inner.completeStoryTransaction(
        request,
        beforeCommitHook: beforeCommitHook,
      );

  @override
  Future<void> completePreviewTransaction(
    PreviewCompletionWriteRequest request, {
    Future<void> Function()? beforeCommitHook,
  }) =>
      inner.completePreviewTransaction(
        request,
        beforeCommitHook: beforeCommitHook,
      );

  @override
  Future<void> runSettlementTransaction(
    DungeonSettlementWriteRequest request, {
    Future<void> Function()? beforeCommitHook,
  }) =>
      inner.runSettlementTransaction(
        request,
        beforeCommitHook: beforeCommitHook,
      );

  @override
  Future<void> feedCompanionTransaction(
    FeedCompanionRequest request, {
    Future<void> Function()? beforeCommitHook,
  }) =>
      inner.feedCompanionTransaction(
        request,
        beforeCommitHook: beforeCommitHook,
      );

  @override
  Future<void> switchCompanionTransaction(
    SwitchCompanionRequest request, {
    Future<void> Function()? beforeCommitHook,
  }) =>
      inner.switchCompanionTransaction(
        request,
        beforeCommitHook: beforeCommitHook,
      );

  @override
  Future<void> equipInventorySlotTransaction(
    EquipInventorySlotRequest request, {
    Future<void> Function()? beforeCommitHook,
  }) =>
      inner.equipInventorySlotTransaction(
        request,
        beforeCommitHook: beforeCommitHook,
      );

  @override
  Future<void> equipPetGearTransaction(
    EquipPetGearRequest request, {
    Future<void> Function()? beforeCommitHook,
  }) =>
      inner.equipPetGearTransaction(
        request,
        beforeCommitHook: beforeCommitHook,
      );

  @override
  Future<void> executeForgeTransaction(
    ForgeTransactionRequest request, {
    Future<void> Function()? beforeCommitHook,
  }) =>
      inner.executeForgeTransaction(
        request,
        beforeCommitHook: beforeCommitHook,
      );

  @override
  Future<void> executeShopPurchaseTransaction(
    ShopPurchaseTransactionRequest request, {
    Future<void> Function()? beforeCommitHook,
  }) =>
      inner.executeShopPurchaseTransaction(
        request,
        beforeCommitHook: beforeCommitHook,
      );

  @override
  Future<void> claimQuestRewardTransaction(
    QuestClaimWriteRequest request, {
    Future<void> Function()? beforeCommitHook,
  }) =>
      inner.claimQuestRewardTransaction(
        request,
        beforeCommitHook: beforeCommitHook,
      );

  @override
  Future<void> recordStreakCheckinTransaction(
    StreakCheckinWriteRequest request, {
    Future<void> Function()? beforeCommitHook,
  }) =>
      inner.recordStreakCheckinTransaction(
        request,
        beforeCommitHook: beforeCommitHook,
      );

  @override
  Future<void> saveParentConfigTransaction(
    SaveParentConfigRequest request, {
    Future<void> Function()? beforeCommitHook,
  }) =>
      inner.saveParentConfigTransaction(
        request,
        beforeCommitHook: beforeCommitHook,
      );

  @override
  Future<void> close() => inner.close();
}
