import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:study_buddy/domain/models/models.dart';
import 'package:study_buddy/domain/pack_models/pack_models.dart';
import 'package:study_buddy/domain/parent/parent.dart';

List<CurriculumUnit> _sampleUnits() {
  const mastery = MasteryCriteria(
    minAccuracy: 0.8,
    minAttempts: 3,
    recommendedReviewDays: <int>[1, 3, 7],
  );
  return const <CurriculumUnit>[
    CurriculumUnit(
      unitId: 'sh54.g1.s1.math.u01',
      grade: 1,
      semester: 's1',
      subject: 'math',
      order: 1,
      title: '10 以内的数与加减法',
      textbookVariant: 'hujiao_2024rev',
      themeStory: '橡果森林',
      estimatedMinutes: 15,
      knowledgePoints: <KnowledgePoint>[
        KnowledgePoint(
          kpId: 'sh54.g1.s1.math.u01.kp01',
          order: 1,
          title: '数的分与合',
          kidFriendlyTitle: '松果分一分',
          summary: '分与合',
          learningObjectives: <String>['掌握 10 以内分合'],
          prerequisites: <String>[],
          targetScenarios: <String>['consolidation'],
          masteryCriteria: mastery,
          tags: <String>['math'],
        ),
        KnowledgePoint(
          kpId: 'sh54.g1.s1.math.u01.kp02',
          order: 2,
          title: '10 以内加减法',
          kidFriendlyTitle: '数字桥算一算',
          summary: '加减法',
          learningObjectives: <String>['熟练口算'],
          prerequisites: <String>[],
          targetScenarios: <String>['consolidation'],
          masteryCriteria: mastery,
          tags: <String>['math'],
        ),
      ],
    ),
    CurriculumUnit(
      unitId: 'sh54.g1.s1.chinese.u01',
      grade: 1,
      semester: 's1',
      subject: 'chinese',
      order: 1,
      title: '象形识字与拼音',
      textbookVariant: 'tongbian_54',
      themeStory: '汉字小桥',
      estimatedMinutes: 12,
      knowledgePoints: <KnowledgePoint>[
        KnowledgePoint(
          kpId: 'sh54.g1.s1.chinese.u01.kp01',
          order: 1,
          title: '日月水火象形字',
          kidFriendlyTitle: '看图认汉字',
          summary: '识字',
          learningObjectives: <String>['认读象形字'],
          prerequisites: <String>[],
          targetScenarios: <String>['consolidation'],
          masteryCriteria: mastery,
          tags: <String>['chinese'],
        ),
      ],
    ),
    CurriculumUnit(
      unitId: 'sh54.g1.s1.english.u01',
      grade: 1,
      semester: 's1',
      subject: 'english',
      order: 1,
      title: 'Hello & Colors',
      textbookVariant: 'hujiao_oxford_2024rev',
      themeStory: '彩虹打招呼',
      estimatedMinutes: 10,
      knowledgePoints: <KnowledgePoint>[
        KnowledgePoint(
          kpId: 'sh54.g1.s1.english.u01.kp01',
          order: 1,
          title: '日常问候与颜色词',
          kidFriendlyTitle: '英语打招呼',
          summary: '英语听说',
          learningObjectives: <String>['听辨问候语'],
          prerequisites: <String>[],
          targetScenarios: <String>['consolidation'],
          masteryCriteria: mastery,
          tags: <String>['english'],
        ),
      ],
    ),
  ];
}

List<QuestionItem> _sampleQuestionsWithDiagnosis() {
  const voice = VoiceScript(text: '请作答', locale: 'zh-CN');
  return const <QuestionItem>[
    QuestionItem(
      questionId: 'q.g1s1.math.u01_kp01_001',
      kpIds: <String>['sh54.g1.s1.math.u01.kp01'],
      grade: 1,
      semester: 's1',
      subject: 'math',
      scenarios: <String>['consolidation'],
      gameplayType: 'single_choice',
      difficulty: 1,
      cognitiveLevel: 'understand',
      estimatedSeconds: 20,
      prompt: QuestionPrompt(text: '3 + 5 = ?', voiceScript: voice),
      interaction: QuestionInteraction(),
      answer: QuestionAnswer(
        value: '8',
        explanationForKid: '3 加 5 等于 8',
        explanationVoice: voice,
      ),
      hintLadder: <HintStep>[],
      errorDiagnosis: <ErrorDiagnosis>[
        ErrorDiagnosis(
          errorTag: 'counting_off_by_one',
          misconception: '数数多算或少算 1 个',
          kidFeedback: '再慢慢指着数一遍哦',
          remediationTip: '用手指点数或画小圆点辅助核对数量，避免跳数漏数。',
          recommendedMaterialId: 'mat.g1s1.math.u01_add10_preview',
        ),
        ErrorDiagnosis(
          errorTag: 'sign_confusion_add_sub',
          misconception: '加号和减号看反了',
          kidFeedback: '先看清中间的符号再算哦',
          remediationTip: '做题前先用手指圈出 + 或 - 符号，再判断变多还是变少。',
        ),
      ],
      rewards: QuestionRewards(baseXp: 15, masteryWeight: 1.0),
      tags: <String>['math'],
    ),
  ];
}

void main() {
  group('ParentGateService', () {
    test(
        'hashes 4-digit PIN with random salt in sha256\$<salt>\$<digest> format and verifies in constant time',
        () {
      final gate = ParentGateService(random: Random(42));
      final hash1 = gate.hashPin('2580');
      final hash2 = gate.hashPin('2580');

      expect(hash1, startsWith('sha256\$'));
      final parts = hash1.split(r'$');
      expect(parts, hasLength(3));
      expect(parts[0], 'sha256');
      expect(parts[1].length, 32);
      expect(parts[2].length, 64);
      // Distinct random salts yield completely different digests for same PIN.
      expect(hash1, isNot(equals(hash2)));
      expect(hash1, isNot(contains('2580')));

      expect(gate.hasConfiguredPin(hash1), isTrue);
      expect(gate.verifyPin(inputPin: '2580', storedPinHash: hash1), isTrue);
      expect(gate.verifyPin(inputPin: '2580', storedPinHash: hash2), isTrue);
      expect(gate.verifyPin(inputPin: '1111', storedPinHash: hash1), isFalse);
      expect(gate.verifyPin(inputPin: '258', storedPinHash: hash1), isFalse);
      expect(gate.verifyPin(inputPin: '25800', storedPinHash: hash1), isFalse);
      expect(gate.verifyPin(inputPin: 'abcd', storedPinHash: hash1), isFalse);
      expect(gate.verifyPin(inputPin: '2580', storedPinHash: null), isFalse);
      expect(
        gate.verifyPin(inputPin: '2580', storedPinHash: 'plain:2580'),
        isFalse,
      );

      expect(() => gate.hashPin('123'), throwsArgumentError);
      expect(() => gate.hashPin('12a4'), throwsArgumentError);
    });

    test('resolves PIN vs math fallback cleanly including forgotPin flow', () {
      final gate = ParentGateService(random: Random(7));
      final hash = gate.hashPin('4321');
      final withPin = ParentSettingsRecord(
        profileId: 'p1',
        pinHash: hash,
        updatedAt: 1000,
      );
      const withoutPin = ParentSettingsRecord(
        profileId: 'p1',
        pinHash: null,
        updatedAt: 1000,
      );

      expect(
        gate.resolveChallengeMode(withPin),
        ParentGateChallengeMode.pin,
      );
      expect(
        gate.resolveChallengeMode(withPin, forgotPin: true),
        ParentGateChallengeMode.mathFallback,
      );
      expect(
        gate.resolveChallengeMode(withoutPin),
        ParentGateChallengeMode.mathFallback,
      );
      expect(
        gate.resolveChallengeMode(null),
        ParentGateChallengeMode.mathFallback,
      );
    });

    test(
        'generates deterministic two-digit multiplication and exact integer division challenges',
        () {
      final gateA = ParentGateService(random: Random(2026));
      final gateB = ParentGateService(random: Random(2026));

      final c1 = gateA.generateMathChallenge();
      final c2 = gateB.generateMathChallenge();
      expect(c1, equals(c2));

      for (var i = 0; i < 50; i++) {
        final mult = gateA.generateMathChallenge(
          operation: ParentMathOperation.multiplication,
        );
        expect(mult.leftOperand, inInclusiveRange(12, 29));
        expect(mult.rightOperand, inInclusiveRange(4, 9));
        expect(mult.expectedAnswer, mult.leftOperand * mult.rightOperand);
        expect(mult.promptText, '${mult.leftOperand} × ${mult.rightOperand} = ?');
        expect(
          gateA.verifyMathChallenge(mult, '  ${mult.expectedAnswer}  '),
          isTrue,
        );
        expect(
          gateA.verifyMathChallenge(mult, '${mult.expectedAnswer - 1}'),
          isFalse,
        );
        expect(gateA.verifyMathChallenge(mult, 'abc'), isFalse);

        final div = gateA.generateMathChallenge(
          operation: ParentMathOperation.division,
        );
        expect(div.leftOperand, inInclusiveRange(42, 99));
        expect(div.rightOperand, inInclusiveRange(3, 9));
        expect(div.leftOperand % div.rightOperand, 0);
        expect(div.expectedAnswer, div.leftOperand ~/ div.rightOperand);
        expect(div.expectedAnswer, greaterThanOrEqualTo(11));
        expect(div.promptText, '${div.leftOperand} ÷ ${div.rightOperand} = ?');
        expect(
          gateA.verifyMathChallenge(div, '${div.expectedAnswer}'),
          isTrue,
        );
      }
    });
  });

  group('LearningReportAggregator', () {
    const aggregator = LearningReportAggregator();
    final units = _sampleUnits();
    final questions = _sampleQuestionsWithDiagnosis();
    final localNow = DateTime(2026, 12, 30, 18, 0);
    final nowMs = localNow.millisecondsSinceEpoch;

    test(
        'aggregates multi-subject mastery heat, mistake Top-3 error tags, last 7 days duration/accuracy, and streak summary',
        () {
      final kpRecords = <KpMasteryRecord>[
        KpMasteryRecord(
          profileId: 'p1',
          kpId: 'sh54.g1.s1.math.u01.kp01',
          masteryScore: 90.0,
          attempts: 5,
          correctCount: 5,
          lastPracticedAt: nowMs - 3600000,
        ),
        KpMasteryRecord(
          profileId: 'p1',
          kpId: 'sh54.g1.s1.math.u01.kp02',
          masteryScore: 40.0,
          attempts: 4,
          correctCount: 2,
          lastPracticedAt: nowMs - 7200000,
        ),
        KpMasteryRecord(
          profileId: 'p1',
          kpId: 'sh54.g1.s1.chinese.u01.kp01',
          masteryScore: 65.0,
          attempts: 3,
          correctCount: 2,
          lastPracticedAt: nowMs - 86400000,
        ),
      ];

      final mistakes = <MistakeRecord>[
        MistakeRecord(
          id: 1,
          profileId: 'p1',
          questionId: 'q1',
          kpId: 'sh54.g1.s1.math.u01.kp02',
          wrongAnswerJson: '"7"',
          errorTags: const <String>['counting_off_by_one'],
          srsStage: 0,
          nextReviewAt: nowMs - 1000, // due
          createdAt: nowMs - 90000000,
        ),
        MistakeRecord(
          id: 2,
          profileId: 'p1',
          questionId: 'q2',
          kpId: 'sh54.g1.s1.math.u01.kp02',
          wrongAnswerJson: '"6"',
          errorTags: const <String>['counting_off_by_one', 'sign_confusion_add_sub'],
          srsStage: 1,
          nextReviewAt: nowMs + 86400000, // not due yet
          createdAt: nowMs - 50000000,
        ),
        MistakeRecord(
          id: 3,
          profileId: 'p1',
          questionId: 'q3',
          kpId: 'sh54.g1.s1.math.u01.kp01',
          wrongAnswerJson: '"2"',
          errorTags: const <String>['counting_off_by_one', 'careless_tap'],
          srsStage: 0,
          nextReviewAt: nowMs - 500, // due
          createdAt: nowMs - 40000000,
        ),
        MistakeRecord(
          id: 4,
          profileId: 'p1',
          questionId: 'q4',
          kpId: 'sh54.g1.s1.chinese.u01.kp01',
          wrongAnswerJson: '"B"',
          errorTags: const <String>['sign_confusion_add_sub', 'rare_tag'],
          srsStage: 2,
          nextReviewAt: nowMs + 100000,
          createdAt: nowMs - 30000000,
        ),
        MistakeRecord(
          id: 5,
          profileId: 'p1',
          questionId: 'q5',
          kpId: 'sh54.g1.s1.math.u01.kp01',
          wrongAnswerJson: '"4"',
          errorTags: const <String>['old_resolved_tag'],
          srsStage: 5,
          nextReviewAt: nowMs + 2592000000,
          resolvedAt: nowMs - 10000,
          createdAt: nowMs - 500000000,
        ),
      ];

      int tsForDay(int year, int month, int day, int hour) =>
          DateTime(year, month, day, hour, 0).millisecondsSinceEpoch;

      final sessionLogs = <SessionLogRecord>[
        // Outside 7-day window (2026-12-20) -> MUST be excluded from last7Days!
        SessionLogRecord(
          id: 1,
          profileId: 'p1',
          dungeonId: 'dng.old',
          scenarioType: 'consolidation',
          subject: 'math',
          durationSec: 600,
          correctCount: 5,
          totalCount: 5,
          correctRate: 1.0,
          hintsUsed: 0,
          starsEarned: 3,
          xpEarned: 50,
          stardustEarned: 20,
          createdAt: tsForDay(2026, 12, 20, 10),
        ),
        // 2026-12-24 (start of 7-day window): 3 min, 4/5 = 0.8
        SessionLogRecord(
          id: 2,
          profileId: 'p1',
          dungeonId: 'dng.1',
          scenarioType: 'consolidation',
          subject: 'math',
          durationSec: 180,
          correctCount: 4,
          totalCount: 5,
          correctRate: 0.8,
          hintsUsed: 0,
          starsEarned: 2,
          xpEarned: 40,
          stardustEarned: 15,
          createdAt: tsForDay(2026, 12, 24, 15),
        ),
        // 2026-12-29: two sessions -> 120s + 240s = 360s (6 min), (3+7)/(4+8) = 10/12
        SessionLogRecord(
          id: 3,
          profileId: 'p1',
          dungeonId: 'dng.2',
          scenarioType: 'preview',
          subject: 'chinese',
          durationSec: 120,
          correctCount: 3,
          totalCount: 4,
          correctRate: 0.75,
          hintsUsed: 1,
          starsEarned: 2,
          xpEarned: 30,
          stardustEarned: 10,
          createdAt: tsForDay(2026, 12, 29, 9),
        ),
        SessionLogRecord(
          id: 4,
          profileId: 'p1',
          dungeonId: 'dng.3',
          scenarioType: 'consolidation',
          subject: 'math',
          durationSec: 240,
          correctCount: 7,
          totalCount: 8,
          correctRate: 0.875,
          hintsUsed: 0,
          starsEarned: 3,
          xpEarned: 60,
          stardustEarned: 20,
          createdAt: tsForDay(2026, 12, 29, 17),
        ),
        // 2026-12-30 (today): 300s (5 min), 3/3 = 1.0
        SessionLogRecord(
          id: 5,
          profileId: 'p1',
          dungeonId: 'dng.4',
          scenarioType: 'mistake_review',
          subject: 'math',
          durationSec: 300,
          correctCount: 3,
          totalCount: 3,
          correctRate: 1.0,
          hintsUsed: 0,
          starsEarned: 3,
          xpEarned: 45,
          stardustEarned: 15,
          createdAt: tsForDay(2026, 12, 30, 17),
        ),
      ];

      final streak = StreakStateRecord(
        profileId: 'p1',
        currentStreak: 6,
        longestStreak: 11,
        lastCheckinDateKey: '2026-12-30',
        restCardMonthKey: '2026-12',
        restCardsRemaining: 1,
        checkedInDates: const <String>['2026-12-28', '2026-12-29', '2026-12-30'],
        restCardUsedDates: const <String>['2026-12-27'],
        claimedMilestones: const <int>[3],
        updatedAt: nowMs,
      );

      final report = aggregator.aggregate(
        units: units,
        questions: questions,
        kpMasteryRecords: kpRecords,
        mistakes: mistakes,
        sessionLogs: sessionLogs,
        streakState: streak,
        localNow: localNow,
        nowMs: nowMs,
      );

      expect(report.generatedForDateKey, '2026-12-30');

      // 1) Multi-subject mastery heat
      final bySubject = report.subjectSummariesByKey;
      expect(bySubject.keys, containsAll(<String>['chinese', 'math', 'english']));

      final math = bySubject['math']!;
      expect(math.totalKpCount, 2);
      expect(math.practicedKpCount, 2);
      expect(math.masteredKpCount, 1);
      expect(math.averageMasteryScore, closeTo(65.0, 0.001));
      expect(math.kpItems[0].heatBand, MasteryHeatBand.mastered);
      expect(math.kpItems[0].title, '数的分与合');
      expect(math.kpItems[1].heatBand, MasteryHeatBand.needsFocus);

      final chinese = bySubject['chinese']!;
      expect(chinese.kpItems.first.heatBand, MasteryHeatBand.growing);

      final english = bySubject['english']!;
      expect(english.practicedKpCount, 0);
      expect(english.kpItems.first.heatBand, MasteryHeatBand.notStarted);

      // 2) Mistake analytics & Top-3 error tags with remediation tips
      expect(report.mistakeSummary.activeCount, 4);
      expect(report.mistakeSummary.dueCount, 2);
      expect(report.mistakeSummary.resolvedCount, 1);
      expect(report.mistakeSummary.totalCount, 5);
      expect(report.mistakeSummary.topErrorTags, hasLength(3));
      expect(report.mistakeSummary.topErrorTags[0].errorTag, 'counting_off_by_one');
      expect(report.mistakeSummary.topErrorTags[0].count, 3);
      expect(
        report.mistakeSummary.topErrorTags[0].remediationTip,
        contains('画小圆点'),
      );
      expect(
        report.mistakeSummary.topErrorTags[0].recommendedMaterialId,
        'mat.g1s1.math.u01_add10_preview',
      );
      expect(
        report.mistakeSummary.topErrorTags[1].errorTag,
        'sign_confusion_add_sub',
      );
      expect(report.mistakeSummary.topErrorTags[1].count, 2);
      // Tie-break between careless_tap (1) and rare_tag (1) -> alphabetical 'careless_tap'
      expect(report.mistakeSummary.topErrorTags[2].errorTag, 'careless_tap');
      expect(report.mistakeSummary.topErrorTags[2].count, 1);
      expect(report.mistakeSummary.topErrorTags[2].remediationTip, isNotEmpty);

      // 3) Trailing 7 days local date window (`2026-12-24` .. `2026-12-30`)
      expect(report.last7Days, hasLength(7));
      expect(report.last7Days.first.dateKey, '2026-12-24');
      expect(report.last7Days.last.dateKey, '2026-12-30');
      expect(report.last7Days[0].studyMinutes, closeTo(3.0, 0.001));
      expect(report.last7Days[0].averageCorrectRate, closeTo(0.8, 0.001));
      expect(report.last7Days[1].sessionCount, 0); // 12-25 idle
      expect(report.last7Days[5].dateKey, '2026-12-29');
      expect(report.last7Days[5].sessionCount, 2);
      expect(report.last7Days[5].studyMinutes, closeTo(6.0, 0.001));
      expect(
        report.last7Days[5].averageCorrectRate,
        closeTo(10 / 12, 0.001),
      );
      expect(report.last7Days[6].studyMinutes, closeTo(5.0, 0.001));
      expect(report.last7Days[6].averageCorrectRate, closeTo(1.0, 0.001));

      // Total 7-day rollups exclude 2026-12-20 log: 3 + 6 + 5 = 14 min, 4 sessions, (4+10+3)/(5+12+3)=17/20=0.85
      expect(report.last7DaysTotalMinutes, closeTo(14.0, 0.001));
      expect(report.last7DaysSessionCount, 4);
      expect(report.last7DaysAverageCorrectRate, closeTo(0.85, 0.001));

      // 4) Streak summary
      expect(report.streakSummary.currentStreak, 6);
      expect(report.streakSummary.longestStreak, 11);
      expect(report.streakSummary.restCardsRemaining, 1);
      expect(report.streakSummary.checkedInToday, isTrue);
      expect(report.streakSummary.claimedMilestones, <int>[3]);
    });

    test('reflects refreshed 2 rest cards when streakState is from a previous month',
        () {
      final prevMonthStreak = const StreakStateRecord(
        profileId: 'p1',
        currentStreak: 4,
        longestStreak: 4,
        lastCheckinDateKey: '2026-12-31',
        restCardMonthKey: '2026-12',
        restCardsRemaining: 0,
        updatedAt: 1000,
      );

      final report = aggregator.aggregate(
        units: units,
        questions: questions,
        kpMasteryRecords: const <KpMasteryRecord>[],
        mistakes: const <MistakeRecord>[],
        sessionLogs: const <SessionLogRecord>[],
        streakState: prevMonthStreak,
        localNow: DateTime(2027, 1, 2, 10, 0),
      );

      expect(report.streakSummary.restCardsRemaining, 2);
      expect(report.streakSummary.checkedInToday, isFalse);
      expect(report.last7Days, hasLength(7));
      expect(report.last7DaysTotalMinutes, 0.0);
    });

    test(
        'includes video_lesson duration in 7-day metrics and gracefully renders uninstalled external pack kp_mastery',
        () {
      final todayTs = DateTime(2026, 12, 30, 16, 0).millisecondsSinceEpoch;
      final sessionLogs = <SessionLogRecord>[
        SessionLogRecord(
          id: 10,
          profileId: 'p1',
          dungeonId: 'dng.g1s1.math.u01_forest_bridge',
          scenarioType: 'consolidation',
          subject: 'math',
          durationSec: 180,
          correctCount: 4,
          totalCount: 5,
          correctRate: 0.8,
          hintsUsed: 0,
          starsEarned: 2,
          xpEarned: 40,
          stardustEarned: 15,
          createdAt: todayTs - 3600000,
        ),
        SessionLogRecord(
          id: 11,
          profileId: 'p1',
          dungeonId: 'vid.g1s1.math.u01_add10_story',
          scenarioType: 'video_lesson',
          subject: 'math',
          durationSec: 120,
          correctCount: 1,
          totalCount: 1,
          correctRate: 1.0,
          hintsUsed: 0,
          starsEarned: 3,
          xpEarned: 20,
          stardustEarned: 10,
          createdAt: todayTs,
        ),
        // Pure-watch video session without pause_check questions (totalCount=0).
        SessionLogRecord(
          id: 12,
          profileId: 'p1',
          dungeonId: 'vid.g2s1.math.u01_mul_story',
          scenarioType: 'video_lesson',
          subject: 'math',
          durationSec: 60,
          correctCount: 0,
          totalCount: 0,
          correctRate: 1.0,
          hintsUsed: 0,
          starsEarned: 0,
          xpEarned: 20,
          stardustEarned: 10,
          createdAt: todayTs + 1000,
        ),
      ];

      // Include historical kp_mastery records belonging to uninstalled external packs.
      final kpRecords = <KpMasteryRecord>[
        KpMasteryRecord(
          profileId: 'p1',
          kpId: 'sh54.g1.s1.math.u01.kp01',
          masteryScore: 88.0,
          attempts: 5,
          correctCount: 5,
          lastPracticedAt: todayTs,
        ),
        KpMasteryRecord(
          profileId: 'p1',
          kpId: 'sh54.g2.s1.math.u01.kp01',
          masteryScore: 72.0,
          attempts: 3,
          correctCount: 2,
          lastPracticedAt: todayTs - 10000,
        ),
        KpMasteryRecord(
          profileId: 'p1',
          kpId: 'legacy.custom.kp99',
          masteryScore: 55.0,
          attempts: 2,
          correctCount: 1,
          lastPracticedAt: todayTs - 20000,
        ),
      ];

      final report = aggregator.aggregate(
        units: units,
        questions: questions,
        kpMasteryRecords: kpRecords,
        mistakes: const <MistakeRecord>[],
        sessionLogs: sessionLogs,
        streakState: null,
        localNow: localNow,
        nowMs: nowMs,
      );

      // Total today = 180s + 120s + 60s = 360s = 6.0 min across 3 sessions (2 video_lesson).
      expect(report.last7DaysTotalMinutes, closeTo(6.0, 0.001));
      expect(report.last7DaysSessionCount, 3);
      expect(report.last7DaysVideoLessonMinutes, closeTo(3.0, 0.001));
      expect(report.last7DaysVideoLessonSessionCount, 2);
      // Accuracy weighted across 5 + 1 = 6 questions: (4 + 1) / 6.
      expect(report.last7DaysAverageCorrectRate, closeTo(5 / 6, 0.001));

      final todayMetric = report.last7Days.last;
      expect(todayMetric.totalDurationSec, 360);
      expect(todayMetric.videoLessonDurationSec, 180);
      expect(todayMetric.videoLessonSessionCount, 2);

      // Uninstalled canonical G2 math KP is gracefully categorized under math.
      final mathSummary = report.subjectSummariesByKey['math']!;
      expect(mathSummary.totalKpCount, 3); // 2 loaded G1 + 1 uninstalled G2
      final uninstalledMathKp = mathSummary.kpItems.firstWhere(
        (item) => item.kpId == 'sh54.g2.s1.math.u01.kp01',
      );
      expect(uninstalledMathKp.isFromUninstalledPack, isTrue);
      expect(uninstalledMathKp.title, contains('已卸载内容包'));
      expect(uninstalledMathKp.title, contains('二年级上册'));
      expect(uninstalledMathKp.unitTitle, '已卸载外部内容包');
      expect(uninstalledMathKp.heatBand, MasteryHeatBand.growing);
      expect(uninstalledMathKp.masteryScore, closeTo(72.0, 0.001));

      // Non-canonical unknown KP falls back safely under 'other' with readable label.
      final otherSummary = report.subjectSummariesByKey['other']!;
      expect(otherSummary.kpItems, hasLength(1));
      expect(otherSummary.kpItems.first.isFromUninstalledPack, isTrue);
      expect(otherSummary.kpItems.first.title, contains('legacy.custom.kp99'));
      expect(otherSummary.kpItems.first.unitTitle, '已卸载外部内容包');
    });
  });
}
