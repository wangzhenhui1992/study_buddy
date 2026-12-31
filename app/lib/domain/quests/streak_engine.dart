import '../avatar/avatar_growth_calculator.dart';
import '../models/domain_entities.dart';
import '../pack_models/gamification_models.dart';
import '../repositories/game_storage_bundle.dart';
import 'date_key_utils.dart';

/// Declarative definition of a gentle streak milestone (`3 / 7 / 14 / 30` days).
class StreakMilestoneDefinition {
  const StreakMilestoneDefinition({
    required this.days,
    required this.title,
    required this.xpReward,
    required this.stardustReward,
    this.badgeRewardId,
  });

  final int days;
  final String title;
  final int xpReward;
  final int stardustReward;

  /// Optional declarative reward ID (granted only when present in the loaded
  /// pack's `rewardsById` so engine stays pack-agnostic).
  final String? badgeRewardId;
}

/// Concrete milestone reward awarded upon reaching a new streak threshold.
class StreakMilestoneAward {
  const StreakMilestoneAward({
    required this.days,
    required this.title,
    required this.xpReward,
    required this.stardustReward,
    this.badgeRewardId,
  });

  final int days;
  final String title;
  final int xpReward;
  final int stardustReward;
  final String? badgeRewardId;
}

/// Outcome category for a learning-driven automatic check-in.
enum StreakCheckinOutcome {
  firstCheckin,
  continued,
  protectedByRestCard,
  gentleRestart,
  alreadyCheckedInToday,
}

/// Immutable result produced by [StreakEngine.recordLearningCheckin].
class StreakCheckinResult {
  const StreakCheckinResult({
    required this.updatedState,
    required this.outcome,
    required this.didCheckIn,
    required this.restCardsConsumed,
    required this.bridgedDates,
    required this.unlockedMilestones,
    required this.totalXpEarned,
    required this.totalStardustEarned,
    required this.unlockedBadgeIds,
    required this.encouragementMessage,
    this.updatedProfile,
    this.xpUpdate,
    required this.writeRequest,
  });

  final StreakStateRecord updatedState;
  final StreakCheckinOutcome outcome;
  final bool didCheckIn;
  final int restCardsConsumed;
  final List<String> bridgedDates;
  final List<StreakMilestoneAward> unlockedMilestones;
  final int totalXpEarned;
  final int totalStardustEarned;
  final List<String> unlockedBadgeIds;
  final String encouragementMessage;
  final ChildProfile? updatedProfile;
  final AvatarXpUpdate? xpUpdate;
  final StreakCheckinWriteRequest writeRequest;

  bool get usedRestCards => restCardsConsumed > 0;
  bool get hasMilestoneAwards => unlockedMilestones.isNotEmpty;
}

/// Pure-Dart learning-driven gentle streak engine with monthly rest cards.
///
/// Child-safety & non-punitive invariants:
/// - Simply opening the app NEVER checks in; check-ins only happen upon real
///   learning activity completion (`recordLearningCheckin`).
/// - Every calendar month automatically refreshes rest cards to `2` (max cap 2).
/// - When missed days `<= restCardsRemaining`, rest cards automatically bridge
///   the absence and keep the streak unbroken.
/// - Exceeding available rest cards gently restarts `currentStreak` at `1` while
///   preserving `longestStreak`, level, XP, stardust, inventory, and pet bond.
/// - Unlocks `3 / 7 / 14 / 30`-day milestones once each, never double-paying.
class StreakEngine {
  const StreakEngine({
    AvatarGrowthCalculator? growthCalculator,
  }) : _growthCalculator = growthCalculator ?? const AvatarGrowthCalculator();

  static const int kMonthlyRestCardQuota = 2;
  static const int kMaxStoredHistoryDates = 90;
  static const String kSevenDayStreakBadgeId = 'rew.badge.streak_7days';

  static const List<StreakMilestoneDefinition> kMilestones =
      <StreakMilestoneDefinition>[
    StreakMilestoneDefinition(
      days: 3,
      title: '三天小坚持',
      xpReward: 40,
      stardustReward: 20,
    ),
    StreakMilestoneDefinition(
      days: 7,
      title: '七天小坚持',
      xpReward: 80,
      stardustReward: 40,
      badgeRewardId: kSevenDayStreakBadgeId,
    ),
    StreakMilestoneDefinition(
      days: 14,
      title: '两周小毅力',
      xpReward: 140,
      stardustReward: 70,
    ),
    StreakMilestoneDefinition(
      days: 30,
      title: '三十天星光达人',
      xpReward: 240,
      stardustReward: 120,
    ),
  ];

  final AvatarGrowthCalculator _growthCalculator;

  /// Refreshes monthly rest cards to [kMonthlyRestCardQuota] (2) when entering
  /// a new `YYYY-MM` month WITHOUT triggering a check-in.
  ///
  /// Safe to call when opening the app so the child sees their current month's
  /// rest cards without falsely checking in before learning.
  StreakStateRecord ensureMonthlyRestCards({
    required String profileId,
    required StreakStateRecord? existing,
    required DateTime localDate,
    required int nowMs,
  }) {
    final monthKey = LocalDateKeys.formatMonthKey(localDate);
    if (existing == null) {
      return StreakStateRecord(
        profileId: profileId,
        currentStreak: 0,
        longestStreak: 0,
        lastCheckinDateKey: null,
        restCardMonthKey: monthKey,
        restCardsRemaining: kMonthlyRestCardQuota,
        checkedInDates: const <String>[],
        restCardUsedDates: const <String>[],
        claimedMilestones: const <int>[],
        updatedAt: nowMs,
      );
    }

    if (existing.restCardMonthKey != monthKey) {
      return existing.copyWith(
        restCardMonthKey: monthKey,
        restCardsRemaining: kMonthlyRestCardQuota,
        updatedAt: nowMs,
      );
    }

    if (existing.restCardsRemaining > kMonthlyRestCardQuota) {
      return existing.copyWith(
        restCardsRemaining: kMonthlyRestCardQuota,
        updatedAt: nowMs,
      );
    }

    return existing;
  }

  /// Records a learning-driven automatic check-in for [localDate], applying
  /// monthly rest card protection and milestone rewards immutably.
  StreakCheckinResult recordLearningCheckin({
    required String profileId,
    required StreakStateRecord? existing,
    required DateTime localDate,
    required int nowMs,
    ChildProfile? profile,
    List<GrowthStage> growthStages = const <GrowthStage>[],
    Map<String, RewardItem> rewardsById = const <String, RewardItem>{},
    List<DailyQuestRecord> questUpdates = const <DailyQuestRecord>[],
  }) {
    final todayKey = LocalDateKeys.formatDateKey(localDate);
    final baseState = ensureMonthlyRestCards(
      profileId: profileId,
      existing: existing,
      localDate: localDate,
      nowMs: nowMs,
    );

    final lastKey = baseState.lastCheckinDateKey;
    final gapDays = lastKey == null
        ? null
        : LocalDateKeys.calendarDaysBetween(lastKey, todayKey);

    // Same calendar day (or device clock moved backward): strictly idempotent.
    if (gapDays != null && gapDays <= 0) {
      return StreakCheckinResult(
        updatedState: baseState,
        outcome: StreakCheckinOutcome.alreadyCheckedInToday,
        didCheckIn: false,
        restCardsConsumed: 0,
        bridgedDates: const <String>[],
        unlockedMilestones: const <StreakMilestoneAward>[],
        totalXpEarned: 0,
        totalStardustEarned: 0,
        unlockedBadgeIds: const <String>[],
        encouragementMessage: '今天已经点亮学习星光啦，继续加油探索吧！',
        updatedProfile: profile,
        writeRequest: StreakCheckinWriteRequest(
          profileId: profileId,
          streakState: baseState,
          updatedProfile: null,
          milestoneRewardIds: const <String>[],
          rewardCategoryById: const <String, String>{},
          questUpdates: questUpdates,
          nowMs: nowMs,
        ),
      );
    }

    late final int nextStreak;
    late final StreakCheckinOutcome outcome;
    var restCardsRemaining = baseState.restCardsRemaining;
    var restCardsConsumed = 0;
    final bridgedDates = <String>[];
    late final String message;

    if (lastKey == null || gapDays == null) {
      nextStreak = 1;
      outcome = StreakCheckinOutcome.firstCheckin;
      message = '太棒啦！点亮了第 1 天星光学习打卡！';
    } else if (gapDays == 1) {
      nextStreak = baseState.currentStreak + 1;
      outcome = StreakCheckinOutcome.continued;
      message = '真了不起！已经连续学习打卡 $nextStreak 天啦！';
    } else {
      final missedDays = gapDays - 1;
      if (missedDays <= restCardsRemaining) {
        restCardsConsumed = missedDays;
        restCardsRemaining -= missedDays;
        for (var offset = 1; offset <= missedDays; offset++) {
          bridgedDates.add(LocalDateKeys.addCalendarDays(lastKey, offset));
        }
        nextStreak = baseState.currentStreak + 1;
        outcome = StreakCheckinOutcome.protectedByRestCard;
        message =
            '温和休息卡帮你守护了 $missedDays 天休息时光，连续打卡顺利升至 $nextStreak 天啦！';
      } else {
        // Gentle restart: NEVER penalize level, XP, stardust, or pet bond.
        nextStreak = 1;
        outcome = StreakCheckinOutcome.gentleRestart;
        final preservedBest =
            baseState.longestStreak > 1 ? baseState.longestStreak : 1;
        message =
            '欢迎回到星光群岛！今天重新点亮第 1 天，你之前的最长 $preservedBest 天纪录一直珍藏着哦！';
      }
    }

    final nextLongest = nextStreak > baseState.longestStreak
        ? nextStreak
        : baseState.longestStreak;

    final nextCheckedInDates = _appendBoundedUniqueDates(
      baseState.checkedInDates,
      <String>[todayKey],
    );
    final nextRestCardUsedDates = _appendBoundedUniqueDates(
      baseState.restCardUsedDates,
      bridgedDates,
    );

    // Evaluate newly reached milestones (`3 / 7 / 14 / 30` days), once each.
    final claimedSet = baseState.claimedMilestones.toSet();
    final newlyClaimedDays = <int>[...baseState.claimedMilestones];
    final unlockedMilestones = <StreakMilestoneAward>[];
    final unlockedBadgeIds = <String>[];
    final rewardCategories = <String, String>{};
    var totalXp = 0;
    var totalStardust = 0;

    for (final milestone in kMilestones) {
      if (nextStreak >= milestone.days && !claimedSet.contains(milestone.days)) {
        claimedSet.add(milestone.days);
        newlyClaimedDays.add(milestone.days);
        totalXp += milestone.xpReward;
        totalStardust += milestone.stardustReward;

        String? grantedBadgeId;
        if (milestone.badgeRewardId != null &&
            rewardsById.containsKey(milestone.badgeRewardId)) {
          grantedBadgeId = milestone.badgeRewardId!;
          unlockedBadgeIds.add(grantedBadgeId);
          rewardCategories[grantedBadgeId] =
              rewardsById[grantedBadgeId]!.category;
        }

        unlockedMilestones.add(
          StreakMilestoneAward(
            days: milestone.days,
            title: milestone.title,
            xpReward: milestone.xpReward,
            stardustReward: milestone.stardustReward,
            badgeRewardId: grantedBadgeId,
          ),
        );
      }
    }
    newlyClaimedDays.sort();

    final updatedState = baseState.copyWith(
      currentStreak: nextStreak,
      longestStreak: nextLongest,
      lastCheckinDateKey: todayKey,
      restCardsRemaining: restCardsRemaining,
      checkedInDates: nextCheckedInDates,
      restCardUsedDates: nextRestCardUsedDates,
      claimedMilestones: newlyClaimedDays,
      updatedAt: nowMs,
    );

    ChildProfile? updatedProfile = profile;
    AvatarXpUpdate? xpUpdate;
    if (profile != null && (totalXp > 0 || totalStardust > 0)) {
      xpUpdate = _growthCalculator.applyXp(
        profile: profile,
        xpDelta: totalXp,
        growthStages: growthStages,
        nowMs: nowMs,
      );
      updatedProfile = _growthCalculator.applyStardust(
        profile: xpUpdate.profile,
        delta: totalStardust,
        nowMs: nowMs,
      );
    }

    final writeRequest = StreakCheckinWriteRequest(
      profileId: profileId,
      streakState: updatedState,
      updatedProfile:
          (totalXp > 0 || totalStardust > 0) ? updatedProfile : null,
      milestoneRewardIds: List<String>.unmodifiable(unlockedBadgeIds),
      rewardCategoryById: Map<String, String>.unmodifiable(rewardCategories),
      questUpdates: List<DailyQuestRecord>.unmodifiable(questUpdates),
      nowMs: nowMs,
    );

    return StreakCheckinResult(
      updatedState: updatedState,
      outcome: outcome,
      didCheckIn: true,
      restCardsConsumed: restCardsConsumed,
      bridgedDates: List<String>.unmodifiable(bridgedDates),
      unlockedMilestones:
          List<StreakMilestoneAward>.unmodifiable(unlockedMilestones),
      totalXpEarned: totalXp,
      totalStardustEarned: totalStardust,
      unlockedBadgeIds: List<String>.unmodifiable(unlockedBadgeIds),
      encouragementMessage: message,
      updatedProfile: updatedProfile,
      xpUpdate: xpUpdate,
      writeRequest: writeRequest,
    );
  }

  List<String> _appendBoundedUniqueDates(
    List<String> existing,
    List<String> incoming,
  ) {
    final merged = <String>{...existing, ...incoming}.toList()..sort();
    if (merged.length > kMaxStoredHistoryDates) {
      return List<String>.unmodifiable(
        merged.sublist(merged.length - kMaxStoredHistoryDates),
      );
    }
    return List<String>.unmodifiable(merged);
  }
}
