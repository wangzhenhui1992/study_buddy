import 'dart:async';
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
    Map<String, StreakStateRecord>? streakStates,
    Map<String, ShopWeeklyPurchaseRecord>? shopWeeklyPurchases,
    Map<String, DailyPacingStateRecord>? dailyPacingStates,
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
        parentSettings = parentSettings ?? <String, ParentSettingsRecord>{},
        streakStates = streakStates ?? <String, StreakStateRecord>{},
        shopWeeklyPurchases =
            shopWeeklyPurchases ?? <String, ShopWeeklyPurchaseRecord>{},
        dailyPacingStates =
            dailyPacingStates ?? <String, DailyPacingStateRecord>{};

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
  final Map<String, StreakStateRecord> streakStates;
  final Map<String, ShopWeeklyPurchaseRecord> shopWeeklyPurchases;
  final Map<String, DailyPacingStateRecord> dailyPacingStates;
  int nextSessionLogId;
  int nextMistakeId;

  _StoreState clone() => _StoreState.fromJson(toJson());

  Map<String, dynamic> toJson() => <String, dynamic>{
        'schema_version': WebLocalGameStore.currentSchemaVersion,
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
        'streak_states': streakStates.values.map((e) => e.toJson()).toList(),
        'shop_weekly_purchases':
            shopWeeklyPurchases.values.map((e) => e.toJson()).toList(),
        'daily_pacing_states':
            dailyPacingStates.values.map((e) => e.toJson()).toList(),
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
    // v2 collections — gracefully default to empty when upgrading from a v1 snapshot.
    for (final raw in json['streak_states'] as List<dynamic>? ?? const []) {
      final item =
          StreakStateRecord.fromJson(Map<String, dynamic>.from(raw as Map));
      state.streakStates[item.profileId] = item;
    }
    for (final raw
        in json['shop_weekly_purchases'] as List<dynamic>? ?? const []) {
      final item = ShopWeeklyPurchaseRecord.fromJson(
        Map<String, dynamic>.from(raw as Map),
      );
      state.shopWeeklyPurchases[
          _tripleKey(item.profileId, item.weekKey, item.shopItemId)] = item;
    }
    for (final raw
        in json['daily_pacing_states'] as List<dynamic>? ?? const []) {
      final item = DailyPacingStateRecord.fromJson(
        Map<String, dynamic>.from(raw as Map),
      );
      state.dailyPacingStates[_pairKey(item.profileId, item.dateKey)] = item;
    }
    return state;
  }

  /// Row IDs are unique across profiles. Check raw values before fromJson
  /// truncates fractional numbers. A v1 archive may lack IDs or counters,
  /// and an older browser may already have persisted them that way as v2.
  factory _StoreState.fromSnapshot(
    Map<String, dynamic> snapshot, {
    required bool fromBackup,
  }) {
    const maxSafeInteger = 9007199254740991; // Web uses JavaScript numbers.
    final strict = fromBackup && snapshot['schema_version'] != 1;
    final normalized = Map<String, dynamic>.of(snapshot);
    for (final (table, counter) in const [
      ('mistakes', 'next_mistake_id'),
      ('session_logs', 'next_session_log_id'),
    ]) {
      final rows = snapshot[table] as List? ?? const [];
      final saved = snapshot[counter];
      final validCounter = saved is int && saved > 0 && saved < maxSafeInteger;
      if (!validCounter && (strict || (fromBackup && saved != null))) {
        throw FormatException('Invalid snapshot counter: $counter');
      }
      var next = validCounter ? saved : 1;
      final seen = <int>{};
      final missing = <int>[];
      for (var i = 0; i < rows.length; i++) {
        final id = (rows[i] as Map)['id'];
        if (id is! int || id < 1 || id >= maxSafeInteger || !seen.add(id)) {
          if (strict || (fromBackup && id != null)) {
            throw FormatException('Invalid or duplicate ID in $table');
          }
          missing.add(i);
        } else if (id >= next) {
          if (strict) throw FormatException('Stale snapshot counter: $counter');
          next = id + 1;
        }
      }
      // Reserve all existing IDs first, including IDs after an unnumbered row.
      if (next + missing.length >= maxSafeInteger) {
        throw FormatException('No usable ID remaining in $table');
      }
      if (missing.isNotEmpty) {
        final repaired = List<dynamic>.of(rows);
        for (final index in missing) {
          repaired[index] = {...rows[index] as Map, 'id': next++};
        }
        normalized[table] = repaired;
      }
      normalized[counter] = next;
    }
    return _StoreState.fromJson(normalized);
  }

  /// Local boot tolerates old defaults. Import must never silently substitute
  /// those defaults for a missing collection or a missing field in a v2 file.
  factory _StoreState.fromBackup(Map<String, dynamic> snapshot) {
    final version = snapshot['schema_version'];
    if (version is! int ||
        version < 1 ||
        version > WebLocalGameStore.currentSchemaVersion) {
      throw FormatException('Unsupported Web snapshot schema_version: $version');
    }
    if (snapshot['profiles'] is! List) {
      throw const FormatException('Missing profiles');
    }
    final _StoreState draft;
    try {
      draft = _StoreState.fromSnapshot(snapshot, fromBackup: true);
    } on TypeError {
      throw const FormatException('Missing or malformed snapshot field');
    }
    // Legacy exports could omit empty collections and v2-only fields.
    if (version == 1) return draft;
    for (final entry in draft.toJson().entries) {
      final expected = entry.value;
      final actual = snapshot[entry.key];
      if (expected is List) {
        if (actual is! List || actual.length != expected.length) {
          throw FormatException('Missing or duplicate rows in ${entry.key}');
        }
        for (var i = 0; i < expected.length; i++) {
          final row = actual[i] as Map;
          for (final field in (expected[i] as Map).entries) {
            if (!row.containsKey(field.key) ||
                (field.value != null && row[field.key] == null)) {
              throw FormatException('Missing field in ${entry.key}: ${field.key}');
            }
          }
        }
      }
    }
    return draft;
  }
}

/// A restore or activity may initialize quests and rest cards while reloading.
/// Only code in the transaction's zone sees these changes until commit.
class _StoreDraft {
  _StoreDraft(this.state);
  _StoreState state;
  bool dirty = false;
}

String _pairKey(String a, String b) => '$a::$b';
String _tripleKey(String a, String b, String c) => '$a::$b::$c';

bool _shouldUpdateMistakeInPlace(MistakeRecord record) =>
    record.id != null || record.srsStage > 0 || record.resolvedAt != null;

/// Zero-WASM lightweight local store implementing all 7 domain repositories and
/// atomic transactions over an in-memory state + JSON snapshot backend.
class WebLocalGameStore implements GameStorageBundle {
  WebLocalGameStore({
    KeyValueStoreBackend? backend,
    this.storageKey = kWebPreviewStorageNamespace,
  }) : _backend = backend ?? InMemoryKeyValueBackend() {
    _live = _loadInitialState();
    _profilesRepo = _WebProfileRepository(this);
    _companionInventoryRepo = _WebCompanionInventoryRepository(this);
    _storiesRepo = _WebStoryProgressRepository(this);
    _dungeonsRepo = _WebDungeonProgressRepository(this);
    _sessionsRepo = _WebSessionLogRepository(this);
    _shopPurchasesRepo = _WebShopPurchaseRepository(this);
    _streakPacingRepo = _WebStreakPacingRepository(this);
  }

  static const int currentSchemaVersion = 2;

  final KeyValueStoreBackend _backend;
  final String storageKey;
  late _StoreState _live;
  _StoreDraft? get _draft => Zone.current[this] as _StoreDraft?;
  _StoreState get _state => _draft?.state ?? _live;

  late final ProfileRepository _profilesRepo;
  late final CompanionInventoryRepository _companionInventoryRepo;
  late final StoryProgressRepository _storiesRepo;
  late final DungeonProgressRepository _dungeonsRepo;
  late final SessionLogRepository _sessionsRepo;
  late final ShopPurchaseRepository _shopPurchasesRepo;
  late final StreakPacingRepository _streakPacingRepo;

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

  @override
  ShopPurchaseRepository get shopPurchases => _shopPurchasesRepo;

  @override
  StreakPacingRepository get streakPacing => _streakPacingRepo;

  /// Exports a canonical JSON-serializable map containing `schema_version = 2`
  /// and all 14 collections for offline `.sbk` Web backup.
  Map<String, dynamic> exportSnapshotMap() => _state.toJson();

  /// Exports a canonical JSON snapshot string for offline `.sbk` Web backup.
  String exportSnapshotJson() => jsonEncode(_state.toJson());

  /// Validates and atomically replaces the in-memory and persisted Web store
  /// state from a decoded snapshot map (supporting `schema_version` 1..2).
  /// Any parse, schema version, or commit-hook error leaves live state untouched.
  Future<void> restoreFromSnapshotMap(
    Map<String, dynamic> snapshot, {
    Future<void> Function()? beforeCommitHook,
    Future<void> Function()? verifyDraft,
  }) async {
    final draft = _StoreDraft(_StoreState.fromBackup(snapshot));
    if (verifyDraft != null) {
      await runZoned(
        verifyDraft,
        zoneValues: {this: draft},
      );
    }
    if (beforeCommitHook != null) {
      await beforeCommitHook();
    }
    _commit(draft.state);
  }

  /// Validates and atomically replaces the Web store state from a JSON string.
  Future<void> restoreFromSnapshotJson(
    String rawJson, {
    Future<void> Function()? beforeCommitHook,
  }) async {
    final decoded = jsonDecode(rawJson);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Web backup snapshot root must be a JSON object');
    }
    await restoreFromSnapshotMap(
      decoded,
      beforeCommitHook: beforeCommitHook,
    );
  }

  _StoreState _loadInitialState() {
    try {
      final raw = _backend.read(storageKey);
      if (raw == null || raw.isEmpty) {
        return _StoreState();
      }
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        final rawVersion = decoded['schema_version'];
        if (rawVersion == null ||
            (rawVersion is int &&
                rawVersion >= 1 &&
                rawVersion <= currentSchemaVersion)) {
          return _StoreState.fromSnapshot(decoded, fromBackup: false);
        }
      }
    } catch (_) {
      // Corrupt or unavailable snapshot gracefully falls back to clean store.
    }
    return _StoreState();
  }

  void _persist() {
    final draft = _draft;
    if (draft != null) {
      draft.dirty = true;
      return;
    }
    try {
      _backend.write(storageKey, jsonEncode(_state.toJson()));
    } catch (_) {
      // Storage quota or private mode failure keeps in-memory session usable.
    }
  }

  // Persist before exposing new state. A full browser store is a failed
  // transaction, so the UI must not claim an import or settlement succeeded.
  void _commit(_StoreState draft) {
    final outer = _draft;
    if (outer != null) {
      outer.state = draft;
      outer.dirty = true;
      return;
    }
    _backend.write(storageKey, jsonEncode(draft.toJson()));
    _live = draft;
  }

  @override
  Future<T> runActivityTransaction<T>(Future<T> Function() activity) async {
    final draft = _StoreDraft(_state.clone());
    final result = await runZoned(activity, zoneValues: {this: draft});
    if (draft.dirty) _commit(draft.state);
    return result;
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
    _commit(draft);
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
      // Prefer active row for `(profileId, questionId)` first.
      for (var i = target.mistakes.length - 1; i >= 0; i--) {
        final m = target.mistakes[i];
        if (m.profileId == clean.profileId &&
            m.questionId == clean.questionId &&
            m.resolvedAt == null) {
          targetIndex = i;
          break;
        }
      }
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
      final existing = target.mistakes[targetIndex];
      final mergedTags = dedupedTags.isEmpty
          ? existing.errorTags
          : _mergeUniqueTags(existing.errorTags, dedupedTags);
      target.mistakes[targetIndex] = clean.copyWith(
        id: existing.id,
        errorTags: mergedTags,
        createdAt: existing.createdAt,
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
          if (_shouldUpdateMistakeInPlace(mistake)) {
            _updateMistakeInState(draft, mistake);
          } else {
            _upsertMistakeInState(draft, mistake);
          }
        }
        final checkin = request.checkin;
        if (checkin != null) {
          _applyCheckin(draft, checkin);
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
          if (_shouldUpdateMistakeInPlace(update)) {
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
  Future<void> feedCompanionTransaction(
    FeedCompanionRequest request, {
    Future<void> Function()? beforeCommitHook,
  }) {
    return _runAtomic(
      (draft) async {
        if (request.snackQuantity <= 0) {
          throw ArgumentError.value(
            request.snackQuantity,
            'snackQuantity',
            'Must be > 0',
          );
        }
        final snackKey = _pairKey(request.profileId, request.snackRewardId);
        final snack = draft.inventory[snackKey];
        if (snack == null || snack.quantity < request.snackQuantity) {
          throw StateError(
            'Insufficient pet snack ${request.snackRewardId} '
            '(have ${snack?.quantity ?? 0}, need ${request.snackQuantity})',
          );
        }
        draft.inventory[snackKey] = snack.copyWith(
          quantity: snack.quantity - request.snackQuantity,
          updatedAt: request.nowMs,
        );

        final compKey = _pairKey(
          request.profileId,
          request.updatedCompanion.companionId,
        );
        final existingComp = draft.companions[compKey];
        final incoming = request.updatedCompanion;
        final safeCompanion = existingComp == null
            ? incoming
            : incoming.copyWith(
                bondPoints: incoming.bondPoints < existingComp.bondPoints
                    ? existingComp.bondPoints
                    : incoming.bondPoints,
                evolutionStage:
                    incoming.evolutionStage < existingComp.evolutionStage
                        ? existingComp.evolutionStage
                        : incoming.evolutionStage,
                unlockedAt: existingComp.unlockedAt,
                updatedAt: request.nowMs,
              );
        draft.companions[compKey] = safeCompanion;
      },
      beforeCommitHook: beforeCommitHook,
    );
  }

  @override
  Future<void> switchCompanionTransaction(
    SwitchCompanionRequest request, {
    Future<void> Function()? beforeCommitHook,
  }) {
    return _runAtomic(
      (draft) async {
        final profile = draft.profiles[request.profileId];
        if (profile == null) {
          throw StateError('Profile not found: ${request.profileId}');
        }
        final compKey = _pairKey(request.profileId, request.companionId);
        if (!draft.companions.containsKey(compKey)) {
          draft.companions[compKey] = request.initialCompanionState ??
              CompanionStateRecord(
                profileId: request.profileId,
                companionId: request.companionId,
                bondPoints: 0,
                evolutionStage: 1,
                unlockedAt: request.nowMs,
                updatedAt: request.nowMs,
              );
        }
        draft.profiles[request.profileId] = profile.copyWith(
          activeCompanionId: request.companionId,
          updatedAt: request.nowMs,
        );
      },
      beforeCommitHook: beforeCommitHook,
    );
  }

  @override
  Future<void> equipInventorySlotTransaction(
    EquipInventorySlotRequest request, {
    Future<void> Function()? beforeCommitHook,
  }) {
    return _runAtomic(
      (draft) async {
        final slot = request.slot.trim();
        if (slot.isEmpty || slot == 'pet_gear') {
          throw ArgumentError.value(
            request.slot,
            'slot',
            'pet_gear must use equipPetGearTransaction; slot cannot be empty',
          );
        }

        InventoryItemRecord? targetItem;
        if (request.rewardId != null) {
          targetItem =
              draft.inventory[_pairKey(request.profileId, request.rewardId!)];
          if (targetItem == null || targetItem.quantity <= 0) {
            throw StateError(
              'Cannot equip unowned item ${request.rewardId} in slot $slot',
            );
          }
        }

        // Clear any existing item currently equipped in the same slot.
        final keysToClear = <String>[];
        for (final entry in draft.inventory.entries) {
          final item = entry.value;
          if (item.profileId == request.profileId &&
              item.equippedSlot == slot &&
              item.rewardId != request.rewardId) {
            keysToClear.add(entry.key);
          }
        }
        for (final key in keysToClear) {
          final oldItem = draft.inventory[key]!;
          draft.inventory[key] = oldItem.copyWith(
            clearEquippedSlot: true,
            updatedAt: request.nowMs,
          );
        }

        if (targetItem != null) {
          draft.inventory[_pairKey(request.profileId, targetItem.rewardId)] =
              targetItem.copyWith(
            equippedSlot: slot,
            updatedAt: request.nowMs,
          );
        }
      },
      beforeCommitHook: beforeCommitHook,
    );
  }

  @override
  Future<void> equipPetGearTransaction(
    EquipPetGearRequest request, {
    Future<void> Function()? beforeCommitHook,
  }) {
    return _runAtomic(
      (draft) async {
        final compKey = _pairKey(request.profileId, request.companionId);
        final companion = draft.companions[compKey];
        if (companion == null) {
          throw StateError(
            'Companion ${request.companionId} is not unlocked for ${request.profileId}',
          );
        }
        if (request.petGearRewardId != null) {
          final gearItem = draft.inventory[
              _pairKey(request.profileId, request.petGearRewardId!)];
          if (gearItem == null || gearItem.quantity <= 0) {
            throw StateError(
              'Cannot equip unowned pet gear ${request.petGearRewardId}',
            );
          }
        }
        draft.companions[compKey] = companion.copyWith(
          equippedPetGearId: request.petGearRewardId,
          clearEquippedPetGear: request.petGearRewardId == null,
          updatedAt: request.nowMs,
        );
      },
      beforeCommitHook: beforeCommitHook,
    );
  }

  @override
  Future<void> executeForgeTransaction(
    ForgeTransactionRequest request, {
    Future<void> Function()? beforeCommitHook,
  }) {
    return _runAtomic(
      (draft) async {
        if (request.recipeType != 'craft' &&
            request.recipeType != 'upgrade' &&
            request.recipeType != 'synthesize') {
          throw ArgumentError.value(
            request.recipeType,
            'recipeType',
            'Must be craft, upgrade, or synthesize',
          );
        }
        if (request.stardustCost < 0) {
          throw ArgumentError.value(
            request.stardustCost,
            'stardustCost',
            'Must be >= 0',
          );
        }
        if (request.outputQuantity <= 0) {
          throw ArgumentError.value(
            request.outputQuantity,
            'outputQuantity',
            'Must be > 0',
          );
        }

        final profile = draft.profiles[request.profileId];
        if (profile == null) {
          throw StateError('Profile not found: ${request.profileId}');
        }
        if (profile.stardust < request.stardustCost) {
          throw StateError(
            'Insufficient stardust (have ${profile.stardust}, need ${request.stardustCost})',
          );
        }

        for (final entry in request.consumedIngredients.entries) {
          if (entry.value <= 0) {
            throw ArgumentError.value(
              entry.value,
              'consumedIngredients[${entry.key}]',
              'Must be > 0',
            );
          }
          final item = draft.inventory[_pairKey(request.profileId, entry.key)];
          if (item == null || item.quantity < entry.value) {
            throw StateError(
              'Insufficient ingredient ${entry.key} '
              '(have ${item?.quantity ?? 0}, need ${entry.value})',
            );
          }
        }

        InventoryItemRecord? existingUpgradeTarget;
        if (request.recipeType == 'upgrade') {
          final targetLevel = request.targetUpgradeLevel;
          if (targetLevel == null || targetLevel < 2) {
            throw ArgumentError.value(
              targetLevel,
              'targetUpgradeLevel',
              'Upgrade recipe requires targetUpgradeLevel >= 2',
            );
          }
          existingUpgradeTarget = draft.inventory[
              _pairKey(request.profileId, request.outputRewardId)];
          if (existingUpgradeTarget == null ||
              existingUpgradeTarget.quantity <= 0) {
            throw StateError(
              'Cannot upgrade unowned item ${request.outputRewardId}',
            );
          }
          if (existingUpgradeTarget.upgradeLevel >= targetLevel) {
            throw StateError(
              'Item ${request.outputRewardId} is already at level '
              '${existingUpgradeTarget.upgradeLevel} (target: $targetLevel)',
            );
          }
        }

        // Deduct stardust and consumed ingredients.
        draft.profiles[request.profileId] = profile.copyWith(
          stardust: profile.stardust - request.stardustCost,
          updatedAt: request.nowMs,
        );

        for (final entry in request.consumedIngredients.entries) {
          final key = _pairKey(request.profileId, entry.key);
          final item = draft.inventory[key]!;
          draft.inventory[key] = item.copyWith(
            quantity: item.quantity - entry.value,
            updatedAt: request.nowMs,
          );
        }

        // Grant forged output or apply star upgrade.
        if (request.recipeType == 'upgrade') {
          final key = _pairKey(request.profileId, request.outputRewardId);
          final current = draft.inventory[key]!;
          draft.inventory[key] = current.copyWith(
            upgradeLevel: request.targetUpgradeLevel!,
            updatedAt: request.nowMs,
          );
        } else {
          _addInventoryInState(
            draft,
            profileId: request.profileId,
            rewardId: request.outputRewardId,
            category: request.outputCategory,
            delta: request.outputQuantity,
            nowMs: request.nowMs,
          );
        }
      },
      beforeCommitHook: beforeCommitHook,
    );
  }

  @override
  Future<void> executeShopPurchaseTransaction(
    ShopPurchaseTransactionRequest request, {
    Future<void> Function()? beforeCommitHook,
  }) {
    return _runAtomic(
      (draft) async {
        if (request.stardustPrice < 0) {
          throw ArgumentError.value(
            request.stardustPrice,
            'stardustPrice',
            'Must be >= 0',
          );
        }
        if (request.quantity <= 0) {
          throw ArgumentError.value(
            request.quantity,
            'quantity',
            'Must be > 0',
          );
        }
        if (request.weekKey.trim().isEmpty) {
          throw ArgumentError.value(
            request.weekKey,
            'weekKey',
            'Must not be empty',
          );
        }

        final profile = draft.profiles[request.profileId];
        if (profile == null) {
          throw StateError('Profile not found: ${request.profileId}');
        }
        if (profile.stardust < request.stardustPrice) {
          throw StateError(
            'Insufficient stardust (have ${profile.stardust}, need ${request.stardustPrice})',
          );
        }

        final purchaseKey =
            _tripleKey(request.profileId, request.weekKey, request.shopItemId);
        final existingPurchase = draft.shopWeeklyPurchases[purchaseKey];
        final currentCount = existingPurchase?.purchasedCount ?? 0;
        if (request.stockLimitPerWeek != null &&
            currentCount >= request.stockLimitPerWeek!) {
          throw StateError(
            'Weekly stock limit (${request.stockLimitPerWeek}) reached for '
            '${request.shopItemId} in ${request.weekKey}',
          );
        }

        draft.profiles[request.profileId] = profile.copyWith(
          stardust: profile.stardust - request.stardustPrice,
          updatedAt: request.nowMs,
        );

        _addInventoryInState(
          draft,
          profileId: request.profileId,
          rewardId: request.rewardId,
          category: request.rewardCategory,
          delta: request.quantity,
          nowMs: request.nowMs,
        );

        draft.shopWeeklyPurchases[purchaseKey] = ShopWeeklyPurchaseRecord(
          profileId: request.profileId,
          weekKey: request.weekKey,
          shopItemId: request.shopItemId,
          purchasedCount: currentCount + 1,
          updatedAt: request.nowMs,
        );
      },
      beforeCommitHook: beforeCommitHook,
    );
  }

  @override
  Future<void> claimQuestRewardTransaction(
    QuestClaimWriteRequest request, {
    Future<void> Function()? beforeCommitHook,
  }) {
    return _runAtomic(
      (draft) async {
        final existingQuest = draft.dailyQuests[request.questId];
        if (existingQuest == null ||
            existingQuest.profileId != request.profileId) {
          throw StateError('Quest not found: ${request.questId}');
        }
        if (existingQuest.claimed) {
          throw StateError('Quest already claimed: ${request.questId}');
        }
        if (!existingQuest.isCompleted) {
          throw StateError(
            'Quest ${request.questId} is not completed '
            '(${existingQuest.progressCount}/${existingQuest.targetCount})',
          );
        }

        draft.dailyQuests[request.questId] = existingQuest.copyWith(
          claimed: true,
          updatedAt: request.nowMs,
        );
        draft.profiles[request.updatedProfile.id] = request.updatedProfile;

        if (request.bonusRewardId != null && request.bonusRewardQuantity > 0) {
          _addInventoryInState(
            draft,
            profileId: request.profileId,
            rewardId: request.bonusRewardId!,
            category: request.bonusRewardCategory ?? 'badge',
            delta: request.bonusRewardQuantity,
            nowMs: request.nowMs,
          );
        }
      },
      beforeCommitHook: beforeCommitHook,
    );
  }

  void _applyCheckin(_StoreState draft, StreakCheckinWriteRequest request) {
    draft.streakStates[request.profileId] = request.streakState;

    if (request.updatedProfile != null) {
      draft.profiles[request.updatedProfile!.id] = request.updatedProfile!;
    }

    for (final rewardId in request.milestoneRewardIds) {
      _addInventoryInState(
        draft,
        profileId: request.profileId,
        rewardId: rewardId,
        category: request.rewardCategoryById[rewardId] ?? 'badge',
        delta: 1,
        nowMs: request.nowMs,
      );
    }

    for (final quest in request.questUpdates) {
      draft.dailyQuests[quest.id] = quest;
    }
  }

  @override
  Future<void> recordStreakCheckinTransaction(
    StreakCheckinWriteRequest request, {
    Future<void> Function()? beforeCommitHook,
  }) {
    return _runAtomic(
      (draft) async {
        _applyCheckin(draft, request);
      },
      beforeCommitHook: beforeCommitHook,
    );
  }

  @override
  Future<void> saveParentConfigTransaction(
    SaveParentConfigRequest request, {
    Future<void> Function()? beforeCommitHook,
  }) {
    return _runAtomic(
      (draft) async {
        draft.parentSettings[request.settings.profileId] = request.settings;
        if (request.updatedProfile != null) {
          draft.profiles[request.updatedProfile!.id] = request.updatedProfile!;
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
    if (pack.source == 'builtin') {
      _store._state.installedPacks[pack.packId] = pack;
      _store._persist();
      return;
    }
    final draft = _store._state.clone();
    draft.installedPacks[pack.packId] = pack;
    _store._commit(draft);
  }

  @override
  Future<void> deleteInstalledPack(String packId) async {
    final existing = _store._state.installedPacks[packId];
    if (existing == null) {
      return;
    }
    if (existing.source == 'builtin') {
      throw StateError('Cannot delete builtin installed pack "$packId"');
    }
    final draft = _store._state.clone();
    draft.installedPacks.remove(packId);
    _store._commit(draft);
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
  Future<Set<(String, String)>> completedLessonKeys(String profileId) async =>
      Set.unmodifiable({
        for (final log in _store._state.sessionLogs)
          if (log.profileId == profileId &&
              (log.scenarioType == 'preview' || log.scenarioType == 'video_lesson'))
            (log.scenarioType, log.dungeonId),
      });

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
    String? cadence,
  }) async =>
      List<DailyQuestRecord>.unmodifiable(
        _store._state.dailyQuests.values.where(
          (q) =>
              q.profileId == profileId &&
              (dateKey == null || q.dateKey == dateKey) &&
              (cadence == null || q.cadence == cadence),
        ),
      );

  @override
  Future<DailyQuestRecord?> getDailyQuest(
    String profileId,
    String questId,
  ) async {
    final quest = _store._state.dailyQuests[questId];
    if (quest == null || quest.profileId != profileId) {
      return null;
    }
    return quest;
  }

  @override
  Future<void> upsertDailyQuest(DailyQuestRecord quest) async {
    _store._state.dailyQuests[quest.id] = quest;
    _store._persist();
  }

  @override
  Future<void> upsertDailyQuests(List<DailyQuestRecord> quests) async {
    await _store._runAtomic((draft) async {
      for (final quest in quests) {
        draft.dailyQuests[quest.id] = quest;
      }
    });
  }
}

class _WebShopPurchaseRepository implements ShopPurchaseRepository {
  _WebShopPurchaseRepository(this._store);

  final WebLocalGameStore _store;

  @override
  Future<List<ShopWeeklyPurchaseRecord>> listWeeklyPurchases(
    String profileId, {
    String? weekKey,
  }) async =>
      List<ShopWeeklyPurchaseRecord>.unmodifiable(
        _store._state.shopWeeklyPurchases.values.where(
          (r) =>
              r.profileId == profileId &&
              (weekKey == null || r.weekKey == weekKey),
        ),
      );

  @override
  Future<ShopWeeklyPurchaseRecord?> getWeeklyPurchase(
    String profileId,
    String weekKey,
    String shopItemId,
  ) async =>
      _store._state.shopWeeklyPurchases[
          _tripleKey(profileId, weekKey, shopItemId)];

  @override
  Future<void> upsertWeeklyPurchase(ShopWeeklyPurchaseRecord record) async {
    _store._state.shopWeeklyPurchases[
        _tripleKey(record.profileId, record.weekKey, record.shopItemId)] =
        record;
    _store._persist();
  }
}

class _WebStreakPacingRepository implements StreakPacingRepository {
  _WebStreakPacingRepository(this._store);

  final WebLocalGameStore _store;

  @override
  Future<StreakStateRecord?> getStreakState(String profileId) async =>
      _store._state.streakStates[profileId];

  @override
  Future<void> saveStreakState(StreakStateRecord state) async {
    _store._state.streakStates[state.profileId] = state;
    _store._persist();
  }

  @override
  Future<DailyPacingStateRecord?> getDailyPacingState(
    String profileId,
    String dateKey,
  ) async =>
      _store._state.dailyPacingStates[_pairKey(profileId, dateKey)];

  @override
  Future<List<DailyPacingStateRecord>> listDailyPacingStates(
    String profileId,
  ) async {
    final items = _store._state.dailyPacingStates.values
        .where((p) => p.profileId == profileId)
        .toList()
      ..sort((a, b) => a.dateKey.compareTo(b.dateKey));
    return List<DailyPacingStateRecord>.unmodifiable(items);
  }

  @override
  Future<void> saveDailyPacingState(DailyPacingStateRecord state) async {
    _store._state.dailyPacingStates[_pairKey(state.profileId, state.dateKey)] =
        state;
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
