import '../models/domain_entities.dart';

abstract class ProfileRepository {
  Future<ChildProfile?> getPrimaryProfile();
  Future<ChildProfile?> getProfileById(String profileId);
  Future<void> saveProfile(ChildProfile profile);

  Future<ParentSettingsRecord?> getParentSettings(String profileId);
  Future<void> saveParentSettings(ParentSettingsRecord settings);

  Future<List<InstalledPackRecord>> listInstalledPacks();
  Future<void> upsertInstalledPack(InstalledPackRecord pack);

  /// Deletes an installed pack metadata record by [packId].
  ///
  /// Implementations MUST refuse deleting any record with `source == 'builtin'`
  /// by throwing [StateError]. Deleting a non-existent [packId] is a safe no-op.
  Future<void> deleteInstalledPack(String packId);
}

abstract class CompanionInventoryRepository {
  Future<List<CompanionStateRecord>> listCompanions(String profileId);
  Future<CompanionStateRecord?> getCompanion(
    String profileId,
    String companionId,
  );
  Future<void> upsertCompanion(CompanionStateRecord state);

  Future<List<InventoryItemRecord>> listInventory(String profileId);
  Future<InventoryItemRecord?> getInventoryItem(
    String profileId,
    String rewardId,
  );
  Future<void> upsertInventoryItem(InventoryItemRecord item);

  Future<void> addInventoryQuantity({
    required String profileId,
    required String rewardId,
    required String category,
    required int delta,
    required int nowMs,
  });
}

abstract class StoryProgressRepository {
  Future<List<StoryProgressRecord>> listStoryProgress(String profileId);
  Future<StoryProgressRecord?> getStoryProgress(
    String profileId,
    String storyId,
  );
  Future<void> upsertStoryProgress(StoryProgressRecord progress);
  Future<List<StoryProgressRecord>> listCollectedStorybookPages(
    String profileId,
  );
}

abstract class DungeonProgressRepository {
  Future<List<DungeonProgressRecord>> listDungeonProgress(String profileId);
  Future<DungeonProgressRecord?> getDungeonProgress(
    String profileId,
    String dungeonId,
  );
  Future<void> upsertDungeonProgress(DungeonProgressRecord progress);

  Future<List<KpMasteryRecord>> listKpMastery(String profileId);
  Future<Map<String, KpMasteryRecord>> getKpMasteryMap(String profileId);
  Future<void> upsertKpMastery(KpMasteryRecord record);

  Future<List<MistakeRecord>> listMistakes(String profileId);
  Future<List<MistakeRecord>> listActiveMistakes(String profileId);
  Future<List<MistakeRecord>> listDueMistakes(
    String profileId, {
    required int nowMs,
  });
  Future<int> insertMistake(MistakeRecord record);

  /// Inserts a new stage-0 mistake or updates an existing record for the same
  /// `(profileId, questionId)` in place — resetting `srsStage = 0`, clearing
  /// `resolvedAt`, updating `wrongAnswerJson`/`nextReviewAt`, and merging
  /// deduplicated `errorTags` to prevent duplicate active rows.
  Future<MistakeRecord> upsertMistakeOnWrong(MistakeRecord record);

  /// Updates an existing [MistakeRecord] (SRS stage promotion, resolution, or
  /// reset) in place.
  Future<void> updateMistake(MistakeRecord record);
}

abstract class SessionLogRepository {
  /// Distinct (scenario, content ID) pairs, independent of recent history.
  Future<Set<(String, String)>> completedLessonKeys(String profileId);

  Future<List<SessionLogRecord>> listSessionLogs(
    String profileId, {
    int? limit,
  });
  Future<int> insertSessionLog(SessionLogRecord log);

  Future<List<DailyQuestRecord>> listDailyQuests(
    String profileId, {
    String? dateKey,
    String? cadence,
  });
  Future<DailyQuestRecord?> getDailyQuest(
    String profileId,
    String questId,
  );
  Future<void> upsertDailyQuest(DailyQuestRecord quest);
  Future<void> upsertDailyQuests(List<DailyQuestRecord> quests);
}

abstract class ShopPurchaseRepository {
  Future<List<ShopWeeklyPurchaseRecord>> listWeeklyPurchases(
    String profileId, {
    String? weekKey,
  });
  Future<ShopWeeklyPurchaseRecord?> getWeeklyPurchase(
    String profileId,
    String weekKey,
    String shopItemId,
  );
  Future<void> upsertWeeklyPurchase(ShopWeeklyPurchaseRecord record);
}

abstract class StreakPacingRepository {
  Future<StreakStateRecord?> getStreakState(String profileId);
  Future<void> saveStreakState(StreakStateRecord state);

  Future<DailyPacingStateRecord?> getDailyPacingState(
    String profileId,
    String dateKey,
  );
  Future<List<DailyPacingStateRecord>> listDailyPacingStates(String profileId);
  Future<void> saveDailyPacingState(DailyPacingStateRecord state);
}
