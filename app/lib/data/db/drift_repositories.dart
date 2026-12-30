import 'dart:convert';

import 'package:drift/drift.dart';

import '../../domain/models/domain_entities.dart';
import '../../domain/repositories/repositories.dart';
import 'app_database.dart';

/// Drift SQLite implementation of [GameStorageBundle] used on Android tablets
/// and Dart VM tests.
class DriftGameStorageBundle implements GameStorageBundle {
  DriftGameStorageBundle(this.database)
      : _profiles = DriftProfileRepository(database),
        _companionInventory = DriftCompanionInventoryRepository(database),
        _stories = DriftStoryProgressRepository(database),
        _dungeons = DriftDungeonProgressRepository(database),
        _sessions = DriftSessionLogRepository(database);

  final AppDatabase database;
  final DriftProfileRepository _profiles;
  final DriftCompanionInventoryRepository _companionInventory;
  final DriftStoryProgressRepository _stories;
  final DriftDungeonProgressRepository _dungeons;
  final DriftSessionLogRepository _sessions;

  @override
  ProfileRepository get profiles => _profiles;

  @override
  CompanionInventoryRepository get companionInventory => _companionInventory;

  @override
  StoryProgressRepository get stories => _stories;

  @override
  DungeonProgressRepository get dungeons => _dungeons;

  @override
  SessionLogRepository get sessions => _sessions;

  @override
  Future<void> createProfileTransaction(CreateProfileRequest request) {
    return database.transaction(() async {
      await _profiles.saveProfile(request.profile);
      await _companionInventory.upsertCompanion(request.starterCompanion);
      await _profiles.saveParentSettings(request.initialSettings);
      for (final dp in request.initialDungeons) {
        await _dungeons.upsertDungeonProgress(dp);
      }
    });
  }

  @override
  Future<void> completeStoryTransaction(
    StoryCompletionWriteRequest request, {
    Future<void> Function()? beforeCommitHook,
  }) {
    return database.transaction(() async {
      await _stories.upsertStoryProgress(request.storyProgress);

      if (request.markOnboardingCompleted) {
        final existing = await _profiles.getProfileById(request.profileId);
        if (existing != null) {
          await _profiles.saveProfile(
            existing.copyWith(
              onboardingCompleted: true,
              updatedAt: request.nowMs,
            ),
          );
        }
      }

      if (request.updatedCompanion != null) {
        await _companionInventory.upsertCompanion(request.updatedCompanion!);
      }

      for (final rewardId in request.rewardIds) {
        await _companionInventory.addInventoryQuantity(
          profileId: request.profileId,
          rewardId: rewardId,
          category: request.rewardCategoryById[rewardId] ?? 'badge',
          delta: 1,
          nowMs: request.nowMs,
        );
      }

      if (beforeCommitHook != null) {
        await beforeCommitHook();
      }
    });
  }

  @override
  Future<void> completePreviewTransaction(
    PreviewCompletionWriteRequest request, {
    Future<void> Function()? beforeCommitHook,
  }) {
    return database.transaction(() async {
      await _profiles.saveProfile(request.updatedProfile);

      if (request.updatedCompanion != null) {
        await _companionInventory.upsertCompanion(request.updatedCompanion!);
      }

      for (final kp in request.kpMasteryUpdates) {
        await _dungeons.upsertKpMastery(kp);
      }

      await _sessions.insertSessionLog(request.sessionLog);

      for (final mistake in request.mistakeUpdates) {
        if (mistake.id != null) {
          await _dungeons.updateMistake(mistake);
        } else {
          await _dungeons.upsertMistakeOnWrong(mistake);
        }
      }

      if (beforeCommitHook != null) {
        await beforeCommitHook();
      }
    });
  }

  @override
  Future<void> runSettlementTransaction(
    DungeonSettlementWriteRequest request, {
    Future<void> Function()? beforeCommitHook,
  }) {
    return database.transaction(() async {
      final profileId = request.updatedProfile.id;
      await _profiles.saveProfile(request.updatedProfile);

      if (request.updatedCompanion != null) {
        await _companionInventory.upsertCompanion(request.updatedCompanion!);
      }

      final dp = request.dungeonProgress;
      final prevDp = await _dungeons.getDungeonProgress(
        dp.profileId,
        dp.dungeonId,
      );
      final mergedDp = prevDp == null
          ? dp
          : dp.copyWith(
              bestStars: dp.bestStars > prevDp.bestStars
                  ? dp.bestStars
                  : prevDp.bestStars,
              unlocked: dp.unlocked || prevDp.unlocked,
            );
      await _dungeons.upsertDungeonProgress(mergedDp);

      for (final unlockedId in request.newlyUnlockedDungeonIds) {
        final existing =
            await _dungeons.getDungeonProgress(profileId, unlockedId);
        if (existing == null) {
          await _dungeons.upsertDungeonProgress(
            DungeonProgressRecord(
              profileId: profileId,
              dungeonId: unlockedId,
              bestStars: 0,
              clearCount: 0,
              unlocked: true,
            ),
          );
        } else if (!existing.unlocked) {
          await _dungeons.upsertDungeonProgress(
            existing.copyWith(unlocked: true),
          );
        }
      }

      for (final kp in request.kpMasteryUpdates) {
        await _dungeons.upsertKpMastery(kp);
      }

      for (final entry in request.itemDrops.entries) {
        await _companionInventory.addInventoryQuantity(
          profileId: profileId,
          rewardId: entry.key,
          category: request.rewardCategoryById[entry.key] ?? 'craft_material',
          delta: entry.value,
          nowMs: request.nowMs,
        );
      }

      await _sessions.insertSessionLog(request.sessionLog);

      final handledQuestionIds = <String>{};
      for (final update in request.mistakeUpdates) {
        handledQuestionIds.add(update.questionId);
        if (update.id != null) {
          await _dungeons.updateMistake(update);
        } else {
          await _dungeons.upsertMistakeOnWrong(update);
        }
      }

      for (final mistake in request.mistakes) {
        if (handledQuestionIds.contains(mistake.questionId)) {
          continue;
        }
        await _dungeons.upsertMistakeOnWrong(mistake);
      }

      if (beforeCommitHook != null) {
        await beforeCommitHook();
      }
    });
  }

  @override
  Future<void> close() => database.close();
}

class DriftProfileRepository implements ProfileRepository {
  DriftProfileRepository(this._db);

  final AppDatabase _db;

  @override
  Future<ChildProfile?> getPrimaryProfile() async {
    final row = await (_db.select(_db.childProfilesTable)
          ..orderBy(<OrderingTerm Function($ChildProfilesTableTable)>[
            (t) => OrderingTerm.asc(t.createdAt),
          ])
          ..limit(1))
        .getSingleOrNull();
    return row == null ? null : _mapProfile(row);
  }

  @override
  Future<ChildProfile?> getProfileById(String profileId) async {
    final row = await (_db.select(_db.childProfilesTable)
          ..where((t) => t.id.equals(profileId)))
        .getSingleOrNull();
    return row == null ? null : _mapProfile(row);
  }

  @override
  Future<void> saveProfile(ChildProfile profile) async {
    await _db.into(_db.childProfilesTable).insertOnConflictUpdate(
          ChildProfilesTableCompanion(
            id: Value<String>(profile.id),
            nickname: Value<String>(profile.nickname),
            avatarId: Value<String>(profile.avatarId),
            grade: Value<int>(profile.grade),
            semester: Value<String>(profile.semester),
            level: Value<int>(profile.level),
            xp: Value<int>(profile.xp),
            stardust: Value<int>(profile.stardust),
            activeCompanionId: Value<String>(profile.activeCompanionId),
            onboardingCompleted: Value<bool>(profile.onboardingCompleted),
            createdAt: Value<int>(profile.createdAt),
            updatedAt: Value<int>(profile.updatedAt),
          ),
        );
  }

  @override
  Future<ParentSettingsRecord?> getParentSettings(String profileId) async {
    final row = await (_db.select(_db.parentSettingsTable)
          ..where((t) => t.profileId.equals(profileId)))
        .getSingleOrNull();
    if (row == null) {
      return null;
    }
    return ParentSettingsRecord(
      profileId: row.profileId,
      pinHash: row.pinHash,
      enabledGrades: _decodeIntList(row.enabledGradesJson),
      enabledSubjects: _decodeStringList(row.enabledSubjectsJson),
      dailyLimitMinutes: row.dailyLimitMinutes,
      eyeRestIntervalMinutes: row.eyeRestIntervalMinutes,
      dailyQuestTarget: row.dailyQuestTarget,
      bgmEnabled: row.bgmEnabled,
      sfxEnabled: row.sfxEnabled,
      voiceAutoPlay: row.voiceAutoPlay,
      updatedAt: row.updatedAt,
    );
  }

  @override
  Future<void> saveParentSettings(ParentSettingsRecord settings) async {
    await _db.into(_db.parentSettingsTable).insertOnConflictUpdate(
          ParentSettingsTableCompanion(
            profileId: Value<String>(settings.profileId),
            pinHash: Value<String?>(settings.pinHash),
            enabledGradesJson: Value<String>(jsonEncode(settings.enabledGrades)),
            enabledSubjectsJson:
                Value<String>(jsonEncode(settings.enabledSubjects)),
            dailyLimitMinutes: Value<int>(settings.dailyLimitMinutes),
            eyeRestIntervalMinutes: Value<int>(settings.eyeRestIntervalMinutes),
            dailyQuestTarget: Value<int>(settings.dailyQuestTarget),
            bgmEnabled: Value<bool>(settings.bgmEnabled),
            sfxEnabled: Value<bool>(settings.sfxEnabled),
            voiceAutoPlay: Value<bool>(settings.voiceAutoPlay),
            updatedAt: Value<int>(settings.updatedAt),
          ),
        );
  }

  @override
  Future<List<InstalledPackRecord>> listInstalledPacks() async {
    final rows = await _db.select(_db.installedPacksTable).get();
    return List<InstalledPackRecord>.unmodifiable(
      rows.map(
        (r) => InstalledPackRecord(
          packId: r.packId,
          version: r.version,
          editionYear: r.editionYear,
          source: r.source,
          checksum: r.checksum,
          installedAt: r.installedAt,
        ),
      ),
    );
  }

  @override
  Future<void> upsertInstalledPack(InstalledPackRecord pack) async {
    await _db.into(_db.installedPacksTable).insertOnConflictUpdate(
          InstalledPacksTableCompanion(
            packId: Value<String>(pack.packId),
            version: Value<String>(pack.version),
            editionYear: Value<int>(pack.editionYear),
            source: Value<String>(pack.source),
            checksum: Value<String>(pack.checksum),
            installedAt: Value<int>(pack.installedAt),
          ),
        );
  }

  ChildProfile _mapProfile(ChildProfilesTableData row) {
    return ChildProfile(
      id: row.id,
      nickname: row.nickname,
      avatarId: row.avatarId,
      grade: row.grade,
      semester: row.semester,
      level: row.level,
      xp: row.xp,
      stardust: row.stardust,
      activeCompanionId: row.activeCompanionId,
      onboardingCompleted: row.onboardingCompleted,
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
    );
  }
}

class DriftCompanionInventoryRepository
    implements CompanionInventoryRepository {
  DriftCompanionInventoryRepository(this._db);

  final AppDatabase _db;

  @override
  Future<List<CompanionStateRecord>> listCompanions(String profileId) async {
    final rows = await (_db.select(_db.companionStatesTable)
          ..where((t) => t.profileId.equals(profileId)))
        .get();
    return List<CompanionStateRecord>.unmodifiable(rows.map(_mapCompanion));
  }

  @override
  Future<CompanionStateRecord?> getCompanion(
    String profileId,
    String companionId,
  ) async {
    final row = await (_db.select(_db.companionStatesTable)
          ..where(
            (t) =>
                t.profileId.equals(profileId) &
                t.companionId.equals(companionId),
          ))
        .getSingleOrNull();
    return row == null ? null : _mapCompanion(row);
  }

  @override
  Future<void> upsertCompanion(CompanionStateRecord state) async {
    await _db.into(_db.companionStatesTable).insertOnConflictUpdate(
          CompanionStatesTableCompanion(
            profileId: Value<String>(state.profileId),
            companionId: Value<String>(state.companionId),
            bondPoints: Value<int>(state.bondPoints),
            evolutionStage: Value<int>(state.evolutionStage),
            equippedPetGearId: Value<String?>(state.equippedPetGearId),
            unlockedAt: Value<int>(state.unlockedAt),
            updatedAt: Value<int>(state.updatedAt),
          ),
        );
  }

  @override
  Future<List<InventoryItemRecord>> listInventory(String profileId) async {
    final rows = await (_db.select(_db.inventoryItemsTable)
          ..where((t) => t.profileId.equals(profileId)))
        .get();
    return List<InventoryItemRecord>.unmodifiable(rows.map(_mapInventory));
  }

  @override
  Future<InventoryItemRecord?> getInventoryItem(
    String profileId,
    String rewardId,
  ) async {
    final row = await (_db.select(_db.inventoryItemsTable)
          ..where(
            (t) =>
                t.profileId.equals(profileId) & t.rewardId.equals(rewardId),
          ))
        .getSingleOrNull();
    return row == null ? null : _mapInventory(row);
  }

  @override
  Future<void> upsertInventoryItem(InventoryItemRecord item) async {
    await _db.into(_db.inventoryItemsTable).insertOnConflictUpdate(
          InventoryItemsTableCompanion(
            profileId: Value<String>(item.profileId),
            rewardId: Value<String>(item.rewardId),
            category: Value<String>(item.category),
            quantity: Value<int>(item.quantity),
            upgradeLevel: Value<int>(item.upgradeLevel),
            equippedSlot: Value<String?>(item.equippedSlot),
            unlockedAt: Value<int>(item.unlockedAt),
            updatedAt: Value<int>(item.updatedAt),
          ),
        );
  }

  @override
  Future<void> addInventoryQuantity({
    required String profileId,
    required String rewardId,
    required String category,
    required int delta,
    required int nowMs,
  }) async {
    final existing = await getInventoryItem(profileId, rewardId);
    if (existing == null) {
      await upsertInventoryItem(
        InventoryItemRecord(
          profileId: profileId,
          rewardId: rewardId,
          category: category,
          quantity: delta < 0 ? 0 : delta,
          upgradeLevel: 1,
          unlockedAt: nowMs,
          updatedAt: nowMs,
        ),
      );
    } else {
      final nextQty = existing.quantity + delta;
      await upsertInventoryItem(
        existing.copyWith(
          quantity: nextQty < 0 ? 0 : nextQty,
          updatedAt: nowMs,
        ),
      );
    }
  }

  CompanionStateRecord _mapCompanion(CompanionStatesTableData row) {
    return CompanionStateRecord(
      profileId: row.profileId,
      companionId: row.companionId,
      bondPoints: row.bondPoints,
      evolutionStage: row.evolutionStage,
      equippedPetGearId: row.equippedPetGearId,
      unlockedAt: row.unlockedAt,
      updatedAt: row.updatedAt,
    );
  }

  InventoryItemRecord _mapInventory(InventoryItemsTableData row) {
    return InventoryItemRecord(
      profileId: row.profileId,
      rewardId: row.rewardId,
      category: row.category,
      quantity: row.quantity,
      upgradeLevel: row.upgradeLevel,
      equippedSlot: row.equippedSlot,
      unlockedAt: row.unlockedAt,
      updatedAt: row.updatedAt,
    );
  }
}

class DriftStoryProgressRepository implements StoryProgressRepository {
  DriftStoryProgressRepository(this._db);

  final AppDatabase _db;

  @override
  Future<List<StoryProgressRecord>> listStoryProgress(String profileId) async {
    final rows = await (_db.select(_db.storyProgressTable)
          ..where((t) => t.profileId.equals(profileId)))
        .get();
    return List<StoryProgressRecord>.unmodifiable(rows.map(_mapStory));
  }

  @override
  Future<StoryProgressRecord?> getStoryProgress(
    String profileId,
    String storyId,
  ) async {
    final row = await (_db.select(_db.storyProgressTable)
          ..where(
            (t) => t.profileId.equals(profileId) & t.storyId.equals(storyId),
          ))
        .getSingleOrNull();
    return row == null ? null : _mapStory(row);
  }

  @override
  Future<void> upsertStoryProgress(StoryProgressRecord progress) async {
    await _db.into(_db.storyProgressTable).insertOnConflictUpdate(
          StoryProgressTableCompanion(
            profileId: Value<String>(progress.profileId),
            storyId: Value<String>(progress.storyId),
            storybookPageId: Value<String?>(progress.storybookPageId),
            completed: Value<bool>(progress.completed),
            lastChoiceIdsJson: Value<String>(jsonEncode(progress.lastChoiceIds)),
            completedAt: Value<int?>(progress.completedAt),
          ),
        );
  }

  @override
  Future<List<StoryProgressRecord>> listCollectedStorybookPages(
    String profileId,
  ) async {
    final rows = await (_db.select(_db.storyProgressTable)
          ..where(
            (t) =>
                t.profileId.equals(profileId) &
                t.completed.equals(true) &
                t.storybookPageId.isNotNull(),
          )
          ..orderBy(<OrderingTerm Function($StoryProgressTableTable)>[
            (t) => OrderingTerm.asc(t.completedAt),
          ]))
        .get();
    return List<StoryProgressRecord>.unmodifiable(rows.map(_mapStory));
  }

  StoryProgressRecord _mapStory(StoryProgressTableData row) {
    return StoryProgressRecord(
      profileId: row.profileId,
      storyId: row.storyId,
      storybookPageId: row.storybookPageId,
      completed: row.completed,
      lastChoiceIds: _decodeStringList(row.lastChoiceIdsJson),
      completedAt: row.completedAt,
    );
  }
}

class DriftDungeonProgressRepository implements DungeonProgressRepository {
  DriftDungeonProgressRepository(this._db);

  final AppDatabase _db;

  @override
  Future<List<DungeonProgressRecord>> listDungeonProgress(
    String profileId,
  ) async {
    final rows = await (_db.select(_db.dungeonProgressTable)
          ..where((t) => t.profileId.equals(profileId)))
        .get();
    return List<DungeonProgressRecord>.unmodifiable(rows.map(_mapDungeon));
  }

  @override
  Future<DungeonProgressRecord?> getDungeonProgress(
    String profileId,
    String dungeonId,
  ) async {
    final row = await (_db.select(_db.dungeonProgressTable)
          ..where(
            (t) =>
                t.profileId.equals(profileId) & t.dungeonId.equals(dungeonId),
          ))
        .getSingleOrNull();
    return row == null ? null : _mapDungeon(row);
  }

  @override
  Future<void> upsertDungeonProgress(DungeonProgressRecord progress) async {
    await _db.into(_db.dungeonProgressTable).insertOnConflictUpdate(
          DungeonProgressTableCompanion(
            profileId: Value<String>(progress.profileId),
            dungeonId: Value<String>(progress.dungeonId),
            bestStars: Value<int>(progress.bestStars),
            clearCount: Value<int>(progress.clearCount),
            unlocked: Value<bool>(progress.unlocked),
            lastClearedAt: Value<int?>(progress.lastClearedAt),
          ),
        );
  }

  @override
  Future<List<KpMasteryRecord>> listKpMastery(String profileId) async {
    final rows = await (_db.select(_db.kpMasteryTable)
          ..where((t) => t.profileId.equals(profileId)))
        .get();
    return List<KpMasteryRecord>.unmodifiable(rows.map(_mapKpMastery));
  }

  @override
  Future<Map<String, KpMasteryRecord>> getKpMasteryMap(String profileId) async {
    final list = await listKpMastery(profileId);
    return Map<String, KpMasteryRecord>.unmodifiable(<String, KpMasteryRecord>{
      for (final item in list) item.kpId: item,
    });
  }

  @override
  Future<void> upsertKpMastery(KpMasteryRecord record) async {
    await _db.into(_db.kpMasteryTable).insertOnConflictUpdate(
          KpMasteryTableCompanion(
            profileId: Value<String>(record.profileId),
            kpId: Value<String>(record.kpId),
            masteryScore: Value<double>(record.masteryScore),
            attempts: Value<int>(record.attempts),
            correctCount: Value<int>(record.correctCount),
            lastPracticedAt: Value<int>(record.lastPracticedAt),
          ),
        );
  }

  @override
  Future<List<MistakeRecord>> listMistakes(String profileId) async {
    final rows = await (_db.select(_db.mistakeRecordsTable)
          ..where((t) => t.profileId.equals(profileId))
          ..orderBy(<OrderingTerm Function($MistakeRecordsTableTable)>[
            (t) => OrderingTerm.asc(t.id),
          ]))
        .get();
    return List<MistakeRecord>.unmodifiable(rows.map(_mapMistake));
  }

  @override
  Future<List<MistakeRecord>> listActiveMistakes(String profileId) async {
    final rows = await (_db.select(_db.mistakeRecordsTable)
          ..where((t) => t.profileId.equals(profileId) & t.resolvedAt.isNull())
          ..orderBy(<OrderingTerm Function($MistakeRecordsTableTable)>[
            (t) => OrderingTerm.asc(t.nextReviewAt),
            (t) => OrderingTerm.asc(t.createdAt),
            (t) => OrderingTerm.asc(t.id),
          ]))
        .get();
    return List<MistakeRecord>.unmodifiable(rows.map(_mapMistake));
  }

  @override
  Future<List<MistakeRecord>> listDueMistakes(
    String profileId, {
    required int nowMs,
  }) async {
    final rows = await (_db.select(_db.mistakeRecordsTable)
          ..where(
            (t) =>
                t.profileId.equals(profileId) &
                t.resolvedAt.isNull() &
                t.nextReviewAt.isSmallerOrEqualValue(nowMs),
          )
          ..orderBy(<OrderingTerm Function($MistakeRecordsTableTable)>[
            (t) => OrderingTerm.asc(t.nextReviewAt),
            (t) => OrderingTerm.asc(t.srsStage),
            (t) => OrderingTerm.asc(t.createdAt),
            (t) => OrderingTerm.asc(t.id),
          ]))
        .get();
    return List<MistakeRecord>.unmodifiable(rows.map(_mapMistake));
  }

  @override
  Future<int> insertMistake(MistakeRecord record) {
    return _db.into(_db.mistakeRecordsTable).insert(
          MistakeRecordsTableCompanion.insert(
            profileId: record.profileId,
            questionId: record.questionId,
            kpId: record.kpId,
            wrongAnswerJson: record.wrongAnswerJson,
            errorTagsJson: Value<String>(jsonEncode(record.errorTags)),
            srsStage: Value<int>(record.srsStage),
            nextReviewAt: record.nextReviewAt,
            resolvedAt: Value<int?>(record.resolvedAt),
            createdAt: record.createdAt,
          ),
        );
  }

  @override
  Future<MistakeRecord> upsertMistakeOnWrong(MistakeRecord record) async {
    final existingRows = await (_db.select(_db.mistakeRecordsTable)
          ..where(
            (t) =>
                t.profileId.equals(record.profileId) &
                t.questionId.equals(record.questionId),
          )
          ..orderBy(<OrderingTerm Function($MistakeRecordsTableTable)>[
            (t) => OrderingTerm.desc(t.id),
          ]))
        .get();

    MistakeRecordsTableData? targetRow;
    for (final row in existingRows) {
      if (row.resolvedAt == null) {
        targetRow = row;
        break;
      }
    }
    targetRow ??= existingRows.isEmpty ? null : existingRows.first;

    if (targetRow != null) {
      final existing = _mapMistake(targetRow);
      final mergedTags = _mergeUniqueTags(existing.errorTags, record.errorTags);
      final updated = existing.copyWith(
        wrongAnswerJson: record.wrongAnswerJson,
        errorTags: mergedTags,
        srsStage: 0,
        nextReviewAt: record.nextReviewAt,
        clearResolvedAt: true,
      );
      await updateMistake(updated);
      return updated;
    }

    final clean = record.copyWith(
      errorTags: _mergeUniqueTags(const <String>[], record.errorTags),
      srsStage: 0,
      clearResolvedAt: true,
    );
    final insertedId = await insertMistake(clean);
    return clean.copyWith(id: insertedId);
  }

  @override
  Future<void> updateMistake(MistakeRecord record) async {
    final dedupedTags = _mergeUniqueTags(const <String>[], record.errorTags);
    if (record.id != null) {
      await _writeMistakeById(
        record.id!,
        record.copyWith(errorTags: dedupedTags),
      );
      return;
    }

    final existingRows = await (_db.select(_db.mistakeRecordsTable)
          ..where(
            (t) =>
                t.profileId.equals(record.profileId) &
                t.questionId.equals(record.questionId),
          )
          ..orderBy(<OrderingTerm Function($MistakeRecordsTableTable)>[
            (t) => OrderingTerm.desc(t.id),
          ]))
        .get();
    if (existingRows.isEmpty) {
      await insertMistake(record.copyWith(errorTags: dedupedTags));
      return;
    }
    await _writeMistakeById(
      existingRows.first.id,
      record.copyWith(errorTags: dedupedTags),
    );
  }

  Future<void> _writeMistakeById(int id, MistakeRecord record) async {
    await (_db.update(_db.mistakeRecordsTable)
          ..where((t) => t.id.equals(id)))
        .write(
      MistakeRecordsTableCompanion(
        kpId: Value<String>(record.kpId),
        wrongAnswerJson: Value<String>(record.wrongAnswerJson),
        errorTagsJson: Value<String>(jsonEncode(record.errorTags)),
        srsStage: Value<int>(record.srsStage),
        nextReviewAt: Value<int>(record.nextReviewAt),
        resolvedAt: Value<int?>(record.resolvedAt),
      ),
    );
  }

  DungeonProgressRecord _mapDungeon(DungeonProgressTableData row) {
    return DungeonProgressRecord(
      profileId: row.profileId,
      dungeonId: row.dungeonId,
      bestStars: row.bestStars,
      clearCount: row.clearCount,
      unlocked: row.unlocked,
      lastClearedAt: row.lastClearedAt,
    );
  }

  KpMasteryRecord _mapKpMastery(KpMasteryTableData row) {
    return KpMasteryRecord(
      profileId: row.profileId,
      kpId: row.kpId,
      masteryScore: row.masteryScore,
      attempts: row.attempts,
      correctCount: row.correctCount,
      lastPracticedAt: row.lastPracticedAt,
    );
  }

  MistakeRecord _mapMistake(MistakeRecordsTableData row) {
    return MistakeRecord(
      id: row.id,
      profileId: row.profileId,
      questionId: row.questionId,
      kpId: row.kpId,
      wrongAnswerJson: row.wrongAnswerJson,
      errorTags: _decodeStringList(row.errorTagsJson),
      srsStage: row.srsStage,
      nextReviewAt: row.nextReviewAt,
      resolvedAt: row.resolvedAt,
      createdAt: row.createdAt,
    );
  }
}

class DriftSessionLogRepository implements SessionLogRepository {
  DriftSessionLogRepository(this._db);

  final AppDatabase _db;

  @override
  Future<List<SessionLogRecord>> listSessionLogs(
    String profileId, {
    int? limit,
  }) async {
    final query = _db.select(_db.sessionLogsTable)
      ..where((t) => t.profileId.equals(profileId))
      ..orderBy(<OrderingTerm Function($SessionLogsTableTable)>[
        (t) => OrderingTerm.desc(t.createdAt),
      ]);
    if (limit != null) {
      query.limit(limit);
    }
    final rows = await query.get();
    return List<SessionLogRecord>.unmodifiable(
      rows.map(
        (r) => SessionLogRecord(
          id: r.id,
          profileId: r.profileId,
          dungeonId: r.dungeonId,
          scenarioType: r.scenarioType,
          subject: r.subject,
          durationSec: r.durationSec,
          correctCount: r.correctCount,
          totalCount: r.totalCount,
          correctRate: r.correctRate,
          hintsUsed: r.hintsUsed,
          starsEarned: r.starsEarned,
          xpEarned: r.xpEarned,
          stardustEarned: r.stardustEarned,
          createdAt: r.createdAt,
        ),
      ),
    );
  }

  @override
  Future<int> insertSessionLog(SessionLogRecord log) {
    return _db.into(_db.sessionLogsTable).insert(
          SessionLogsTableCompanion.insert(
            profileId: log.profileId,
            dungeonId: log.dungeonId,
            scenarioType: log.scenarioType,
            subject: log.subject,
            durationSec: log.durationSec,
            correctCount: log.correctCount,
            totalCount: log.totalCount,
            correctRate: log.correctRate,
            hintsUsed: log.hintsUsed,
            starsEarned: log.starsEarned,
            xpEarned: log.xpEarned,
            stardustEarned: log.stardustEarned,
            createdAt: log.createdAt,
          ),
        );
  }

  @override
  Future<List<DailyQuestRecord>> listDailyQuests(
    String profileId, {
    String? dateKey,
  }) async {
    final query = _db.select(_db.dailyQuestsTable)
      ..where(
        (t) => dateKey == null
            ? t.profileId.equals(profileId)
            : t.profileId.equals(profileId) & t.dateKey.equals(dateKey),
      );
    final rows = await query.get();
    return List<DailyQuestRecord>.unmodifiable(
      rows.map(
        (r) => DailyQuestRecord(
          id: r.id,
          profileId: r.profileId,
          dateKey: r.dateKey,
          templateId: r.templateId,
          cadence: r.cadence,
          targetCount: r.targetCount,
          progressCount: r.progressCount,
          claimed: r.claimed,
          updatedAt: r.updatedAt,
        ),
      ),
    );
  }

  @override
  Future<void> upsertDailyQuest(DailyQuestRecord quest) async {
    await _db.into(_db.dailyQuestsTable).insertOnConflictUpdate(
          DailyQuestsTableCompanion(
            id: Value<String>(quest.id),
            profileId: Value<String>(quest.profileId),
            dateKey: Value<String>(quest.dateKey),
            templateId: Value<String>(quest.templateId),
            cadence: Value<String>(quest.cadence),
            targetCount: Value<int>(quest.targetCount),
            progressCount: Value<int>(quest.progressCount),
            claimed: Value<bool>(quest.claimed),
            updatedAt: Value<int>(quest.updatedAt),
          ),
        );
  }
}

List<String> _decodeStringList(String rawJson) {
  try {
    final decoded = jsonDecode(rawJson);
    if (decoded is List) {
      return List<String>.unmodifiable(decoded.map((e) => e.toString()));
    }
  } catch (_) {}
  return const <String>[];
}

List<int> _decodeIntList(String rawJson) {
  try {
    final decoded = jsonDecode(rawJson);
    if (decoded is List) {
      return List<int>.unmodifiable(decoded.map((e) => (e as num).toInt()));
    }
  } catch (_) {}
  return const <int>[];
}

List<String> _mergeUniqueTags(List<String> existing, List<String> incoming) {
  final seen = <String>{};
  final merged = <String>[];
  for (final raw in <String>[...existing, ...incoming]) {
    final tag = raw.trim();
    if (tag.isNotEmpty && seen.add(tag)) {
      merged.add(tag);
    }
  }
  return List<String>.unmodifiable(merged);
}
