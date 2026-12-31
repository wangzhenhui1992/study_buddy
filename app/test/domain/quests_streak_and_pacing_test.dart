import 'package:flutter_test/flutter_test.dart';
import 'package:study_buddy/data/storage/web_local_game_store.dart';
import 'package:study_buddy/domain/models/models.dart';
import 'package:study_buddy/domain/pacing/pacing.dart';
import 'package:study_buddy/domain/pack_models/pack_models.dart';
import 'package:study_buddy/domain/quests/quests.dart';
import 'package:study_buddy/domain/repositories/repositories.dart';

List<QuestTemplate> _sampleStarterTemplates() {
  const voice = VoiceScript(text: '加油！', locale: 'zh-CN', speed: 'slow');
  return const <QuestTemplate>[
    QuestTemplate(
      templateId: 'qt.daily.preview_one',
      cadence: 'daily',
      title: '新地图小侦察',
      kidPrompt: voice,
      triggerScenario: QuestTriggerScenarios.preview,
      targetCount: 1,
      xpReward: 25,
      stardustReward: 10,
    ),
    QuestTemplate(
      templateId: 'qt.daily.clear_one_stage',
      cadence: 'daily',
      title: '完成 1 次学科副本',
      kidPrompt: voice,
      triggerScenario: QuestTriggerScenarios.consolidation,
      targetCount: 1,
      xpReward: 35,
      stardustReward: 15,
    ),
    QuestTemplate(
      templateId: 'qt.daily.clear_mistakes',
      cadence: 'daily',
      title: '吹散 3 道错题迷雾',
      kidPrompt: voice,
      triggerScenario: QuestTriggerScenarios.mistakeReview,
      targetCount: 3,
      xpReward: 40,
      stardustReward: 15,
    ),
    QuestTemplate(
      templateId: 'qt.daily.literacy_explore',
      cadence: 'daily',
      title: '探索岛小发现',
      kidPrompt: voice,
      triggerScenario: QuestTriggerScenarios.literacyExplore,
      targetCount: 1,
      xpReward: 25,
      stardustReward: 10,
    ),
    QuestTemplate(
      templateId: 'qt.weekly.five_adventures',
      cadence: 'weekly',
      title: '本周冒险小达人',
      kidPrompt: voice,
      triggerScenario: QuestTriggerScenarios.consolidation,
      targetCount: 5,
      xpReward: 120,
      stardustReward: 50,
      bonusRewardId: 'rew.pet_snack.honey_pinecone',
    ),
  ];
}

Map<String, RewardItem> _sampleRewardsById() {
  const visual = MediaRef(
    path: 'assets/images/placeholder.webp',
    altText: '奖励图标',
    status: 'planned',
  );
  return const <String, RewardItem>{
    'rew.pet_snack.honey_pinecone': RewardItem(
      rewardId: 'rew.pet_snack.honey_pinecone',
      category: 'pet_snack',
      name: '蜂蜜松果',
      description: '香甜零食',
      unlockSource: 'dungeon_drop',
      visual: visual,
    ),
    'rew.badge.streak_7days': RewardItem(
      rewardId: 'rew.badge.streak_7days',
      category: 'badge',
      name: '七天小坚持徽章',
      description: '连续 7 天学习打卡',
      unlockSource: 'streak_badge',
      visual: visual,
    ),
  };
}

List<GrowthStage> _sampleGrowthStages() {
  const visual = MediaRef(
    path: 'assets/images/stage.webp',
    altText: '阶段徽章',
    status: 'planned',
  );
  return const <GrowthStage>[
    GrowthStage(
      stageId: 'stg.sprout',
      title: '见习小芽',
      minLevel: 1,
      maxLevel: 5,
      description: '初级阶段',
      visual: visual,
    ),
    GrowthStage(
      stageId: 'stg.forest_explorer',
      title: '森林探索家',
      minLevel: 6,
      maxLevel: 15,
      description: '进阶阶段',
      visual: visual,
    ),
  ];
}

ChildProfile _sampleProfile({
  String id = 'p_kid',
  int level = 1,
  int xp = 0,
  int stardust = 50,
}) {
  return ChildProfile(
    id: id,
    nickname: '小果',
    avatarId: 'av_sprout',
    grade: 1,
    semester: 's1',
    level: level,
    xp: xp,
    stardust: stardust,
    activeCompanionId: 'cmp.mili_fox',
    onboardingCompleted: true,
    createdAt: 1000,
    updatedAt: 1000,
  );
}

void main() {
  group('LocalDateKeys', () {
    test('formats local date, month, and ISO-8601 week keys across year boundaries',
        () {
      expect(LocalDateKeys.formatDateKey(DateTime(2026, 12, 30)), '2026-12-30');
      expect(LocalDateKeys.formatMonthKey(DateTime(2026, 12, 30)), '2026-12');
      expect(
        LocalDateKeys.formatIsoWeekKey(DateTime(2026, 12, 30)),
        '2026-W53',
      );
      expect(
        LocalDateKeys.formatIsoWeekKey(DateTime(2027, 1, 1)),
        '2026-W53',
      );
      expect(
        LocalDateKeys.formatIsoWeekKey(DateTime(2025, 12, 29)),
        '2026-W01',
      );
      expect(
        LocalDateKeys.formatIsoWeekKey(DateTime(2026, 1, 1)),
        '2026-W01',
      );
    });

    test('rejects invalid dates and computes exact calendar day diffs', () {
      expect(LocalDateKeys.parseDateKeyUtc('2026-02-30'), isNull);
      expect(LocalDateKeys.parseDateKeyUtc('not-a-date'), isNull);
      expect(
        LocalDateKeys.calendarDaysBetween('2026-12-10', '2026-12-13'),
        3,
      );
      expect(
        LocalDateKeys.calendarDaysBetween('2026-02-28', '2026-03-01'),
        1,
      );
      expect(
        LocalDateKeys.addCalendarDays('2026-12-30', 2),
        '2027-01-01',
      );
    });
  });

  group('QuestBoardEngine', () {
    const engine = QuestBoardEngine();
    final templates = _sampleStarterTemplates();
    final rewardsById = _sampleRewardsById();
    final stages = _sampleGrowthStages();
    final dec30 = DateTime(2026, 12, 30, 10, 0);

    test(
        'generates 3–5 daily quests and 3 weekly quests idempotently without losing progress',
        () {
      for (final target in <int>[3, 4, 5]) {
        final first = engine.ensureQuestsForDate(
          profileId: 'p_kid',
          packTemplates: templates,
          existingQuests: const <DailyQuestRecord>[],
          localDate: dec30,
          dailyQuestTarget: target,
          hasActiveMistakes: true,
          nowMs: 1000,
        );

        expect(first.dateKey, '2026-12-30');
        expect(first.weekKey, '2026-W53');
        expect(first.dailyQuests, hasLength(target));
        expect(first.weeklyQuests, hasLength(3));
        expect(first.newlyCreatedQuests, hasLength(target + 3));

        // Simulate partial progress on one daily quest, then reload repeatedly.
        final persisted = first.allActiveQuests.map((q) {
          if (q.templateId == 'qt.daily.clear_mistakes') {
            return q.copyWith(progressCount: 2, updatedAt: 2000);
          }
          return q;
        }).toList();

        final reload = engine.ensureQuestsForDate(
          profileId: 'p_kid',
          packTemplates: templates,
          existingQuests: persisted,
          localDate: dec30,
          dailyQuestTarget: target,
          hasActiveMistakes: true,
          nowMs: 3000,
        );

        expect(reload.newlyCreatedQuests, isEmpty);
        expect(reload.dailyQuests, hasLength(target));
        expect(reload.weeklyQuests, hasLength(3));
        final reloadedMistakeQuest = reload.dailyQuests
            .where((q) => q.templateId == 'qt.daily.clear_mistakes')
            .firstOrNull;
        if (reloadedMistakeQuest != null) {
          expect(reloadedMistakeQuest.progressCount, 2);
        }
      }
    });

    test(
        'smoothly replaces daily mistake_review quest with consolidation when child has zero active mistakes',
        () {
      final board = engine.ensureQuestsForDate(
        profileId: 'p_kid',
        packTemplates: templates,
        existingQuests: const <DailyQuestRecord>[],
        localDate: dec30,
        dailyQuestTarget: 4,
        hasActiveMistakes: false,
        nowMs: 1000,
      );

      expect(board.dailyQuests, hasLength(4));
      final dailyScenarios = board.dailyQuests
          .map((q) => board.resolvedTemplatesById[q.templateId]!.triggerScenario)
          .toList();
      expect(dailyScenarios, isNot(contains(QuestTriggerScenarios.mistakeReview)));
      expect(
        dailyScenarios.where((s) => s == QuestTriggerScenarios.consolidation).length,
        greaterThanOrEqualTo(2),
      );
    });

    test('respects enabledSubjects by omitting disabled literacy quests', () {
      final board = engine.ensureQuestsForDate(
        profileId: 'p_kid',
        packTemplates: templates,
        existingQuests: const <DailyQuestRecord>[],
        localDate: dec30,
        dailyQuestTarget: 4,
        enabledSubjects: const <String>['math', 'chinese'],
        hasActiveMistakes: true,
        nowMs: 1000,
      );

      final allScenarios = board.allActiveQuests
          .map((q) => board.resolvedTemplatesById[q.templateId]!.triggerScenario)
          .toList();
      expect(allScenarios, isNot(contains(QuestTriggerScenarios.literacyExplore)));
      expect(board.dailyQuests, hasLength(4));
      expect(board.weeklyQuests, hasLength(3));
    });

    test(
        'advances progress on preview, consolidation, mistake clearing, literacy, and care/forge activities',
        () {
      final board = engine.ensureQuestsForDate(
        profileId: 'p_kid',
        packTemplates: templates,
        existingQuests: const <DailyQuestRecord>[],
        localDate: dec30,
        dailyQuestTarget: 5,
        hasActiveMistakes: true,
        nowMs: 1000,
      );

      var quests = board.allActiveQuests;

      // 1) Preview completion advances qt.daily.preview_one (1/1).
      final afterPreview = engine.applyActivity(
        activeQuests: quests,
        packTemplates: templates,
        event: const QuestActivityEvent(
          triggerScenario: QuestTriggerScenarios.preview,
        ),
        nowMs: 2000,
      );
      quests = afterPreview.updatedQuests;
      expect(
        quests.firstWhere((q) => q.templateId == 'qt.daily.preview_one').isCompleted,
        isTrue,
      );

      // 2) Mainline consolidation advances both daily (1/1) & weekly (1/5).
      final afterStage = engine.applyActivity(
        activeQuests: quests,
        packTemplates: templates,
        event: const QuestActivityEvent(
          triggerScenario: QuestTriggerScenarios.consolidation,
          subject: 'math',
        ),
        nowMs: 3000,
      );
      quests = afterStage.updatedQuests;
      expect(
        quests
            .firstWhere((q) => q.templateId == 'qt.daily.clear_one_stage')
            .progressCount,
        1,
      );
      expect(
        quests
            .firstWhere((q) => q.templateId == 'qt.weekly.five_adventures')
            .progressCount,
        1,
      );

      // 3) Mistake clearing with count=3 completes qt.daily.clear_mistakes (3/3) and advances weekly (3/6).
      final afterMistakes = engine.applyActivity(
        activeQuests: quests,
        packTemplates: templates,
        event: const QuestActivityEvent(
          triggerScenario: QuestTriggerScenarios.mistakeReview,
          count: 3,
        ),
        nowMs: 4000,
      );
      quests = afterMistakes.updatedQuests;
      expect(
        quests
            .firstWhere((q) => q.templateId == 'qt.daily.clear_mistakes')
            .progressCount,
        3,
      );
      expect(
        quests
            .firstWhere((q) => q.templateId == 'qt.builtin.weekly_clear_mistakes')
            .progressCount,
        3,
      );

      // 4) Pet feeding / forging emits daily_habit -> advances daily/weekly care quest if present.
      final afterCare = engine.applyActivity(
        activeQuests: quests,
        packTemplates: templates,
        event: const QuestActivityEvent(
          triggerScenario: QuestTriggerScenarios.dailyHabit,
        ),
        nowMs: 5000,
      );
      final careQuests = afterCare.updatedQuests.where(
        (q) =>
            engine.resolveTemplate(q.templateId, templates)?.triggerScenario ==
            QuestTriggerScenarios.dailyHabit,
      );
      for (final cq in careQuests) {
        expect(cq.progressCount, 1);
      }
    });

    test(
        'claims completed quest atomically with XP/stardust/pet_snack and blocks duplicate or incomplete claims',
        () async {
      final store = WebLocalGameStore();
      final profile = _sampleProfile(xp: 80, stardust: 40);
      await store.createProfileTransaction(
        CreateProfileRequest(
          profile: profile,
          starterCompanion: const CompanionStateRecord(
            profileId: 'p_kid',
            companionId: 'cmp.mili_fox',
            unlockedAt: 1000,
            updatedAt: 1000,
          ),
          initialSettings: const ParentSettingsRecord(
            profileId: 'p_kid',
            updatedAt: 1000,
          ),
        ),
      );

      final board = engine.ensureQuestsForDate(
        profileId: 'p_kid',
        packTemplates: templates,
        existingQuests: const <DailyQuestRecord>[],
        localDate: dec30,
        dailyQuestTarget: 3,
        hasActiveMistakes: true,
        nowMs: 1000,
      );
      await store.sessions.upsertDailyQuests(board.newlyCreatedQuests);

      final weeklyQuest = board.weeklyQuests
          .firstWhere((q) => q.templateId == 'qt.weekly.five_adventures');

      // Incomplete claim MUST fail cleanly.
      final incomplete = engine.prepareClaim(
        quest: weeklyQuest,
        profile: profile,
        packTemplates: templates,
        growthStages: stages,
        rewardsById: rewardsById,
        nowMs: 2000,
      );
      expect(incomplete.isSuccess, isFalse);
      expect(incomplete.failureReason, QuestClaimFailureReason.notCompleted);

      // Complete 5 adventures, persist progress, then claim.
      final completedWeekly = weeklyQuest.copyWith(
        progressCount: 5,
        updatedAt: 2500,
      );
      await store.sessions.upsertDailyQuest(completedWeekly);

      final claim = engine.prepareClaim(
        quest: completedWeekly,
        profile: profile,
        packTemplates: templates,
        growthStages: stages,
        rewardsById: rewardsById,
        nowMs: 3000,
      );
      expect(claim.isSuccess, isTrue);
      expect(claim.xpEarned, 120);
      expect(claim.stardustEarned, 50);
      expect(claim.bonusRewardId, 'rew.pet_snack.honey_pinecone');
      expect(claim.bonusRewardCategory, 'pet_snack');
      // 80 + 120 = 200 XP -> Lv.1->2 costs 100 XP -> Lv.2 with 100 XP remaining.
      expect(claim.updatedProfile!.level, 2);
      expect(claim.updatedProfile!.xp, 100);
      expect(claim.updatedProfile!.stardust, 90);

      await store.claimQuestRewardTransaction(claim.writeRequest!);

      // Verify persisted reward & snack drop.
      final savedProfile = await store.profiles.getProfileById('p_kid');
      expect(savedProfile!.level, 2);
      expect(savedProfile.stardust, 90);
      final snack = await store.companionInventory
          .getInventoryItem('p_kid', 'rew.pet_snack.honey_pinecone');
      expect(snack!.quantity, 1);

      // Duplicate claim MUST be blocked by both domain engine and storage layer!
      final duplicate = engine.prepareClaim(
        quest: claim.updatedQuest!,
        profile: savedProfile,
        packTemplates: templates,
        growthStages: stages,
        rewardsById: rewardsById,
        nowMs: 4000,
      );
      expect(duplicate.isSuccess, isFalse);
      expect(duplicate.failureReason, QuestClaimFailureReason.alreadyClaimed);
      await expectLater(
        store.claimQuestRewardTransaction(claim.writeRequest!),
        throwsStateError,
      );
    });
  });

  group('StreakEngine', () {
    const streakEngine = StreakEngine();
    final rewardsById = _sampleRewardsById();
    final stages = _sampleGrowthStages();

    test('opening app refreshes monthly rest cards to 2 WITHOUT checking in', () {
      final fresh = streakEngine.ensureMonthlyRestCards(
        profileId: 'p_kid',
        existing: null,
        localDate: DateTime(2026, 12, 1),
        nowMs: 1000,
      );
      expect(fresh.currentStreak, 0);
      expect(fresh.lastCheckinDateKey, isNull);
      expect(fresh.restCardsRemaining, 2);
      expect(fresh.restCardMonthKey, '2026-12');

      // Exhaust cards in Dec -> crossing into Jan refreshes cleanly to cap 2 (never 3).
      final exhaustedDec = fresh.copyWith(restCardsRemaining: 0);
      final refreshedJan = streakEngine.ensureMonthlyRestCards(
        profileId: 'p_kid',
        existing: exhaustedDec,
        localDate: DateTime(2027, 1, 1),
        nowMs: 2000,
      );
      expect(refreshedJan.restCardMonthKey, '2027-01');
      expect(refreshedJan.restCardsRemaining, 2);
      expect(refreshedJan.lastCheckinDateKey, isNull);
    });

    test(
        'automatically spends 2 monthly rest cards to bridge a 2-day illness gap without breaking streak',
        () {
      const existing = StreakStateRecord(
        profileId: 'p_kid',
        currentStreak: 5,
        longestStreak: 5,
        lastCheckinDateKey: '2026-12-10',
        restCardMonthKey: '2026-12',
        restCardsRemaining: 2,
        checkedInDates: <String>[
          '2026-12-06',
          '2026-12-07',
          '2026-12-08',
          '2026-12-09',
          '2026-12-10',
        ],
        updatedAt: 1000,
      );

      final result = streakEngine.recordLearningCheckin(
        profileId: 'p_kid',
        existing: existing,
        localDate: DateTime(2026, 12, 13),
        nowMs: 5000,
        profile: _sampleProfile(),
        growthStages: stages,
        rewardsById: rewardsById,
      );

      expect(result.didCheckIn, isTrue);
      expect(result.outcome, StreakCheckinOutcome.protectedByRestCard);
      expect(result.restCardsConsumed, 2);
      expect(result.bridgedDates, <String>['2026-12-11', '2026-12-12']);
      expect(result.updatedState.currentStreak, 6);
      expect(result.updatedState.longestStreak, 6);
      expect(result.updatedState.restCardsRemaining, 0);
      expect(
        result.updatedState.restCardUsedDates,
        containsAll(<String>['2026-12-11', '2026-12-12']),
      );
    });

    test(
        'awards 3/7/14/30-day milestones once, grants rew.badge.streak_7days at day 7, and is same-day idempotent',
        () {
      var profile = _sampleProfile(xp: 0, stardust: 0);
      StreakStateRecord? state;
      final unlockedDays = <int>[];
      final badges = <String>[];

      for (var day = 1; day <= 30; day++) {
        final date = DateTime(2026, 12, 1).add(Duration(days: day - 1));
        final res = streakEngine.recordLearningCheckin(
          profileId: 'p_kid',
          existing: state,
          localDate: date,
          nowMs: day * 10000,
          profile: profile,
          growthStages: stages,
          rewardsById: rewardsById,
        );
        expect(res.didCheckIn, isTrue);
        state = res.updatedState;
        profile = res.updatedProfile ?? profile;
        for (final award in res.unlockedMilestones) {
          unlockedDays.add(award.days);
        }
        badges.addAll(res.unlockedBadgeIds);

        // Second learning activity on the exact same calendar day -> idempotent.
        final sameDayRes = streakEngine.recordLearningCheckin(
          profileId: 'p_kid',
          existing: state,
          localDate: date,
          nowMs: day * 10000 + 500,
          profile: profile,
          growthStages: stages,
          rewardsById: rewardsById,
        );
        expect(sameDayRes.didCheckIn, isFalse);
        expect(sameDayRes.outcome, StreakCheckinOutcome.alreadyCheckedInToday);
        expect(sameDayRes.unlockedMilestones, isEmpty);
        expect(sameDayRes.totalXpEarned, 0);
      }

      expect(state!.currentStreak, 30);
      expect(state.longestStreak, 30);
      expect(unlockedDays, <int>[3, 7, 14, 30]);
      expect(state.claimedMilestones, <int>[3, 7, 14, 30]);
      expect(badges, <String>['rew.badge.streak_7days']);
      expect(profile.stardust, 20 + 40 + 70 + 120);
    });

    test(
        'gently restarts streak at 1 after rest cards run out while preserving longestStreak and zero penalties',
        () {
      final profile = _sampleProfile(level: 3, xp: 45, stardust: 120);
      const exhausted = StreakStateRecord(
        profileId: 'p_kid',
        currentStreak: 8,
        longestStreak: 8,
        lastCheckinDateKey: '2026-12-10',
        restCardMonthKey: '2026-12',
        restCardsRemaining: 0,
        claimedMilestones: <int>[3, 7],
        updatedAt: 1000,
      );

      final result = streakEngine.recordLearningCheckin(
        profileId: 'p_kid',
        existing: exhausted,
        localDate: DateTime(2026, 12, 15),
        nowMs: 9000,
        profile: profile,
        growthStages: stages,
        rewardsById: rewardsById,
      );

      expect(result.outcome, StreakCheckinOutcome.gentleRestart);
      expect(result.updatedState.currentStreak, 1);
      expect(result.updatedState.longestStreak, 8);
      expect(result.updatedState.restCardsRemaining, 0);
      // Zero punishment: profile level, xp, stardust untouched.
      expect(result.updatedProfile!.level, 3);
      expect(result.updatedProfile!.xp, 45);
      expect(result.updatedProfile!.stardust, 120);

      // Re-reaching day 3 after gentle restart does NOT double-claim milestone 3.
      var state = result.updatedState;
      for (var d = 16; d <= 17; d++) {
        final next = streakEngine.recordLearningCheckin(
          profileId: 'p_kid',
          existing: state,
          localDate: DateTime(2026, 12, d),
          nowMs: d * 1000,
          profile: profile,
          growthStages: stages,
          rewardsById: rewardsById,
        );
        expect(next.unlockedMilestones, isEmpty);
        state = next.updatedState;
      }
      expect(state.currentStreak, 3);
    });
  });

  group('PacingController', () {
    const pacing = PacingController();
    final day1 = DateTime(2026, 12, 30, 16, 0);

    test(
        'triggers gentle eye-rest at 1200s, supports countdown completion and Parent Gate skip',
        () {
      var state = pacing.initialize(
        profileId: 'p_kid',
        localNow: day1,
        nowMs: 1000,
      );
      expect(state.phase, PacingPhase.active);
      expect(state.eyeRestIntervalSec, 1200);
      expect(state.effectiveDailyLimitSec, 2400);

      state = pacing.tick(
        state,
        elapsedSeconds: 1199,
        localNow: day1,
        nowMs: 2000,
      );
      expect(state.phase, PacingPhase.active);

      state = pacing.tick(
        state,
        elapsedSeconds: 1,
        localNow: day1,
        nowMs: 3000,
      );
      expect(state.phase, PacingPhase.eyeRestDue);
      expect(state.isEyeRestOverlayVisible, isTrue);

      // Start guided 20s eye rest and finish countdown.
      state = pacing.startEyeRestBreak(state, nowMs: 4000);
      expect(state.phase, PacingPhase.eyeRestBreak);
      expect(state.eyeRestCountdownRemainingSec, 20);

      state = pacing.tick(
        state,
        elapsedSeconds: 20,
        localNow: day1,
        nowMs: 24000,
      );
      expect(state.phase, PacingPhase.active);
      expect(state.continuousSec, 0);
      expect(state.eyeRestBreaksTaken, 1);

      // Trigger another eye rest after setting interval to 10 min, then skip via Parent Gate.
      state = pacing.applyParentSettings(
        state,
        settings: const ParentSettingsRecord(
          profileId: 'p_kid',
          eyeRestIntervalMinutes: 10,
          dailyLimitMinutes: 40,
          updatedAt: 25000,
        ),
        nowMs: 25000,
      );
      state = pacing.tick(
        state,
        elapsedSeconds: 600,
        localNow: day1,
        nowMs: 26000,
      );
      expect(state.phase, PacingPhase.eyeRestDue);

      state = pacing.skipEyeRestByParent(state, nowMs: 27000);
      expect(state.phase, PacingPhase.active);
      expect(state.continuousSec, 0);
      expect(state.eyeRestBreaksTaken, 1);
    });

    test(
        'allows graceful finish mid-stage at daily cap, transitions immediately to dailyLimitReached on exit, persists across restart, and supports +15m parent extension',
        () {
      var state = pacing.initialize(
        profileId: 'p_kid',
        localNow: day1,
        nowMs: 1000,
      );

      // Reach 39 minutes (2340s) with one completed eye rest in the middle.
      state = pacing.tick(state, elapsedSeconds: 1200, localNow: day1, nowMs: 2000);
      state = pacing.completeEyeRest(state, nowMs: 3000);
      state = pacing.tick(state, elapsedSeconds: 1140, localNow: day1, nowMs: 4000);
      expect(state.accumulatedSec, 2340);
      expect(state.phase, PacingPhase.active);

      // Enter playable dungeon stage at minute 39.
      state = pacing.setInActiveSession(
        state,
        isInActiveSession: true,
        nowMs: 5000,
      );

      // Cross 40 minutes (2400s) mid-stage -> graceful finish allowed!
      state = pacing.tick(state, elapsedSeconds: 70, localNow: day1, nowMs: 6000);
      expect(state.accumulatedSec, 2410);
      expect(state.phase, PacingPhase.dailyCapGracefulFinish);
      expect(state.pendingGracefulFinish, isTrue);
      expect(state.isDailyLimitReached, isFalse);
      expect(state.shouldBlockNewSessions, isFalse);

      // Child finishes stage, collects rewards, then exits stage -> instant lock.
      state = pacing.setInActiveSession(
        state,
        isInActiveSession: false,
        nowMs: 7000,
      );
      expect(state.phase, PacingPhase.dailyLimitReached);
      expect(state.isDailyLimitReached, isTrue);
      expect(state.isDailyCompleted, isTrue);
      expect(state.pendingGracefulFinish, isFalse);
      expect(state.shouldBlockNewSessions, isTrue);

      // Persist & cold restart on the same calendar day -> MUST remain locked!
      final persisted = state.toPersistenceRecord();
      final restarted = pacing.initialize(
        profileId: 'p_kid',
        localNow: DateTime(2026, 12, 30, 19, 30),
        nowMs: 8000,
        persistedRecord: persisted,
      );
      expect(restarted.phase, PacingPhase.dailyLimitReached);
      expect(restarted.accumulatedSec, 2410);

      // Parent grants +15 minutes -> effective cap becomes 55 min (3300s), unlocked!
      final extended = pacing.grantExtraMinutesByParent(
        restarted,
        nowMs: 9000,
      );
      expect(extended.extraGrantedMinutes, 15);
      expect(extended.effectiveDailyLimitSec, 3300);
      expect(extended.phase, PacingPhase.active);
      expect(extended.continuousSec, 0);

      // Background pause stops ticking; next calendar day resets cleanly.
      final paused = pacing.setPaused(extended, isPaused: true, nowMs: 9500);
      final afterPausedTick = pacing.tick(
        paused,
        elapsedSeconds: 500,
        localNow: DateTime(2026, 12, 30, 20, 0),
        nowMs: 10000,
      );
      expect(afterPausedTick.accumulatedSec, extended.accumulatedSec);

      final nextMorning = pacing.syncLocalDate(
        afterPausedTick,
        localNow: DateTime(2026, 12, 31, 8, 30),
        nowMs: 20000,
      );
      expect(nextMorning.dateKey, '2026-12-31');
      expect(nextMorning.accumulatedSec, 0);
      expect(nextMorning.continuousSec, 0);
      expect(nextMorning.extraGrantedMinutes, 0);
      expect(nextMorning.phase, PacingPhase.active);
    });
  });
}
