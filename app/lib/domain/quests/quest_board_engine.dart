import '../avatar/avatar_growth_calculator.dart';
import '../models/domain_entities.dart';
import '../pack_models/common_models.dart';
import '../pack_models/gamification_models.dart';
import '../repositories/game_storage_bundle.dart';
import 'date_key_utils.dart';

/// Supported quest activity trigger scenarios aligned with
/// `content-spec/schemas/common.schema.json#LearningScenario`.
class QuestTriggerScenarios {
  const QuestTriggerScenarios._();

  static const String preview = 'preview';
  static const String consolidation = 'consolidation';
  static const String homeworkHint = 'homework_hint';
  static const String mistakeReview = 'mistake_review';
  static const String dailyHabit = 'daily_habit';
  static const String literacyExplore = 'literacy_explore';
}

/// Learning or camp-care activity event that advances matching daily/weekly quests.
class QuestActivityEvent {
  const QuestActivityEvent({
    required this.triggerScenario,
    this.count = 1,
    this.subject,
  });

  /// Scenario identifier (e.g. `preview`, `consolidation`, `mistake_review`,
  /// `literacy_explore`, `homework_hint`, or `daily_habit` for feeding/forging).
  final String triggerScenario;

  /// Progress units completed (e.g. 1 cleared stage, or 3 mistakes cleared).
  final int count;

  /// Optional subject context (`chinese`, `math`, `english`, `literacy`) used
  /// when a template declares `subjectFilter`.
  final String? subject;
}

/// Resolved daily & weekly quest board snapshot for a specific local date.
class QuestBoardSnapshot {
  const QuestBoardSnapshot({
    required this.dateKey,
    required this.weekKey,
    required this.dailyQuests,
    required this.weeklyQuests,
    required this.newlyCreatedQuests,
    required this.resolvedTemplatesById,
  });

  final String dateKey;
  final String weekKey;
  final List<DailyQuestRecord> dailyQuests;
  final List<DailyQuestRecord> weeklyQuests;

  /// Subset of quests generated on this call that should be persisted.
  final List<DailyQuestRecord> newlyCreatedQuests;

  /// Declarative metadata for every active quest (pack templates + content-agnostic fallbacks).
  final Map<String, QuestTemplate> resolvedTemplatesById;

  List<DailyQuestRecord> get allActiveQuests =>
      List<DailyQuestRecord>.unmodifiable(<DailyQuestRecord>[
        ...dailyQuests,
        ...weeklyQuests,
      ]);

  int get claimableCount =>
      allActiveQuests.where((q) => q.isCompleted && !q.claimed).length;

  int get completedDailyCount => dailyQuests.where((q) => q.isCompleted).length;

  int get completedWeeklyCount =>
      weeklyQuests.where((q) => q.isCompleted).length;
}

/// Result of advancing quests after a learning or camp activity.
class QuestProgressUpdateResult {
  const QuestProgressUpdateResult({
    required this.updatedQuests,
    required this.changedQuests,
    required this.newlyCompletedQuestIds,
  });

  final List<DailyQuestRecord> updatedQuests;
  final List<DailyQuestRecord> changedQuests;
  final List<String> newlyCompletedQuestIds;

  bool get hasChanges => changedQuests.isNotEmpty;
}

enum QuestClaimFailureReason {
  alreadyClaimed,
  notCompleted,
  templateNotFound,
}

/// Reward breakdown & atomic write payload produced when claiming a quest.
class QuestClaimResult {
  const QuestClaimResult._({
    required this.isSuccess,
    this.failureReason,
    required this.message,
    this.updatedQuest,
    this.updatedProfile,
    this.xpUpdate,
    this.xpEarned = 0,
    this.stardustEarned = 0,
    this.bonusRewardId,
    this.bonusRewardCategory,
    this.bonusRewardQuantity = 0,
    this.writeRequest,
  });

  factory QuestClaimResult.failure({
    required QuestClaimFailureReason reason,
    required String message,
  }) {
    return QuestClaimResult._(
      isSuccess: false,
      failureReason: reason,
      message: message,
    );
  }

  factory QuestClaimResult.success({
    required DailyQuestRecord updatedQuest,
    required ChildProfile updatedProfile,
    required AvatarXpUpdate xpUpdate,
    required int xpEarned,
    required int stardustEarned,
    String? bonusRewardId,
    String? bonusRewardCategory,
    int bonusRewardQuantity = 0,
    required QuestClaimWriteRequest writeRequest,
    required String message,
  }) {
    return QuestClaimResult._(
      isSuccess: true,
      message: message,
      updatedQuest: updatedQuest,
      updatedProfile: updatedProfile,
      xpUpdate: xpUpdate,
      xpEarned: xpEarned,
      stardustEarned: stardustEarned,
      bonusRewardId: bonusRewardId,
      bonusRewardCategory: bonusRewardCategory,
      bonusRewardQuantity: bonusRewardQuantity,
      writeRequest: writeRequest,
    );
  }

  final bool isSuccess;
  final QuestClaimFailureReason? failureReason;
  final String message;
  final DailyQuestRecord? updatedQuest;
  final ChildProfile? updatedProfile;
  final AvatarXpUpdate? xpUpdate;
  final int xpEarned;
  final int stardustEarned;
  final String? bonusRewardId;
  final String? bonusRewardCategory;
  final int bonusRewardQuantity;
  final QuestClaimWriteRequest? writeRequest;
}

/// Pure-Dart daily (3–5 items) & weekly (3 items) quest board engine.
///
/// Key guarantees:
/// - Idempotent generation per `(profileId, YYYY-MM-DD)` and `(profileId, YYYY-Www)`.
/// - Respects parent `dailyQuestTarget` (`3..5`) and `enabledSubjects`.
/// - Smoothly replaces `mistake_review` daily quests with a consolidation quest
///   when the child has no active unresolved mistakes (never blocks completion).
/// - Zero pack-specific or subject-unit hardcoding: generic fallback templates
///   only reference universal `LearningScenario` values.
/// - Duplicate-claim protection with immutable reward & XP calculation.
class QuestBoardEngine {
  const QuestBoardEngine({
    AvatarGrowthCalculator? growthCalculator,
  }) : _growthCalculator = growthCalculator ?? const AvatarGrowthCalculator();

  static const int kMinDailyQuests = 3;
  static const int kMaxDailyQuests = 5;
  static const int kWeeklyQuestCount = 3;

  final AvatarGrowthCalculator _growthCalculator;

  /// Content-agnostic fallback templates used ONLY when:
  /// 1) Zero active mistakes exist and a daily `mistake_review` quest is replaced, or
  /// 2) Parent's `dailyQuestTarget` / weekly 3-quest quota exceeds pack templates.
  static const List<QuestTemplate> builtinFallbackTemplates = <QuestTemplate>[
    QuestTemplate(
      templateId: 'qt.builtin.daily_consolidation_replace',
      cadence: 'daily',
      title: '星光巩固再出发',
      kidPrompt: VoiceScript(
        text: '今天没有待清雾的错题啦，再来通关 1 次学科巩固冒险吧！',
        locale: 'zh-CN',
        speed: 'slow',
      ),
      triggerScenario: QuestTriggerScenarios.consolidation,
      targetCount: 1,
      xpReward: 35,
      stardustReward: 15,
    ),
    QuestTemplate(
      templateId: 'qt.builtin.daily_two_adventures',
      cadence: 'daily',
      title: '今日双倍小探险',
      kidPrompt: VoiceScript(
        text: '今天一共完成 2 次任意学科副本闯关，收获满满星尘！',
        locale: 'zh-CN',
        speed: 'slow',
      ),
      triggerScenario: QuestTriggerScenarios.consolidation,
      targetCount: 2,
      xpReward: 45,
      stardustReward: 20,
    ),
    QuestTemplate(
      templateId: 'qt.builtin.daily_habit_care',
      cadence: 'daily',
      title: '树屋与工坊小互动',
      kidPrompt: VoiceScript(
        text: '去树屋喂一次伙伴零食，或在叮当熊铁匠铺敲一次装备吧！',
        locale: 'zh-CN',
        speed: 'slow',
      ),
      triggerScenario: QuestTriggerScenarios.dailyHabit,
      targetCount: 1,
      xpReward: 20,
      stardustReward: 10,
    ),
    QuestTemplate(
      templateId: 'qt.builtin.daily_homework_helper',
      cadence: 'daily',
      title: '学伴思考小能手',
      kidPrompt: VoiceScript(
        text: '在学伴实验室用提示梯独立完成 1 次思考小练习！',
        locale: 'zh-CN',
        speed: 'slow',
      ),
      triggerScenario: QuestTriggerScenarios.homeworkHint,
      targetCount: 1,
      xpReward: 30,
      stardustReward: 15,
    ),
    QuestTemplate(
      templateId: 'qt.builtin.daily_preview_extra',
      cadence: 'daily',
      title: '提前预习小侦察',
      kidPrompt: VoiceScript(
        text: '打开 1 张预习导学卡，提前认识新知识点！',
        locale: 'zh-CN',
        speed: 'slow',
      ),
      triggerScenario: QuestTriggerScenarios.preview,
      targetCount: 1,
      xpReward: 25,
      stardustReward: 10,
    ),
    QuestTemplate(
      templateId: 'qt.builtin.weekly_clear_mistakes',
      cadence: 'weekly',
      title: '本周清雾小英雄',
      kidPrompt: VoiceScript(
        text: '这一周在错题迷雾山谷攻克 6 道错题，让知识更牢固！',
        locale: 'zh-CN',
        speed: 'slow',
      ),
      triggerScenario: QuestTriggerScenarios.mistakeReview,
      targetCount: 6,
      xpReward: 100,
      stardustReward: 45,
    ),
    QuestTemplate(
      templateId: 'qt.builtin.weekly_literacy_explore',
      cadence: 'weekly',
      title: '本周探索岛发现家',
      kidPrompt: VoiceScript(
        text: '这一周去探索岛完成 2 次综合素养小冒险！',
        locale: 'zh-CN',
        speed: 'slow',
      ),
      triggerScenario: QuestTriggerScenarios.literacyExplore,
      targetCount: 2,
      xpReward: 90,
      stardustReward: 40,
    ),
    QuestTemplate(
      templateId: 'qt.builtin.weekly_habit_care',
      cadence: 'weekly',
      title: '本周伙伴暖心陪伴',
      kidPrompt: VoiceScript(
        text: '这一周累计完成 3 次喂宠互动或铁匠铺锻造吧！',
        locale: 'zh-CN',
        speed: 'slow',
      ),
      triggerScenario: QuestTriggerScenarios.dailyHabit,
      targetCount: 3,
      xpReward: 85,
      stardustReward: 35,
    ),
    QuestTemplate(
      templateId: 'qt.builtin.weekly_preview_three',
      cadence: 'weekly',
      title: '本周预习小先锋',
      kidPrompt: VoiceScript(
        text: '这一周累计完成 3 次新知识预习导学！',
        locale: 'zh-CN',
        speed: 'slow',
      ),
      triggerScenario: QuestTriggerScenarios.preview,
      targetCount: 3,
      xpReward: 90,
      stardustReward: 40,
    ),
    QuestTemplate(
      templateId: 'qt.builtin.weekly_five_adventures',
      cadence: 'weekly',
      title: '本周学科小达人',
      kidPrompt: VoiceScript(
        text: '这一周累计完成 5 次学科副本冒险！',
        locale: 'zh-CN',
        speed: 'slow',
      ),
      triggerScenario: QuestTriggerScenarios.consolidation,
      targetCount: 5,
      xpReward: 120,
      stardustReward: 50,
    ),
  ];

  static final Map<String, QuestTemplate> _builtinById =
      Map<String, QuestTemplate>.unmodifiable(<String, QuestTemplate>{
    for (final t in builtinFallbackTemplates) t.templateId: t,
  });

  /// Resolves a [QuestTemplate] by [templateId], checking pack templates first
  /// and then built-in content-agnostic fallback templates.
  QuestTemplate? resolveTemplate(
    String templateId,
    List<QuestTemplate> packTemplates,
  ) {
    for (final t in packTemplates) {
      if (t.templateId == templateId) {
        return t;
      }
    }
    return _builtinById[templateId];
  }

  /// Idempotently builds the active daily (`3..5`) and weekly (`3`) quests for
  /// [localDate]. Existing rows for the same `dateKey` / `weekKey` are preserved
  /// verbatim with zero duplication or progress loss.
  QuestBoardSnapshot ensureQuestsForDate({
    required String profileId,
    required List<QuestTemplate> packTemplates,
    required List<DailyQuestRecord> existingQuests,
    required DateTime localDate,
    required int dailyQuestTarget,
    List<String> enabledSubjects = const <String>[
      'chinese',
      'math',
      'english',
      'literacy',
    ],
    required bool hasActiveMistakes,
    required int nowMs,
  }) {
    final dateKey = LocalDateKeys.formatDateKey(localDate);
    final weekKey = LocalDateKeys.formatIsoWeekKey(localDate);
    final clampedDailyTarget =
        dailyQuestTarget.clamp(kMinDailyQuests, kMaxDailyQuests);

    final existingDaily = existingQuests
        .where(
          (q) =>
              q.profileId == profileId &&
              q.cadence == 'daily' &&
              q.dateKey == dateKey,
        )
        .toList();
    final existingWeekly = existingQuests
        .where(
          (q) =>
              q.profileId == profileId &&
              q.cadence == 'weekly' &&
              q.dateKey == weekKey,
        )
        .toList();

    final newlyCreated = <DailyQuestRecord>[];
    final dailyResult = List<DailyQuestRecord>.from(existingDaily);
    final weeklyResult = List<DailyQuestRecord>.from(existingWeekly);

    // 1. Daily quests (idempotent preserve + top-up up to clampedDailyTarget).
    if (dailyResult.length < clampedDailyTarget) {
      final usedTemplateIds = dailyResult.map((q) => q.templateId).toSet();
      final candidates = _buildDailyCandidates(
        packTemplates: packTemplates,
        enabledSubjects: enabledSubjects,
        hasActiveMistakes: hasActiveMistakes,
      );
      for (final template in candidates) {
        if (dailyResult.length >= clampedDailyTarget) {
          break;
        }
        if (!usedTemplateIds.add(template.templateId)) {
          continue;
        }
        final created = DailyQuestRecord(
          id: buildQuestRecordId(
            profileId: profileId,
            periodKey: dateKey,
            templateId: template.templateId,
          ),
          profileId: profileId,
          dateKey: dateKey,
          templateId: template.templateId,
          cadence: 'daily',
          targetCount: template.targetCount,
          progressCount: 0,
          claimed: false,
          updatedAt: nowMs,
        );
        dailyResult.add(created);
        newlyCreated.add(created);
      }
    }

    // 2. Weekly quests (idempotent preserve + top-up to 3).
    if (weeklyResult.length < kWeeklyQuestCount) {
      final usedTemplateIds = weeklyResult.map((q) => q.templateId).toSet();
      final candidates = _buildWeeklyCandidates(
        packTemplates: packTemplates,
        enabledSubjects: enabledSubjects,
        hasActiveMistakes: hasActiveMistakes,
      );
      for (final template in candidates) {
        if (weeklyResult.length >= kWeeklyQuestCount) {
          break;
        }
        if (!usedTemplateIds.add(template.templateId)) {
          continue;
        }
        final created = DailyQuestRecord(
          id: buildQuestRecordId(
            profileId: profileId,
            periodKey: weekKey,
            templateId: template.templateId,
          ),
          profileId: profileId,
          dateKey: weekKey,
          templateId: template.templateId,
          cadence: 'weekly',
          targetCount: template.targetCount,
          progressCount: 0,
          claimed: false,
          updatedAt: nowMs,
        );
        weeklyResult.add(created);
        newlyCreated.add(created);
      }
    }

    final resolved = <String, QuestTemplate>{};
    for (final q in <DailyQuestRecord>[...dailyResult, ...weeklyResult]) {
      final tpl = resolveTemplate(q.templateId, packTemplates);
      if (tpl != null) {
        resolved[q.templateId] = tpl;
      }
    }

    return QuestBoardSnapshot(
      dateKey: dateKey,
      weekKey: weekKey,
      dailyQuests: List<DailyQuestRecord>.unmodifiable(dailyResult),
      weeklyQuests: List<DailyQuestRecord>.unmodifiable(weeklyResult),
      newlyCreatedQuests: List<DailyQuestRecord>.unmodifiable(newlyCreated),
      resolvedTemplatesById: Map<String, QuestTemplate>.unmodifiable(resolved),
    );
  }

  /// Deterministic quest row primary key for a profile, date/week key, and template.
  static String buildQuestRecordId({
    required String profileId,
    required String periodKey,
    required String templateId,
  }) =>
      'q_${profileId}_${periodKey}_$templateId';

  /// Advances all matching active quests immutably when a learning or camp
  /// activity occurs. Already-claimed or already-completed quests stay unchanged.
  QuestProgressUpdateResult applyActivity({
    required List<DailyQuestRecord> activeQuests,
    required List<QuestTemplate> packTemplates,
    required QuestActivityEvent event,
    required int nowMs,
  }) {
    final delta = event.count <= 0 ? 0 : event.count;
    if (delta == 0 || activeQuests.isEmpty) {
      return QuestProgressUpdateResult(
        updatedQuests: List<DailyQuestRecord>.unmodifiable(activeQuests),
        changedQuests: const <DailyQuestRecord>[],
        newlyCompletedQuestIds: const <String>[],
      );
    }

    final updatedAll = <DailyQuestRecord>[];
    final changed = <DailyQuestRecord>[];
    final newlyCompleted = <String>[];

    for (final quest in activeQuests) {
      if (quest.claimed || quest.progressCount >= quest.targetCount) {
        updatedAll.add(quest);
        continue;
      }

      final template = resolveTemplate(quest.templateId, packTemplates);
      if (template == null || !_matchesEvent(template, event)) {
        updatedAll.add(quest);
        continue;
      }

      final nextProgress = (quest.progressCount + delta) > quest.targetCount
          ? quest.targetCount
          : quest.progressCount + delta;
      if (nextProgress == quest.progressCount) {
        updatedAll.add(quest);
        continue;
      }

      final nextQuest = quest.copyWith(
        progressCount: nextProgress,
        updatedAt: nowMs,
      );
      updatedAll.add(nextQuest);
      changed.add(nextQuest);
      if (!quest.isCompleted && nextQuest.isCompleted) {
        newlyCompleted.add(nextQuest.id);
      }
    }

    return QuestProgressUpdateResult(
      updatedQuests: List<DailyQuestRecord>.unmodifiable(updatedAll),
      changedQuests: List<DailyQuestRecord>.unmodifiable(changed),
      newlyCompletedQuestIds: List<String>.unmodifiable(newlyCompleted),
    );
  }

  /// Validates and prepares an atomic quest reward claim (including XP level-up,
  /// stardust balance update, and optional bonus badge/pet_snack reward).
  ///
  /// Strictly rejects already-claimed or incomplete quests to prevent duplicate payouts.
  QuestClaimResult prepareClaim({
    required DailyQuestRecord quest,
    required ChildProfile profile,
    required List<QuestTemplate> packTemplates,
    required List<GrowthStage> growthStages,
    required Map<String, RewardItem> rewardsById,
    required int nowMs,
  }) {
    if (quest.claimed) {
      return QuestClaimResult.failure(
        reason: QuestClaimFailureReason.alreadyClaimed,
        message: '这项任务的奖励已经领过啦！',
      );
    }
    if (!quest.isCompleted) {
      return QuestClaimResult.failure(
        reason: QuestClaimFailureReason.notCompleted,
        message: '任务进度还差一点点，完成后就能领取奖励啦！',
      );
    }

    final template = resolveTemplate(quest.templateId, packTemplates);
    if (template == null) {
      return QuestClaimResult.failure(
        reason: QuestClaimFailureReason.templateNotFound,
        message: '未找到该任务的奖励配置，请稍后再试。',
      );
    }

    final xpEarned = template.xpReward < 0 ? 0 : template.xpReward;
    final stardustEarned =
        template.stardustReward < 0 ? 0 : template.stardustReward;

    final xpUpdate = _growthCalculator.applyXp(
      profile: profile,
      xpDelta: xpEarned,
      growthStages: growthStages,
      nowMs: nowMs,
    );
    final updatedProfile = _growthCalculator.applyStardust(
      profile: xpUpdate.profile,
      delta: stardustEarned,
      nowMs: nowMs,
    );

    final rawBonusId = template.bonusRewardId;
    final bonusReward = rawBonusId == null ? null : rewardsById[rawBonusId];
    final effectiveBonusId = bonusReward?.rewardId;
    final effectiveBonusCategory = bonusReward?.category;
    final effectiveBonusQty = effectiveBonusId != null ? 1 : 0;

    final updatedQuest = quest.copyWith(
      claimed: true,
      updatedAt: nowMs,
    );

    final writeRequest = QuestClaimWriteRequest(
      profileId: profile.id,
      questId: quest.id,
      updatedProfile: updatedProfile,
      bonusRewardId: effectiveBonusId,
      bonusRewardCategory: effectiveBonusCategory,
      bonusRewardQuantity: effectiveBonusQty,
      nowMs: nowMs,
    );

    return QuestClaimResult.success(
      updatedQuest: updatedQuest,
      updatedProfile: updatedProfile,
      xpUpdate: xpUpdate,
      xpEarned: xpEarned,
      stardustEarned: stardustEarned,
      bonusRewardId: effectiveBonusId,
      bonusRewardCategory: effectiveBonusCategory,
      bonusRewardQuantity: effectiveBonusQty,
      writeRequest: writeRequest,
      message: '太棒啦！领取了 +$xpEarned 经验与 +$stardustEarned 星尘！',
    );
  }

  List<QuestTemplate> _buildDailyCandidates({
    required List<QuestTemplate> packTemplates,
    required List<String> enabledSubjects,
    required bool hasActiveMistakes,
  }) {
    final subjectSet = enabledSubjects.toSet();
    final ordered = <QuestTemplate>[];
    var replacedMistake = false;

    for (final template in packTemplates) {
      if (template.cadence != 'daily') {
        continue;
      }
      if (!_isSubjectAllowed(template, subjectSet)) {
        continue;
      }
      if (template.triggerScenario == QuestTriggerScenarios.mistakeReview &&
          !hasActiveMistakes) {
        // Smoothly replace mistake quest with a consolidation quest so zero
        // active mistakes never leaves an uncompletable quest on the board.
        if (!replacedMistake) {
          replacedMistake = true;
          ordered.add(_builtinById['qt.builtin.daily_consolidation_replace']!);
        }
        continue;
      }
      ordered.add(template);
    }

    // Append content-agnostic daily fallbacks (respecting enabledSubjects &
    // zero-mistake rule) for targets up to 5 or minimal packs.
    for (final fallback in builtinFallbackTemplates) {
      if (fallback.cadence != 'daily') {
        continue;
      }
      if (!_isSubjectAllowed(fallback, subjectSet)) {
        continue;
      }
      if (fallback.triggerScenario == QuestTriggerScenarios.mistakeReview &&
          !hasActiveMistakes) {
        continue;
      }
      ordered.add(fallback);
    }

    return ordered;
  }

  List<QuestTemplate> _buildWeeklyCandidates({
    required List<QuestTemplate> packTemplates,
    required List<String> enabledSubjects,
    required bool hasActiveMistakes,
  }) {
    final subjectSet = enabledSubjects.toSet();
    final ordered = <QuestTemplate>[];

    for (final template in packTemplates) {
      if (template.cadence != 'weekly') {
        continue;
      }
      if (!_isSubjectAllowed(template, subjectSet)) {
        continue;
      }
      ordered.add(template);
    }

    // Prefer non-mistake weekly goals first if child currently has no mistakes,
    // while still keeping weekly mistake clearing available when mistakes exist.
    final weeklyFallbacks = builtinFallbackTemplates
        .where((t) => t.cadence == 'weekly' && _isSubjectAllowed(t, subjectSet))
        .toList();

    if (hasActiveMistakes) {
      ordered.addAll(weeklyFallbacks);
    } else {
      ordered.addAll(
        weeklyFallbacks.where(
          (t) => t.triggerScenario != QuestTriggerScenarios.mistakeReview,
        ),
      );
      ordered.addAll(
        weeklyFallbacks.where(
          (t) => t.triggerScenario == QuestTriggerScenarios.mistakeReview,
        ),
      );
    }

    return ordered;
  }

  bool _isSubjectAllowed(QuestTemplate template, Set<String> enabledSubjects) {
    if (enabledSubjects.isEmpty) {
      return true;
    }
    if (template.subjectFilter != null &&
        !enabledSubjects.contains(template.subjectFilter)) {
      return false;
    }
    if (template.triggerScenario == QuestTriggerScenarios.literacyExplore &&
        !enabledSubjects.contains('literacy')) {
      return false;
    }
    return true;
  }

  bool _matchesEvent(QuestTemplate template, QuestActivityEvent event) {
    if (template.triggerScenario != event.triggerScenario) {
      return false;
    }
    if (template.subjectFilter != null &&
        event.subject != null &&
        template.subjectFilter != event.subject) {
      return false;
    }
    return true;
  }
}
