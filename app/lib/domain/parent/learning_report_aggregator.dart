import '../models/domain_entities.dart';
import '../pack_models/curriculum_models.dart';
import '../pack_models/question_models.dart';
import '../quests/date_key_utils.dart';
import '../quests/streak_engine.dart';
import '../srs/srs_scheduler.dart';

/// Qualitative mastery heat band for parent-facing knowledge point heatbars.
enum MasteryHeatBand {
  notStarted,
  needsFocus,
  growing,
  mastered,
}

/// Per-knowledge-point mastery item inside a subject report.
class KpMasteryItemSummary {
  const KpMasteryItemSummary({
    required this.kpId,
    required this.title,
    required this.kidFriendlyTitle,
    required this.unitTitle,
    required this.masteryScore,
    required this.attempts,
    required this.correctCount,
    required this.heatBand,
    this.lastPracticedAt,
    this.isFromUninstalledPack = false,
  });

  final String kpId;
  final String title;
  final String kidFriendlyTitle;
  final String unitTitle;
  final double masteryScore;
  final int attempts;
  final int correctCount;
  final MasteryHeatBand heatBand;
  final int? lastPracticedAt;

  /// True when this persisted `kp_mastery` row belongs to an external `.sbp`
  /// content pack that is not currently installed.
  final bool isFromUninstalledPack;

  double get accuracyRate => attempts <= 0 ? 0.0 : correctCount / attempts;
  bool get isPracticed => attempts > 0;
  bool get isMastered => heatBand == MasteryHeatBand.mastered;
}

/// Aggregated mastery heat distribution for a single subject.
class SubjectMasterySummary {
  const SubjectMasterySummary({
    required this.subject,
    required this.averageMasteryScore,
    required this.practicedAverageMasteryScore,
    required this.totalKpCount,
    required this.practicedKpCount,
    required this.masteredKpCount,
    required this.kpItems,
  });

  final String subject;

  /// Mean mastery score (`0..100`) across all KPs in this subject.
  final double averageMasteryScore;

  /// Mean mastery score (`0..100`) across KPs with `attempts > 0`.
  final double practicedAverageMasteryScore;

  final int totalKpCount;
  final int practicedKpCount;
  final int masteredKpCount;
  final List<KpMasteryItemSummary> kpItems;
}

/// High-frequency error tag insight with localized remediation guidance from pack data.
class ErrorTagInsight {
  const ErrorTagInsight({
    required this.errorTag,
    required this.count,
    this.misconception,
    required this.remediationTip,
    this.recommendedMaterialId,
  });

  final String errorTag;
  final int count;
  final String? misconception;
  final String remediationTip;
  final String? recommendedMaterialId;
}

/// Mistake backlog, resolution progress, and top-3 error diagnostics.
class MistakeAnalyticsSummary {
  const MistakeAnalyticsSummary({
    required this.activeCount,
    required this.dueCount,
    required this.resolvedCount,
    required this.topErrorTags,
    required this.allTimeTopErrorTags,
  });

  final int activeCount;
  final int dueCount;
  final int resolvedCount;
  final List<ErrorTagInsight> topErrorTags;
  final List<ErrorTagInsight> allTimeTopErrorTags;

  int get totalCount => activeCount + resolvedCount;
}

/// Single local calendar day study summary in the trailing 7-day chart.
class DailyStudyMetric {
  const DailyStudyMetric({
    required this.dateKey,
    required this.sessionCount,
    required this.totalDurationSec,
    required this.studyMinutes,
    required this.displayMinutes,
    required this.totalQuestions,
    required this.correctQuestions,
    required this.averageCorrectRate,
    required this.xpEarned,
    required this.stardustEarned,
    this.videoLessonDurationSec = 0,
    this.videoLessonSessionCount = 0,
  });

  final String dateKey;
  final int sessionCount;
  final int totalDurationSec;

  /// Exact duration in minutes (`totalDurationSec / 60.0`).
  final double studyMinutes;

  /// Rounded display minutes (`0` when no activity, otherwise `>= 1`).
  final int displayMinutes;

  final int totalQuestions;
  final int correctQuestions;

  /// Weighted accuracy (`0.0..1.0`) for all sessions on this date.
  final double averageCorrectRate;

  final int xpEarned;
  final int stardustEarned;

  /// Subset of [totalDurationSec] attributed to `video_lesson` sessions.
  final int videoLessonDurationSec;

  /// Subset of [sessionCount] attributed to `video_lesson` sessions.
  final int videoLessonSessionCount;

  bool get hasActivity => sessionCount > 0;
}

/// Parent-friendly streak & gentle rest-card overview.
class StreakReportSummary {
  const StreakReportSummary({
    required this.currentStreak,
    required this.longestStreak,
    required this.restCardsRemaining,
    required this.restCardQuota,
    this.lastCheckinDateKey,
    required this.checkedInToday,
    required this.checkedInDatesCount,
    required this.restCardUsedDatesCount,
    required this.claimedMilestones,
  });

  final int currentStreak;
  final int longestStreak;
  final int restCardsRemaining;
  final int restCardQuota;
  final String? lastCheckinDateKey;
  final bool checkedInToday;
  final int checkedInDatesCount;
  final int restCardUsedDatesCount;
  final List<int> claimedMilestones;
}

/// Full offline learning report rendered in `/parent`.
class LearningReportSummary {
  const LearningReportSummary({
    required this.generatedForDateKey,
    required this.subjectSummaries,
    required this.mistakeSummary,
    required this.last7Days,
    required this.last7DaysTotalMinutes,
    required this.last7DaysSessionCount,
    required this.last7DaysAverageCorrectRate,
    required this.streakSummary,
    this.last7DaysVideoLessonMinutes = 0.0,
    this.last7DaysVideoLessonSessionCount = 0,
  });

  final String generatedForDateKey;
  final List<SubjectMasterySummary> subjectSummaries;
  final MistakeAnalyticsSummary mistakeSummary;
  final List<DailyStudyMetric> last7Days;
  final double last7DaysTotalMinutes;
  final int last7DaysSessionCount;
  final double last7DaysAverageCorrectRate;
  final StreakReportSummary streakSummary;
  final double last7DaysVideoLessonMinutes;
  final int last7DaysVideoLessonSessionCount;

  Map<String, SubjectMasterySummary> get subjectSummariesByKey =>
      Map<String, SubjectMasterySummary>.unmodifiable(
        <String, SubjectMasterySummary>{
          for (final s in subjectSummaries) s.subject: s,
        },
      );
}

/// Pure-Dart offline learning analytics aggregator for the Parent Hub report.
///
/// Zero Flutter/IO/network dependencies; derives all knowledge point titles and
/// error-tag remediation guidance declaratively from loaded pack models.
class LearningReportAggregator {
  const LearningReportAggregator({
    SrsScheduler? srsScheduler,
  }) : _srsScheduler = srsScheduler ?? const SrsScheduler();

  static const List<String> kCanonicalSubjectOrder = <String>[
    'chinese',
    'math',
    'english',
    'literacy',
  ];

  static const double kNeedsFocusThreshold = 50.0;
  static const double kMasteredThreshold = 80.0;
  static const int kTopErrorTagLimit = 3;
  static const int kTrailingDaysWindow = 7;

  static const String _kDefaultRemediationTip =
      '建议在错题迷雾副本和导学卡中再练一次，放慢节奏一步步检查哦。';

  final SrsScheduler _srsScheduler;

  /// Aggregates multi-subject mastery heat, mistake backlog & top-3 error tags,
  /// trailing 7-day local study duration/accuracy metrics, and streak summary.
  LearningReportSummary aggregate({
    required List<CurriculumUnit> units,
    required List<QuestionItem> questions,
    required List<KpMasteryRecord> kpMasteryRecords,
    required List<MistakeRecord> mistakes,
    required List<SessionLogRecord> sessionLogs,
    StreakStateRecord? streakState,
    required DateTime localNow,
    int? nowMs,
    List<String>? enabledSubjects,
    bool activeOnlyTopErrorTags = true,
  }) {
    final effectiveNowMs = nowMs ?? localNow.millisecondsSinceEpoch;
    final todayKey = LocalDateKeys.formatDateKey(localNow);
    final monthKey = LocalDateKeys.formatMonthKey(localNow);

    final subjectSummaries = _aggregateSubjectMastery(
      units: units,
      kpMasteryRecords: kpMasteryRecords,
      enabledSubjects: enabledSubjects,
    );

    final mistakeSummary = _aggregateMistakes(
      mistakes: mistakes,
      questions: questions,
      nowMs: effectiveNowMs,
      activeOnlyTopErrorTags: activeOnlyTopErrorTags,
    );

    final dailyMetrics = _aggregateTrailing7Days(
      sessionLogs: sessionLogs,
      localNow: localNow,
    );

    var total7dSec = 0;
    var total7dSessions = 0;
    var total7dVideoSec = 0;
    var total7dVideoSessions = 0;
    var total7dQuestions = 0;
    var total7dCorrect = 0;
    var unweightedRateSum = 0.0;
    var unweightedRateSessions = 0;

    for (final day in dailyMetrics) {
      total7dSec += day.totalDurationSec;
      total7dSessions += day.sessionCount;
      total7dVideoSec += day.videoLessonDurationSec;
      total7dVideoSessions += day.videoLessonSessionCount;
      total7dQuestions += day.totalQuestions;
      total7dCorrect += day.correctQuestions;
      if (day.sessionCount > 0 && day.totalQuestions == 0) {
        unweightedRateSum += day.averageCorrectRate * day.sessionCount;
        unweightedRateSessions += day.sessionCount;
      }
    }

    final avg7dRate = total7dQuestions > 0
        ? (total7dCorrect / total7dQuestions).clamp(0.0, 1.0)
        : (unweightedRateSessions > 0
            ? (unweightedRateSum / unweightedRateSessions).clamp(0.0, 1.0)
            : 0.0);

    final streakSummary = _aggregateStreak(
      streakState: streakState,
      todayKey: todayKey,
      monthKey: monthKey,
    );

    return LearningReportSummary(
      generatedForDateKey: todayKey,
      subjectSummaries: subjectSummaries,
      mistakeSummary: mistakeSummary,
      last7Days: dailyMetrics,
      last7DaysTotalMinutes: total7dSec / 60.0,
      last7DaysSessionCount: total7dSessions,
      last7DaysAverageCorrectRate: avg7dRate,
      streakSummary: streakSummary,
      last7DaysVideoLessonMinutes: total7dVideoSec / 60.0,
      last7DaysVideoLessonSessionCount: total7dVideoSessions,
    );
  }

  List<SubjectMasterySummary> _aggregateSubjectMastery({
    required List<CurriculumUnit> units,
    required List<KpMasteryRecord> kpMasteryRecords,
    List<String>? enabledSubjects,
  }) {
    final masteryByKpId = <String, KpMasteryRecord>{
      for (final r in kpMasteryRecords) r.kpId: r,
    };

    final itemsBySubject = <String, List<KpMasteryItemSummary>>{};
    final knownKpIds = <String>{};

    // 1. Walk curriculum units in order so all pack KPs appear with friendly titles.
    final sortedUnits = List<CurriculumUnit>.from(units)
      ..sort((a, b) {
        final byGrade = a.grade.compareTo(b.grade);
        if (byGrade != 0) {
          return byGrade;
        }
        final byOrder = a.order.compareTo(b.order);
        return byOrder != 0 ? byOrder : a.unitId.compareTo(b.unitId);
      });

    for (final unit in sortedUnits) {
      final bucket =
          itemsBySubject.putIfAbsent(unit.subject, () => <KpMasteryItemSummary>[]);
      final sortedKps = List<KnowledgePoint>.from(unit.knowledgePoints)
        ..sort((a, b) => a.order.compareTo(b.order));
      for (final kp in sortedKps) {
        knownKpIds.add(kp.kpId);
        final record = masteryByKpId[kp.kpId];
        final score = (record?.masteryScore ?? 0.0).clamp(0.0, 100.0);
        final attempts = record?.attempts ?? 0;
        final correct = record?.correctCount ?? 0;
        bucket.add(
          KpMasteryItemSummary(
            kpId: kp.kpId,
            title: kp.title,
            kidFriendlyTitle: kp.kidFriendlyTitle,
            unitTitle: unit.title,
            masteryScore: score,
            attempts: attempts,
            correctCount: correct,
            heatBand: _classifyHeatBand(score: score, attempts: attempts),
            lastPracticedAt: record?.lastPracticedAt,
          ),
        );
      }
    }

    // 2. Gracefully include persisted kp_mastery records belonging to
    // uninstalled external packs so historical learning progress never crashes
    // the parent report and displays a friendly Chinese fallback label.
    final unknownRecords = kpMasteryRecords
        .where((r) => !knownKpIds.contains(r.kpId))
        .toList()
      ..sort((a, b) => a.kpId.compareTo(b.kpId));

    for (final record in unknownRecords) {
      final inferredSubject = _inferSubjectFromKpId(record.kpId);
      final bucket = itemsBySubject.putIfAbsent(
        inferredSubject,
        () => <KpMasteryItemSummary>[],
      );
      final rawScore = record.masteryScore.isFinite ? record.masteryScore : 0.0;
      final score = rawScore.clamp(0.0, 100.0);
      final safeAttempts = record.attempts < 0 ? 0 : record.attempts;
      final safeCorrect = record.correctCount < 0
          ? 0
          : (record.correctCount > safeAttempts
              ? safeAttempts
              : record.correctCount);
      final fallback = _buildUninstalledKpFallbackLabels(
        kpId: record.kpId,
        inferredSubject: inferredSubject,
      );
      bucket.add(
        KpMasteryItemSummary(
          kpId: record.kpId,
          title: fallback.title,
          kidFriendlyTitle: fallback.kidFriendlyTitle,
          unitTitle: fallback.unitTitle,
          masteryScore: score,
          attempts: safeAttempts,
          correctCount: safeCorrect,
          heatBand: _classifyHeatBand(score: score, attempts: safeAttempts),
          lastPracticedAt: record.lastPracticedAt,
          isFromUninstalledPack: true,
        ),
      );
    }

    // Determine ordered subject keys.
    final allowedSet = enabledSubjects == null || enabledSubjects.isEmpty
        ? null
        : enabledSubjects.toSet();
    final subjectKeys = <String>[];
    for (final subject in kCanonicalSubjectOrder) {
      if (allowedSet != null && !allowedSet.contains(subject)) {
        continue;
      }
      if (itemsBySubject.containsKey(subject) || allowedSet != null) {
        subjectKeys.add(subject);
      }
    }
    final extras = itemsBySubject.keys
        .where((s) => !kCanonicalSubjectOrder.contains(s))
        .toList()
      ..sort();
    for (final extra in extras) {
      if (allowedSet == null || allowedSet.contains(extra)) {
        subjectKeys.add(extra);
      }
    }

    return List<SubjectMasterySummary>.unmodifiable(<SubjectMasterySummary>[
      for (final subject in subjectKeys)
        _buildSubjectSummary(
          subject: subject,
          items: itemsBySubject[subject] ?? const <KpMasteryItemSummary>[],
        ),
    ]);
  }

  SubjectMasterySummary _buildSubjectSummary({
    required String subject,
    required List<KpMasteryItemSummary> items,
  }) {
    final total = items.length;
    var sumAll = 0.0;
    var sumPracticed = 0.0;
    var practicedCount = 0;
    var masteredCount = 0;

    for (final item in items) {
      sumAll += item.masteryScore;
      if (item.isPracticed) {
        practicedCount += 1;
        sumPracticed += item.masteryScore;
      }
      if (item.isMastered) {
        masteredCount += 1;
      }
    }

    return SubjectMasterySummary(
      subject: subject,
      averageMasteryScore: total == 0 ? 0.0 : sumAll / total,
      practicedAverageMasteryScore:
          practicedCount == 0 ? 0.0 : sumPracticed / practicedCount,
      totalKpCount: total,
      practicedKpCount: practicedCount,
      masteredKpCount: masteredCount,
      kpItems: List<KpMasteryItemSummary>.unmodifiable(items),
    );
  }

  MistakeAnalyticsSummary _aggregateMistakes({
    required List<MistakeRecord> mistakes,
    required List<QuestionItem> questions,
    required int nowMs,
    required bool activeOnlyTopErrorTags,
  }) {
    var activeCount = 0;
    var dueCount = 0;
    var resolvedCount = 0;

    for (final m in mistakes) {
      if (_srsScheduler.isResolved(m)) {
        resolvedCount += 1;
      } else {
        activeCount += 1;
        if (_srsScheduler.isDue(m, nowMs)) {
          dueCount += 1;
        }
      }
    }

    // Build lookup table `error_tag -> ErrorDiagnosis` from loaded pack questions.
    final diagnosisByTag = <String, ErrorDiagnosis>{};
    for (final q in questions) {
      for (final diag in q.errorDiagnosis) {
        diagnosisByTag.putIfAbsent(diag.errorTag.trim(), () => diag);
      }
    }

    List<ErrorTagInsight> mapEntries(List<MapEntry<String, int>> entries) {
      return List<ErrorTagInsight>.unmodifiable(<ErrorTagInsight>[
        for (final entry in entries)
          ErrorTagInsight(
            errorTag: entry.key,
            count: entry.value,
            misconception: diagnosisByTag[entry.key]?.misconception,
            remediationTip: diagnosisByTag[entry.key]?.remediationTip ??
                _kDefaultRemediationTip,
            recommendedMaterialId:
                diagnosisByTag[entry.key]?.recommendedMaterialId,
          ),
      ]);
    }

    final topActiveEntries = _srsScheduler.topErrorTags(
      mistakes,
      activeOnly: activeOnlyTopErrorTags,
      limit: kTopErrorTagLimit,
    );
    final allTimeEntries = _srsScheduler.topErrorTags(
      mistakes,
      activeOnly: false,
      limit: kTopErrorTagLimit,
    );

    return MistakeAnalyticsSummary(
      activeCount: activeCount,
      dueCount: dueCount,
      resolvedCount: resolvedCount,
      topErrorTags: mapEntries(topActiveEntries),
      allTimeTopErrorTags: mapEntries(allTimeEntries),
    );
  }

  List<DailyStudyMetric> _aggregateTrailing7Days({
    required List<SessionLogRecord> sessionLogs,
    required DateTime localNow,
  }) {
    final dateKeys = LocalDateKeys.trailingDateKeys(
      localNow,
      days: kTrailingDaysWindow,
    );
    final logsByDate = <String, List<SessionLogRecord>>{
      for (final key in dateKeys) key: <SessionLogRecord>[],
    };

    for (final log in sessionLogs) {
      final key = LocalDateKeys.dateKeyFromEpochMs(log.createdAt);
      final bucket = logsByDate[key];
      if (bucket != null) {
        bucket.add(log);
      }
    }

    return List<DailyStudyMetric>.unmodifiable(<DailyStudyMetric>[
      for (final key in dateKeys) _buildDailyMetric(key, logsByDate[key]!),
    ]);
  }

  DailyStudyMetric _buildDailyMetric(
    String dateKey,
    List<SessionLogRecord> logs,
  ) {
    var totalSec = 0;
    var videoLessonSec = 0;
    var videoLessonCount = 0;
    var totalQuestions = 0;
    var correctQuestions = 0;
    var xp = 0;
    var stardust = 0;
    var rateSum = 0.0;

    for (final log in logs) {
      final safeDur = log.durationSec < 0 ? 0 : log.durationSec;
      totalSec += safeDur;
      if (log.scenarioType == 'video_lesson') {
        videoLessonSec += safeDur;
        videoLessonCount += 1;
      }
      totalQuestions += log.totalCount < 0 ? 0 : log.totalCount;
      correctQuestions += log.correctCount < 0 ? 0 : log.correctCount;
      xp += log.xpEarned < 0 ? 0 : log.xpEarned;
      stardust += log.stardustEarned < 0 ? 0 : log.stardustEarned;
      final safeRate =
          log.correctRate.isFinite ? log.correctRate.clamp(0.0, 1.0) : 0.0;
      rateSum += safeRate;
    }

    final double avgRate;
    if (totalQuestions > 0) {
      avgRate = (correctQuestions / totalQuestions).clamp(0.0, 1.0);
    } else if (logs.isNotEmpty) {
      avgRate = (rateSum / logs.length).clamp(0.0, 1.0);
    } else {
      avgRate = 0.0;
    }

    final studyMinutes = totalSec / 60.0;
    final rounded = studyMinutes.round();
    final displayMinutes = totalSec == 0 ? 0 : (rounded < 1 ? 1 : rounded);

    return DailyStudyMetric(
      dateKey: dateKey,
      sessionCount: logs.length,
      totalDurationSec: totalSec,
      studyMinutes: studyMinutes,
      displayMinutes: displayMinutes,
      totalQuestions: totalQuestions,
      correctQuestions: correctQuestions,
      averageCorrectRate: avgRate,
      xpEarned: xp,
      stardustEarned: stardust,
      videoLessonDurationSec: videoLessonSec,
      videoLessonSessionCount: videoLessonCount,
    );
  }

  StreakReportSummary _aggregateStreak({
    required StreakStateRecord? streakState,
    required String todayKey,
    required String monthKey,
  }) {
    if (streakState == null) {
      return const StreakReportSummary(
        currentStreak: 0,
        longestStreak: 0,
        restCardsRemaining: StreakEngine.kMonthlyRestCardQuota,
        restCardQuota: StreakEngine.kMonthlyRestCardQuota,
        lastCheckinDateKey: null,
        checkedInToday: false,
        checkedInDatesCount: 0,
        restCardUsedDatesCount: 0,
        claimedMilestones: <int>[],
      );
    }

    final refreshedRestCards = streakState.restCardMonthKey != monthKey
        ? StreakEngine.kMonthlyRestCardQuota
        : streakState.restCardsRemaining
            .clamp(0, StreakEngine.kMonthlyRestCardQuota);

    return StreakReportSummary(
      currentStreak: streakState.currentStreak,
      longestStreak: streakState.longestStreak,
      restCardsRemaining: refreshedRestCards,
      restCardQuota: StreakEngine.kMonthlyRestCardQuota,
      lastCheckinDateKey: streakState.lastCheckinDateKey,
      checkedInToday: streakState.lastCheckinDateKey == todayKey,
      checkedInDatesCount: streakState.checkedInDates.length,
      restCardUsedDatesCount: streakState.restCardUsedDates.length,
      claimedMilestones: List<int>.unmodifiable(streakState.claimedMilestones),
    );
  }

  MasteryHeatBand _classifyHeatBand({
    required double score,
    required int attempts,
  }) {
    if (attempts <= 0 && score <= 0.0) {
      return MasteryHeatBand.notStarted;
    }
    if (score >= kMasteredThreshold) {
      return MasteryHeatBand.mastered;
    }
    if (score >= kNeedsFocusThreshold) {
      return MasteryHeatBand.growing;
    }
    return MasteryHeatBand.needsFocus;
  }

  String _inferSubjectFromKpId(String kpId) {
    // Canonical format: sh54.g1.s1.<subject>.u01.kp01
    final parts = kpId.trim().toLowerCase().split('.');
    if (parts.length >= 4 && kCanonicalSubjectOrder.contains(parts[3])) {
      return parts[3];
    }
    for (final token in parts) {
      if (kCanonicalSubjectOrder.contains(token)) {
        return token;
      }
    }
    return 'other';
  }

  ({String title, String kidFriendlyTitle, String unitTitle})
      _buildUninstalledKpFallbackLabels({
    required String kpId,
    required String inferredSubject,
  }) {
    final trimmed = kpId.trim();
    final parts = trimmed.split('.');
    const subjectLabels = <String, String>{
      'chinese': '语文',
      'math': '数学',
      'english': '英语',
      'literacy': '综合素养',
      'other': '扩展学科',
    };
    const gradeLabels = <String, String>{
      'g1': '一年级',
      'g2': '二年级',
      'g3': '三年级',
      'g4': '四年级',
      'g5': '五年级',
    };
    const semesterLabels = <String, String>{
      's1': '上册',
      's2': '下册',
      'all': '通识',
    };

    final subjectName = subjectLabels[inferredSubject] ?? '扩展学科';
    if (parts.length >= 6 && parts[0].toLowerCase() == 'sh54') {
      final gradeLabel = gradeLabels[parts[1].toLowerCase()] ?? parts[1];
      final semLabel = semesterLabels[parts[2].toLowerCase()] ?? '';
      final unitNum = parts[4].toLowerCase().replaceFirst('u', '');
      final kpNum = parts[5].toLowerCase().replaceFirst('kp', '');
      return (
        title: '已卸载内容包 · $gradeLabel$semLabel 第$unitNum单元 知识点$kpNum',
        kidFriendlyTitle: '历史记录（$gradeLabel$semLabel $subjectName）',
        unitTitle: '已卸载外部内容包',
      );
    }

    final displayId = trimmed.isEmpty ? '未知知识点' : trimmed;
    return (
      title: '已卸载内容包 · $displayId',
      kidFriendlyTitle: '历史学习记录（$subjectName）',
      unitTitle: '已卸载外部内容包',
    );
  }
}
