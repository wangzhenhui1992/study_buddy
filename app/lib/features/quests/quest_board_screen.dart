import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app_router.dart';
import '../../data/audio/audio_voice_service.dart';
import '../../domain/models/models.dart';
import '../../domain/pack_models/pack_models.dart';
import '../../domain/quests/quests.dart';
import '../providers/providers.dart';
import '../shared/art/art.dart';
import '../shared/theme/theme.dart';
import 'quest_availability.dart';

enum _QuestBoardTab {
  daily(label: '今日冒险任务', icon: Icons.wb_sunny_rounded),
  weekly(label: '本周冒险目标', icon: Icons.emoji_events_rounded);

  const _QuestBoardTab({
    required this.label,
    required this.icon,
  });

  final String label;
  final IconData icon;
}

/// Daily & Weekly Adventure Quest Board with Gentle Check-In Diary (`/quests`).
///
/// - Left panel (`冒险打卡日记`): consecutive streak badge, automatic learning
///   check-in indicator (`完成任意学习自动签到`), monthly gentle rest-card quota
///   (`X/2 张`, `生病出游也不怕断签`), 7-day mini calendar strip, and
///   `3 / 7 / 14 / 30`-day streak milestone progress nodes.
/// - Right panel: `今日冒险任务（3–5 项）` and `本周冒险目标（3 项）` tabs
///   (`>= 56dp`), progress bars, XP/stardust/bonus badges, voice prompts,
///   atomic `claimQuestReward` (`try / catch / finally`) with duplicate-claim
///   prevention, and convenient scenario shortcuts for incomplete quests.
class QuestBoardScreen extends ConsumerStatefulWidget {
  const QuestBoardScreen({
    super.key,
    this.onBackToIsland,
    this.onNavigateToRoute,
  });

  final VoidCallback? onBackToIsland;
  final ValueChanged<String>? onNavigateToRoute;

  @override
  ConsumerState<QuestBoardScreen> createState() => _QuestBoardScreenState();
}

class _QuestBoardScreenState extends ConsumerState<QuestBoardScreen> {
  _QuestBoardTab _activeTab = _QuestBoardTab.daily;
  final Set<String> _claimingQuestIds = <String>{};
  int _burstNonce = 0;
  String? _celebrationBanner;
  String? _errorBanner;

  void _navigateToRoute(BuildContext context, String route) {
    if (route == AppRoutes.island && widget.onBackToIsland != null) {
      widget.onBackToIsland!();
      return;
    }
    if (widget.onNavigateToRoute != null) {
      widget.onNavigateToRoute!(route);
      return;
    }
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      router.go(route);
    } else if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  void _playVoice(VoiceScript script, String packRoot) {
    unawaited(
      ref.read(audioVoiceServiceProvider).speak(
            script,
            packRootPath: packRoot,
          ),
    );
  }

  void _playSfx(SfxCue cue, String packRoot) {
    unawaited(
      ref.read(audioVoiceServiceProvider).playSfx(
            cue,
            packRootPath: packRoot,
          ),
    );
  }

  Future<void> _handleClaimQuest({
    required DailyQuestRecord quest,
    required AppGameState gameState,
  }) async {
    if (_claimingQuestIds.contains(quest.id) ||
        quest.claimed ||
        !quest.isCompleted) {
      return;
    }
    final packRoot = gameState.pack.packRoot;

    setState(() {
      _claimingQuestIds.add(quest.id);
      _errorBanner = null;
    });

    try {
      final result = await ref
          .read(gameSessionControllerProvider.notifier)
          .claimQuestReward(quest.id);
      if (!mounted) {
        return;
      }
      if (!result.isSuccess) {
        setState(() {
          _errorBanner = result.message;
        });
        _playSfx(SfxCue.gentleRetry, packRoot);
        return;
      }

      final bonusName = result.bonusRewardId == null
          ? null
          : gameState.pack.rewardsById[result.bonusRewardId!]?.name;
      final levelUpNote = (result.xpUpdate?.leveledUp ?? false)
          ? ' 冒险家升到 Lv.${result.xpUpdate!.newLevel} 啦！'
          : '';
      final bonusNote = bonusName != null ? ' 额外获得「$bonusName」！' : '';

      setState(() {
        _burstNonce += 1;
        _celebrationBanner = '${result.message}$bonusNote$levelUpNote';
        _errorBanner = null;
      });
      _playSfx(SfxCue.victory, packRoot);
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _errorBanner = '领取奖励时遇到一点小状况，请稍后再试一次吧！';
      });
      _playSfx(SfxCue.gentleRetry, packRoot);
    } finally {
      if (mounted) {
        setState(() {
          _claimingQuestIds.remove(quest.id);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final asyncState = ref.watch(gameSessionControllerProvider);
    final gameState = asyncState.valueOrNull;
    final profile = gameState?.profile;

    if (gameState == null || profile == null) {
      return const Scaffold(
        backgroundColor: StudyBuddyColors.creamCanvas,
        body: Center(child: Text('正在打开每日冒险任务板……')),
      );
    }

    final nowMs = ref.read(clockProvider)();
    final localNow = DateTime.fromMillisecondsSinceEpoch(nowMs);
    final todayKey = LocalDateKeys.formatDateKey(localNow);

    final dailyQuests = gameState.dailyQuests;
    final weeklyQuests = gameState.weeklyQuests;
    final activeList =
        _activeTab == _QuestBoardTab.daily ? dailyQuests : weeklyQuests;

    bool canClaim(DailyQuestRecord q) =>
        q.isCompleted &&
        !q.claimed &&
        gameState.resolvedQuestTemplatesById.containsKey(q.templateId);
    final dailyClaimable = dailyQuests.where(canClaim).length;
    final weeklyClaimable = weeklyQuests.where(canClaim).length;

    return Scaffold(
      key: const ValueKey<String>('quest_board_screen'),
      backgroundColor: StudyBuddyColors.creamCanvas,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 740;
            final compact = constraints.maxHeight < 650;

            return Stack(
              children: <Widget>[
                Padding(
                  padding: EdgeInsets.all(compact ? 10 : 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      _buildTopBar(
                        context: context,
                        profile: profile,
                        claimableTotal: dailyClaimable + weeklyClaimable,
                        compact: compact,
                      ),
                      SizedBox(height: compact ? 8 : 12),
                      if (_celebrationBanner != null) ...<Widget>[
                        _buildCelebrationBanner(_celebrationBanner!),
                        const SizedBox(height: 8),
                      ],
                      if (_errorBanner != null) ...<Widget>[
                        _buildErrorBanner(_errorBanner!),
                        const SizedBox(height: 8),
                      ],
                      Expanded(
                        child: isWide
                            ? Row(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: <Widget>[
                                  Expanded(
                                    flex: 9,
                                    child: _buildStreakDiaryPanel(
                                      gameState: gameState,
                                      localNow: localNow,
                                      todayKey: todayKey,
                                      compact: compact,
                                    ),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    flex: 13,
                                    child: _buildQuestListPanel(
                                      context: context,
                                      gameState: gameState,
                                      dailyQuests: dailyQuests,
                                      weeklyQuests: weeklyQuests,
                                      activeList: activeList,
                                      dailyClaimable: dailyClaimable,
                                      weeklyClaimable: weeklyClaimable,
                                      compact: compact,
                                    ),
                                  ),
                                ],
                              )
                            : SingleChildScrollView(
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: <Widget>[
                                    _buildStreakDiaryPanel(
                                      gameState: gameState,
                                      localNow: localNow,
                                      todayKey: todayKey,
                                      compact: true,
                                      isScrollEmbedded: true,
                                    ),
                                    const SizedBox(height: 12),
                                    SizedBox(
                                      height: 500,
                                      child: _buildQuestListPanel(
                                        context: context,
                                        gameState: gameState,
                                        dailyQuests: dailyQuests,
                                        weeklyQuests: weeklyQuests,
                                        activeList: activeList,
                                        dailyClaimable: dailyClaimable,
                                        weeklyClaimable: weeklyClaimable,
                                        compact: true,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                      ),
                    ],
                  ),
                ),
                Positioned.fill(
                  child: StarlightBurstOverlay(burstNonce: _burstNonce),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildTopBar({
    required BuildContext context,
    required ChildProfile profile,
    required int claimableTotal,
    required bool compact,
  }) {
    return Row(
      children: <Widget>[
        TactileGameButton(
          key: const ValueKey<String>('quests_back_island_btn'),
          onPressed: () => _navigateToRoute(context, AppRoutes.island),
          backgroundColor: StudyBuddyColors.softParchment,
          shadowColor: StudyBuddyColors.warmSand,
          foregroundColor: StudyBuddyColors.inkPrimary,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(Icons.map_rounded, size: 22),
              SizedBox(width: 6),
              Text('返回地图'),
            ],
          ),
        ),
        const SizedBox(width: 10),
        const Icon(
          Icons.checklist_rounded,
          color: StudyBuddyColors.forestEmerald,
          size: 26,
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            '每日冒险任务板',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: compact ? 19 : 22,
              fontWeight: FontWeight.w900,
              color: StudyBuddyColors.inkPrimary,
            ),
          ),
        ),
        if (claimableTotal > 0) ...<Widget>[
          Container(
            key: const ValueKey<String>('quests_claimable_header_badge'),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: StudyBuddyColors.coralSoft,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: StudyBuddyColors.warmCoral,
                width: 2,
              ),
            ),
            child: Text(
              '有 $claimableTotal 项可领奖！',
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w900,
                color: StudyBuddyColors.coralDeep,
              ),
            ),
          ),
          const SizedBox(width: 8),
        ],
        Container(
          key: const ValueKey<String>('quests_level_badge'),
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
          decoration: BoxDecoration(
            color: StudyBuddyColors.forestSoft,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: StudyBuddyColors.forestLeaf,
              width: 2,
            ),
          ),
          child: Text(
            'Lv.${profile.level}',
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w900,
              color: StudyBuddyColors.forestDeep,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Container(
          key: const ValueKey<String>('quests_stardust_badge'),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: StudyBuddyColors.starlightSoft,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: StudyBuddyColors.starlightGold,
              width: 2,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Icon(
                Icons.auto_awesome_rounded,
                color: StudyBuddyColors.starlightDeep,
                size: 18,
              ),
              const SizedBox(width: 4),
              Text(
                '星尘 ${profile.stardust}',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w900,
                  color: StudyBuddyColors.inkPrimary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildStreakDiaryPanel({
    required AppGameState gameState,
    required DateTime localNow,
    required String todayKey,
    required bool compact,
    bool isScrollEmbedded = false,
  }) {
    final streak = gameState.streakState;
    final currentStreak = streak?.currentStreak ?? 0;
    final longestStreak = streak?.longestStreak ?? 0;
    final restCardsRemaining =
        streak?.restCardsRemaining ?? StreakEngine.kMonthlyRestCardQuota;
    final checkedInSet = (streak?.checkedInDates ?? const <String>[]).toSet();
    final restUsedSet =
        (streak?.restCardUsedDates ?? const <String>[]).toSet();
    final claimedMilestones =
        (streak?.claimedMilestones ?? const <int>[]).toSet();
    final checkedInToday =
        streak?.lastCheckinDateKey == todayKey || checkedInSet.contains(todayKey);

    final companion = gameState.activeCompanionDef;
    final companionState = gameState.activeCompanionState;
    final trailing7Days = LocalDateKeys.trailingDateKeys(localNow, days: 7);

    final innerContent = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        // Diary Header + Big Consecutive Streak Badge
        Container(
          key: const ValueKey<String>('quests_streak_days_badge'),
          padding: EdgeInsets.all(compact ? 10 : 14),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: <Color>[
                Color(0xFFFFF6DC),
                Color(0xFFEAF7EC),
              ],
            ),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: StudyBuddyColors.starlightGold,
              width: 2.2,
            ),
          ),
          child: Row(
            children: <Widget>[
              if (companion != null) ...<Widget>[
                CompanionIllustration(
                  companionId: companion.companionId,
                  expression: checkedInToday
                      ? CompanionExpression.celebrate
                      : CompanionExpression.happy,
                  evolutionStage: companionState?.evolutionStage ?? 1,
                  equippedPetGearId: gameState.activePetGearId,
                  size: compact ? 68 : 78,
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Text(
                      '冒险打卡日记',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: StudyBuddyColors.barkBrown,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '连续打卡 $currentStreak 天',
                      style: TextStyle(
                        fontSize: compact ? 22 : 25,
                        fontWeight: FontWeight.w900,
                        color: StudyBuddyColors.forestDeep,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '历史最长纪录：$longestStreak 天',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: StudyBuddyColors.inkSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        SizedBox(height: compact ? 8 : 10),
        // Today's Automatic Check-in Status
        Container(
          key: const ValueKey<String>('quests_today_checkin_status'),
          padding: EdgeInsets.symmetric(
            horizontal: 12,
            vertical: compact ? 8 : 10,
          ),
          decoration: BoxDecoration(
            color: checkedInToday
                ? StudyBuddyColors.forestSoft
                : StudyBuddyColors.skySoft,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: checkedInToday
                  ? StudyBuddyColors.forestEmerald
                  : StudyBuddyColors.skyBlue,
              width: 2,
            ),
          ),
          child: Row(
            children: <Widget>[
              Icon(
                checkedInToday
                    ? Icons.check_circle_rounded
                    : Icons.auto_awesome_rounded,
                color: checkedInToday
                    ? StudyBuddyColors.forestEmerald
                    : StudyBuddyColors.skyDeep,
                size: 24,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      checkedInToday
                          ? '今日已完成学习自动签到 ✓'
                          : '今日待点亮 · 完成任意学习自动签到',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w900,
                        color: checkedInToday
                            ? StudyBuddyColors.forestDeep
                            : StudyBuddyColors.skyDeep,
                      ),
                    ),
                    const SizedBox(height: 2),
                    const Text(
                      '完成任意学习自动签到（预习、副本、清错题或探索岛都会自动点亮！）',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: StudyBuddyColors.inkSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        SizedBox(height: compact ? 8 : 10),
        // Monthly Gentle Rest Cards Quota
        Container(
          key: const ValueKey<String>('quests_rest_cards_panel'),
          padding: EdgeInsets.all(compact ? 10 : 12),
          decoration: BoxDecoration(
            color: StudyBuddyColors.lavenderTint,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: StudyBuddyColors.lavenderSoft,
              width: 2,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  const Icon(
                    Icons.spa_rounded,
                    color: StudyBuddyColors.lavenderDeep,
                    size: 20,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '本月温和休息卡：$restCardsRemaining/${StreakEngine.kMonthlyRestCardQuota} 张',
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w900,
                        color: StudyBuddyColors.lavenderDeep,
                      ),
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      for (var i = 0;
                          i < StreakEngine.kMonthlyRestCardQuota;
                          i++) ...<Widget>[
                        if (i > 0) const SizedBox(width: 5),
                        Icon(
                          i < restCardsRemaining
                              ? Icons.confirmation_number_rounded
                              : Icons.confirmation_number_outlined,
                          size: 20,
                          color: i < restCardsRemaining
                              ? StudyBuddyColors.lavenderDeep
                              : StudyBuddyColors.inkSecondary.withAlpha(110),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 4),
              const Text(
                '生病出游也不怕断签！每月自动赠送 2 张休息卡，断签 1–2 天自动温柔守护。',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: StudyBuddyColors.inkSecondary,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
        SizedBox(height: compact ? 8 : 10),
        // Mini 7-day check-in dot strip
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: StudyBuddyColors.creamCanvas,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: StudyBuddyColors.outlineWarm,
              width: 1.8,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              for (final dateKey in trailing7Days)
                _buildDayBubble(
                  dateKey: dateKey,
                  isToday: dateKey == todayKey,
                  isCheckedIn: checkedInSet.contains(dateKey),
                  isRestProtected: restUsedSet.contains(dateKey),
                ),
            ],
          ),
        ),
        SizedBox(height: compact ? 8 : 10),
        // 3 / 7 / 14 / 30 Day Streak Milestones
        Container(
          key: const ValueKey<String>('quests_streak_milestones'),
          padding: EdgeInsets.all(compact ? 10 : 12),
          decoration: BoxDecoration(
            color: StudyBuddyColors.creamCanvas,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: StudyBuddyColors.outlineWarm,
              width: 2,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Row(
                children: <Widget>[
                  Icon(
                    Icons.flag_rounded,
                    color: StudyBuddyColors.starlightDeep,
                    size: 19,
                  ),
                  SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '连续打卡里程碑（3 / 7 / 14 / 30 天）',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w900,
                        color: StudyBuddyColors.inkPrimary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: <Widget>[
                  for (var i = 0;
                      i < StreakEngine.kMilestones.length;
                      i++) ...<Widget>[
                    if (i > 0) const SizedBox(width: 6),
                    Expanded(
                      child: _buildMilestoneNode(
                        milestone: StreakEngine.kMilestones[i],
                        currentStreak: currentStreak,
                        isAchieved: claimedMilestones
                                .contains(StreakEngine.kMilestones[i].days) ||
                            currentStreak >= StreakEngine.kMilestones[i].days,
                        badgeName: StreakEngine.kMilestones[i].badgeRewardId ==
                                null
                            ? null
                            : gameState
                                .pack
                                .rewardsById[
                                    StreakEngine.kMilestones[i].badgeRewardId!]
                                ?.name,
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ],
    );

    return Container(
      key: const ValueKey<String>('quests_streak_diary_panel'),
      padding: EdgeInsets.all(compact ? 10 : 14),
      decoration: BoxDecoration(
        color: StudyBuddyColors.warmPaper,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: StudyBuddyColors.outlineWarm, width: 2.5),
      ),
      child: isScrollEmbedded
          ? innerContent
          : SingleChildScrollView(child: innerContent),
    );
  }

  Widget _buildDayBubble({
    required String dateKey,
    required bool isToday,
    required bool isCheckedIn,
    required bool isRestProtected,
  }) {
    final dayLabel = dateKey.length >= 10 ? dateKey.substring(8, 10) : dateKey;
    final Color bg;
    final Color border;
    final IconData icon;
    final Color iconColor;

    if (isCheckedIn) {
      bg = StudyBuddyColors.starlightSoft;
      border = StudyBuddyColors.starlightGold;
      icon = Icons.star_rounded;
      iconColor = StudyBuddyColors.starlightDeep;
    } else if (isRestProtected) {
      bg = StudyBuddyColors.lavenderTint;
      border = StudyBuddyColors.lavenderSoft;
      icon = Icons.spa_rounded;
      iconColor = StudyBuddyColors.lavenderDeep;
    } else {
      bg = StudyBuddyColors.warmPaper;
      border = isToday
          ? StudyBuddyColors.skyBlue
          : StudyBuddyColors.outlineWarm;
      icon = Icons.circle_outlined;
      iconColor = StudyBuddyColors.inkSecondary.withAlpha(110);
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: bg,
            border: Border.all(color: border, width: isToday ? 2.2 : 1.6),
          ),
          child: Icon(icon, size: 16, color: iconColor),
        ),
        const SizedBox(height: 3),
        Text(
          isToday ? '今天' : '$dayLabel日',
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: isToday ? FontWeight.w900 : FontWeight.w700,
            color: isToday
                ? StudyBuddyColors.forestDeep
                : StudyBuddyColors.inkSecondary,
          ),
        ),
      ],
    );
  }

  Widget _buildMilestoneNode({
    required StreakMilestoneDefinition milestone,
    required int currentStreak,
    required bool isAchieved,
    required String? badgeName,
  }) {
    final remaining = (milestone.days - currentStreak).clamp(0, milestone.days);
    return Container(
      key: ValueKey<String>('quests_milestone_${milestone.days}'),
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 7),
      decoration: BoxDecoration(
        color: isAchieved
            ? StudyBuddyColors.starlightSoft
            : StudyBuddyColors.warmPaper,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isAchieved
              ? StudyBuddyColors.starlightGold
              : StudyBuddyColors.outlineWarm,
          width: isAchieved ? 2 : 1.5,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(
            isAchieved
                ? Icons.workspace_premium_rounded
                : Icons.emoji_events_outlined,
            size: 20,
            color: isAchieved
                ? StudyBuddyColors.starlightDeep
                : StudyBuddyColors.inkSecondary,
          ),
          const SizedBox(height: 3),
          Text(
            '${milestone.days} 天',
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w900,
              color: isAchieved
                  ? StudyBuddyColors.forestDeep
                  : StudyBuddyColors.inkPrimary,
            ),
          ),
          Text(
            '+${milestone.stardustReward}星尘',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              color: StudyBuddyColors.barkBrown,
            ),
          ),
          if (badgeName != null)
            const Text(
              '含徽章',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w900,
                color: StudyBuddyColors.coralDeep,
              ),
            ),
          const SizedBox(height: 2),
          Text(
            isAchieved ? '已达成 ✓' : '差$remaining天',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              color: isAchieved
                  ? StudyBuddyColors.forestEmerald
                  : StudyBuddyColors.inkSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuestListPanel({
    required BuildContext context,
    required AppGameState gameState,
    required List<DailyQuestRecord> dailyQuests,
    required List<DailyQuestRecord> weeklyQuests,
    required List<DailyQuestRecord> activeList,
    required int dailyClaimable,
    required int weeklyClaimable,
    required bool compact,
  }) {
    final dailyCompleted = dailyQuests.where((q) => q.isCompleted).length;
    final weeklyCompleted = weeklyQuests.where((q) => q.isCompleted).length;

    return Container(
      padding: EdgeInsets.all(compact ? 10 : 14),
      decoration: BoxDecoration(
        color: StudyBuddyColors.warmPaper,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: StudyBuddyColors.outlineWarm, width: 2.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          // Dual Tabs: Daily (3-5) & Weekly (3) (>= 56dp)
          Row(
            children: <Widget>[
              Expanded(
                child: _buildQuestTabButton(
                  tab: _QuestBoardTab.daily,
                  key: const ValueKey<String>('quests_tab_daily'),
                  completedCount: dailyCompleted,
                  totalCount: dailyQuests.length,
                  claimableCount: dailyClaimable,
                  compact: compact,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildQuestTabButton(
                  tab: _QuestBoardTab.weekly,
                  key: const ValueKey<String>('quests_tab_weekly'),
                  completedCount: weeklyCompleted,
                  totalCount: weeklyQuests.length,
                  claimableCount: weeklyClaimable,
                  compact: compact,
                ),
              ),
            ],
          ),
          SizedBox(height: compact ? 8 : 12),
          Expanded(
            child: activeList.isEmpty
                ? const Center(
                    child: Text(
                      '今日星光任务正在准备中，去岛上先探索一关吧！',
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                        color: StudyBuddyColors.inkSecondary,
                      ),
                    ),
                  )
                : ListView.separated(
                    key: ValueKey<String>('quests_list_${_activeTab.name}'),
                    itemCount: activeList.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      return _buildQuestCard(
                        context: context,
                        quest: activeList[index],
                        gameState: gameState,
                        compact: compact,
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuestTabButton({
    required _QuestBoardTab tab,
    required Key key,
    required int completedCount,
    required int totalCount,
    required int claimableCount,
    required bool compact,
  }) {
    final isSelected = _activeTab == tab;
    return TactileGameButton(
      key: key,
      onPressed: () {
        setState(() {
          _activeTab = tab;
          _errorBanner = null;
        });
      },
      backgroundColor: isSelected
          ? StudyBuddyColors.forestEmerald
          : StudyBuddyColors.softParchment,
      shadowColor: isSelected
          ? StudyBuddyColors.forestDeep
          : StudyBuddyColors.warmSand,
      foregroundColor:
          isSelected ? Colors.white : StudyBuddyColors.inkPrimary,
      minHeight: StudyBuddyColors.minButtonHeight,
      borderRadius: 18,
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 10 : 14,
        vertical: 8,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(tab.icon, size: 20),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              '${tab.label} ($completedCount/$totalCount)',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: compact ? 14 : 15,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          if (claimableCount > 0) ...<Widget>[
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: StudyBuddyColors.warmCoral,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                '$claimableCount',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildQuestCard({
    required BuildContext context,
    required DailyQuestRecord quest,
    required AppGameState gameState,
    required bool compact,
  }) {
    final template = gameState.resolvedQuestTemplatesById[quest.templateId] ??
        ref.read(questBoardEngineProvider).resolveTemplate(
              quest.templateId,
              gameState.pack.questTemplates,
            );
    final packRoot = gameState.pack.packRoot;
    final title = template?.title ?? '冒险小任务';
    final pause = questPauseReason(gameState, quest, template);
    final prompt = pause == null
        ? template?.kidPrompt
        : VoiceScript(text: pause, locale: 'zh-CN', speed: 'slow');
    final promptText = prompt?.text ?? '这项任务的奖励已经领过啦！';
    final scenario = template?.triggerScenario ?? QuestTriggerScenarios.consolidation;
    final bonusReward = template?.bonusRewardId == null
        ? null
        : gameState.pack.rewardsById[template!.bonusRewardId!];

    final progressRatio = quest.targetCount <= 0
        ? 1.0
        : (quest.progressCount / quest.targetCount).clamp(0.0, 1.0);
    final isClaimable = quest.isCompleted && !quest.claimed && pause == null;
    final isClaiming = _claimingQuestIds.contains(quest.id);
    final navTarget = _guidanceForScenario(scenario);

    return Container(
      key: ValueKey<String>('quest_card_${quest.id}'),
      padding: EdgeInsets.all(compact ? 11 : 14),
      decoration: BoxDecoration(
        color: quest.claimed
            ? StudyBuddyColors.forestSoft.withAlpha(110)
            : isClaimable
                ? StudyBuddyColors.starlightSoft.withAlpha(155)
                : StudyBuddyColors.creamCanvas,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: quest.claimed
              ? StudyBuddyColors.forestLeaf
              : isClaimable
                  ? StudyBuddyColors.starlightGold
                  : StudyBuddyColors.outlineWarm,
          width: isClaimable ? 2.4 : 1.8,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: navTarget.bgColor,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: navTarget.borderColor, width: 1.8),
                ),
                child: Icon(
                  navTarget.icon,
                  size: 26,
                  color: navTarget.fgColor,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: compact ? 15.5 : 17,
                        fontWeight: FontWeight.w900,
                        color: StudyBuddyColors.inkPrimary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      promptText,
                      style: TextStyle(
                        fontSize: compact ? 13 : 13.5,
                        fontWeight: FontWeight.w600,
                        color: StudyBuddyColors.inkSecondary,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
              if (prompt != null) ...<Widget>[
                const SizedBox(width: 8),
                VoiceSpeakerButton(
                  key: ValueKey<String>('quest_voice_${quest.id}'),
                  size: StudyBuddyColors.minButtonHeight,
                  onPressed: () => _playVoice(prompt, packRoot),
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
          // Progress Bar + Count
          Row(
            children: <Widget>[
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: LinearProgressIndicator(
                    value: progressRatio,
                    minHeight: 12,
                    backgroundColor: StudyBuddyColors.warmSand,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      quest.claimed || isClaimable
                          ? StudyBuddyColors.forestEmerald
                          : StudyBuddyColors.starlightGold,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                '${quest.progressCount} / ${quest.targetCount}',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w900,
                  color: StudyBuddyColors.inkPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          // Reward Chips + >= 56dp Action Button
          Row(
            children: <Widget>[
              Expanded(
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: <Widget>[
                    if (template != null) ...[
                      _buildRewardChip(
                        icon: Icons.bolt_rounded,
                        label: '+${template.xpReward} 经验',
                        bg: StudyBuddyColors.forestSoft,
                        border: StudyBuddyColors.forestLeaf,
                        fg: StudyBuddyColors.forestDeep,
                      ),
                      _buildRewardChip(
                        icon: Icons.auto_awesome_rounded,
                        label: '+${template.stardustReward} 星尘',
                        bg: StudyBuddyColors.starlightSoft,
                        border: StudyBuddyColors.starlightGold,
                        fg: StudyBuddyColors.inkPrimary,
                      ),
                    ],
                    if (bonusReward != null)
                      _buildRewardChip(
                        icon: Icons.card_giftcard_rounded,
                        label: bonusReward.name,
                        bg: StudyBuddyColors.coralSoft,
                        border: StudyBuddyColors.warmCoral,
                        fg: StudyBuddyColors.coralDeep,
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              if (quest.claimed)
                TactileGameButton(
                  key: ValueKey<String>('quest_claimed_badge_${quest.id}'),
                  onPressed: null,
                  minHeight: StudyBuddyColors.minButtonHeight,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(Icons.check_circle_rounded, size: 19),
                      SizedBox(width: 5),
                      Text('已领取'),
                    ],
                  ),
                )
              else if (pause != null)
                Row(
                  key: ValueKey<String>('quest_paused_${quest.id}'),
                  mainAxisSize: MainAxisSize.min,
                  children: const [
                    Icon(
                      Icons.pause_circle_outline_rounded,
                      color: StudyBuddyColors.inkSecondary,
                    ),
                    SizedBox(width: 6),
                    Text(
                      '已暂停',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: StudyBuddyColors.inkSecondary,
                      ),
                    ),
                  ],
                )
              else if (isClaimable)
                TactileGameButton(
                  key: ValueKey<String>('quest_claim_btn_${quest.id}'),
                  onPressed: isClaiming
                      ? null
                      : () => _handleClaimQuest(
                            quest: quest,
                            gameState: gameState,
                          ),
                  backgroundColor: StudyBuddyColors.starlightGold,
                  shadowColor: StudyBuddyColors.starlightDeep,
                  foregroundColor: StudyBuddyColors.inkPrimary,
                  minHeight: StudyBuddyColors.minButtonHeight,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      const Icon(Icons.redeem_rounded, size: 21),
                      const SizedBox(width: 6),
                      Text(isClaiming ? '领取中…' : '领取奖励'),
                    ],
                  ),
                )
              else
                TactileGameButton(
                  key: ValueKey<String>('quest_go_btn_${quest.id}'),
                  onPressed: () => _navigateToRoute(context, navTarget.route),
                  backgroundColor: StudyBuddyColors.skyBlue,
                  shadowColor: StudyBuddyColors.skyDeep,
                  foregroundColor: Colors.white,
                  minHeight: StudyBuddyColors.minButtonHeight,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        navTarget.ctaLabel,
                        style: const TextStyle(fontSize: 14),
                      ),
                      const SizedBox(width: 4),
                      const Icon(Icons.arrow_forward_rounded, size: 18),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildRewardChip({
    required IconData icon,
    required String label,
    required Color bg,
    required Color border,
    required Color fg,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: border, width: 1.4),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 15, color: fg),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCelebrationBanner(String message) {
    return Container(
      key: const ValueKey<String>('quests_celebration_banner'),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: StudyBuddyColors.forestSoft,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: StudyBuddyColors.forestEmerald,
          width: 2,
        ),
      ),
      child: Row(
        children: <Widget>[
          const Icon(
            Icons.celebration_rounded,
            color: StudyBuddyColors.forestEmerald,
            size: 21,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w900,
                color: StudyBuddyColors.forestDeep,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorBanner(String message) {
    return Container(
      key: const ValueKey<String>('quests_error_banner'),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: StudyBuddyColors.gentleRetryBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: StudyBuddyColors.gentleRetryBorder,
          width: 2,
        ),
      ),
      child: Row(
        children: <Widget>[
          const Icon(
            Icons.info_outline_rounded,
            color: StudyBuddyColors.gentleRetryText,
            size: 20,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: StudyBuddyColors.gentleRetryText,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ScenarioGuidance {
  const _ScenarioGuidance({
    required this.route,
    required this.ctaLabel,
    required this.icon,
    required this.bgColor,
    required this.borderColor,
    required this.fgColor,
  });

  final String route;
  final String ctaLabel;
  final IconData icon;
  final Color bgColor;
  final Color borderColor;
  final Color fgColor;
}

_ScenarioGuidance _guidanceForScenario(String triggerScenario) {
  switch (triggerScenario) {
    case QuestTriggerScenarios.preview:
      return const _ScenarioGuidance(
        route: AppRoutes.preview,
        ctaLabel: '去预习导学',
        icon: Icons.menu_book_rounded,
        bgColor: StudyBuddyColors.skySoft,
        borderColor: StudyBuddyColors.skyBlue,
        fgColor: StudyBuddyColors.skyDeep,
      );
    case QuestTriggerScenarios.mistakeReview:
      return const _ScenarioGuidance(
        route: AppRoutes.mistakes,
        ctaLabel: '去清错题雾',
        icon: Icons.cloud_done_rounded,
        bgColor: StudyBuddyColors.lavenderTint,
        borderColor: StudyBuddyColors.lavenderSoft,
        fgColor: StudyBuddyColors.lavenderDeep,
      );
    case QuestTriggerScenarios.literacyExplore:
      return const _ScenarioGuidance(
        route: AppRoutes.literacy,
        ctaLabel: '去探索岛',
        icon: Icons.explore_rounded,
        bgColor: StudyBuddyColors.coralSoft,
        borderColor: StudyBuddyColors.warmCoral,
        fgColor: StudyBuddyColors.coralDeep,
      );
    case QuestTriggerScenarios.homeworkHint:
      return const _ScenarioGuidance(
        route: AppRoutes.homework,
        ctaLabel: '去学伴实验',
        icon: Icons.lightbulb_rounded,
        bgColor: StudyBuddyColors.starlightSoft,
        borderColor: StudyBuddyColors.starlightGold,
        fgColor: StudyBuddyColors.starlightDeep,
      );
    case QuestTriggerScenarios.dailyHabit:
      return const _ScenarioGuidance(
        route: AppRoutes.treehouse,
        ctaLabel: '去树屋互动',
        icon: Icons.cabin_rounded,
        bgColor: StudyBuddyColors.forestSoft,
        borderColor: StudyBuddyColors.forestLeaf,
        fgColor: StudyBuddyColors.forestDeep,
      );
    case QuestTriggerScenarios.consolidation:
    default:
      return const _ScenarioGuidance(
        route: AppRoutes.island,
        ctaLabel: '去闯关冒险',
        icon: Icons.flag_rounded,
        bgColor: StudyBuddyColors.forestSoft,
        borderColor: StudyBuddyColors.forestEmerald,
        fgColor: StudyBuddyColors.forestDeep,
      );
  }
}
