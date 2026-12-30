import 'dart:convert';

import '../../domain/models/domain_entities.dart';
import '../../domain/repositories/repositories.dart';

/// Namespace key for Web preview localStorage persistence.
const String kWebPreviewStorageNamespace = 'study_buddy_preview_v1';

/// Minimal synchronous key-value backend for [WebLocalGameStore].
/// Browser builds use `window.localStorage`; VM contract tests use [InMemoryKeyValueBackend].
abstract class KeyValueStoreBackend {
  String? read(String key);
  void write(String key, String value);
  void remove(String key);
}

class InMemoryKeyValueBackend implements KeyValueStoreBackend {
  final Map<String, String> _entries = <String, String>{};

  @override
  String? read(String key) => _entries[key];

  @override
  void write(String key, String value) {
    _entries[key] = value;
  }

  @override
  void remove(String key) {
    _entries.remove(key);
  }
}

class _StoreState {
  _StoreState({
    Map<String, ChildProfile>? profiles,
    Map<String, InstalledPackRecord>? installedPacks,
    Map<String, KpMasteryRecord>? kpMastery,
    Map<String, DungeonProgressRecord>? dungeonProgress,
    Map<String, CompanionStateRecord>? companions,
    Map<String, InventoryItemRecord>? inventory,
    Map<String, StoryProgressRecord>? stories,
    List<SessionLogRecord>? sessionLogs,
    List<MistakeRecord>? mistakes,
    Map<String, DailyQuestRecord>? dailyQuests,
    Map<String, ParentSettingsRecord>? parentSettings,
    this.nextSessionLogId = 1,
    this.nextMistakeId = 1,
  })  : profiles = profiles ?? <String, ChildProfile>{},
        installedPacks = installedPacks ?? <String, InstalledPackRecord>{},
        kpMastery = kpMastery ?? <String, KpMasteryRecord>{},
        dungeonProgress = dungeonProgress ?? <String, DungeonProgressRecord>{},
        companions = companions ?? <String, CompanionStateRecord>{},
        inventory = inventory ?? <String, InventoryItemRecord>{},
        stories = stories ?? <String, StoryProgressRecord>{},
        sessionLogs = sessionLogs ?? <SessionLogRecord>[],
        mistakes = mistakes ?? <MistakeRecord>[],
        dailyQuests = dailyQuests ?? <String, DailyQuestRecord>{},
        parentSettings = parentSettings ?? <String, ParentSettingsRecord>{};

  final Map<String, ChildProfile> profiles;
  final Map<String, InstalledPackRecord> installedPacks;
  final Map<String, KpMasteryRecord> kpMastery;
  final Map<String, DungeonProgressRecord> dungeonProgress;
  final Map<String, CompanionStateRecord> companions;
  final Map<String, InventoryItemRecord> inventory;
  final Map<String, StoryProgressRecord> stories;
  final List<SessionLogRecord> sessionLogs;
  final List<MistakeRecord> mistakes;
  final Map<String, DailyQuestRecord> dailyQuests;
  final Map<String, ParentSettingsRecord> parentSettings;
  int nextSessionLogId;
  int nextMistakeId;

  _StoreState clone() => _StoreState.fromJson(toJson());

  Map<String, dynamic> toJson() => <String, dynamic>{
        'schema_version': 1,
        'next_session_log_id': nextSessionLogId,
        'next_mistake_id': nextMistakeId,
        'profiles': profiles.values.map((e) => e.toJson()).toList(),
        'installed_packs':
            installedPacks.values.map((e) => e.toJson()).toList(),
        'kp_mastery': kpMastery.values.map((e) => e.toJson()).toList(),
        'dungeon_progress':
            dungeonProgress.values.map((e) => e.toJson()).toList(),
        'companions': companions.values.map((e) => e.toJson()).toList(),
        'inventory': inventory.values.map((e) => e.toJson()).toList(),
        'stories': stories.values.map((e) => e.toJson()).toList(),
        'session_logs': sessionLogs.map((e) => e.toJson()).toList(),
        'mistakes': mistakes.map((e) => e.toJson()).toList(),
        'daily_quests': dailyQuests.values.map((e) => e.toJson()).toList(),
        'parent_settings':
            parentSettings.values.map((e) => e.toJson()).toList(),
      };

  factory _StoreState.fromJson(Map<String, dynamic> json) {
    final state = _StoreState(
      nextSessionLogId: (json['next_session_log_id'] as num?)?.toInt() ?? 1,
      nextMistakeId: (json['next_mistake_id'] as num?)?.toInt() ?? 1,
    );

    for (final raw in json['profiles'] as List<dynamic>? ?? const []) {
      final item = ChildProfile.fromJson(Map<String, dynamic>.from(raw as Map));
      state.profiles[item.id] = item;
    }
    for (final raw in json['installed_packs'] as List<dynamic>? ?? const []) {
      final item =
          InstalledPackRecord.fromJson(Map<String, dynamic>.from(raw as Map));
      state.installedPacks[item.packId] = item;
    }
    for (final raw in json['kp_mastery'] as List<dynamic>? ?? const []) {
      final item =
          KpMasteryRecord.fromJson(Map<String, dynamic>.from(raw as Map));
      state.kpMastery[_pairKey(item.profileId, item.kpId)] = item;
    }
    for (final raw in json['dungeon_progress'] as List<dynamic>? ?? const []) {
      final item =
          DungeonProgressRecord.fromJson(Map<String, dynamic>.from(raw as Map));
      state.dungeonProgress[_pairKey(item.profileId, item.dungeonId)] = item;
    }
    for (final raw in json['companions'] as List<dynamic>? ?? const []) {
      final item =
          CompanionStateRecord.fromJson(Map<String, dynamic>.from(raw as Map));
      state.companions[_pairKey(item.profileId, item.companionId)] = item;
    }
    for (final raw in json['inventory'] as List<dynamic>? ?? const []) {
      final item =
          InventoryItemRecord.fromJson(Map<String, dynamic>.from(raw as Map));
      state.inventory[_pairKey(item.profileId, item.rewardId)] = item;
    }
    for (final raw in json['stories'] as List<dynamic>? ?? const []) {
      final item =
          StoryProgressRecord.fromJson(Map<String, dynamic>.from(raw as Map));
      state.stories[_pairKey(item.profileId, item.storyId)] = item;
    }
    for (final raw in json['session_logs'] as List<dynamic>? ?? const []) {
      state.sessionLogs.add(
        SessionLogRecord.fromJson(Map<String, dynamic>.from(raw as Map)),
      );
    }
    for (final raw in json['mistakes'] as List<dynamic>? ?? const []) {
      state.mistakes.add(
        MistakeRecord.fromJson(Map<String, dynamic>.from(raw as Map)),
      );
    }
    for (final raw in json['daily_quests'] as List<dynamic>? ?? const []) {
      final item =
          DailyQuestRecord.fromJson(Map<String, dynamic>.from(raw as Map));
      state.dailyQuests[item.id] = item;
    }
    for (final raw in json['parent_settings'] as List<dynamic>? ?? const []) {
      final item =
          ParentSettingsRecord.fromJson(Map<String, dynamic>.from(raw as Map));
      state.parentSettings[item.profileId] = item;
    }
    return state;
  }
}

String _pairKey(String a, String b) => '$a::$b';

/// Zero-WASM lightweight local store implementing all 5 domain repositories and
/// atomic transactions over an in-memory state + JSON snapshot backend.
class WebLocalGameStore implements GameStorageBundle {
  WebLocalGameStore({
    KeyValueStoreBackend? backend,
    this.storageKey = kWebPreviewStorageNamespace,
  }) : _backend = backend ?? InMemoryKeyValueBackend() {
    _state = _loadInitialState();
    _profilesRepo = _WebProfileRepository(this);
    _companionInventoryRepo = _WebCompanionInventoryRepository(this);
    _storiesRepo = _WebStoryProgressRepository(this);
    _dungeonsRepo = _WebDungeonProgressRepository(this);
    _sessionsRepo = _WebSessionLogRepository(this);
  }

  final KeyValueStoreBackend _backend;
  final String storageKey;
  late _StoreState _state;

  late final ProfileRepository _profilesRepo;
  late final CompanionInventoryRepository _companionInventoryRepo;
  late final StoryProgressRepository _storiesRepo;
  late final DungeonProgressRepository _dungeonsRepo;
  late final SessionLogRepository _sessionsRepo;

  @override
  ProfileRepository get profiles => _profilesRepo;

  @override
  CompanionInventoryRepository get companionInventory =>
      _companionInventoryRepo;

  @override
  StoryProgressRepository get stories => _storiesRepo;

  @override
  DungeonProgressRepository get dungeons => _dungeonsRepo;

  @override
  SessionLogRepository get sessions => _sessionsRepo;

  _StoreState _loadInitialState() {
    try {
      final raw = _backend.read(storageKey);
      if (raw == null || raw.isEmpty) {
        return _StoreState();
      }
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return _StoreState.fromJson(decoded);
      }
    } catch (_) {
      // Corrupt or unavailable snapshot gracefully falls back to clean store.
    }
    return _StoreState();
  }

  void _persist() {
    try {
      _backend.write(storageKey, jsonEncode(_state.toJson()));
    } catch (_) {
      // Storage quota or private mode failure keeps in-memory session usable.
    }
  }

  Future<void> _runAtomic(
    Future<void> Function(_StoreState draft) action, {
    Future<void> Function()? beforeCommitHook,
  }) async {
    final draft = _state.clone();
    await action(draft);
    if (beforeCommitHook != null) {
      await beforeCommitHook();
    }
    _state = draft;
    _persist();
  }

  void _addInventoryInState(
    _StoreState target, {
    required String profileId,
    required String rewardId,
    required String category,
    required int delta,
    required int nowMs,
  }) {
    final key = _pairKey(profileId, rewardId);
    final existing = target.inventory[key];
    if (existing == null) {
      final initialQty = delta < 0 ? 0 : delta;
      target.inventory[key] = InventoryItemRecord(
        profileId: profileId,
        rewardId: rewardId,
        category: category,
        quantity: initialQty,
        upgradeLevel: 1,
        unlockedAt: nowMs,
        updatedAt: nowMs,
      );
    } else {
      final nextQty = existing.quantity + delta;
      target.inventory[key] = existing.copyWith(
        quantity: nextQty < 0 ? 0 : nextQty,
        updatedAt: nowMs,
      );
    }
  }

  MistakeRecord _upsertMistakeInState(
    _StoreState target,
    MistakeRecord record,
  ) {
    var targetIndex = -1;
    // Prefer an active record for `(profileId, questionId)`.
    for (var i = target.mistakes.length - 1; i >= 0; i--) {
      final m = target.mistakes[i];
      if (m.profileId == record.profileId &&
          m.questionId == record.questionId &&
          m.resolvedAt == null) {
        targetIndex = i;
        break;
      }
    }
    // Otherwise reopen the most recent record for `(profileId, questionId)`.
    if (targetIndex < 0) {
      for (var i = target.mistakes.length - 1; i >= 0; i--) {
        final m = target.mistakes[i];
        if (m.profileId == record.profileId &&
            m.questionId == record.questionId) {
          targetIndex = i;
          break;
        }
      }
    }

    if (targetIndex >= 0) {
      final existing = target.mistakes[targetIndex];
      final mergedTags = _mergeUniqueTags(existing.errorTags, record.errorTags);
      final updated = existing.copyWith(
        wrongAnswerJson: record.wrongAnswerJson,
        errorTags: mergedTags,
        srsStage: 0,
        nextReviewAt: record.nextReviewAt,
        clearResolvedAt: true,
      );
      target.mistakes[targetIndex] = updated;
      return updated;
    }

    final id = target.nextMistakeId++;
    final inserted = record.copyWith(
      id: id,
      errorTags: _mergeUniqueTags(const <String>[], record.errorTags),
      srsStage: 0,
      clearResolvedAt: true,
    );
    target.mistakes.add(inserted);
    return inserted;
  }

  void _updateMistakeInState(_StoreState target, MistakeRecord record) {
    final dedupedTags = _mergeUniqueTags(const <String>[], record.errorTags);
    final clean = record.copyWith(errorTags: dedupedTags);

    var targetIndex = -1;
    if (clean.id != null) {
      targetIndex = target.mistakes.indexWhere((m) => m.id == clean.id);
    }
    if (targetIndex < 0) {
      for (var i = target.mistakes.length - 1; i >= 0; i--) {
        final m = target.mistakes[i];
        if (m.profileId == clean.profileId &&
            m.questionId == clean.questionId) {
          targetIndex = i;
          break;
        }
      }
    }

    if (targetIndex >= 0) {
      final existingId = target.mistakes[targetIndex].id;
      final existingCreatedAt = target.mistakes[targetIndex].createdAt;
      target.mistakes[targetIndex] = clean.copyWith(
        id: existingId,
        createdAt: existingCreatedAt,
      );
    } else {
      final id = target.nextMistakeId++;
      target.mistakes.add(clean.copyWith(id: id));
    }
  }

  @override
  Future<void> createProfileTransaction(CreateProfileRequest request) {
    return _runAtomic((draft) async {
      draft.profiles[request.profile.id] = request.profile;
      draft.companions[_pairKey(
        request.starterCompanion.profileId,
        request.starterCompanion.companionId,
      )] = request.starterCompanion;
      draft.parentSettings[request.initialSettings.profileId] =
          request.initialSettings;
      for (final dp in request.initialDungeons) {
        draft.dungeonProgress[_pairKey(dp.profileId, dp.dungeonId)] = dp;
      }
    });
  }

  @override
  Future<void> completeStoryTransaction(
    StoryCompletionWriteRequest request, {
    Future<void> Function()? beforeCommitHook,
  }) {
    return _runAtomic(
      (draft) async {
        draft.stories[
            _pairKey(request.profileId, request.storyProgress.storyId)] =
            request.storyProgress;

        if (request.markOnboardingCompleted) {
          final profile = draft.profiles[request.profileId];
          if (profile != null) {
            draft.profiles[request.profileId] = profile.copyWith(
              onboardingCompleted: true,
              updatedAt: request.nowMs,
            );
          }
        }

        if (request.updatedCompanion != null) {
          final c = request.updatedCompanion!;
          draft.companions[_pairKey(c.profileId, c.companionId)] = c;
        }

        for (final rewardId in request.rewardIds) {
          _addInventoryInState(
            draft,
            profileId: request.profileId,
            rewardId: rewardId,
            category: request.rewardCategoryById[rewardId] ?? 'badge',
            delta: 1,
            nowMs: request.nowMs,
          );
        }
      },
      beforeCommitHook: beforeCommitHook,
    );
  }

  @override
  Future<void> completePreviewTransaction(
    PreviewCompletionWriteRequest request, {
    Future<void> Function()? beforeCommitHook,
  }) {
    return _runAtomic(
      (draft) async {
        final profileId = request.updatedProfile.id;
        draft.profiles[profileId] = request.updatedProfile;

        if (request.updatedCompanion != null) {
          final c = request.updatedCompanion!;
          draft.companions[_pairKey(c.profileId, c.companionId)] = c;
        }

        for (final kp in request.kpMasteryUpdates) {
          draft.kpMastery[_pairKey(kp.profileId, kp.kpId)] = kp;
        }

        final logId = draft.nextSessionLogId++;
        draft.sessionLogs.add(request.sessionLog.copyWith(id: logId));

        for (final mistake in request.mistakeUpdates) {
          if (mistake.id != null) {
            _updateMistakeInState(draft, mistake);
          } else {
            _upsertMistakeInState(draft, mistake);
          }
        }
      },
      beforeCommitHook: beforeCommitHook,
    );
  }

  @override
  Future<void> runSettlementTransaction(
    DungeonSettlementWriteRequest request, {
    Future<void> Function()? beforeCommitHook,
  }) {
    return _runAtomic(
      (draft) async {
        final profileId = request.updatedProfile.id;
        draft.profiles[profileId] = request.updatedProfile;

        if (request.updatedCompanion != null) {
          final c = request.updatedCompanion!;
          draft.companions[_pairKey(c.profileId, c.companionId)] = c;
        }

        final dp = request.dungeonProgress;
        final dpKey = _pairKey(dp.profileId, dp.dungeonId);
        final prevDp = draft.dungeonProgress[dpKey];
        final mergedDp = prevDp == null
            ? dp
            : dp.copyWith(
                bestStars: dp.bestStars > prevDp.bestStars
                    ? dp.bestStars
                    : prevDp.bestStars,
                unlocked: dp.unlocked || prevDp.unlocked,
              );
        draft.dungeonProgress[dpKey] = mergedDp;

        for (final unlockedId in request.newlyUnlockedDungeonIds) {
          final key = _pairKey(profileId, unlockedId);
          final existing = draft.dungeonProgress[key];
          if (existing == null) {
            draft.dungeonProgress[key] = DungeonProgressRecord(
              profileId: profileId,
              dungeonId: unlockedId,
              bestStars: 0,
              clearCount: 0,
              unlocked: true,
            );
          } else if (!existing.unlocked) {
            draft.dungeonProgress[key] = existing.copyWith(unlocked: true);
          }
        }

        for (final kp in request.kpMasteryUpdates) {
          draft.kpMastery[_pairKey(kp.profileId, kp.kpId)] = kp;
        }

        for (final entry in request.itemDrops.entries) {
          _addInventoryInState(
            draft,
            profileId: profileId,
            rewardId: entry.key,
            category: request.rewardCategoryById[entry.key] ?? 'craft_material',
            delta: entry.value,
            nowMs: request.nowMs,
          );
        }

        final logId = draft.nextSessionLogId++;
        draft.sessionLogs.add(request.sessionLog.copyWith(id: logId));

        final handledQuestionIds = <String>{};
        for (final update in request.mistakeUpdates) {
          handledQuestionIds.add(update.questionId);
          if (update.id != null) {
            _updateMistakeInState(draft, update);
          } else {
            _upsertMistakeInState(draft, update);
          }
        }

        for (final mistake in request.mistakes) {
          if (handledQuestionIds.contains(mistake.questionId)) {
            continue;
          }
          _upsertMistakeInState(draft, mistake);
        }
      },
      beforeCommitHook: beforeCommitHook,
    );
  }

  @override
  Future<void> close() async {
    // Nothing to release for localStorage / memory store.
  }
}

class _WebProfileRepository implements ProfileRepository {
  _WebProfileRepository(this._store);

  final WebLocalGameStore _store;

  @override
  Future<ChildProfile?> getPrimaryProfile() async {
    if (_store._state.profiles.isEmpty) {
      return null;
    }
    final sorted = _store._state.profiles.values.toList()
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return sorted.first;
  }

  @override
  Future<ChildProfile?> getProfileById(String profileId) async =>
      _store._state.profiles[profileId];

  @override
  Future<void> saveProfile(ChildProfile profile) async {
    _store._state.profiles[profile.id] = profile;
    _store._persist();
  }

  @override
  Future<ParentSettingsRecord?> getParentSettings(String profileId) async =>
      _store._state.parentSettings[profileId];

  @override
  Future<void> saveParentSettings(ParentSettingsRecord settings) async {
    _store._state.parentSettings[settings.profileId] = settings;
    _store._persist();
  }

  @override
  Future<List<InstalledPackRecord>> listInstalledPacks() async =>
      List<InstalledPackRecord>.unmodifiable(
        _store._state.installedPacks.values,
      );

  @override
  Future<void> upsertInstalledPack(InstalledPackRecord pack) async {
    _store._state.installedPacks[pack.packId] = pack;
    _store._persist();
  }
}

class _WebCompanionInventoryRepository implements CompanionInventoryRepository {
  _WebCompanionInventoryRepository(this._store);

  final WebLocalGameStore _store;

  @override
  Future<List<CompanionStateRecord>> listCompanions(String profileId) async =>
      List<CompanionStateRecord>.unmodifiable(
        _store._state.companions.values.where((c) => c.profileId == profileId),
      );

  @override
  Future<CompanionStateRecord?> getCompanion(
    String profileId,
    String companionId,
  ) async =>
      _store._state.companions[_pairKey(profileId, companionId)];

  @override
  Future<void> upsertCompanion(CompanionStateRecord state) async {
    _store._state.companions[_pairKey(state.profileId, state.companionId)] =
        state;
    _store._persist();
  }

  @override
  Future<List<InventoryItemRecord>> listInventory(String profileId) async =>
      List<InventoryItemRecord>.unmodifiable(
        _store._state.inventory.values.where((i) => i.profileId == profileId),
      );

  @override
  Future<InventoryItemRecord?> getInventoryItem(
    String profileId,
    String rewardId,
  ) async =>
      _store._state.inventory[_pairKey(profileId, rewardId)];

  @override
  Future<void> upsertInventoryItem(InventoryItemRecord item) async {
    _store._state.inventory[_pairKey(item.profileId, item.rewardId)] = item;
    _store._persist();
  }

  @override
  Future<void> addInventoryQuantity({
    required String profileId,
    required String rewardId,
    required String category,
    required int delta,
    required int nowMs,
  }) async {
    _store._addInventoryInState(
      _store._state,
      profileId: profileId,
      rewardId: rewardId,
      category: category,
      delta: delta,
      nowMs: nowMs,
    );
    _store._persist();
  }
}

class _WebStoryProgressRepository implements StoryProgressRepository {
  _WebStoryProgressRepository(this._store);

  final WebLocalGameStore _store;

  @override
  Future<List<StoryProgressRecord>> listStoryProgress(String profileId) async =>
      List<StoryProgressRecord>.unmodifiable(
        _store._state.stories.values.where((s) => s.profileId == profileId),
      );

  @override
  Future<StoryProgressRecord?> getStoryProgress(
    String profileId,
    String storyId,
  ) async =>
      _store._state.stories[_pairKey(profileId, storyId)];

  @override
  Future<void> upsertStoryProgress(StoryProgressRecord progress) async {
    _store._state.stories[_pairKey(progress.profileId, progress.storyId)] =
        progress;
    _store._persist();
  }

  @override
  Future<List<StoryProgressRecord>> listCollectedStorybookPages(
    String profileId,
  ) async {
    final items = _store._state.stories.values
        .where(
          (s) =>
              s.profileId == profileId &&
              s.completed &&
              s.storybookPageId != null,
        )
        .toList()
      ..sort((a, b) => (a.completedAt ?? 0).compareTo(b.completedAt ?? 0));
    return List<StoryProgressRecord>.unmodifiable(items);
  }
}

class _WebDungeonProgressRepository implements DungeonProgressRepository {
  _WebDungeonProgressRepository(this._store);

  final WebLocalGameStore _store;

  @override
  Future<List<DungeonProgressRecord>> listDungeonProgress(
    String profileId,
  ) async =>
      List<DungeonProgressRecord>.unmodifiable(
        _store._state.dungeonProgress.values
            .where((d) => d.profileId == profileId),
      );

  @override
  Future<DungeonProgressRecord?> getDungeonProgress(
    String profileId,
    String dungeonId,
  ) async =>
      _store._state.dungeonProgress[_pairKey(profileId, dungeonId)];

  @override
  Future<void> upsertDungeonProgress(DungeonProgressRecord progress) async {
    _store._state
        .dungeonProgress[_pairKey(progress.profileId, progress.dungeonId)] =
        progress;
    _store._persist();
  }

  @override
  Future<List<KpMasteryRecord>> listKpMastery(String profileId) async =>
      List<KpMasteryRecord>.unmodifiable(
        _store._state.kpMastery.values.where((k) => k.profileId == profileId),
      );

  @override
  Future<Map<String, KpMasteryRecord>> getKpMasteryMap(
    String profileId,
  ) async =>
      Map<String, KpMasteryRecord>.unmodifiable(<String, KpMasteryRecord>{
        for (final k in _store._state.kpMastery.values)
          if (k.profileId == profileId) k.kpId: k,
      });

  @override
  Future<void> upsertKpMastery(KpMasteryRecord record) async {
    _store._state.kpMastery[_pairKey(record.profileId, record.kpId)] = record;
    _store._persist();
  }

  @override
  Future<List<MistakeRecord>> listMistakes(String profileId) async {
    final items = _store._state.mistakes
        .where((m) => m.profileId == profileId)
        .toList()
      ..sort((a, b) => (a.id ?? 0).compareTo(b.id ?? 0));
    return List<MistakeRecord>.unmodifiable(items);
  }

  @override
  Future<List<MistakeRecord>> listActiveMistakes(String profileId) async {
    final items = _store._state.mistakes
        .where((m) => m.profileId == profileId && m.resolvedAt == null)
        .toList()
      ..sort((a, b) {
        final byReview = a.nextReviewAt.compareTo(b.nextReviewAt);
        if (byReview != 0) {
          return byReview;
        }
        final byCreated = a.createdAt.compareTo(b.createdAt);
        if (byCreated != 0) {
          return byCreated;
        }
        return (a.id ?? 0).compareTo(b.id ?? 0);
      });
    return List<MistakeRecord>.unmodifiable(items);
  }

  @override
  Future<List<MistakeRecord>> listDueMistakes(
    String profileId, {
    required int nowMs,
  }) async {
    final items = _store._state.mistakes
        .where(
          (m) =>
              m.profileId == profileId &&
              m.resolvedAt == null &&
              m.nextReviewAt <= nowMs,
        )
        .toList()
      ..sort((a, b) {
        final byReview = a.nextReviewAt.compareTo(b.nextReviewAt);
        if (byReview != 0) {
          return byReview;
        }
        final byStage = a.srsStage.compareTo(b.srsStage);
        if (byStage != 0) {
          return byStage;
        }
        final byCreated = a.createdAt.compareTo(b.createdAt);
        if (byCreated != 0) {
          return byCreated;
        }
        return (a.id ?? 0).compareTo(b.id ?? 0);
      });
    return List<MistakeRecord>.unmodifiable(items);
  }

  @override
  Future<int> insertMistake(MistakeRecord record) async {
    final id = _store._state.nextMistakeId++;
    _store._state.mistakes.add(record.copyWith(id: id));
    _store._persist();
    return id;
  }

  @override
  Future<MistakeRecord> upsertMistakeOnWrong(MistakeRecord record) async {
    final saved = _store._upsertMistakeInState(_store._state, record);
    _store._persist();
    return saved;
  }

  @override
  Future<void> updateMistake(MistakeRecord record) async {
    _store._updateMistakeInState(_store._state, record);
    _store._persist();
  }
}

class _WebSessionLogRepository implements SessionLogRepository {
  _WebSessionLogRepository(this._store);

  final WebLocalGameStore _store;

  @override
  Future<List<SessionLogRecord>> listSessionLogs(
    String profileId, {
    int? limit,
  }) async {
    final items = _store._state.sessionLogs
        .where((s) => s.profileId == profileId)
        .toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    if (limit != null && items.length > limit) {
      return List<SessionLogRecord>.unmodifiable(items.sublist(0, limit));
    }
    return List<SessionLogRecord>.unmodifiable(items);
  }

  @override
  Future<int> insertSessionLog(SessionLogRecord log) async {
    final id = _store._state.nextSessionLogId++;
    _store._state.sessionLogs.add(log.copyWith(id: id));
    _store._persist();
    return id;
  }

  @override
  Future<List<DailyQuestRecord>> listDailyQuests(
    String profileId, {
    String? dateKey,
  }) async =>
      List<DailyQuestRecord>.unmodifiable(
        _store._state.dailyQuests.values.where(
          (q) =>
              q.profileId == profileId &&
              (dateKey == null || q.dateKey == dateKey),
        ),
      );

  @override
  Future<void> upsertDailyQuest(DailyQuestRecord quest) async {
    _store._state.dailyQuests[quest.id] = quest;
    _store._persist();
  }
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
