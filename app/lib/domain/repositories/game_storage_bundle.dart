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
    this.updatedCompanion,
    this.kpMasteryUpdates = const <KpMasteryRecord>[],
    required this.sessionLog,
    this.mistakeUpdates = const <MistakeRecord>[],
    required this.nowMs,
  });

  final ChildProfile updatedProfile;
  final CompanionStateRecord? updatedCompanion;
  final List<KpMasteryRecord> kpMasteryUpdates;
  final SessionLogRecord sessionLog;
  final List<MistakeRecord> mistakeUpdates;
  final int nowMs;
}

/// Unified storage bundle aggregating all 5 domain repositories and atomic
/// cross-table transactions (implemented by both Drift SQLite and WebLocalGameStore).
abstract class GameStorageBundle {
  ProfileRepository get profiles;
  CompanionInventoryRepository get companionInventory;
  StoryProgressRepository get stories;
  DungeonProgressRepository get dungeons;
  SessionLogRepository get sessions;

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

  Future<void> close();
}
