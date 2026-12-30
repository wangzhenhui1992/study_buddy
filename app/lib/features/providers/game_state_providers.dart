import 'dart:convert';

import 'package:collection/collection.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../content_engine/content_engine.dart';
import '../../domain/avatar/avatar_growth_calculator.dart';
import '../../domain/dungeon/dungeon.dart';
import '../../domain/models/models.dart';
import '../../domain/pack_models/pack_models.dart';
import '../../domain/repositories/repositories.dart';
import '../../domain/story/story_player_fsm.dart';
import 'service_providers.dart';

/// Immutable root application state combining the read-only indexed content pack
/// with the active child's persisted progression state.
class AppGameState {
  const AppGameState({
    required this.pack,
    this.profile,
    this.settings,
    this.companionsById = const <String, CompanionStateRecord>{},
    this.inventoryByRewardId = const <String, InventoryItemRecord>{},
    this.storyProgressById = const <String, StoryProgressRecord>{},
    this.dungeonProgressById = const <String, DungeonProgressRecord>{},
    this.kpMasteryById = const <String, KpMasteryRecord>{},
    this.mistakes = const <MistakeRecord>[],
    this.recentSessions = const <SessionLogRecord>[],
  });

  final LoadedContentPack pack;
  final ChildProfile? profile;
  final ParentSettingsRecord? settings;
  final Map<String, CompanionStateRecord> companionsById;
  final Map<String, InventoryItemRecord> inventoryByRewardId;
  final Map<String, StoryProgressRecord> storyProgressById;
  final Map<String, DungeonProgressRecord> dungeonProgressById;
  final Map<String, KpMasteryRecord> kpMasteryById;
  final List<MistakeRecord> mistakes;
  final List<SessionLogRecord> recentSessions;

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
      activeCompanionDef?.petSkill?.skillCode == 'material_drop_boost';

  /// True if the child owns `rew.skill.leaf_shield` or has an active companion
  /// with the `boss_shield_plus_one` skill.
  bool get hasBossLeafShield =>
      (inventoryByRewardId[BossBattleFsm.kLeafShieldRewardId]?.quantity ?? 0) >
          0 ||
      activeCompanionDef?.petSkill?.skillCode ==
          BossBattleFsm.kBossShieldPetSkillCode;

  /// All unresolved mistakes sorted by earliest review time first.
  List<MistakeRecord> get activeMistakes {
    final list = mistakes.where((m) => m.resolvedAt == null).toList()
      ..sort((a, b) {
        final byDue = a.nextReviewAt.compareTo(b.nextReviewAt);
        if (byDue != 0) {
          return byDue;
        }
        return a.createdAt.compareTo(b.createdAt);
      });
    return List<MistakeRecord>.unmodifiable(list);
  }

  /// All mastered/resolved mistakes sorted by most recently resolved first.
  List<MistakeRecord> get resolvedMistakes {
    final list = mistakes.where((m) => m.resolvedAt != null).toList()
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

  bool isMaterialPreviewed(String materialId) => recentSessions.any(
        (s) => s.scenarioType == 'preview' && s.dungeonId == materialId,
      );

  GrowthStage? get currentGrowthStage {
    final level = profile?.level ?? 1;
    return const AvatarGrowthCalculator().stageForLevel(
      level,
      pack.growthStages,
    );
  }

  int get xpToNextLevel =>
      const AvatarGrowthCalculator().xpToNextLevel(profile?.level ?? 1);

  IslandDefinition? get currentIsland =>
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
    if (dungeon == null) {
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
    if (dungeon == null) {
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
  });

  final DungeonSettlementResult settlement;
  final AvatarXpUpdate xpUpdate;
  final CompanionBondUpdate? bondUpdate;
  final List<String> newlyUnlockedDungeonIds;
}

class PreviewCompletionPersistenceResult {
  const PreviewCompletionPersistenceResult({
    required this.materialId,
    required this.xpUpdate,
    required this.stardustEarned,
    this.bondUpdate,
    required this.quickCheckCorrectCount,
    required this.quickCheckTotalCount,
  });

  final String materialId;
  final AvatarXpUpdate xpUpdate;
  final int stardustEarned;
  final CompanionBondUpdate? bondUpdate;
  final int quickCheckCorrectCount;
  final int quickCheckTotalCount;
}

/// Global Riverpod AsyncNotifier coordinating content pack bootstrap, profile
/// creation, branching story completion, and atomic dungeon settlements.
class GameSessionController extends AsyncNotifier<AppGameState> {
  static const int _oneDayMs = 24 * 60 * 60 * 1000;

  @override
  Future<AppGameState> build() async {
    final pack = await ref.read(packRepositoryProvider).loadBuiltinPack();
    final storage = await ref.watch(storageBundleProvider.future);
    final nowMs = ref.read(clockProvider)();

    // Register built-in pack metadata idempotently in `installed_packs`.
    await storage.profiles.upsertInstalledPack(
      InstalledPackRecord(
        packId: pack.packId,
        version: pack.manifest.version,
        editionYear: pack.manifest.editionYear,
        source: 'builtin',
        checksum: pack.checksum,
        installedAt: nowMs,
      ),
    );

    return _loadStateSnapshot(pack: pack, storage: storage);
  }

  Future<AppGameState> _loadStateSnapshot({
    required LoadedContentPack pack,
    required GameStorageBundle storage,
  }) async {
    final profile = await storage.profiles.getPrimaryProfile();
    if (profile == null) {
      return AppGameState(pack: pack);
    }

    final settings = await storage.profiles.getParentSettings(profile.id);
    final companions =
        await storage.companionInventory.listCompanions(profile.id);
    final inventory =
        await storage.companionInventory.listInventory(profile.id);
    final stories = await storage.stories.listStoryProgress(profile.id);
    final dungeons = await storage.dungeons.listDungeonProgress(profile.id);
    final mastery = await storage.dungeons.getKpMasteryMap(profile.id);
    final mistakes = await storage.dungeons.listMistakes(profile.id);
    final logs = await storage.sessions.listSessionLogs(profile.id, limit: 50);

    return AppGameState(
      pack: pack,
      profile: profile,
      settings: settings,
      companionsById: Map<String, CompanionStateRecord>.unmodifiable(
        <String, CompanionStateRecord>{
          for (final c in companions) c.companionId: c,
        },
      ),
      inventoryByRewardId: Map<String, InventoryItemRecord>.unmodifiable(
        <String, InventoryItemRecord>{
          for (final i in inventory) i.rewardId: i,
        },
      ),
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
    );
  }

  Future<void> reload() async {
    final currentPack = state.valueOrNull?.pack ??
        await ref.read(packRepositoryProvider).loadBuiltinPack();
    final storage = await ref.read(storageBundleProvider.future);
    final refreshed = await _loadStateSnapshot(
      pack: currentPack,
      storage: storage,
    );
    state = AsyncData<AppGameState>(refreshed);
  }

  /// Creates the child's local zero-account profile and adopts a starter companion.
  Future<ChildProfile> createProfile({
    required String nickname,
    required String avatarId,
    required int grade,
    String semester = 's1',
    required String companionId,
  }) async {
    final cleanNickname = nickname.trim();
    if (cleanNickname.isEmpty) {
      throw ArgumentError.value(nickname, 'nickname', 'Nickname cannot be empty');
    }

    final current = state.valueOrNull ?? await future;
    final storage = await ref.read(storageBundleProvider.future);
    final nowMs = ref.read(clockProvider)();
    final clampedGrade = grade.clamp(1, 5);
    final profileId = 'profile_primary';

    final companionExists = current.pack.companionsById.containsKey(companionId);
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

    await reload();
    return profile;
  }

  /// Atomically persists a completed branching story, rewards, companion bond,
  /// storybook page, and (for onboarding intro) `onboarding_completed = true`.
  Future<StoryCompletionPersistenceResult> completeStory({
    required StoryCompletionSummary summary,
    bool? markOnboardingCompleted,
  }) async {
    final current = state.valueOrNull ?? await future;
    final profile = current.profile;
    if (profile == null) {
      throw StateError('Cannot complete story before a child profile exists');
    }

    final storage = await ref.read(storageBundleProvider.future);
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
      bondUpdate = ref.read(avatarGrowthCalculatorProvider).applyCompanionBond(
            state: activeCompanion,
            bondDelta: summary.totalBondDelta,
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

    await reload();
    return StoryCompletionPersistenceResult(
      summary: summary,
      bondUpdate: bondUpdate,
      unlockedPage: summary.storybookPage,
    );
  }

  /// Atomically persists a completed dungeon play session: XP level-up,
  /// stardust, companion bond, best stars & clear count, newly unlocked map
  /// nodes, `kp_mastery`, inventory drops, `session_logs`, and initial mistakes.
  Future<DungeonSettlementPersistenceResult> settleDungeonSession({
    required Dungeon dungeon,
    required DungeonSettlementResult settlement,
  }) async {
    final current = state.valueOrNull ?? await future;
    final profile = current.profile;
    if (profile == null) {
      throw StateError('Cannot settle dungeon before a child profile exists');
    }

    final storage = await ref.read(storageBundleProvider.future);
    final calculator = ref.read(avatarGrowthCalculatorProvider);
    final unlockEvaluator = ref.read(dungeonUnlockEvaluatorProvider);
    final nowMs = ref.read(clockProvider)();

    final xpUpdate = calculator.applyXp(
      profile: profile,
      xpDelta: settlement.xpEarned,
      growthStages: current.pack.growthStages,
      nowMs: nowMs,
    );
    final updatedProfile = calculator.applyStardust(
      profile: xpUpdate.profile,
      delta: settlement.stardustEarned,
      nowMs: nowMs,
    );

    CompanionBondUpdate? bondUpdate;
    final activeCompanion = current.activeCompanionState;
    final activeCompDef = current.activeCompanionDef;
    if (activeCompanion != null && activeCompDef != null) {
      bondUpdate = calculator.applyCompanionBond(
        state: activeCompanion,
        bondDelta: settlement.companionBondEarned,
        companion: activeCompDef,
        nowMs: nowMs,
      );
    }

    final prevProgress = current.dungeonProgressById[dungeon.dungeonId];
    final prevStars = prevProgress?.bestStars ?? 0;
    final updatedDungeonProgress = DungeonProgressRecord(
      profileId: profile.id,
      dungeonId: dungeon.dungeonId,
      bestStars: settlement.starsEarned > prevStars
          ? settlement.starsEarned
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
      if (candidate.dungeonId == dungeon.dungeonId) {
        continue;
      }
      final wasUnlocked = current.unlockStatusFor(candidate.dungeonId).isUnlocked;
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
      for (final rewId in settlement.itemDrops.keys)
        rewId: current.pack.rewardsById[rewId]?.category ?? 'craft_material',
    };

    final sessionLog = SessionLogRecord(
      profileId: profile.id,
      dungeonId: dungeon.dungeonId,
      scenarioType: _scenarioForDungeonType(dungeon.dungeonType),
      subject: dungeon.subject,
      durationSec: settlement.durationSec,
      correctCount: settlement.firstAttemptCorrectCount,
      totalCount: settlement.totalQuestions,
      correctRate: settlement.firstAttemptAccuracy,
      hintsUsed: settlement.hintsUsedTotal,
      starsEarned: settlement.starsEarned,
      xpEarned: settlement.xpEarned,
      stardustEarned: settlement.stardustEarned,
      createdAt: nowMs,
    );

    final fallbackMistakes = settlement.mistakeSrsUpdates.isNotEmpty
        ? const <MistakeRecord>[]
        : <MistakeRecord>[
            for (final draft in settlement.recordedMistakes)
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
        kpMasteryUpdates: settlement.updatedKpMastery.values.toList(),
        itemDrops: settlement.itemDrops,
        rewardCategoryById: rewardCategoryById,
        sessionLog: sessionLog,
        mistakes: fallbackMistakes,
        mistakeUpdates: settlement.mistakeSrsUpdates,
        nowMs: nowMs,
      ),
    );

    await reload();
    return DungeonSettlementPersistenceResult(
      settlement: settlement,
      xpUpdate: xpUpdate,
      bondUpdate: bondUpdate,
      newlyUnlockedDungeonIds: List<String>.unmodifiable(newlyUnlocked),
    );
  }

  /// Atomically persists completion of an offline preview guide material
  /// (`learning-material`), awarding light exploration XP/stardust/bond,
  /// nudging associated `kp_mastery`, recording a `preview` session log, and
  /// storing any wrong quick-check attempts in `mistake_records`.
  Future<PreviewCompletionPersistenceResult> completePreviewMaterial({
    required LearningMaterial material,
    int quickCheckCorrectCount = 0,
    int quickCheckTotalCount = 0,
    int durationSec = 60,
    List<MistakeDraft> quickCheckMistakes = const <MistakeDraft>[],
    int xpReward = 20,
    int stardustReward = 10,
    int companionBondReward = 5,
  }) async {
    final current = state.valueOrNull ?? await future;
    final profile = current.profile;
    if (profile == null) {
      throw StateError('Cannot complete preview before a child profile exists');
    }

    final storage = await ref.read(storageBundleProvider.future);
    final calculator = ref.read(avatarGrowthCalculatorProvider);
    final srs = ref.read(srsSchedulerProvider);
    final nowMs = ref.read(clockProvider)();

    final xpUpdate = calculator.applyXp(
      profile: profile,
      xpDelta: xpReward,
      growthStages: current.pack.growthStages,
      nowMs: nowMs,
    );
    final updatedProfile = calculator.applyStardust(
      profile: xpUpdate.profile,
      delta: stardustReward,
      nowMs: nowMs,
    );

    CompanionBondUpdate? bondUpdate;
    final activeCompanion = current.activeCompanionState;
    final activeCompDef = current.activeCompanionDef;
    if (activeCompanion != null &&
        activeCompDef != null &&
        companionBondReward > 0) {
      bondUpdate = calculator.applyCompanionBond(
        state: activeCompanion,
        bondDelta: companionBondReward,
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
      stardustEarned: stardustReward,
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

    await storage.completePreviewTransaction(
      PreviewCompletionWriteRequest(
        updatedProfile: updatedProfile,
        updatedCompanion: bondUpdate?.state,
        kpMasteryUpdates: kpUpdates,
        sessionLog: sessionLog,
        mistakeUpdates: mistakeUpdates,
        nowMs: nowMs,
      ),
    );

    await reload();
    return PreviewCompletionPersistenceResult(
      materialId: material.materialId,
      xpUpdate: xpUpdate,
      stardustEarned: stardustReward,
      bondUpdate: bondUpdate,
      quickCheckCorrectCount: safeCorrect,
      quickCheckTotalCount: safeTotal,
    );
  }

  /// Persists a single practice attempt from Homework Lab (`/homework`).
  /// Wrong answers are deduplicated into `mistake_records` at `srsStage = 0`
  /// (`+1` day) immediately so they appear in Mistake Station and Mist Valley.
  Future<MistakeRecord?> recordPracticeAttempt({
    required QuestionItem question,
    required AnswerEvaluation evaluation,
    int maxHintLevelUsed = 0,
    bool updateMastery = true,
  }) async {
    final current = state.valueOrNull ?? await future;
    final profile = current.profile;
    if (profile == null) {
      throw StateError(
        'Cannot record practice attempt before a child profile exists',
      );
    }

    final storage = await ref.read(storageBundleProvider.future);
    final srs = ref.read(srsSchedulerProvider);
    final nowMs = ref.read(clockProvider)();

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

    await reload();
    return persistedMistake;
  }

  String _scenarioForDungeonType(String dungeonType) {
    switch (dungeonType) {
      case 'mistake_dungeon_template':
        return 'mistake_review';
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
