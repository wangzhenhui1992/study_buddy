import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:collection/collection.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../content_engine/content_engine.dart';
import '../../data/backup/backup_service.dart';
import '../../data/packs/external_pack_store.dart';
import '../../data/packs/grade_library.dart';
import '../../domain/avatar/avatar_growth_calculator.dart';
import '../../domain/curriculum/course_scope.dart';
import '../../domain/dungeon/dungeon.dart';
import '../../domain/economy/economy.dart';
import '../../domain/equipment/equipment.dart';
import '../../domain/models/models.dart';
import '../../domain/pacing/pacing.dart';
import '../../domain/pack_models/pack_models.dart';
import '../../domain/quests/quests.dart';
import '../../domain/repositories/repositories.dart';
import '../../domain/story/story_player_fsm.dart';
import '../../domain/video/video.dart';
import 'service_providers.dart';

/// Convenience alias matching OpenSpec / UI terminology for [ParentSettingsRecord].
typedef ParentSettings = ParentSettingsRecord;

/// Declarative status for one `companion_bond` story linked to the active companion.
class CompanionBondStoryStatus {
  const CompanionBondStoryStatus({
    required this.story,
    required this.requiredBondPoints,
    required this.isUnlocked,
    required this.isCompleted,
  });

  final StoryChapter story;
  final int requiredBondPoints;
  final bool isUnlocked;
  final bool isCompleted;
}

/// Immutable root application state combining the read-only indexed content pack
/// with the active child's persisted progression state.
class AppGameState {
  const AppGameState({
    required this.pack,
    this.installedPacks = const <InstalledPackSummary>[],
    this.selectedIslandId,
    this.profile,
    this.settings,
    this.companionsById = const <String, CompanionStateRecord>{},
    this.inventoryByRewardId = const <String, InventoryItemRecord>{},
    this.storyProgressById = const <String, StoryProgressRecord>{},
    this.dungeonProgressById = const <String, DungeonProgressRecord>{},
    this.kpMasteryById = const <String, KpMasteryRecord>{},
    this.mistakes = const <MistakeRecord>[],
    this.recentSessions = const <SessionLogRecord>[],
    this.completedLessonKeys = const <(String, String)>{},
    this.streakState,
    this.dailyQuests = const <DailyQuestRecord>[],
    this.weeklyQuests = const <DailyQuestRecord>[],
    this.resolvedQuestTemplatesById = const <String, QuestTemplate>{},
    this.weeklyShopPurchases = const <ShopWeeklyPurchaseRecord>[],
    this.todayPacingState,
    this.effectiveBonuses = EquipmentBonusSummary.zero,
  });

  static const List<String> kHeroEquipSlots = <String>[
    'head',
    'cloak',
    'weapon_tool',
    'backpack',
    'outfit',
  ];

  static const List<String> kTreehouseDecorSlots = <String>[
    'wall_lantern',
    'desk_prop',
    'window_view',
    'floor_rug',
  ];

  static const List<int> kCompanionBondStoryThresholds = <int>[50, 100, 300];

  final LoadedContentPack pack;
  final List<InstalledPackSummary> installedPacks;
  final String? selectedIslandId;
  final ChildProfile? profile;
  final ParentSettingsRecord? settings;
  final Map<String, CompanionStateRecord> companionsById;
  final Map<String, InventoryItemRecord> inventoryByRewardId;
  final Map<String, StoryProgressRecord> storyProgressById;
  final Map<String, DungeonProgressRecord> dungeonProgressById;
  final Map<String, KpMasteryRecord> kpMasteryById;
  final List<MistakeRecord> mistakes;
  final List<SessionLogRecord> recentSessions;
  final Set<(String, String)> completedLessonKeys;
  final StreakStateRecord? streakState;
  final List<DailyQuestRecord> dailyQuests;
  final List<DailyQuestRecord> weeklyQuests;
  final Map<String, QuestTemplate> resolvedQuestTemplatesById;
  final List<ShopWeeklyPurchaseRecord> weeklyShopPurchases;
  final DailyPacingStateRecord? todayPacingState;
  final EquipmentBonusSummary effectiveBonuses;

  bool get hasProfile => profile != null;
  bool get onboardingCompleted => profile?.onboardingCompleted ?? false;
  bool get showPinyinByDefault => (profile?.grade ?? 1) <= 2;

  CompanionStateRecord? get activeCompanionState {
    final compId = profile?.activeCompanionId;
    if (compId == null) {
      return null;
    }
    return companionsById[compId];
  }

  CompanionDefinition? get activeCompanionDef {
    final compId = profile?.activeCompanionId;
    if (compId == null) {
      return null;
    }
    return pack.companionsById[compId];
  }

  bool get activeCompanionHasMaterialBoost =>
      effectiveBonuses.materialDropBoost ||
      activeCompanionDef?.petSkill?.skillCode == 'material_drop_boost';

  /// True if the child has boss shield protection from equipped gear
  /// (`boss_shield_plus_one`), `rew.skill.leaf_shield`, or companion skill.
  bool get hasBossLeafShield =>
      effectiveBonuses.hasBossShield ||
      (inventoryByRewardId[BossBattleFsm.kLeafShieldRewardId]?.quantity ?? 0) >
          0 ||
      activeCompanionDef?.petSkill?.skillCode ==
          BossBattleFsm.kBossShieldPetSkillCode;

  /// All active daily + weekly quests for the current local date / ISO week.
  List<DailyQuestRecord> get allActiveQuests =>
      List<DailyQuestRecord>.unmodifiable(<DailyQuestRecord>[
        ...dailyQuests,
        ...weeklyQuests,
      ]);

  /// Number of completed quests whose rewards have not been claimed yet.
  int get claimableQuestCount => allActiveQuests.where(
        (q) => q.isCompleted && !q.claimed &&
            resolvedQuestTemplatesById.containsKey(q.templateId),
      ).length;

  /// Weekly purchase count map (`shopItemId -> purchasedCount`) for the active ISO week.
  Map<String, int> get weeklyShopPurchaseCountByItemId =>
      Map<String, int>.unmodifiable(<String, int>{
        for (final record in weeklyShopPurchases)
          if (record.purchasedCount > 0)
            record.shopItemId: record.purchasedCount,
      });

  /// Currently equipped hero equipment (`head`/`cloak`/`weapon_tool`/`backpack`)
  /// and `outfit` keyed by slot.
  Map<String, String> get equippedHeroBySlot {
    final result = <String, String>{};
    for (final item in inventoryByRewardId.values) {
      final slot = item.equippedSlot;
      if (item.quantity > 0 && slot != null && kHeroEquipSlots.contains(slot)) {
        result[slot] = item.rewardId;
      }
    }
    return Map<String, String>.unmodifiable(result);
  }

  /// Currently placed treehouse decor (`wall_lantern`/`desk_prop`/`window_view`/`floor_rug`)
  /// keyed by `treehouse_slot`.
  Map<String, String> get equippedTreehouseBySlot {
    final result = <String, String>{};
    for (final item in inventoryByRewardId.values) {
      final slot = item.equippedSlot;
      if (item.quantity > 0 &&
          slot != null &&
          kTreehouseDecorSlots.contains(slot)) {
        result[slot] = item.rewardId;
      }
    }
    return Map<String, String>.unmodifiable(result);
  }

  /// Active companion's equipped `pet_gear` reward ID (single source of truth
  /// from `companion_states.equipped_pet_gear_id`).
  String? get activePetGearId => activeCompanionState?.equippedPetGearId;

  /// Content-agnostic list of `companion_bond` stories for the active companion
  /// paired with ascending thresholds `[50, 100, 300]`.
  List<CompanionBondStoryStatus> get activeCompanionBondStories {
    final compId = profile?.activeCompanionId;
    if (compId == null) {
      return const <CompanionBondStoryStatus>[];
    }
    final bond = activeCompanionState?.bondPoints ?? 0;
    final chapters = pack
        .storiesByTrigger('companion_bond', targetId: compId)
        .toList()
      ..sort((a, b) => a.storyId.compareTo(b.storyId));

    return List<CompanionBondStoryStatus>.unmodifiable(
      <CompanionBondStoryStatus>[
        for (var i = 0; i < chapters.length; i++)
          CompanionBondStoryStatus(
            story: chapters[i],
            requiredBondPoints: i < kCompanionBondStoryThresholds.length
                ? kCompanionBondStoryThresholds[i]
                : kCompanionBondStoryThresholds.last,
            isUnlocked: bond >=
                (i < kCompanionBondStoryThresholds.length
                    ? kCompanionBondStoryThresholds[i]
                    : kCompanionBondStoryThresholds.last),
            isCompleted: isStoryCompleted(chapters[i].storyId),
          ),
      ],
    );
  }

  /// First unlocked `companion_bond` story ID for the active companion
  /// (prioritizing uncompleted stories, then allowing replay of unlocked ones).
  String? get availableCompanionBondStoryId {
    final bondStories = activeCompanionBondStories;
    final uncompleted = bondStories.firstWhereOrNull(
      (entry) => entry.isUnlocked && !entry.isCompleted,
    );
    if (uncompleted != null) {
      return uncompleted.story.storyId;
    }
    final replayable = bondStories.firstWhereOrNull((entry) => entry.isUnlocked);
    return replayable?.story.storyId;
  }

  /// True when at least one unlocked companion bond story has not been played yet.
  bool get hasNewCompanionBondStory =>
      activeCompanionBondStories.any((e) => e.isUnlocked && !e.isCompleted);

  CourseScope get courseScope => CourseScope(
    enabledSubjects: settings?.enabledSubjects,
    questions: pack.questionsById,
  );

  /// Sailing to a different island is an explicit grade choice. Without it,
  /// the child's profile takes precedence even for courses sharing an island.
  CourseBook get preferredBook {
    final visit = pack.islandsById[selectedIslandId];
    var grade = visit?.grade ?? profile?.grade ?? 1;
    if (visit != null) {
      // Some external islands borrow an entire book from a dependent pack.
      // Only an explicit visit can select it. Inspect all nodes before any
      // subject filtering, so a paused subject cannot change the grade.
      final nodes = pack.dungeonsOnIsland(visit.islandId);
      if (nodes.isNotEmpty &&
          nodes.first.grade != grade &&
          nodes.every((d) => d.grade == nodes.first.grade)) {
        grade = nodes.first.grade;
      }
    }
    return (grade: grade, semester: profile?.semester ?? 's1');
  }

  List<Dungeon> dungeonsOnIsland(String islandId) => List.unmodifiable(
    pack.dungeonsOnIsland(islandId).where(courseScope.allowsDungeon),
  );

  List<LearningMaterial> get availableMaterials =>
      List.unmodifiable(pack.materials.where(courseScope.allowsMaterial));

  List<QuestionItem> get practiceQuestions =>
      List.unmodifiable(pack.questions.where(courseScope.allowsQuestion));

  /// A saved error may still need its guide before the new grade is installed.
  bool canOpenGuide(LearningMaterial material) {
    if (!courseScope.allowsMaterial(material)) return false;
    if (currentIsland != null) return true;
    return activeMistakes.any((mistake) {
      final item = pack.questionsById[mistake.questionId];
      return item != null &&
          (item.kpIds.any(material.kpIds.contains) ||
              item.errorDiagnosis.any(
                (e) => e.recommendedMaterialId == material.materialId,
              ));
    });
  }

  /// Warmups start fresh practice. Saved mistakes keep their original books.
  List<QuestionItem> warmupQuestions(CourseBook? selection) => CourseShelf.of(
    practiceQuestions,
    (q) => (grade: q.grade, semester: q.semester),
    preferred: preferredBook,
    selection: selection,
  ).items;

  Iterable<MistakeRecord> _reviews(ReviewAvailability status) {
    final scope = courseScope;
    return mistakes.where((m) => scope.reviewAvailability(m) == status);
  }

  /// Unresolved records remain stored when their course is removed or paused.
  /// Only questions the child can actually play belong in badges and SRS.
  List<MistakeRecord> get activeMistakes {
    final list = _reviews(ReviewAvailability.ready).toList()
      ..sort((a, b) {
        final byDue = a.nextReviewAt.compareTo(b.nextReviewAt);
        if (byDue != 0) {
          return byDue;
        }
        return a.createdAt.compareTo(b.createdAt);
      });
    return List<MistakeRecord>.unmodifiable(list);
  }

  List<MistakeRecord> get offShelfMistakes =>
      List.unmodifiable(_reviews(ReviewAvailability.offShelf));

  int get pausedMistakeCount => _reviews(ReviewAvailability.paused).length;

  /// All mastered/resolved mistakes sorted by most recently resolved first.
  List<MistakeRecord> get resolvedMistakes {
    final list = _reviews(ReviewAvailability.mastered).toList()
      ..sort((a, b) => (b.resolvedAt ?? 0).compareTo(a.resolvedAt ?? 0));
    return List<MistakeRecord>.unmodifiable(list);
  }

  int get activeMistakeCount => activeMistakes.length;

  /// Active unresolved mistakes due at or before [nowMs].
  List<MistakeRecord> dueMistakesAt(int nowMs) =>
      List<MistakeRecord>.unmodifiable(
        activeMistakes.where((m) => m.nextReviewAt <= nowMs),
      );

  /// Active mistakes indexed by `questionId` for quick O(1) lookup.
  Map<String, MistakeRecord> get activeMistakesByQuestionId =>
      Map<String, MistakeRecord>.unmodifiable(<String, MistakeRecord>{
        for (final m in activeMistakes) m.questionId: m,
      });

  bool isMaterialPreviewed(String materialId) =>
      completedLessonKeys.contains(('preview', materialId)) || recentSessions.any(
        (s) => s.scenarioType == 'preview' && s.dungeonId == materialId,
      );

  /// True when the child has completed the offline micro-lesson [videoId] at
  /// least once (`session_logs.scenario_type == 'video_lesson'`).
  bool isVideoCompleted(String videoId) =>
      completedLessonKeys.contains(('video_lesson', videoId)) || recentSessions.any(
        (s) => s.scenarioType == 'video_lesson' && s.dungeonId == videoId,
      );

  /// All child-visible micro-lesson videos across merged packs (filtering out
  /// `draft_script` entries).
  List<VideoLesson> get playableVideos =>
      VideoLessonSessionFsm.filterPlayableLessons(
        pack.videos.where(courseScope.allowsVideo),
      );

  /// All islands available across the built-in starter pack and any installed
  /// external `.sbp` content packs, sorted deterministically by grade then ID.
  List<IslandDefinition> get allIslands => pack.allIslands;

  GrowthStage? get currentGrowthStage {
    final level = profile?.level ?? 1;
    return const AvatarGrowthCalculator().stageForLevel(
      level,
      pack.growthStages,
    );
  }

  int get xpToNextLevel =>
      const AvatarGrowthCalculator().xpToNextLevel(profile?.level ?? 1);

  /// A temporary visit to another grade does not install the child's course.
  bool get hasProfileGradeIsland =>
      profile != null && pack.islandForGrade(profile!.grade) != null;

  /// Before onboarding the starter island is available for the introduction.
  /// A saved profile with a missing course waits for an explicit island choice.
  IslandDefinition? get currentIsland =>
      pack.islandsById[selectedIslandId] ??
      pack.islandForGrade(profile?.grade ?? 1);

  bool isStoryCompleted(String storyId) =>
      storyProgressById[storyId]?.completed ?? false;

  List<StorybookPage> get collectedStorybookPages {
    final completedWithPages = storyProgressById.values
        .where((s) => s.completed && s.storybookPageId != null)
        .toList()
      ..sort((a, b) => (a.completedAt ?? 0).compareTo(b.completedAt ?? 0));

    return List<StorybookPage>.unmodifiable(<StorybookPage>[
      for (final record in completedWithPages)
        if (pack.storybookPagesById[record.storybookPageId!] != null)
          pack.storybookPagesById[record.storybookPageId!]!,
    ]);
  }

  DungeonUnlockStatus unlockStatusFor(String dungeonId, {DateTime? localNow}) {
    final dungeon = pack.dungeonsById[dungeonId];
    if (dungeon == null || !courseScope.allowsDungeon(dungeon)) {
      return DungeonUnlockStatus(
        dungeonId: dungeonId,
        isUnlocked: false,
        reason: '未找到该冒险景点',
      );
    }
    return const DungeonUnlockEvaluator().evaluate(
      dungeon: dungeon,
      progressByDungeonId: dungeonProgressById,
      playerLevel: profile?.level ?? 1,
      localNow: localNow,
    );
  }

  DungeonCapabilityResult capabilityFor(String dungeonId) {
    final dungeon = pack.dungeonsById[dungeonId];
    if (dungeon == null || !courseScope.allowsDungeon(dungeon)) {
      return const DungeonCapabilityResult(
        isPlayable: false,
        reason: DungeonUnsupportedReason.emptyQuestions,
        previewMessage: '未找到该冒险景点',
      );
    }
    return const DungeonCapabilityChecker().checkSupport(
      dungeon,
      pack.questionsForDungeon(dungeonId),
    );
  }

  AppGameState copyWith({
    LoadedContentPack? pack,
    List<InstalledPackSummary>? installedPacks,
    String? selectedIslandId,
    bool clearSelectedIslandId = false,
    ChildProfile? profile,
    ParentSettingsRecord? settings,
    Map<String, CompanionStateRecord>? companionsById,
    Map<String, InventoryItemRecord>? inventoryByRewardId,
    Map<String, StoryProgressRecord>? storyProgressById,
    Map<String, DungeonProgressRecord>? dungeonProgressById,
    Map<String, KpMasteryRecord>? kpMasteryById,
    List<MistakeRecord>? mistakes,
    List<SessionLogRecord>? recentSessions,
    StreakStateRecord? streakState,
    List<DailyQuestRecord>? dailyQuests,
    List<DailyQuestRecord>? weeklyQuests,
    Map<String, QuestTemplate>? resolvedQuestTemplatesById,
    List<ShopWeeklyPurchaseRecord>? weeklyShopPurchases,
    DailyPacingStateRecord? todayPacingState,
    EquipmentBonusSummary? effectiveBonuses,
  }) {
    return AppGameState(
      pack: pack ?? this.pack,
      installedPacks: installedPacks ?? this.installedPacks,
      selectedIslandId: clearSelectedIslandId
          ? null
          : (selectedIslandId ?? this.selectedIslandId),
      profile: profile ?? this.profile,
      settings: settings ?? this.settings,
      companionsById: companionsById ?? this.companionsById,
      inventoryByRewardId: inventoryByRewardId ?? this.inventoryByRewardId,
      storyProgressById: storyProgressById ?? this.storyProgressById,
      dungeonProgressById: dungeonProgressById ?? this.dungeonProgressById,
      kpMasteryById: kpMasteryById ?? this.kpMasteryById,
      mistakes: mistakes ?? this.mistakes,
      recentSessions: recentSessions ?? this.recentSessions,
      completedLessonKeys: completedLessonKeys,
      streakState: streakState ?? this.streakState,
      dailyQuests: dailyQuests ?? this.dailyQuests,
      weeklyQuests: weeklyQuests ?? this.weeklyQuests,
      resolvedQuestTemplatesById:
          resolvedQuestTemplatesById ?? this.resolvedQuestTemplatesById,
      weeklyShopPurchases: weeklyShopPurchases ?? this.weeklyShopPurchases,
      todayPacingState: todayPacingState ?? this.todayPacingState,
      effectiveBonuses: effectiveBonuses ?? this.effectiveBonuses,
    );
  }
}

class StoryCompletionPersistenceResult {
  const StoryCompletionPersistenceResult({
    required this.summary,
    this.bondUpdate,
    this.unlockedPage,
  });

  final StoryCompletionSummary summary;
  final CompanionBondUpdate? bondUpdate;
  final StorybookPage? unlockedPage;
}

class DungeonSettlementPersistenceResult {
  const DungeonSettlementPersistenceResult({
    required this.settlement,
    required this.xpUpdate,
    this.bondUpdate,
    required this.newlyUnlockedDungeonIds,
    this.streakCheckin,
    this.newlyCompletedQuestIds = const <String>[],
  });

  final DungeonSettlementResult settlement;
  final AvatarXpUpdate xpUpdate;
  final CompanionBondUpdate? bondUpdate;
  final List<String> newlyUnlockedDungeonIds;
  final StreakCheckinResult? streakCheckin;
  final List<String> newlyCompletedQuestIds;
}

class PreviewCompletionPersistenceResult {
  const PreviewCompletionPersistenceResult({
    required this.materialId,
    required this.xpUpdate,
    required this.stardustEarned,
    this.bondUpdate,
    required this.quickCheckCorrectCount,
    required this.quickCheckTotalCount,
    this.streakCheckin,
    this.newlyCompletedQuestIds = const <String>[],
  });

  final String materialId;
  final AvatarXpUpdate xpUpdate;
  final int stardustEarned;
  final CompanionBondUpdate? bondUpdate;
  final int quickCheckCorrectCount;
  final int quickCheckTotalCount;
  final StreakCheckinResult? streakCheckin;
  final List<String> newlyCompletedQuestIds;
}

class CompanionFeedResult {
  const CompanionFeedResult({
    required this.succeeded,
    required this.snackRewardId,
    required this.isFavoriteSnack,
    required this.bondDelta,
    required this.previousBondPoints,
    required this.newBondPoints,
    required this.previousStage,
    required this.newStage,
    this.newEvolutionStage,
    required this.message,
  });

  final bool succeeded;
  final String snackRewardId;
  final bool isFavoriteSnack;
  final int bondDelta;
  final int previousBondPoints;
  final int newBondPoints;
  final int previousStage;
  final int newStage;
  final CompanionEvolutionStage? newEvolutionStage;
  final String message;

  bool get evolved => newStage > previousStage;
}

/// Global Riverpod AsyncNotifier coordinating content pack bootstrap, profile
/// creation, branching story completion, dungeon settlements, treehouse pet
/// care/evolution, 5-slot equipment & decor, forge, shop, quests/streaks,
/// pacing persistence, parent configuration, and `.sbk` backup/restore.
class GameSessionController extends AsyncNotifier<AppGameState> {
  static const int _oneDayMs = 24 * 60 * 60 * 1000;

  Future<void> _mutationTail = Future<void>.value();
  int _profileRevision = 0;

  /// Serializes asynchronous state mutations so rapid taps or concurrent
  /// lifecycle writes never race, while isolating errors so a single failure
  /// never stalls future operations.
  Future<T> _runSerialized<T>(Future<T> Function() action) {
    final completer = Completer<T>();
    final previous = _mutationTail;
    final current = () async {
      try {
        await previous;
      } catch (_) {
        // Prior errors must never block subsequent queued actions.
      }
      try {
        final result = await action();
        completer.complete(result);
      } catch (error, stackTrace) {
        completer.completeError(error, stackTrace);
      }
    }();
    _mutationTail = current.catchError((Object _, StackTrace _) {});
    return completer.future;
  }

  Future<GameStorageBundle> _resolveStorage() async {
    final reopened = ref.read(reopenedStorageBundleProvider);
    if (reopened != null) {
      return reopened;
    }
    return ref.read(activeStorageBundleProvider.future);
  }

  /// A tablet may resume with yesterday's board. Sample the clock once, then
  /// prepare the correct periods, perform the activity and read back its state
  /// in one transaction. A failed write or readback must leave retries safe.
  Future<T> _runActivity<T>(
    Future<T> Function(AppGameState, GameStorageBundle, int) activity,
  ) {
    return _runSerialized<T>(() async {
      final current = state.valueOrNull ?? await future;
      final storage = await _resolveStorage();
      final nowMs = ref.read(clockProvider)();
      final date = DateTime.fromMillisecondsSinceEpoch(nowMs);
      Future<AppGameState> snapshot() => _reloadUnlocked(
            storageOverride: storage,
            activityTimeMs: nowMs,
            publish: false,
          );

      final day = LocalDateKeys.formatDateKey(date);
      final week = LocalDateKeys.formatIsoWeekKey(date);
      final needsRefresh = current.dailyQuests.firstOrNull?.dateKey != day ||
          current.weeklyQuests.firstOrNull?.dateKey != week;
      final (result, refreshed) = await storage.runActivityTransaction(() async {
        final initial = needsRefresh ? await snapshot() : current;
        final value = await activity(initial, storage, nowMs);
        return (value, await snapshot());
      });
      _publishSnapshot(refreshed);
      return result;
    });
  }

  InstalledPackSummary _fallbackBuiltinSummary(LoadedContentPack builtinPack) {
    return InstalledPackSummary(
      packId: builtinPack.packId,
      version: builtinPack.manifest.version,
      editionYear: builtinPack.manifest.editionYear,
      source: kBuiltinPackSource,
      checksum: builtinPack.checksum,
      installedAt: 0,
      title: builtinPack.manifest.title,
      description: builtinPack.manifest.description,
      grades: builtinPack.manifest.grades,
      semesters: builtinPack.manifest.semesters,
      subjects: builtinPack.manifest.subjects,
      dependencies: builtinPack.manifest.dependencies,
      dependentPackIds: const <String>[],
      unitCount: builtinPack.units.length,
      dungeonCount: builtinPack.dungeons.length,
      videoCount: builtinPack.videos.length,
      questionCount: builtinPack.questions.length,
      islandCount: builtinPack.islands.length,
    );
  }

  String? _resolveValidSelectedIslandId(
    String? candidateIslandId,
    LoadedContentPack pack,
  ) {
    if (candidateIslandId == null) {
      return null;
    }
    return pack.islandsById.containsKey(candidateIslandId)
        ? candidateIslandId
        : null;
  }

  Future<({LoadedContentPack pack, List<InstalledPackSummary> installedPacks})>
      _loadMergedPackAndSummaries({
    required LoadedContentPack builtinPack,
    required GameStorageBundle storage,
  }) async {
    final externalStore = ref.read(externalPackStoreProvider);
    try {
      final snapshot = await externalStore.loadInstalledExternalPacks(
        builtinPack: builtinPack,
        storage: storage,
      );
      final mergedPack = snapshot.loadedPacks.isEmpty
          ? builtinPack
          : LoadedContentPack.merge(builtinPack, snapshot.loadedPacks);
      return (
        pack: mergedPack,
        installedPacks: snapshot.summaries,
      );
    } catch (_) {
      // Safely skip broken/missing external storage so startup is never blocked.
      return (
        pack: builtinPack,
        installedPacks: List<InstalledPackSummary>.unmodifiable(
          <InstalledPackSummary>[
            _fallbackBuiltinSummary(builtinPack),
          ],
        ),
      );
    }
  }

  @override
  Future<AppGameState> build() async {
    final builtinPack = await ref.read(packRepositoryProvider).loadBuiltinPack();
    final storage = await _resolveStorage();
    final nowMs = ref.read(clockProvider)();

    // Register built-in pack metadata idempotently in `installed_packs`.
    await storage.profiles.upsertInstalledPack(
      InstalledPackRecord(
        packId: builtinPack.packId,
        version: builtinPack.manifest.version,
        editionYear: builtinPack.manifest.editionYear,
        source: kBuiltinPackSource,
        checksum: builtinPack.checksum,
        installedAt: nowMs,
      ),
    );

    final merged = await _loadMergedPackAndSummaries(
      builtinPack: builtinPack,
      storage: storage,
    );

    final initial = await _loadStateSnapshot(
      pack: merged.pack,
      installedPacks: merged.installedPacks,
      storage: storage,
    );
    _syncAudioPreferences(initial);
    return initial;
  }

  void _syncAudioPreferences(AppGameState snapshot) {
    final settings = snapshot.settings;
    if (settings != null) {
      ref.read(audioDuckingControllerProvider).syncPreferences(
            bgmEnabled: settings.bgmEnabled,
            sfxEnabled: settings.sfxEnabled,
          );
    }
  }

  void _publishSnapshot(AppGameState snapshot) {
    _syncAudioPreferences(snapshot);
    state = AsyncData<AppGameState>(snapshot);
  }

  Future<AppGameState> _loadStateSnapshot({
    required LoadedContentPack pack,
    required List<InstalledPackSummary> installedPacks,
    String? selectedIslandId,
    required GameStorageBundle storage,
    int? activityTimeMs,
  }) async {
    final validSelectedIslandId =
        _resolveValidSelectedIslandId(selectedIslandId, pack);
    final profile = await storage.profiles.getPrimaryProfile();
    if (profile == null) {
      return AppGameState(
        pack: pack,
        installedPacks: installedPacks,
        selectedIslandId: validSelectedIslandId,
      );
    }

    final nowMs = activityTimeMs ?? ref.read(clockProvider)();
    final localNow = DateTime.fromMillisecondsSinceEpoch(nowMs);
    final todayKey = LocalDateKeys.formatDateKey(localNow);
    final weekKey = LocalDateKeys.formatIsoWeekKey(localNow);

    final settings = await storage.profiles.getParentSettings(profile.id);

    final companions =
        await storage.companionInventory.listCompanions(profile.id);
    final inventory =
        await storage.companionInventory.listInventory(profile.id);
    final stories = await storage.stories.listStoryProgress(profile.id);
    final dungeons = await storage.dungeons.listDungeonProgress(profile.id);
    final mastery = await storage.dungeons.getKpMasteryMap(profile.id);
    final mistakes = await storage.dungeons.listMistakes(profile.id);
    final logs = await storage.sessions.listSessionLogs(profile.id, limit: 200);
    final completedLessons = logs.length == 200
        ? await storage.sessions.completedLessonKeys(profile.id)
        : const <(String, String)>{};

    // 1. Idempotently ensure daily (3-5) and weekly (3) quests for today.
    final scope = CourseScope(
      enabledSubjects: settings?.enabledSubjects,
      questions: pack.questionsById,
    );
    final existingQuests = await storage.sessions.listDailyQuests(profile.id);
    final questSnapshot = ref.read(questBoardEngineProvider).ensureQuestsForDate(
          profileId: profile.id,
          packTemplates: pack.questTemplates,
          existingQuests: existingQuests,
          localDate: localNow,
          dailyQuestTarget: settings?.dailyQuestTarget ?? 3,
          enabledSubjects: settings?.enabledSubjects ??
              const <String>['chinese', 'math', 'english', 'literacy'],
          hasActiveMistakes: mistakes.any(
            (m) => scope.reviewAvailability(m) == ReviewAvailability.ready,
          ),
          nowMs: nowMs,
        );
    if (questSnapshot.newlyCreatedQuests.isNotEmpty) {
      await storage.sessions.upsertDailyQuests(questSnapshot.newlyCreatedQuests);
    }

    // 2. Refresh monthly rest cards without falsely triggering a check-in on open.
    final existingStreak =
        await storage.streakPacing.getStreakState(profile.id);
    final ensuredStreak = ref.read(streakEngineProvider).ensureMonthlyRestCards(
          profileId: profile.id,
          existing: existingStreak,
          localDate: localNow,
          nowMs: nowMs,
        );
    if (existingStreak == null || ensuredStreak != existingStreak) {
      await storage.streakPacing.saveStreakState(ensuredStreak);
    }

    // 3. Load current ISO week's shop purchase counts & today's pacing snapshot.
    final weeklyShopPurchases = await storage.shopPurchases
        .listWeeklyPurchases(profile.id, weekKey: weekKey);
    final todayPacing = await storage.streakPacing
        .getDailyPacingState(profile.id, todayKey);

    final companionsById = Map<String, CompanionStateRecord>.unmodifiable(
      <String, CompanionStateRecord>{
        for (final c in companions) c.companionId: c,
      },
    );
    final inventoryByRewardId = Map<String, InventoryItemRecord>.unmodifiable(
      <String, InventoryItemRecord>{
        for (final i in inventory) i.rewardId: i,
      },
    );

    // 4. Compute globally capped effective equipment & pet skill bonuses.
    final effectiveBonuses = ref.read(equipmentBonusCalculatorProvider).compute(
          inventory: inventory,
          rewardsById: pack.rewardsById,
          activeCompanionState: companionsById[profile.activeCompanionId],
          activeCompanionDefinition:
              pack.companionsById[profile.activeCompanionId],
        );

    return AppGameState(
      pack: pack,
      installedPacks: List<InstalledPackSummary>.unmodifiable(installedPacks),
      selectedIslandId: validSelectedIslandId,
      profile: profile,
      settings: settings,
      companionsById: companionsById,
      inventoryByRewardId: inventoryByRewardId,
      storyProgressById: Map<String, StoryProgressRecord>.unmodifiable(
        <String, StoryProgressRecord>{
          for (final s in stories) s.storyId: s,
        },
      ),
      dungeonProgressById: Map<String, DungeonProgressRecord>.unmodifiable(
        <String, DungeonProgressRecord>{
          for (final d in dungeons) d.dungeonId: d,
        },
      ),
      kpMasteryById: mastery,
      mistakes: mistakes,
      recentSessions: logs,
      completedLessonKeys: completedLessons,
      streakState: ensuredStreak,
      dailyQuests: questSnapshot.dailyQuests,
      weeklyQuests: questSnapshot.weeklyQuests,
      resolvedQuestTemplatesById: questSnapshot.resolvedTemplatesById,
      weeklyShopPurchases: List<ShopWeeklyPurchaseRecord>.unmodifiable(
        weeklyShopPurchases,
      ),
      todayPacingState: todayPacing,
      effectiveBonuses: effectiveBonuses,
    );
  }

  Future<AppGameState> _reloadUnlocked({
    GameStorageBundle? storageOverride,
    int? activityTimeMs,
    bool reloadPacks = false,
    bool clearSelectedIsland = false,
    bool publish = true,
  }) async {
    final storage = storageOverride ?? await _resolveStorage();
    final existing = state.valueOrNull;

    final LoadedContentPack effectivePack;
    final List<InstalledPackSummary> effectiveInstalledPacks;
    if (reloadPacks || existing == null) {
      final builtinPack =
          await ref.read(packRepositoryProvider).loadBuiltinPack();
      final merged = await _loadMergedPackAndSummaries(
        builtinPack: builtinPack,
        storage: storage,
      );
      effectivePack = merged.pack;
      effectiveInstalledPacks = merged.installedPacks;
    } else {
      effectivePack = existing.pack;
      effectiveInstalledPacks = existing.installedPacks;
    }

    // Installing or removing the profile grade returns to its island or setup
    // screen. Unrelated pack changes keep the child's explicit island choice.
    final profileGrade = existing?.profile?.grade;
    final availabilityChanged = reloadPacks &&
        profileGrade != null &&
        existing!.hasProfileGradeIsland !=
            (effectivePack.islandForGrade(profileGrade) != null);
    final candidateIslandId = clearSelectedIsland || availabilityChanged
        ? null
        : existing?.selectedIslandId;
    final refreshed = await _loadStateSnapshot(
      pack: effectivePack,
      installedPacks: effectiveInstalledPacks,
      selectedIslandId: candidateIslandId,
      storage: storage,
      activityTimeMs: activityTimeMs,
    );
    if (publish) _publishSnapshot(refreshed);
    return refreshed;
  }

  Future<void> reload() {
    return _runSerialized<void>(() async {
      await _reloadUnlocked(reloadPacks: true);
    });
  }

  /// Explicitly visits an installed island, even if it is the only island.
  Future<void> selectIsland(String islandId) {
    return _runSerialized<void>(() async {
      final current = state.valueOrNull ?? await future;
      if (!current.pack.islandsById.containsKey(islandId)) {
        if (current.selectedIslandId != null &&
            !current.pack.islandsById.containsKey(current.selectedIslandId)) {
          state = AsyncData<AppGameState>(
            current.copyWith(clearSelectedIslandId: true),
          );
        }
        return;
      }
      if (current.selectedIslandId == islandId) {
        return;
      }
      state = AsyncData<AppGameState>(
        current.copyWith(selectedIslandId: islandId),
      );
    });
  }

  /// Leave a temporary visit without changing the saved grade or semester.
  Future<void> returnToProfileGrade() {
    return _runSerialized<void>(() async {
      final current = state.valueOrNull ?? await future;
      state = AsyncData(current.copyWith(clearSelectedIslandId: true));
      ref.invalidate(selectedCourseBookProvider);
    });
  }

  /// Creates the child's local zero-account profile and adopts a starter companion.
  Future<ChildProfile> createProfile({
    required String nickname,
    required String avatarId,
    required int grade,
    String semester = 's1',
    required String companionId,
  }) {
    return _runSerialized<ChildProfile>(() async {
      final cleanNickname = nickname.trim();
      if (cleanNickname.isEmpty) {
        throw ArgumentError.value(
          nickname,
          'nickname',
          'Nickname cannot be empty',
        );
      }

      final current = state.valueOrNull ?? await future;
      final storage = await _resolveStorage();
      final nowMs = ref.read(clockProvider)();
      final clampedGrade = grade.clamp(1, 5);
      final profileId = 'profile_primary';

      final companionExists =
          current.pack.companionsById.containsKey(companionId);
      final resolvedCompanionId = companionExists
          ? companionId
          : (current.pack.starterCompanions.firstOrNull?.companionId ??
              companionId);

      final profile = ChildProfile(
        id: profileId,
        nickname: cleanNickname,
        avatarId: avatarId,
        grade: clampedGrade,
        semester: semester,
        level: 1,
        xp: 0,
        stardust: 0,
        activeCompanionId: resolvedCompanionId,
        onboardingCompleted: false,
        createdAt: nowMs,
        updatedAt: nowMs,
      );

      final starterCompanion = CompanionStateRecord(
        profileId: profileId,
        companionId: resolvedCompanionId,
        bondPoints: 0,
        evolutionStage: 1,
        unlockedAt: nowMs,
        updatedAt: nowMs,
      );

      final initialSettings = ParentSettingsRecord(
        profileId: profileId,
        enabledGrades: <int>[clampedGrade],
        updatedAt: nowMs,
      );

      final unlockEvaluator = ref.read(dungeonUnlockEvaluatorProvider);
      final initialDungeons = <DungeonProgressRecord>[
        for (final d in current.pack.dungeons)
          if (unlockEvaluator
              .evaluate(
                dungeon: d,
                progressByDungeonId: const <String, DungeonProgressRecord>{},
                playerLevel: 1,
              )
              .isUnlocked)
            DungeonProgressRecord(
              profileId: profileId,
              dungeonId: d.dungeonId,
              bestStars: 0,
              clearCount: 0,
              unlocked: true,
            ),
      ];

      await storage.createProfileTransaction(
        CreateProfileRequest(
          profile: profile,
          starterCompanion: starterCompanion,
          initialSettings: initialSettings,
          initialDungeons: initialDungeons,
        ),
      );

      await _reloadUnlocked();
      return profile;
    });
  }

  /// Atomically persists a completed branching story, rewards, companion bond,
  /// storybook page, and (for onboarding intro) `onboarding_completed = true`.
  Future<StoryCompletionPersistenceResult> completeStory({
    required StoryCompletionSummary summary,
    bool? markOnboardingCompleted,
  }) {
    return _runSerialized<StoryCompletionPersistenceResult>(() async {
      final current = state.valueOrNull ?? await future;
      final profile = current.profile;
      if (profile == null) {
        throw StateError(
          'Cannot complete story before a child profile exists',
        );
      }

      final storage = await _resolveStorage();
      final nowMs = ref.read(clockProvider)();
      final chapter = current.pack.storiesById[summary.storyId];
      final shouldFinishOnboarding = markOnboardingCompleted ??
          (chapter?.triggerType == 'onboarding_intro');

      CompanionBondUpdate? bondUpdate;
      final activeCompanion = current.activeCompanionState;
      final activeCompDef = current.activeCompanionDef;
      if (activeCompanion != null &&
          activeCompDef != null &&
          summary.totalBondDelta > 0) {
        final effectiveBondDelta = current.effectiveBonuses
            .applyCompanionBondBonus(summary.totalBondDelta);
        bondUpdate = ref.read(avatarGrowthCalculatorProvider).applyCompanionBond(
              state: activeCompanion,
              bondDelta: effectiveBondDelta,
              companion: activeCompDef,
              nowMs: nowMs,
            );
      }

      final rewardCategoryById = <String, String>{
        for (final rewId in summary.rewardIds)
          rewId: current.pack.rewardsById[rewId]?.category ?? 'badge',
      };

      final progressRecord = StoryProgressRecord(
        profileId: profile.id,
        storyId: summary.storyId,
        storybookPageId: summary.storybookPage?.pageId,
        completed: true,
        lastChoiceIds: summary.selectedChoiceIds,
        completedAt: nowMs,
      );

      await storage.completeStoryTransaction(
        StoryCompletionWriteRequest(
          profileId: profile.id,
          storyProgress: progressRecord,
          markOnboardingCompleted: shouldFinishOnboarding,
          updatedCompanion: bondUpdate?.state,
          rewardIds: summary.rewardIds,
          rewardCategoryById: rewardCategoryById,
          nowMs: nowMs,
        ),
      );

      await _reloadUnlocked();
      return StoryCompletionPersistenceResult(
        summary: summary,
        bondUpdate: bondUpdate,
        unlockedPage: summary.storybookPage,
      );
    });
  }

  /// Atomically persists a completed dungeon play session: XP level-up,
  /// stardust, companion bond (applying [AppGameState.effectiveBonuses] when
  /// not already baked into [settlement]), best stars & clear count, newly
  /// unlocked map nodes, `kp_mastery`, inventory drops, `session_logs`,
  /// SRS mistakes, automatic learning check-in, and matching quest progress.
  Future<DungeonSettlementPersistenceResult> settleDungeonSession({
    required Dungeon dungeon,
    required DungeonSettlementResult settlement,
  }) {
    return _runActivity((current, storage, nowMs) async {
      final profile = current.profile;
      if (profile == null) {
        throw StateError('Cannot settle dungeon before a child profile exists');
      }

      final calculator = ref.read(avatarGrowthCalculatorProvider);
      final unlockEvaluator = ref.read(dungeonUnlockEvaluatorProvider);

      final bonuses = current.effectiveBonuses;
      final bonusesAlreadyApplied =
          settlement.appliedBonuses != EquipmentBonusSummary.zero;
      final isMistakeDungeon =
          dungeon.dungeonType == 'mistake_dungeon_template' ||
              dungeon.challengeSource.mode == 'dynamic_mistakes';
      final effectiveXp = bonusesAlreadyApplied || !isMistakeDungeon
          ? settlement.xpEarned
          : bonuses.applyMistakeXpBonus(settlement.xpEarned);
      final effectiveStardust = bonusesAlreadyApplied
          ? settlement.stardustEarned
          : bonuses.applyStardustBonus(settlement.stardustEarned);
      final effectiveBond = bonusesAlreadyApplied
          ? settlement.companionBondEarned
          : bonuses.applyCompanionBondBonus(settlement.companionBondEarned);

      final effectiveSettlement = bonusesAlreadyApplied
          ? settlement
          : DungeonSettlementResult(
              dungeonId: settlement.dungeonId,
              isFirstClear: settlement.isFirstClear,
              starsEarned: settlement.starsEarned,
              firstAttemptCorrectCount: settlement.firstAttemptCorrectCount,
              totalQuestions: settlement.totalQuestions,
              firstAttemptAccuracy: settlement.firstAttemptAccuracy,
              hintsUsedTotal: settlement.hintsUsedTotal,
              xpEarned: effectiveXp,
              stardustEarned: effectiveStardust,
              companionBondEarned: effectiveBond,
              itemDrops: settlement.itemDrops,
              updatedKpMastery: settlement.updatedKpMastery,
              recordedMistakes: settlement.recordedMistakes,
              mistakeSrsUpdates: settlement.mistakeSrsUpdates,
              durationSec: settlement.durationSec,
              victoryStoryId: settlement.victoryStoryId,
              appliedBonuses: bonuses,
            );

      final xpUpdate = calculator.applyXp(
        profile: profile,
        xpDelta: effectiveSettlement.xpEarned,
        growthStages: current.pack.growthStages,
        nowMs: nowMs,
      );
      final updatedProfile = calculator.applyStardust(
        profile: xpUpdate.profile,
        delta: effectiveSettlement.stardustEarned,
        nowMs: nowMs,
      );

      CompanionBondUpdate? bondUpdate;
      final activeCompanion = current.activeCompanionState;
      final activeCompDef = current.activeCompanionDef;
      if (activeCompanion != null && activeCompDef != null) {
        bondUpdate = calculator.applyCompanionBond(
          state: activeCompanion,
          bondDelta: effectiveSettlement.companionBondEarned,
          companion: activeCompDef,
          nowMs: nowMs,
        );
      }

      final prevProgress = current.dungeonProgressById[dungeon.dungeonId];
      final prevStars = prevProgress?.bestStars ?? 0;
      final updatedDungeonProgress = DungeonProgressRecord(
        profileId: profile.id,
        dungeonId: dungeon.dungeonId,
        bestStars: effectiveSettlement.starsEarned > prevStars
            ? effectiveSettlement.starsEarned
            : prevStars,
        clearCount: (prevProgress?.clearCount ?? 0) + 1,
        unlocked: true,
        lastClearedAt: nowMs,
      );

      // Dynamically detect any newly unlocked dungeons based on updated progress & level.
      final projectedProgress = Map<String, DungeonProgressRecord>.from(
        current.dungeonProgressById,
      )..[dungeon.dungeonId] = updatedDungeonProgress;

      final newlyUnlocked = <String>[];
      for (final candidate in current.pack.dungeons) {
        if (candidate.dungeonId == dungeon.dungeonId ||
            !current.courseScope.allowsDungeon(candidate)) {
          continue;
        }
        final wasUnlocked =
            current.unlockStatusFor(candidate.dungeonId).isUnlocked;
        final nowUnlocked = unlockEvaluator
            .evaluate(
              dungeon: candidate,
              progressByDungeonId: projectedProgress,
              playerLevel: updatedProfile.level,
            )
            .isUnlocked;
        if (!wasUnlocked && nowUnlocked) {
          newlyUnlocked.add(candidate.dungeonId);
        }
      }

      final rewardCategoryById = <String, String>{
        for (final rewId in effectiveSettlement.itemDrops.keys)
          rewId: current.pack.rewardsById[rewId]?.category ?? 'craft_material',
      };

      // Warmups also use the review stage. Only SRS updates for questions
      // already in the playable queue count towards a review quest. A wrong
      // answer on a warmup can create a record, but is not itself a review.
      final active = isMistakeDungeon
          ? current.activeMistakesByQuestionId
          : const <String, MistakeRecord>{};
      final reviewed = effectiveSettlement.mistakeSrsUpdates
          .map((m) => m.questionId)
          .where(active.containsKey)
          .toSet();
      final scenarioType = isMistakeDungeon
          ? (reviewed.isEmpty
              ? QuestTriggerScenarios.consolidation
              : QuestTriggerScenarios.mistakeReview)
          : _scenarioForDungeonType(dungeon.dungeonType);
      final sessionLog = SessionLogRecord(
        profileId: profile.id,
        dungeonId: dungeon.dungeonId,
        scenarioType: scenarioType,
        subject: dungeon.subject,
        durationSec: effectiveSettlement.durationSec,
        correctCount: effectiveSettlement.firstAttemptCorrectCount,
        totalCount: effectiveSettlement.totalQuestions,
        correctRate: effectiveSettlement.firstAttemptAccuracy,
        hintsUsed: effectiveSettlement.hintsUsedTotal,
        starsEarned: effectiveSettlement.starsEarned,
        xpEarned: effectiveSettlement.xpEarned,
        stardustEarned: effectiveSettlement.stardustEarned,
        createdAt: nowMs,
      );

      final fallbackMistakes = effectiveSettlement.mistakeSrsUpdates.isNotEmpty
          ? const <MistakeRecord>[]
          : <MistakeRecord>[
              for (final draft in effectiveSettlement.recordedMistakes)
                MistakeRecord(
                  profileId: profile.id,
                  questionId: draft.questionId,
                  kpId: draft.kpId,
                  wrongAnswerJson: draft.wrongAnswerJson,
                  errorTags: draft.errorTags,
                  srsStage: 0,
                  nextReviewAt: nowMs + _oneDayMs,
                  createdAt: nowMs,
                ),
            ];

      await storage.runSettlementTransaction(
        DungeonSettlementWriteRequest(
          updatedProfile: updatedProfile,
          updatedCompanion: bondUpdate?.state,
          dungeonProgress: updatedDungeonProgress,
          newlyUnlockedDungeonIds: newlyUnlocked,
          kpMasteryUpdates:
              effectiveSettlement.updatedKpMastery.values.toList(),
          itemDrops: effectiveSettlement.itemDrops,
          rewardCategoryById: rewardCategoryById,
          sessionLog: sessionLog,
          mistakes: fallbackMistakes,
          mistakeUpdates: effectiveSettlement.mistakeSrsUpdates,
          nowMs: nowMs,
        ),
      );

      // Automatically record learning check-in & advance matching quests.
      final activityCount = reviewed.isEmpty ? 1 : reviewed.length;
      final checkinAndQuests = await _applyLearningCheckinAndQuests(
        current: current,
        latestProfile: updatedProfile,
        storage: storage,
        triggerScenario: scenarioType,
        count: activityCount,
        subject: dungeon.subject,
        nowMs: nowMs,
      );

      return DungeonSettlementPersistenceResult(
        settlement: effectiveSettlement,
        xpUpdate: xpUpdate,
        bondUpdate: bondUpdate,
        newlyUnlockedDungeonIds: List<String>.unmodifiable(newlyUnlocked),
        streakCheckin: checkinAndQuests.checkinResult,
        newlyCompletedQuestIds: checkinAndQuests.newlyCompletedQuestIds,
      );
    });
  }

  /// Atomically persists completion of an offline preview guide material
  /// (`learning-material`), applying [AppGameState.effectiveBonuses] to stardust
  /// and companion bond, updating `kp_mastery`, recording a `preview` session
  /// log, storing wrong quick-check attempts, recording learning check-in, and
  /// advancing matching `preview` quests.
  Future<PreviewCompletionPersistenceResult> completePreviewMaterial({
    required LearningMaterial material,
    int quickCheckCorrectCount = 0,
    int quickCheckTotalCount = 0,
    int durationSec = 60,
    List<MistakeDraft> quickCheckMistakes = const <MistakeDraft>[],
    int xpReward = 20,
    int stardustReward = 10,
    int companionBondReward = 5,
  }) {
    return _runActivity((current, storage, nowMs) async {
      final profile = current.profile;
      if (profile == null) {
        throw StateError(
          'Cannot complete preview before a child profile exists',
        );
      }

      final calculator = ref.read(avatarGrowthCalculatorProvider);
      final srs = ref.read(srsSchedulerProvider);

      final effectiveStardust =
          current.effectiveBonuses.applyStardustBonus(stardustReward);
      final effectiveBond =
          current.effectiveBonuses.applyCompanionBondBonus(companionBondReward);

      final xpUpdate = calculator.applyXp(
        profile: profile,
        xpDelta: xpReward,
        growthStages: current.pack.growthStages,
        nowMs: nowMs,
      );
      final updatedProfile = calculator.applyStardust(
        profile: xpUpdate.profile,
        delta: effectiveStardust,
        nowMs: nowMs,
      );

      CompanionBondUpdate? bondUpdate;
      final activeCompanion = current.activeCompanionState;
      final activeCompDef = current.activeCompanionDef;
      if (activeCompanion != null &&
          activeCompDef != null &&
          effectiveBond > 0) {
        bondUpdate = calculator.applyCompanionBond(
          state: activeCompanion,
          bondDelta: effectiveBond,
          companion: activeCompDef,
          nowMs: nowMs,
        );
      }

      final kpUpdates = <KpMasteryRecord>[];
      for (final kpId in material.kpIds) {
        final prev = current.kpMasteryById[kpId] ??
            KpMasteryRecord(
              profileId: profile.id,
              kpId: kpId,
              masteryScore: 0.0,
              attempts: 0,
              correctCount: 0,
              lastPracticedAt: nowMs,
            );
        kpUpdates.add(
          prev.copyWith(
            masteryScore: (prev.masteryScore + 5.0).clamp(0.0, 100.0),
            attempts: prev.attempts + 1,
            correctCount: prev.correctCount + 1,
            lastPracticedAt: nowMs,
          ),
        );
      }

      final safeTotal = quickCheckTotalCount < 0 ? 0 : quickCheckTotalCount;
      final safeCorrect = quickCheckCorrectCount.clamp(0, safeTotal);
      final rate = safeTotal == 0 ? 1.0 : safeCorrect / safeTotal;

      final sessionLog = SessionLogRecord(
        profileId: profile.id,
        dungeonId: material.materialId,
        scenarioType: 'preview',
        subject: material.subject,
        durationSec: durationSec < 1 ? 1 : durationSec,
        correctCount: safeCorrect,
        totalCount: safeTotal,
        correctRate: rate,
        hintsUsed: 0,
        starsEarned: 3,
        xpEarned: xpReward,
        stardustEarned: effectiveStardust,
        createdAt: nowMs,
      );

      final mistakeUpdates = <MistakeRecord>[
        for (final draft in quickCheckMistakes)
          srs.createOnWrong(
            profileId: profile.id,
            questionId: draft.questionId,
            kpId: draft.kpId,
            wrongAnswerJson: draft.wrongAnswerJson,
            errorTags: draft.errorTags,
            nowMs: nowMs,
          ),
      ];

      final checkinAndQuests = _planLearningCheckinAndQuests(
        current: current,
        latestProfile: updatedProfile,
        triggerScenario: QuestTriggerScenarios.preview,
        count: 1,
        subject: material.subject,
        nowMs: nowMs,
      );

      await storage.completePreviewTransaction(
        PreviewCompletionWriteRequest(
          updatedProfile: updatedProfile,
          checkin: checkinAndQuests.checkinResult.writeRequest,
          updatedCompanion: bondUpdate?.state,
          kpMasteryUpdates: kpUpdates,
          sessionLog: sessionLog,
          mistakeUpdates: mistakeUpdates,
          nowMs: nowMs,
        ),
      );

      return PreviewCompletionPersistenceResult(
        materialId: material.materialId,
        xpUpdate: xpUpdate,
        stardustEarned: effectiveStardust,
        bondUpdate: bondUpdate,
        quickCheckCorrectCount: safeCorrect,
        quickCheckTotalCount: safeTotal,
        streakCheckin: checkinAndQuests.checkinResult,
        newlyCompletedQuestIds: checkinAndQuests.newlyCompletedQuestIds,
      );
    });
  }

  /// Atomically persists completion of an offline micro-lesson video
  /// (`video-lesson`) by reusing [GameStorageBundle.completePreviewTransaction]:
  /// awards lightweight exploration XP/stardust (with equipment bonuses) and
  /// companion bond, updates `kp_mastery`, writes a `video_lesson` session log
  /// (`dungeonId: video.videoId`), persists any wrong pause-check attempts into
  /// `mistake_records`, records daily learning check-in, and advances matching
  /// `preview` quests.
  Future<PreviewCompletionPersistenceResult> completeVideoLesson({
    required VideoLesson video,
    required VideoLessonCompletionResult completion,
  }) {
    return _runActivity((current, storage, nowMs) async {
      final profile = current.profile;
      if (profile == null) {
        throw StateError(
          'Cannot complete video lesson before a child profile exists',
        );
      }

      final calculator = ref.read(avatarGrowthCalculatorProvider);
      final srs = ref.read(srsSchedulerProvider);

      final xpReward = completion.xpEarned < 0 ? 0 : completion.xpEarned;
      final baseStardust =
          completion.stardustEarned < 0 ? 0 : completion.stardustEarned;
      final baseBond = completion.companionBondEarned < 0
          ? 0
          : completion.companionBondEarned;
      final effectiveStardust =
          current.effectiveBonuses.applyStardustBonus(baseStardust);
      final effectiveBond =
          current.effectiveBonuses.applyCompanionBondBonus(baseBond);

      final xpUpdate = calculator.applyXp(
        profile: profile,
        xpDelta: xpReward,
        growthStages: current.pack.growthStages,
        nowMs: nowMs,
      );
      final updatedProfile = calculator.applyStardust(
        profile: xpUpdate.profile,
        delta: effectiveStardust,
        nowMs: nowMs,
      );

      CompanionBondUpdate? bondUpdate;
      final activeCompanion = current.activeCompanionState;
      final activeCompDef = current.activeCompanionDef;
      if (activeCompanion != null &&
          activeCompDef != null &&
          effectiveBond > 0) {
        bondUpdate = calculator.applyCompanionBond(
          state: activeCompanion,
          bondDelta: effectiveBond,
          companion: activeCompDef,
          nowMs: nowMs,
        );
      }

      final targetKpIds =
          video.kpIds.isNotEmpty ? video.kpIds : completion.kpIds;
      final masteryDelta = completion.kpMasteryBonus.clamp(0.0, 100.0);
      final kpUpdates = <KpMasteryRecord>[];
      for (final kpId in targetKpIds) {
        final prev = current.kpMasteryById[kpId] ??
            KpMasteryRecord(
              profileId: profile.id,
              kpId: kpId,
              masteryScore: 0.0,
              attempts: 0,
              correctCount: 0,
              lastPracticedAt: nowMs,
            );
        kpUpdates.add(
          prev.copyWith(
            masteryScore: (prev.masteryScore + masteryDelta).clamp(0.0, 100.0),
            attempts: prev.attempts + 1,
            correctCount: prev.correctCount + 1,
            lastPracticedAt: nowMs,
          ),
        );
      }

      final safeTotal = completion.pauseCheckTotalCount < 0
          ? 0
          : completion.pauseCheckTotalCount;
      final safeCorrect =
          completion.pauseCheckCorrectCount.clamp(0, safeTotal);
      final rate = safeTotal == 0
          ? 1.0
          : completion.pauseCheckAccuracy.clamp(0.0, 1.0);

      final sessionLog = SessionLogRecord(
        profileId: profile.id,
        dungeonId: video.videoId,
        scenarioType: 'video_lesson',
        subject: video.subject,
        durationSec: completion.watchedDurationSec < 1
            ? 1
            : completion.watchedDurationSec,
        correctCount: completion.pauseCheckFirstTryCorrectCount.clamp(0, safeTotal),
        totalCount: safeTotal,
        correctRate: rate,
        hintsUsed: completion.hintsUsed,
        starsEarned: 3,
        xpEarned: xpReward,
        stardustEarned: effectiveStardust,
        createdAt: nowMs,
      );

      final mistakeUpdates = <MistakeRecord>[
        for (final draft in completion.mistakeDrafts)
          srs.createOnWrong(
            profileId: profile.id,
            questionId: draft.questionId,
            kpId: draft.kpId,
            wrongAnswerJson: draft.wrongAnswerJson,
            errorTags: draft.errorTags,
            nowMs: nowMs,
          ),
      ];

      final checkinAndQuests = _planLearningCheckinAndQuests(
        current: current,
        latestProfile: updatedProfile,
        triggerScenario: QuestTriggerScenarios.preview,
        count: 1,
        subject: video.subject,
        nowMs: nowMs,
      );

      await storage.completePreviewTransaction(
        PreviewCompletionWriteRequest(
          updatedProfile: updatedProfile,
          checkin: checkinAndQuests.checkinResult.writeRequest,
          updatedCompanion: bondUpdate?.state,
          kpMasteryUpdates: kpUpdates,
          sessionLog: sessionLog,
          mistakeUpdates: mistakeUpdates,
          nowMs: nowMs,
        ),
      );

      return PreviewCompletionPersistenceResult(
        materialId: video.videoId,
        xpUpdate: xpUpdate,
        stardustEarned: effectiveStardust,
        bondUpdate: bondUpdate,
        quickCheckCorrectCount: safeCorrect,
        quickCheckTotalCount: safeTotal,
        streakCheckin: checkinAndQuests.checkinResult,
        newlyCompletedQuestIds: checkinAndQuests.newlyCompletedQuestIds,
      );
    });
  }

  /// Persists a single practice attempt from Homework Lab (`/homework`).
  /// Wrong answers are deduplicated into `mistake_records` at `srsStage = 0`
  /// (`+1` day) immediately so they appear in Mistake Station and Mist Valley.
  /// Correct answers also record learning check-in and advance `homework_hint` quests.
  Future<MistakeRecord?> recordPracticeAttempt({
    required QuestionItem question,
    required AnswerEvaluation evaluation,
    int maxHintLevelUsed = 0,
    bool updateMastery = true,
  }) {
    return _runActivity((current, storage, nowMs) async {
      final profile = current.profile;
      if (profile == null) {
        throw StateError(
          'Cannot record practice attempt before a child profile exists',
        );
      }

      final srs = ref.read(srsSchedulerProvider);

      MistakeRecord? persistedMistake;
      if (!evaluation.isCorrect) {
        final primaryKpId =
            question.kpIds.isNotEmpty ? question.kpIds.first : '';
        final draftRecord = srs.createOnWrong(
          profileId: profile.id,
          questionId: question.questionId,
          kpId: primaryKpId,
          wrongAnswerJson: jsonEncode(evaluation.submittedAnswer),
          errorTags: evaluation.matchedDiagnosis == null
              ? const <String>[]
              : <String>[evaluation.matchedDiagnosis!.errorTag],
          nowMs: nowMs,
        );
        persistedMistake =
            await storage.dungeons.upsertMistakeOnWrong(draftRecord);
      }

      if (updateMastery) {
        final hintCoeff =
            PlaySessionFsm.hintMasteryCoefficient(maxHintLevelUsed);
        final delta = evaluation.isCorrect
            ? 8.0 * question.rewards.masteryWeight * hintCoeff
            : 0.0;
        for (final kpId in question.kpIds) {
          final prev = current.kpMasteryById[kpId] ??
              KpMasteryRecord(
                profileId: profile.id,
                kpId: kpId,
                masteryScore: 0.0,
                attempts: 0,
                correctCount: 0,
                lastPracticedAt: nowMs,
              );
          await storage.dungeons.upsertKpMastery(
            prev.copyWith(
              masteryScore: (prev.masteryScore + delta).clamp(0.0, 100.0),
              attempts: prev.attempts + 1,
              correctCount: prev.correctCount + (evaluation.isCorrect ? 1 : 0),
              lastPracticedAt: nowMs,
            ),
          );
        }
      }

      if (evaluation.isCorrect) {
        await _applyLearningCheckinAndQuests(
          current: current,
          latestProfile: profile,
          storage: storage,
          triggerScenario: QuestTriggerScenarios.homeworkHint,
          count: 1,
          subject: question.subject,
          nowMs: nowMs,
        );
      }

      return persistedMistake;
    });
  }

  /// Atomically consumes 1 `pet_snack` from inventory, increases the active
  /// companion's bond points (applying favorite-snack bonus + equipped
  /// `companion_bond_boost`), evaluates positive-only evolution stages, and
  /// advances `daily_habit` quests.
  Future<CompanionFeedResult> feedActiveCompanion({
    required String snackRewardId,
  }) {
    return _runActivity((current, storage, nowMs) async {
      final profile = current.profile;
      final companionState = current.activeCompanionState;
      final companionDef = current.activeCompanionDef;
      if (profile == null || companionState == null || companionDef == null) {
        throw StateError(
          'Cannot feed companion before a child profile and companion exist',
        );
      }

      final snackReward = current.pack.rewardsById[snackRewardId];
      final ownedSnack = current.inventoryByRewardId[snackRewardId];
      if (snackReward == null ||
          snackReward.category != 'pet_snack' ||
          ownedSnack == null ||
          ownedSnack.quantity < 1) {
        return CompanionFeedResult(
          succeeded: false,
          snackRewardId: snackRewardId,
          isFavoriteSnack: false,
          bondDelta: 0,
          previousBondPoints: companionState.bondPoints,
          newBondPoints: companionState.bondPoints,
          previousStage: companionState.evolutionStage,
          newStage: companionState.evolutionStage,
          message: '背包里暂时没有这款小零食啦，去闯关或星光商城收集一些吧！',
        );
      }

      final calculator = ref.read(avatarGrowthCalculatorProvider);

      final isFavorite = companionDef.favoriteSnacks.contains(snackRewardId);
      final bondDelta = current.effectiveBonuses
          .computeSnackBondGain(isFavorite: isFavorite);
      final bondUpdate = calculator.applyCompanionBond(
        state: companionState,
        bondDelta: bondDelta,
        companion: companionDef,
        nowMs: nowMs,
      );

      await storage.feedCompanionTransaction(
        FeedCompanionRequest(
          profileId: profile.id,
          snackRewardId: snackRewardId,
          snackQuantity: 1,
          updatedCompanion: bondUpdate.state,
          nowMs: nowMs,
        ),
      );

      await _advanceNonCheckinQuestActivity(
        current: current,
        storage: storage,
        triggerScenario: QuestTriggerScenarios.dailyHabit,
        nowMs: nowMs,
      );

      return CompanionFeedResult(
        succeeded: true,
        snackRewardId: snackRewardId,
        isFavoriteSnack: isFavorite,
        bondDelta: bondUpdate.appliedBondDelta,
        previousBondPoints: companionState.bondPoints,
        newBondPoints: bondUpdate.state.bondPoints,
        previousStage: bondUpdate.previousStage,
        newStage: bondUpdate.newStage,
        newEvolutionStage: bondUpdate.currentEvolution,
        message: bondUpdate.evolved
            ? '${companionDef.name}开心地进化成「${bondUpdate.currentEvolution?.title ?? '新阶段'}」啦！'
            : '${companionDef.name}吃得好开心，亲密度 +${bondUpdate.appliedBondDelta}！',
      );
    });
  }

  /// Free adoption / switching of any pack companion (`starter_available == true`
  /// or already unlocked in `companion_states`), preserving existing bond,
  /// evolution stage, and equipped `pet_gear`.
  Future<CompanionStateRecord> adoptOrSwitchCompanion(String companionId) {
    return _runSerialized<CompanionStateRecord>(() async {
      final current = state.valueOrNull ?? await future;
      final profile = current.profile;
      if (profile == null) {
        throw StateError(
          'Cannot switch companion before a child profile exists',
        );
      }

      final companionDef = current.pack.companionsById[companionId];
      if (companionDef == null) {
        throw ArgumentError.value(
          companionId,
          'companionId',
          'Unknown companion ID in active content pack',
        );
      }

      final existing = current.companionsById[companionId];
      if (existing == null && !companionDef.starterAvailable) {
        throw StateError('Companion "$companionId" is not yet unlockable');
      }

      final storage = await _resolveStorage();
      final nowMs = ref.read(clockProvider)();
      final initialState = existing == null
          ? CompanionStateRecord(
              profileId: profile.id,
              companionId: companionId,
              bondPoints: 0,
              evolutionStage: 1,
              unlockedAt: nowMs,
              updatedAt: nowMs,
            )
          : null;

      await storage.switchCompanionTransaction(
        SwitchCompanionRequest(
          profileId: profile.id,
          companionId: companionId,
          initialCompanionState: initialState,
          nowMs: nowMs,
        ),
      );

      final refreshed = await _reloadUnlocked();
      return refreshed.companionsById[companionId] ??
          initialState ??
          existing!;
    });
  }

  /// Equips an owned item into a hero slot (`head`/`cloak`/`weapon_tool`/`backpack`),
  /// `outfit`, treehouse decor slot (`wall_lantern`/`desk_prop`/`window_view`/`floor_rug`),
  /// or active companion's `pet_gear` slot (`companion_states.equipped_pet_gear_id`).
  Future<void> equipInventoryItem({
    required String rewardId,
    required String slot,
  }) {
    return _runSerialized<void>(() async {
      final current = state.valueOrNull ?? await future;
      final profile = current.profile;
      if (profile == null) {
        throw StateError('Cannot equip item before a child profile exists');
      }

      final reward = current.pack.rewardsById[rewardId];
      final owned = current.inventoryByRewardId[rewardId];
      if (reward == null || owned == null || owned.quantity <= 0) {
        throw StateError('Cannot equip unowned reward "$rewardId"');
      }

      final storage = await _resolveStorage();
      final nowMs = ref.read(clockProvider)();

      if (slot == EquipmentBonusCalculator.kPetGearSlot) {
        if (reward.category != 'equipment' ||
            reward.equipmentConfig?.slot != EquipmentBonusCalculator.kPetGearSlot) {
          throw ArgumentError.value(
            rewardId,
            'rewardId',
            'Reward "$rewardId" is not a pet_gear equipment item',
          );
        }
        await storage.equipPetGearTransaction(
          EquipPetGearRequest(
            profileId: profile.id,
            companionId: profile.activeCompanionId,
            petGearRewardId: rewardId,
            nowMs: nowMs,
          ),
        );
      } else {
        final validHeroEquip =
            EquipmentBonusCalculator.kHeroEquipmentSlots.contains(slot) &&
                reward.category == 'equipment' &&
                reward.equipmentConfig?.slot == slot;
        final validOutfit = slot == 'outfit' && reward.category == 'outfit';
        final validDecor = AppGameState.kTreehouseDecorSlots.contains(slot) &&
            reward.category == 'room_decor' &&
            reward.treehouseSlot == slot;

        if (!validHeroEquip && !validOutfit && !validDecor) {
          throw ArgumentError.value(
            slot,
            'slot',
            'Reward "$rewardId" (${reward.category}) cannot be equipped in slot "$slot"',
          );
        }

        await storage.equipInventorySlotTransaction(
          EquipInventorySlotRequest(
            profileId: profile.id,
            slot: slot,
            rewardId: rewardId,
            nowMs: nowMs,
          ),
        );
      }

      await _reloadUnlocked();
    });
  }

  /// Unequips any item currently assigned to [slot] (hero slot, `outfit`,
  /// treehouse decor slot, or active companion's `pet_gear`).
  Future<void> unequipSlot(String slot) {
    return _runSerialized<void>(() async {
      final current = state.valueOrNull ?? await future;
      final profile = current.profile;
      if (profile == null) {
        throw StateError('Cannot unequip slot before a child profile exists');
      }

      final storage = await _resolveStorage();
      final nowMs = ref.read(clockProvider)();

      if (slot == EquipmentBonusCalculator.kPetGearSlot) {
        await storage.equipPetGearTransaction(
          EquipPetGearRequest(
            profileId: profile.id,
            companionId: profile.activeCompanionId,
            petGearRewardId: null,
            nowMs: nowMs,
          ),
        );
      } else {
        await storage.equipInventorySlotTransaction(
          EquipInventorySlotRequest(
            profileId: profile.id,
            slot: slot,
            rewardId: null,
            nowMs: nowMs,
          ),
        );
      }

      await _reloadUnlocked();
    });
  }

  /// Validates a forge recipe via [ForgeEngine] (enforcing `guaranteed_success`)
  /// and atomically deducts ingredients + stardust while granting the crafted,
  /// upgraded, or synthesized output.
  Future<ForgeExecutionResult> executeForgeRecipe(String recipeId) {
    return _runActivity((current, storage, nowMs) async {
      final profile = current.profile;
      if (profile == null) {
        throw StateError('Cannot forge before a child profile exists');
      }

      final forge = current.pack.forge;
      final recipe = current.pack.forgeRecipesById[recipeId];
      if (forge == null || recipe == null) {
        throw ArgumentError.value(
          recipeId,
          'recipeId',
          'Forge recipe "$recipeId" not found in active content pack',
        );
      }

      final result = ref.read(forgeEngineProvider).execute(
            recipe: recipe,
            profile: profile,
            inventoryByRewardId: current.inventoryByRewardId,
            rewardsById: current.pack.rewardsById,
            nowMs: nowMs,
            hammerTaps: forge.hammerTaps,
          );

      if (!result.succeeded || result.transactionRequest == null) {
        return result;
      }

      await storage.executeForgeTransaction(result.transactionRequest!);
      await _advanceNonCheckinQuestActivity(
        current: current,
        storage: storage,
        triggerScenario: QuestTriggerScenarios.dailyHabit,
        nowMs: nowMs,
      );
      return result;
    });
  }

  /// Validates a Starlight Shop purchase via [StarlightShopEngine] (enforcing
  /// pure-stardust anti-monetization, deterministic local daily deals, and ISO
  /// weekly limits) and atomically deducts stardust + adds inventory.
  Future<ShopPurchaseResult> purchaseShopItem(String shopItemId) {
    return _runSerialized<ShopPurchaseResult>(() async {
      final current = state.valueOrNull ?? await future;
      final profile = current.profile;
      if (profile == null) {
        throw StateError('Cannot purchase before a child profile exists');
      }

      final shop = current.pack.shop;
      final item = current.pack.shopItemsById[shopItemId];
      if (shop == null || item == null) {
        throw ArgumentError.value(
          shopItemId,
          'shopItemId',
          'Shop item "$shopItemId" not found in active content pack',
        );
      }

      final storage = await _resolveStorage();
      final nowMs = ref.read(clockProvider)();
      final localNow = DateTime.fromMillisecondsSinceEpoch(nowMs);
      final dateKey = LocalDateKeys.formatDateKey(localNow);
      final weekKey = LocalDateKeys.formatIsoWeekKey(localNow);

      final weeklyCounts = StarlightShopEngine.weeklyCountMapFromRecords(
        current.weeklyShopPurchases,
        weekKey: weekKey,
      );

      final result = ref.read(starlightShopEngineProvider).purchase(
            shop: shop,
            item: item,
            packId: current.pack.packId,
            dateKey: dateKey,
            profile: profile,
            inventoryByRewardId: current.inventoryByRewardId,
            rewardsById: current.pack.rewardsById,
            weeklyPurchasedCountByShopItemId: weeklyCounts,
            nowMs: nowMs,
          );

      if (!result.succeeded || result.transactionRequest == null) {
        return result;
      }

      await storage.executeShopPurchaseTransaction(result.transactionRequest!);
      await _reloadUnlocked();
      return result;
    });
  }

  /// Validates and atomically claims a completed daily/weekly quest reward.
  Future<QuestClaimResult> claimQuestReward(String questId) {
    return _runSerialized<QuestClaimResult>(() async {
      final current = state.valueOrNull ?? await future;
      final profile = current.profile;
      if (profile == null) {
        throw StateError('Cannot claim quest before a child profile exists');
      }

      final storage = await _resolveStorage();
      final quest = current.allActiveQuests.firstWhereOrNull(
            (q) => q.id == questId,
          ) ??
          await storage.sessions.getDailyQuest(profile.id, questId);

      if (quest == null) {
        return QuestClaimResult.failure(
          reason: QuestClaimFailureReason.templateNotFound,
          message: '未找到对应的任务记录，请刷新后再试。',
        );
      }

      final nowMs = ref.read(clockProvider)();
      final result = ref.read(questBoardEngineProvider).prepareClaim(
            quest: quest,
            profile: profile,
            packTemplates: current.pack.questTemplates,
            growthStages: current.pack.growthStages,
            rewardsById: current.pack.rewardsById,
            nowMs: nowMs,
          );

      if (!result.isSuccess || result.writeRequest == null) {
        return result;
      }

      await storage.claimQuestRewardTransaction(result.writeRequest!);
      await _reloadUnlocked();
      return result;
    });
  }

  /// Atomically persists parent settings (and optional child grade/semester
  /// switch), immediately syncing audio ducking preferences, pacing thresholds,
  /// and daily quest board generation.
  Future<ParentSettingsRecord> saveParentSettings(
    ParentSettings updated, {
    int? grade,
    String? semester,
  }) async {
    final checkAccess = _parentAccessGuard();
    checkAccess();
    return _runSerialized<ParentSettingsRecord>(() async {
      checkAccess();
      final current = state.valueOrNull ?? await future;
      final profile = current.profile;
      if (profile == null || updated.profileId != profile.id) {
        throw StateError(
          '当前档案已更改，请重新打开家长设置。',
        );
      }

      final storage = await _resolveStorage();
      final nowMs = ref.read(clockProvider)();
      final normalized = updated.copyWith(
        dailyLimitMinutes: updated.dailyLimitMinutes.clamp(
          PacingController.kMinDailyLimitMinutes,
          PacingController.kMaxDailyLimitMinutes,
        ),
        eyeRestIntervalMinutes: updated.eyeRestIntervalMinutes.clamp(
          PacingController.kMinEyeRestIntervalMinutes,
          PacingController.kMaxEyeRestIntervalMinutes,
        ),
        dailyQuestTarget: updated.dailyQuestTarget.clamp(
          QuestBoardEngine.kMinDailyQuests,
          QuestBoardEngine.kMaxDailyQuests,
        ),
        updatedAt: nowMs,
      );

      final ChildProfile? updatedProfile =
          (grade != null || semester != null)
              ? profile.copyWith(
                  grade: (grade ?? profile.grade).clamp(1, 5),
                  semester: semester ?? profile.semester,
                  updatedAt: nowMs,
                )
              : null;

      checkAccess();
      await storage.saveParentConfigTransaction(
        SaveParentConfigRequest(
          settings: normalized,
          updatedProfile: updatedProfile,
        ),
        beforeCommitHook: () async => checkAccess(),
      );

      ref.read(audioDuckingControllerProvider).syncPreferences(
            bgmEnabled: normalized.bgmEnabled,
            sfxEnabled: normalized.sfxEnabled,
          );
      ref.read(pacingNotifierProvider.notifier).applySettings(normalized);

      final bookChanged = updatedProfile != null &&
          (updatedProfile.grade != profile.grade ||
              updatedProfile.semester != profile.semester);
      await _reloadUnlocked(clearSelectedIsland: bookChanged);
      return normalized;
    });
  }

  /// Persists the active day's pacing counters (`daily_pacing_states`) cleanly
  /// and updates [AppGameState.todayPacingState] without forcing a full DB scan.
  Future<void> syncPacingState(DailyPacingStateRecord record) {
    // Backgrounding or a periodic tick can enqueue the old counters while
    // restore is in flight, even if the restored child has the same ID.
    final revision = _profileRevision;
    return _runSerialized<void>(() async {
      if (_profileRevision != revision) return;
      final storage = await _resolveStorage();
      await storage.streakPacing.saveDailyPacingState(record);
      final current = state.valueOrNull;
      if (current != null) {
        state = AsyncData<AppGameState>(
          current.copyWith(todayPacingState: record),
        );
      }
    });
  }

  /// Exports a verified offline `.sbk` backup archive (optionally saving to
  /// local storage via [BackupFileGateway] when [saveToFile] is true or
  /// [destinationPath] is provided).
  Future<BackupExportResult> exportBackup({
    String? destinationPath,
    bool saveToFile = false,
    bool Function()? authorized,
  }) {
    final checkAccess = _parentAccessGuard(authorized);
    return _runSerialized<BackupExportResult>(() async {
      final backupService = await ref.read(backupServiceProvider.future);
      checkAccess();
      final exportedAtUtc = DateTime.fromMillisecondsSinceEpoch(
        ref.read(clockProvider)(),
        isUtc: true,
      );
      final archive = await backupService.exportBackupBytes(
        exportedAtUtc: exportedAtUtc,
      );
      checkAccess();
      if (!saveToFile && destinationPath == null) return archive;
      final path = await backupService.fileGateway.writeBackupFile(
        fileName: archive.suggestedFileName,
        bytes: archive.bytes,
        customPath: destinationPath,
      );
      return BackupExportResult(
        bytes: archive.bytes,
        manifest: archive.manifest,
        suggestedFileName: archive.suggestedFileName,
        savedFilePath: path,
      );
    });
  }

  /// Convenience wrapper saving a `.sbk` backup file to the local backup directory
  /// (or [destinationPath]) via [BackupFileGateway].
  Future<BackupExportResult> exportBackupToFile({String? destinationPath}) =>
      exportBackup(destinationPath: destinationPath, saveToFile: true);

  /// Lists discoverable local `.sbk` backups sorted newest first.
  Future<List<BackupFileEntry>> listLocalBackups() async {
    final checkAccess = _parentAccessGuard();
    final backupService = await ref.read(backupServiceProvider.future);
    checkAccess();
    return backupService.listLocalBackups();
  }

  /// Executes the verified 6-step atomic `.sbk` restore from raw archive bytes,
  /// updates the live storage bundle reference, and immediately reloads all
  /// Riverpod state + pacing counters from the restored data.
  Future<BackupRestoreResult> restoreBackupBytes(
    Uint8List bytes, {
    bool Function()? authorized,
  }) {
    final checkAccess = _parentAccessGuard(authorized);
    return _runSerialized<BackupRestoreResult>(() async {
      final backupService = await ref.read(backupServiceProvider.future);
      // A queued restore may start well after the picker or confirmation
      // closes. Check access again before verification and at the atomic swap.
      checkAccess();
      // Verify the *whole* state while storage can still discard the draft
      // or roll back SQLite. Audio, pacing and widgets see committed data only.
      late final AppGameState refreshed;
      final result = await backupService.importBackupBytes(
        bytes,
        beforeReplaceHook: () async => checkAccess(),
        verifyRestoredBundle: (bundle) async {
          checkAccess();
          refreshed = await _reloadUnlocked(
            storageOverride: bundle,
            reloadPacks: true,
            clearSelectedIsland: true,
            publish: false,
          );
          checkAccess();
        },
      );

      _profileRevision++;
      final initialStorage = ref.read(storageBundleProvider).valueOrNull;
      if (!identical(result.restoredBundle, initialStorage)) {
        ref
            .read(reopenedStorageBundleProvider.notifier)
            .setReopenedBundle(result.restoredBundle);
      }

      _publishSnapshot(refreshed);
      ref.read(pacingNotifierProvider.notifier).reinitializeFromGameState(
            refreshed,
          );
      return result;
    });
  }

  /// Reads a `.sbk` file via [BackupFileGateway] and atomically restores it.
  Future<BackupRestoreResult> restoreBackupFromFile(
    String filePath, {
    bool Function()? authorized,
  }) async {
    final checkAccess = _parentAccessGuard(authorized);
    final backupService = await ref.read(backupServiceProvider.future);
    checkAccess();
    final bytes = await backupService.fileGateway.readBackupFile(filePath);
    checkAccess();
    return restoreBackupBytes(bytes, authorized: authorized);
  }

  /// Returns the local `.sbp` inbox directory/namespace path scanned for
  /// offline external content packs.
  Future<String> getSbpInboxDirectoryPath() async {
    final checkAccess = _parentAccessGuard();
    checkAccess();
    final store = ref.read(externalPackStoreProvider);
    return store.fileGateway.getInboxDirectoryPath();
  }

  /// Lists discoverable local `.sbp` content pack files sorted newest first.
  Future<List<SbpFileEntry>> listLocalSbpFiles() async {
    final checkAccess = _parentAccessGuard();
    checkAccess();
    final store = ref.read(externalPackStoreProvider);
    return store.listLocalSbpFiles();
  }

  /// Bind the request to the original parent. A fresh login during a slow
  /// picker, queued mutation or disk write must never authorize an older tap.
  void Function() _parentAccessGuard([bool Function()? authorized]) {
    final session = ref.read(parentGateTokenProvider);
    return () {
      if (session == null ||
          !identical(session, ref.read(parentGateTokenProvider)) ||
          !session.isValidAt(ref.read(clockProvider)()) ||
          (authorized != null && !authorized())) {
        throw StateError('请重新通过家长验证。');
      }
    };
  }

  /// Queueing two taps must not turn the second tap into a replacement.
  Future<ExternalPackImportResult> installGradeEdition(
    GradeEdition edition, {
    String? replacingChecksum,
  }) async {
    final checkSession = _parentAccessGuard();
    void checkAccess() {
      checkSession();
      final installed = edition.installedIn(state.valueOrNull?.installedPacks ?? const []);
      if (installed != null && edition.matches(installed)) {
        throw StateError('本年级课程已安装。');
      }
      if (installed?.checksum != replacingChecksum) {
        throw StateError('当前课程已变更，请重新选择。');
      }
    }

    checkAccess();
    final bytes = await ref.read(gradeLibraryProvider).readVerified(edition);
    checkAccess();
    return _installBytes(bytes, checkAccess: checkAccess);
  }

  /// Verifies and atomically installs or upgrades an external `.sbp` content
  /// pack from raw archive bytes, then immediately hot-reloads the merged
  /// [LoadedContentPack] and full [AppGameState].
  Future<ExternalPackImportResult> importExternalSbpBytes(
    Uint8List bytes, {
    String? fileName,
  }) => _installBytes(bytes, checkAccess: _parentAccessGuard());

  Future<ExternalPackImportResult> _installBytes(
    Uint8List bytes, {
    required void Function() checkAccess,
  }) {
    return _runSerialized<ExternalPackImportResult>(() async {
      checkAccess();
      final builtinPack =
          await ref.read(packRepositoryProvider).loadBuiltinPack();
      final storage = await _resolveStorage();
      final store = ref.read(externalPackStoreProvider);
      final nowMs = ref.read(clockProvider)();

      final result = await store.importSbpBytes(
        bytes: bytes,
        builtinPack: builtinPack,
        storage: storage,
        nowMs: nowMs,
        beforeCommitHook: () async => checkAccess(),
      );

      await _reloadUnlocked(reloadPacks: true);
      return result;
    });
  }

  /// Reads a local `.sbp` file via [SbpFileGateway], verifies and atomically
  /// installs or upgrades it, and immediately hot-reloads [AppGameState].
  Future<ExternalPackImportResult> importExternalSbpFile(String filePath) {
    final checkAccess = _parentAccessGuard();
    return _runSerialized<ExternalPackImportResult>(() async {
      checkAccess();
      final builtinPack =
          await ref.read(packRepositoryProvider).loadBuiltinPack();
      final storage = await _resolveStorage();
      final store = ref.read(externalPackStoreProvider);
      final nowMs = ref.read(clockProvider)();

      final result = await store.importSbpFile(
        filePath: filePath,
        builtinPack: builtinPack,
        storage: storage,
        nowMs: nowMs,
        beforeCommitHook: () async => checkAccess(),
      );

      await _reloadUnlocked(reloadPacks: true);
      return result;
    });
  }

  /// Safely uninstalls an external `.sbp` content pack (protecting `builtin`
  /// and packs with dependents, and preserving 100% of historical learning
  /// progress), then hot-reloads [AppGameState] and falls back
  /// [AppGameState.selectedIslandId] cleanly if its island was removed.
  Future<void> uninstallExternalPack(String packId) {
    final checkAccess = _parentAccessGuard();
    return _runSerialized<void>(() async {
      checkAccess();
      final builtinPack =
          await ref.read(packRepositoryProvider).loadBuiltinPack();
      final storage = await _resolveStorage();
      final store = ref.read(externalPackStoreProvider);

      await store.uninstallExternalPack(
        packId: packId,
        builtinPack: builtinPack,
        storage: storage,
        beforeCommitHook: () async => checkAccess(),
      );

      await _reloadUnlocked(reloadPacks: true);
    });
  }

  Future<({StreakCheckinResult checkinResult, List<String> newlyCompletedQuestIds})>
      _applyLearningCheckinAndQuests({
    required AppGameState current,
    required ChildProfile latestProfile,
    required GameStorageBundle storage,
    required String triggerScenario,
    required int count,
    String? subject,
    required int nowMs,
  }) async {
    final planned = _planLearningCheckinAndQuests(
      current: current,
      latestProfile: latestProfile,
      triggerScenario: triggerScenario,
      count: count,
      subject: subject,
      nowMs: nowMs,
    );
    final checkin = planned.checkinResult;
    if (checkin.didCheckIn || checkin.writeRequest.questUpdates.isNotEmpty) {
      await storage.recordStreakCheckinTransaction(checkin.writeRequest);
    }
    return planned;
  }

  ({StreakCheckinResult checkinResult, List<String> newlyCompletedQuestIds})
      _planLearningCheckinAndQuests({
    required AppGameState current,
    required ChildProfile latestProfile,
    required String triggerScenario,
    required int count,
    String? subject,
    required int nowMs,
  }) {
    final localNow = DateTime.fromMillisecondsSinceEpoch(nowMs);
    final questUpdate = ref.read(questBoardEngineProvider).applyActivity(
          activeQuests: current.allActiveQuests,
          packTemplates: current.pack.questTemplates,
          event: QuestActivityEvent(
            triggerScenario: triggerScenario,
            count: count,
            subject: subject,
          ),
          nowMs: nowMs,
        );

    final checkinResult = ref.read(streakEngineProvider).recordLearningCheckin(
          profileId: latestProfile.id,
          existing: current.streakState,
          localDate: localNow,
          nowMs: nowMs,
          profile: latestProfile,
          growthStages: current.pack.growthStages,
          rewardsById: current.pack.rewardsById,
          questUpdates: questUpdate.changedQuests,
        );

    return (
      checkinResult: checkinResult,
      newlyCompletedQuestIds: questUpdate.newlyCompletedQuestIds,
    );
  }

  Future<void> _advanceNonCheckinQuestActivity({
    required AppGameState current,
    required GameStorageBundle storage,
    required String triggerScenario,
    required int nowMs,
  }) async {
    final questUpdate = ref.read(questBoardEngineProvider).applyActivity(
          activeQuests: current.allActiveQuests,
          packTemplates: current.pack.questTemplates,
          event: QuestActivityEvent(
            triggerScenario: triggerScenario,
            count: 1,
          ),
          nowMs: nowMs,
        );
    if (questUpdate.hasChanges) {
      await storage.sessions.upsertDailyQuests(questUpdate.changedQuests);
    }
  }

  String _scenarioForDungeonType(String dungeonType) {
    switch (dungeonType) {
      case 'literacy_adventure':
        return 'literacy_explore';
      default:
        return 'consolidation';
    }
  }
}

/// Primary Riverpod state tree controller for the entire application.
final gameSessionControllerProvider =
    AsyncNotifierProvider<GameSessionController, AppGameState>(
  GameSessionController.new,
);

/// Shared in-session book choice. Returning from a lesson keeps the shelf in
/// view. Changing profile, island or installed packs starts a fresh selection.
final selectedCourseBookProvider = StateProvider<CourseBook?>((ref) {
  ref.watch(gameSessionControllerProvider.select((state) {
    final game = state.valueOrNull;
    return (
      game?.profile?.id,
      game?.preferredBook,
      game?.currentIsland?.islandId,
      game?.pack,
    );
  }));
  return null;
});

/// Riverpod Notifier driving [PacingController] for eye-care rest reminders
/// (default 20 min) and graceful daily playtime completion (default 40 min).
class PacingNotifier extends Notifier<PacingState?> {
  static const int _kAutoPersistIntervalSec = 30;
  int _unsavedElapsedSec = 0;
  bool _isDisposed = false;
  bool _desiredInActiveSession = false;
  final Set<Object> _activeSessionTokens = <Object>{};

  @override
  PacingState? build() {
    _isDisposed = false;
    ref.onDispose(() {
      _isDisposed = true;
      _activeSessionTokens.clear();
    });

    ref.listen<AsyncValue<AppGameState>>(
      gameSessionControllerProvider,
      (_, next) {
        final gameState = next.valueOrNull;
        if (gameState == null) {
          return;
        }
        _syncWithGameState(gameState);
      },
    );

    final initial = ref.read(gameSessionControllerProvider).valueOrNull;
    if (initial == null || initial.profile == null) {
      return null;
    }
    return _initializeState(
      initial,
      isInActiveSession: _desiredInActiveSession,
    );
  }

  PacingState _initializeState(
    AppGameState gameState, {
    required bool isInActiveSession,
  }) {
    final nowMs = ref.read(clockProvider)();
    final localNow = DateTime.fromMillisecondsSinceEpoch(nowMs);
    return ref.read(pacingControllerProvider).initialize(
          profileId: gameState.profile!.id,
          localNow: localNow,
          nowMs: nowMs,
          persistedRecord: gameState.todayPacingState,
          settings: gameState.settings,
          isInActiveSession: isInActiveSession,
        );
  }

  void _syncWithGameState(AppGameState gameState) {
    if (_isDisposed) {
      return;
    }
    final profile = gameState.profile;
    if (profile == null) {
      state = null;
      _unsavedElapsedSec = 0;
      return;
    }

    final current = state;
    if (current == null || current.profileId != profile.id) {
      state = _initializeState(
        gameState,
        isInActiveSession: current?.isInActiveSession ?? _desiredInActiveSession,
      );
      _unsavedElapsedSec = 0;
      return;
    }

    if (gameState.settings != null) {
      applySettings(gameState.settings!);
    }
  }

  /// Forces a clean re-initialization from [gameState] (e.g., after `.sbk` restore).
  void reinitializeFromGameState(AppGameState gameState) {
    if (_isDisposed) {
      return;
    }
    if (gameState.profile == null) {
      state = null;
      _unsavedElapsedSec = 0;
      return;
    }
    state = _initializeState(
      gameState,
      isInActiveSession: state?.isInActiveSession ?? _desiredInActiveSession,
    );
    _unsavedElapsedSec = 0;
  }

  /// Advances the pacing FSM by [elapsedSeconds]. Auto-persists on phase
  /// transitions or every 30 accumulated seconds.
  void tick({int elapsedSeconds = 1}) {
    if (_isDisposed) {
      return;
    }
    final current = state;
    if (current == null || elapsedSeconds <= 0) {
      return;
    }
    final nowMs = ref.read(clockProvider)();
    final localNow = DateTime.fromMillisecondsSinceEpoch(nowMs);
    final next = ref.read(pacingControllerProvider).tick(
          current,
          elapsedSeconds: elapsedSeconds,
          localNow: localNow,
          nowMs: nowMs,
        );
    state = next;

    if (!current.isPaused &&
        (next.accumulatedSec != current.accumulatedSec ||
            next.dateKey != current.dateKey)) {
      _unsavedElapsedSec += elapsedSeconds;
    }

    if (next.phase != current.phase ||
        next.dateKey != current.dateKey ||
        _unsavedElapsedSec >= _kAutoPersistIntervalSec) {
      _unsavedElapsedSec = 0;
      unawaited(persistNow());
    }
  }

  /// Updates whether the child is currently inside an active playable stage or
  /// preview session (enabling graceful stage finish when daily cap is reached).
  ///
  /// When [sessionToken] is provided (e.g. a screen `State` object), concurrent
  /// screen transitions (`PreviewGuideScreen -> PlaySessionScreen`) keep active
  /// session state accurate without the outgoing screen's `dispose()` clobbering
  /// the incoming screen.
  void setInActivePlaySession(
    bool isInActiveSession, {
    Object? sessionToken,
  }) {
    if (_isDisposed) {
      return;
    }
    if (sessionToken != null) {
      if (isInActiveSession) {
        _activeSessionTokens.add(sessionToken);
      } else {
        _activeSessionTokens.remove(sessionToken);
      }
      _desiredInActiveSession = _activeSessionTokens.isNotEmpty;
    } else {
      if (!isInActiveSession) {
        _activeSessionTokens.clear();
      }
      _desiredInActiveSession = isInActiveSession;
    }

    final current = state;
    if (current == null) {
      return;
    }
    final nowMs = ref.read(clockProvider)();
    final next = ref.read(pacingControllerProvider).setInActiveSession(
          current,
          isInActiveSession: _desiredInActiveSession,
          nowMs: nowMs,
        );
    state = next;
    if (next.phase != current.phase) {
      _unsavedElapsedSec = 0;
      unawaited(persistNow());
    }
  }

  /// Pauses or resumes timing on app background/foreground transitions.
  void setPaused(bool isPaused) {
    if (_isDisposed) {
      return;
    }
    final current = state;
    if (current == null) {
      return;
    }
    final nowMs = ref.read(clockProvider)();
    final localNow = DateTime.fromMillisecondsSinceEpoch(nowMs);
    var next = ref.read(pacingControllerProvider).syncLocalDate(
          current,
          localNow: localNow,
          nowMs: nowMs,
        );
    next = ref.read(pacingControllerProvider).setPaused(
          next,
          isPaused: isPaused,
          nowMs: nowMs,
        );
    state = next;
    if (isPaused) {
      _unsavedElapsedSec = 0;
      unawaited(persistNow());
    }
  }

  void startEyeRestBreak({
    int breakDurationSec = PacingController.kDefaultEyeRestBreakSeconds,
  }) {
    if (_isDisposed) {
      return;
    }
    final current = state;
    if (current == null) {
      return;
    }
    final nowMs = ref.read(clockProvider)();
    state = ref.read(pacingControllerProvider).startEyeRestBreak(
          current,
          breakDurationSec: breakDurationSec,
          nowMs: nowMs,
        );
  }

  Future<void> completeEyeRest() async {
    if (_isDisposed) {
      return;
    }
    final current = state;
    if (current == null) {
      return;
    }
    final nowMs = ref.read(clockProvider)();
    state = ref.read(pacingControllerProvider).completeEyeRest(
          current,
          nowMs: nowMs,
        );
    _unsavedElapsedSec = 0;
    await persistNow();
  }

  Future<void> skipEyeRestByParent() async {
    if (_isDisposed) {
      return;
    }
    final current = state;
    if (current == null) {
      return;
    }
    final nowMs = ref.read(clockProvider)();
    state = ref.read(pacingControllerProvider).skipEyeRestByParent(
          current,
          nowMs: nowMs,
        );
    _unsavedElapsedSec = 0;
    await persistNow();
  }

  Future<void> grantExtraMinutesByParent({
    int extraMinutes = PacingController.kDefaultParentExtensionMinutes,
  }) async {
    if (_isDisposed) {
      return;
    }
    final current = state;
    if (current == null) {
      return;
    }
    final nowMs = ref.read(clockProvider)();
    state = ref.read(pacingControllerProvider).grantExtraMinutesByParent(
          current,
          extraMinutes: extraMinutes,
          nowMs: nowMs,
        );
    _unsavedElapsedSec = 0;
    await persistNow();
  }

  void applySettings(ParentSettingsRecord settings) {
    if (_isDisposed) {
      return;
    }
    final current = state;
    if (current == null) {
      return;
    }
    if (current.dailyLimitMinutes == settings.dailyLimitMinutes &&
        current.eyeRestIntervalMinutes == settings.eyeRestIntervalMinutes) {
      return;
    }
    final nowMs = ref.read(clockProvider)();
    state = ref.read(pacingControllerProvider).applyParentSettings(
          current,
          settings: settings,
          nowMs: nowMs,
        );
  }

  Future<void> persistNow() async {
    if (_isDisposed) {
      return;
    }
    final current = state;
    if (current == null) {
      return;
    }
    try {
      await ref
          .read(gameSessionControllerProvider.notifier)
          .syncPacingState(current.toPersistenceRecord());
    } catch (_) {
      // Non-fatal: pacing counters remain intact in memory for next persist cycle.
    }
  }
}

final pacingNotifierProvider = NotifierProvider<PacingNotifier, PacingState?>(
  PacingNotifier.new,
);

/// Alias for bootstrap/router screens observing initial load & profile state.
final appBootstrapProvider = Provider<AsyncValue<AppGameState>>(
  (ref) => ref.watch(gameSessionControllerProvider),
);

/// Convenience read-only selector providers for UI widgets.
final loadedPackProvider = Provider<LoadedContentPack?>(
  (ref) => ref.watch(gameSessionControllerProvider).valueOrNull?.pack,
);

final profileStateProvider = Provider<ChildProfile?>(
  (ref) => ref.watch(gameSessionControllerProvider).valueOrNull?.profile,
);

final parentSettingsProvider = Provider<ParentSettingsRecord?>(
  (ref) => ref.watch(gameSessionControllerProvider).valueOrNull?.settings,
);

final activeCompanionStateProvider = Provider<CompanionStateRecord?>(
  (ref) =>
      ref.watch(gameSessionControllerProvider).valueOrNull?.activeCompanionState,
);

final activeCompanionDefProvider = Provider<CompanionDefinition?>(
  (ref) =>
      ref.watch(gameSessionControllerProvider).valueOrNull?.activeCompanionDef,
);

final collectedStorybookPagesProvider = Provider<List<StorybookPage>>(
  (ref) =>
      ref
          .watch(gameSessionControllerProvider)
          .valueOrNull
          ?.collectedStorybookPages ??
      const <StorybookPage>[],
);

final dungeonProgressMapProvider = Provider<Map<String, DungeonProgressRecord>>(
  (ref) =>
      ref
          .watch(gameSessionControllerProvider)
          .valueOrNull
          ?.dungeonProgressById ??
      const <String, DungeonProgressRecord>{},
);

final inventoryMapProvider = Provider<Map<String, InventoryItemRecord>>(
  (ref) =>
      ref
          .watch(gameSessionControllerProvider)
          .valueOrNull
          ?.inventoryByRewardId ??
      const <String, InventoryItemRecord>{},
);

final allMistakesProvider = Provider<List<MistakeRecord>>(
  (ref) =>
      ref.watch(gameSessionControllerProvider).valueOrNull?.mistakes ??
      const <MistakeRecord>[],
);

final activeMistakesProvider = Provider<List<MistakeRecord>>(
  (ref) =>
      ref.watch(gameSessionControllerProvider).valueOrNull?.activeMistakes ??
      const <MistakeRecord>[],
);

final resolvedMistakesProvider = Provider<List<MistakeRecord>>(
  (ref) =>
      ref.watch(gameSessionControllerProvider).valueOrNull?.resolvedMistakes ??
      const <MistakeRecord>[],
);

final activeMistakeCountProvider = Provider<int>(
  (ref) =>
      ref.watch(gameSessionControllerProvider).valueOrNull?.activeMistakeCount ??
      0,
);

final kpMasteryMapProvider = Provider<Map<String, KpMasteryRecord>>(
  (ref) =>
      ref.watch(gameSessionControllerProvider).valueOrNull?.kpMasteryById ??
      const <String, KpMasteryRecord>{},
);

final recentSessionsProvider = Provider<List<SessionLogRecord>>(
  (ref) =>
      ref.watch(gameSessionControllerProvider).valueOrNull?.recentSessions ??
      const <SessionLogRecord>[],
);

final effectiveBonusesProvider = Provider<EquipmentBonusSummary>(
  (ref) =>
      ref.watch(gameSessionControllerProvider).valueOrNull?.effectiveBonuses ??
      EquipmentBonusSummary.zero,
);

final streakStateProvider = Provider<StreakStateRecord?>(
  (ref) => ref.watch(gameSessionControllerProvider).valueOrNull?.streakState,
);

final dailyQuestsProvider = Provider<List<DailyQuestRecord>>(
  (ref) =>
      ref.watch(gameSessionControllerProvider).valueOrNull?.dailyQuests ??
      const <DailyQuestRecord>[],
);

final weeklyQuestsProvider = Provider<List<DailyQuestRecord>>(
  (ref) =>
      ref.watch(gameSessionControllerProvider).valueOrNull?.weeklyQuests ??
      const <DailyQuestRecord>[],
);

final claimableQuestCountProvider = Provider<int>(
  (ref) =>
      ref.watch(gameSessionControllerProvider).valueOrNull?.claimableQuestCount ??
      0,
);

final weeklyShopPurchasesProvider = Provider<List<ShopWeeklyPurchaseRecord>>(
  (ref) =>
      ref
          .watch(gameSessionControllerProvider)
          .valueOrNull
          ?.weeklyShopPurchases ??
      const <ShopWeeklyPurchaseRecord>[],
);

final todayPacingStateProvider = Provider<DailyPacingStateRecord?>(
  (ref) =>
      ref.watch(gameSessionControllerProvider).valueOrNull?.todayPacingState,
);

final equippedHeroBySlotProvider = Provider<Map<String, String>>(
  (ref) =>
      ref.watch(gameSessionControllerProvider).valueOrNull?.equippedHeroBySlot ??
      const <String, String>{},
);

final equippedTreehouseBySlotProvider = Provider<Map<String, String>>(
  (ref) =>
      ref
          .watch(gameSessionControllerProvider)
          .valueOrNull
          ?.equippedTreehouseBySlot ??
      const <String, String>{},
);

final activePetGearIdProvider = Provider<String?>(
  (ref) =>
      ref.watch(gameSessionControllerProvider).valueOrNull?.activePetGearId,
);

final availableCompanionBondStoryIdProvider = Provider<String?>(
  (ref) => ref
      .watch(gameSessionControllerProvider)
      .valueOrNull
      ?.availableCompanionBondStoryId,
);

/// M4 convenience selector providers for installed packs, playable micro-lessons,
/// and multi-island map navigation.
final installedPacksProvider = Provider<List<InstalledPackSummary>>(
  (ref) =>
      ref.watch(gameSessionControllerProvider).valueOrNull?.installedPacks ??
      const <InstalledPackSummary>[],
);

final playableVideosProvider = Provider<List<VideoLesson>>(
  (ref) =>
      ref.watch(gameSessionControllerProvider).valueOrNull?.playableVideos ??
      const <VideoLesson>[],
);

final allIslandsProvider = Provider<List<IslandDefinition>>(
  (ref) =>
      ref.watch(gameSessionControllerProvider).valueOrNull?.allIslands ??
      const <IslandDefinition>[],
);

final currentIslandProvider = Provider<IslandDefinition?>(
  (ref) =>
      ref.watch(gameSessionControllerProvider).valueOrNull?.currentIsland,
);
