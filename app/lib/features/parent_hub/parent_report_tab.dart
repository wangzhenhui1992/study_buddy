import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/parent/learning_report_aggregator.dart';
import '../providers/providers.dart';
import '../shared/theme/theme.dart';
import 'weekly_study_chart_painter.dart';

/// Tab 2 of [ParentHubScreen]: 100% offline learning analytics rendered via
/// [LearningReportAggregator] and pure Flutter [WeeklyStudyChartPainter].
class ParentReportTab extends ConsumerWidget {
  const ParentReportTab({
    super.key,
    required this.gameState,
  });

  final AppGameState gameState;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nowMs = ref.watch(clockProvider)();
    final localNow = DateTime.fromMillisecondsSinceEpoch(nowMs);
    final aggregator = ref.watch(learningReportAggregatorProvider);

    final report = aggregator.aggregate(
      units: gameState.pack.units,
      questions: gameState.pack.questions,
      kpMasteryRecords: gameState.kpMasteryById.values.toList(),
      mistakes: gameState.mistakes,
      sessionLogs: gameState.recentSessions,
      streakState: gameState.streakState,
      localNow: localNow,
      nowMs: nowMs,
      enabledSubjects: gameState.settings?.enabledSubjects,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 820;
        return SingleChildScrollView(
          key: const ValueKey<String>('parent_report_scroll'),
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              _buildKpiRow(report, isWide: isWide),
              const SizedBox(height: 16),
              if (isWide)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Expanded(
                      flex: 11,
                      child: _buildWeeklyChartCard(report),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      flex: 9,
                      child: _buildStreakAndRestCard(report.streakSummary),
                    ),
                  ],
                )
              else ...<Widget>[
                _buildWeeklyChartCard(report),
                const SizedBox(height: 16),
                _buildStreakAndRestCard(report.streakSummary),
              ],
              const SizedBox(height: 16),
              if (isWide)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Expanded(
                      flex: 12,
                      child: _buildSubjectMasterySection(report.subjectSummaries),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      flex: 10,
                      child: _buildMistakeInsightsSection(report.mistakeSummary),
                    ),
                  ],
                )
              else ...<Widget>[
                _buildSubjectMasterySection(report.subjectSummaries),
                const SizedBox(height: 16),
                _buildMistakeInsightsSection(report.mistakeSummary),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _buildKpiRow(LearningReportSummary report, {required bool isWide}) {
    final totalMin = report.last7DaysTotalMinutes.round();
    final avgPct = (report.last7DaysAverageCorrectRate * 100).round();

    final cards = <Widget>[
      _buildKpiCard(
        key: const ValueKey<String>('parent_report_kpi_7d_time'),
        icon: Icons.schedule_rounded,
        accent: StudyBuddyColors.forestEmerald,
        softBg: StudyBuddyColors.forestSoft,
        title: '近 7 天学习时长',
        value: '$totalMin 分钟',
        subtext: '共完成 ${report.last7DaysSessionCount} 次冒险学习',
      ),
      _buildKpiCard(
        key: const ValueKey<String>('parent_report_kpi_7d_accuracy'),
        icon: Icons.track_changes_rounded,
        accent: StudyBuddyColors.starlightDeep,
        softBg: StudyBuddyColors.starlightSoft,
        title: '近 7 天平均正确率',
        value: report.last7DaysSessionCount == 0 ? '—' : '$avgPct%',
        subtext: report.last7DaysSessionCount == 0 ? '完成首关后自动统计' : '按题量加权计算',
      ),
      _buildKpiCard(
        key: const ValueKey<String>('parent_report_kpi_streak'),
        icon: Icons.local_fire_department_rounded,
        accent: StudyBuddyColors.warmCoral,
        softBg: StudyBuddyColors.coralSoft,
        title: '温和连续打卡',
        value: '${report.streakSummary.currentStreak} 天',
        subtext:
            '最长 ${report.streakSummary.longestStreak} 天 · 休息卡 ${report.streakSummary.restCardsRemaining}/${report.streakSummary.restCardQuota}',
      ),
      _buildKpiCard(
        key: const ValueKey<String>('parent_report_kpi_mistakes'),
        icon: Icons.cloud_done_rounded,
        accent: StudyBuddyColors.skyDeep,
        softBg: StudyBuddyColors.skySoft,
        title: '错题清雾进度',
        value: '待清 ${report.mistakeSummary.activeCount}',
        subtext:
            '到期 ${report.mistakeSummary.dueCount} · 已掌握 ${report.mistakeSummary.resolvedCount}',
      ),
    ];

    if (isWide) {
      return Row(
        children: <Widget>[
          for (var i = 0; i < cards.length; i++) ...<Widget>[
            Expanded(child: cards[i]),
            if (i < cards.length - 1) const SizedBox(width: 12),
          ],
        ],
      );
    }

    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: cards
          .map((c) => SizedBox(width: 240, child: c))
          .toList(growable: false),
    );
  }

  Widget _buildKpiCard({
    required Key key,
    required IconData icon,
    required Color accent,
    required Color softBg,
    required String title,
    required String value,
    required String subtext,
  }) {
    return Container(
      key: key,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: StudyBuddyColors.warmPaper,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: StudyBuddyColors.outlineWarm, width: 1.8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: softBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 18, color: accent),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: StudyBuddyColors.inkSecondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w900,
              color: StudyBuddyColors.inkPrimary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtext,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: StudyBuddyColors.inkSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWeeklyChartCard(LearningReportSummary report) {
    return Container(
      key: const ValueKey<String>('parent_report_weekly_chart_card'),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: StudyBuddyColors.warmPaper,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: StudyBuddyColors.outlineWarm, width: 2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Expanded(
                child: Text(
                  '近 7 天学习时长与正确率趋势',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                    color: StudyBuddyColors.inkPrimary,
                  ),
                ),
              ),
              _buildLegendDot(
                color: StudyBuddyColors.forestEmerald,
                label: '学习分钟',
              ),
              const SizedBox(width: 12),
              _buildLegendDot(
                color: StudyBuddyColors.starlightGold,
                label: '正确率%',
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 210,
            width: double.infinity,
            child: CustomPaint(
              key: const ValueKey<String>('parent_report_weekly_chart'),
              painter: WeeklyStudyChartPainter(days: report.last7Days),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLegendDot({required Color color, required String label}) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: StudyBuddyColors.inkSecondary,
          ),
        ),
      ],
    );
  }

  Widget _buildStreakAndRestCard(StreakReportSummary streak) {
    const allMilestones = <int>[3, 7, 14, 30];

    return Container(
      key: const ValueKey<String>('parent_report_streak_section'),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: StudyBuddyColors.warmPaper,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: StudyBuddyColors.outlineWarm, width: 2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(
                Icons.calendar_month_rounded,
                color: StudyBuddyColors.forestEmerald,
                size: 22,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  '连续打卡与温和休息卡',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                    color: StudyBuddyColors.inkPrimary,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: streak.checkedInToday
                      ? StudyBuddyColors.forestSoft
                      : StudyBuddyColors.softParchment,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  streak.checkedInToday ? '今日已签到' : '今日待学习',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: streak.checkedInToday
                        ? StudyBuddyColors.forestDeep
                        : StudyBuddyColors.inkSecondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: <Widget>[
              Expanded(
                child: _buildMiniStatTile(
                  label: '当前连胜',
                  value: '${streak.currentStreak} 天',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildMiniStatTile(
                  label: '历史最长',
                  value: '${streak.longestStreak} 天',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildMiniStatTile(
                  label: '本月休息卡',
                  value: '${streak.restCardsRemaining}/${streak.restCardQuota} 张',
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            '累计签到 ${streak.checkedInDatesCount} 天 · 休息卡温和守护 ${streak.restCardUsedDatesCount} 天',
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: StudyBuddyColors.inkSecondary,
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            '打卡里程碑',
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: StudyBuddyColors.inkPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (final days in allMilestones)
                _buildMilestoneChip(
                  days: days,
                  reached: streak.claimedMilestones.contains(days) ||
                      streak.longestStreak >= days,
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMiniStatTile({required String label, required String value}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: StudyBuddyColors.creamCanvas,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: StudyBuddyColors.outlineWarm, width: 1.4),
      ),
      child: Column(
        children: <Widget>[
          Text(
            value,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w900,
              color: StudyBuddyColors.inkPrimary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: StudyBuddyColors.inkSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMilestoneChip({required int days, required bool reached}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: reached
            ? StudyBuddyColors.starlightSoft
            : StudyBuddyColors.softParchment,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: reached
              ? StudyBuddyColors.starlightGold
              : StudyBuddyColors.outlineWarm,
          width: 1.5,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(
            reached ? Icons.workspace_premium_rounded : Icons.flag_outlined,
            size: 16,
            color: reached
                ? StudyBuddyColors.starlightDeep
                : StudyBuddyColors.inkSecondary,
          ),
          const SizedBox(width: 4),
          Text(
            '$days 天',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: reached
                  ? StudyBuddyColors.inkPrimary
                  : StudyBuddyColors.inkSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSubjectMasterySection(List<SubjectMasterySummary> subjects) {
    return Container(
      key: const ValueKey<String>('parent_report_subject_mastery_section'),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: StudyBuddyColors.warmPaper,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: StudyBuddyColors.outlineWarm, width: 2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Row(
            children: <Widget>[
              Icon(
                Icons.grid_view_rounded,
                color: StudyBuddyColors.forestEmerald,
                size: 22,
              ),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  '分学科知识点掌握度热力条',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                    color: StudyBuddyColors.inkPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 10,
            runSpacing: 6,
            children: <Widget>[
              _buildLegendDot(
                color: StudyBuddyColors.forestEmerald,
                label: '已掌握 ≥80%',
              ),
              _buildLegendDot(
                color: StudyBuddyColors.starlightGold,
                label: '成长中 50–79%',
              ),
              _buildLegendDot(
                color: StudyBuddyColors.warmCoral,
                label: '待巩固 <50%',
              ),
              _buildLegendDot(
                color: StudyBuddyColors.warmSand,
                label: '未开始',
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (subjects.isEmpty)
            const Text(
              '暂未加载到启蒙学科知识点记录。',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: StudyBuddyColors.inkSecondary,
              ),
            )
          else
            for (var i = 0; i < subjects.length; i++) ...<Widget>[
              _buildSubjectHeatCard(subjects[i]),
              if (i < subjects.length - 1) const SizedBox(height: 12),
            ],
        ],
      ),
    );
  }

  Widget _buildSubjectHeatCard(SubjectMasterySummary summary) {
    final meta = CurriculumMetadataStyle.subjectMeta(summary.subject);
    final avgPct = summary.averageMasteryScore.round();

    return Container(
      key: ValueKey<String>('parent_report_subject_${summary.subject}'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: StudyBuddyColors.creamCanvas,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: StudyBuddyColors.outlineWarm, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(meta.icon, size: 20, color: meta.accentColor),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  meta.label,
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w900,
                    color: StudyBuddyColors.inkPrimary,
                  ),
                ),
              ),
              Text(
                '均分 $avgPct% · 已练 ${summary.practicedKpCount}/${summary.totalKpCount}',
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: StudyBuddyColors.inkSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          // Segmented heatbar across all KPs in this subject
          if (summary.kpItems.isNotEmpty) ...<Widget>[
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: SizedBox(
                height: 12,
                child: Row(
                  children: <Widget>[
                    for (var i = 0; i < summary.kpItems.length; i++) ...<Widget>[
                      Expanded(
                        child: ColoredBox(
                          color: _heatColor(summary.kpItems[i].heatBand),
                        ),
                      ),
                      if (i < summary.kpItems.length - 1)
                        const SizedBox(width: 2),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            for (final kp in summary.kpItems)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _buildKpRow(kp),
              ),
          ] else
            const Text(
              '当前已安装内容包中暂无该学科知识点。',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: StudyBuddyColors.inkSecondary,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildKpRow(KpMasteryItemSummary kp) {
    final bandColor = _heatColor(kp.heatBand);
    final pct = kp.masteryScore.round();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: bandColor,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                kp.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: StudyBuddyColors.inkPrimary,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              kp.isPracticed
                  ? '$pct%（${kp.correctCount}/${kp.attempts}）'
                  : '未开始',
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: StudyBuddyColors.inkSecondary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: (kp.masteryScore / 100.0).clamp(0.0, 1.0),
            minHeight: 7,
            backgroundColor: StudyBuddyColors.softParchment,
            valueColor: AlwaysStoppedAnimation<Color>(bandColor),
          ),
        ),
      ],
    );
  }

  Color _heatColor(MasteryHeatBand band) {
    switch (band) {
      case MasteryHeatBand.mastered:
        return StudyBuddyColors.forestEmerald;
      case MasteryHeatBand.growing:
        return StudyBuddyColors.starlightGold;
      case MasteryHeatBand.needsFocus:
        return StudyBuddyColors.warmCoral;
      case MasteryHeatBand.notStarted:
        return StudyBuddyColors.warmSand;
    }
  }

  Widget _buildMistakeInsightsSection(MistakeAnalyticsSummary mistakes) {
    final insights = mistakes.topErrorTags.isNotEmpty
        ? mistakes.topErrorTags
        : mistakes.allTimeTopErrorTags;

    return Container(
      key: const ValueKey<String>('parent_report_mistakes_section'),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: StudyBuddyColors.warmPaper,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: StudyBuddyColors.outlineWarm, width: 2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Row(
            children: <Widget>[
              Icon(
                Icons.troubleshoot_rounded,
                color: StudyBuddyColors.warmCoral,
                size: 22,
              ),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  '错题统计与高频错因 Top 3',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                    color: StudyBuddyColors.inkPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              Expanded(
                child: _buildMistakeStatChip(
                  label: '待清雾',
                  count: mistakes.activeCount,
                  bg: StudyBuddyColors.coralSoft,
                  fg: StudyBuddyColors.coralDeep,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildMistakeStatChip(
                  label: '今日到期',
                  count: mistakes.dueCount,
                  bg: StudyBuddyColors.starlightSoft,
                  fg: StudyBuddyColors.starlightDeep,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildMistakeStatChip(
                  label: '已掌握',
                  count: mistakes.resolvedCount,
                  bg: StudyBuddyColors.forestSoft,
                  fg: StudyBuddyColors.forestDeep,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (insights.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: StudyBuddyColors.forestSoft,
                borderRadius: BorderRadius.circular(18),
              ),
              child: const Row(
                children: <Widget>[
                  Icon(
                    Icons.emoji_events_rounded,
                    color: StudyBuddyColors.forestEmerald,
                  ),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      '太棒啦！目前还没有高频错因积累，继续保持轻松复习节奏吧。',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: StudyBuddyColors.forestDeep,
                      ),
                    ),
                  ),
                ],
              ),
            )
          else
            for (var i = 0; i < insights.length; i++) ...<Widget>[
              _buildErrorInsightCard(rank: i + 1, insight: insights[i]),
              if (i < insights.length - 1) const SizedBox(height: 10),
            ],
        ],
      ),
    );
  }

  Widget _buildMistakeStatChip({
    required String label,
    required int count,
    required Color bg,
    required Color fg,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: <Widget>[
          Text(
            '$count',
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w900,
              color: fg,
            ),
          ),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorInsightCard({
    required int rank,
    required ErrorTagInsight insight,
  }) {
    final displayTitle =
        CurriculumMetadataStyle.errorTagLabel(insight.errorTag);

    return Container(
      key: ValueKey<String>('parent_report_error_tag_${insight.errorTag}'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: StudyBuddyColors.creamCanvas,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: StudyBuddyColors.outlineWarm, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: StudyBuddyColors.coralSoft,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  'Top $rank',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                    color: StudyBuddyColors.coralDeep,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  displayTitle,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: StudyBuddyColors.inkPrimary,
                  ),
                ),
              ),
              Text(
                '${insight.count} 次',
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w900,
                  color: StudyBuddyColors.coralDeep,
                ),
              ),
            ],
          ),
          if (insight.misconception != null &&
              insight.misconception!.trim().isNotEmpty) ...<Widget>[
            const SizedBox(height: 6),
            Text(
              '常见误区：${insight.misconception}',
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: StudyBuddyColors.inkSecondary,
              ),
            ),
          ],
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Icon(
                Icons.lightbulb_outline_rounded,
                size: 16,
                color: StudyBuddyColors.forestEmerald,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '补救建议：${insight.remediationTip}',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: StudyBuddyColors.forestDeep,
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
