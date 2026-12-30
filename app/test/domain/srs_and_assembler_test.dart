import 'package:flutter_test/flutter_test.dart';
import 'package:study_buddy/content_engine/content_engine.dart';
import 'package:study_buddy/domain/dungeon/dungeon.dart';
import 'package:study_buddy/domain/models/models.dart';
import 'package:study_buddy/domain/pack_models/pack_models.dart';
import 'package:study_buddy/domain/srs/srs.dart';

const _dayMs = SrsScheduler.kMsPerDay;
const _voice = VoiceScript(
  text: '测试',
  locale: 'zh-CN',
  speed: 'slow',
  audioStatus: 'tts_only',
);

QuestionItem _makeQuestion({
  required String id,
  required String gameplayType,
  String subject = 'math',
  int difficulty = 1,
}) {
  return QuestionItem(
    questionId: id,
    kpIds: <String>['sh54.g1.s1.$subject.u01.kp01'],
    grade: 1,
    semester: 's1',
    subject: subject,
    scenarios: const <String>['mistake_review'],
    gameplayType: gameplayType,
    difficulty: difficulty,
    cognitiveLevel: 'apply',
    estimatedSeconds: 30,
    prompt: const QuestionPrompt(text: '测试题', voiceScript: _voice),
    interaction: const QuestionInteraction(),
    answer: const QuestionAnswer(
      value: 'A',
      explanationForKid: '答对啦',
      explanationVoice: _voice,
    ),
    hintLadder: const <HintStep>[],
    errorDiagnosis: const <ErrorDiagnosis>[],
    rewards: const QuestionRewards(baseXp: 15, masteryWeight: 1.0),
    tags: const <String>['测试'],
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const scheduler = SrsScheduler();
  const assembler = MistakeDungeonAssembler();
  late LoadedContentPack pack;

  setUpAll(() async {
    final repo = PackRepository(assetSource: FlutterPackAssetSource());
    pack = await repo.loadBuiltinPack();
  });

  group('SrsScheduler (5-stage +1/3/7/14/30d progression, reset, tag dedup)', () {
    test('creates initial stage 0 (+1 day) and advances across 5 stages to resolved_at',
        () {
      const t0 = 1000 * _dayMs;

      var record = scheduler.createOnWrong(
        profileId: 'p1',
        questionId: 'q.g1s1.math.u01_kp01_001',
        kpId: 'sh54.g1.s1.math.u01.kp01',
        wrongAnswerJson: '["T3"]',
        errorTags: const <String>['counting_off_by_one', 'counting_off_by_one'],
        nowMs: t0,
      );
      expect(record.srsStage, 0);
      expect(record.nextReviewAt, t0 + 1 * _dayMs);
      expect(record.resolvedAt, isNull);
      expect(record.errorTags, <String>['counting_off_by_one']);
      expect(scheduler.isDue(record, t0), isFalse);
      expect(scheduler.isDue(record, t0 + 1 * _dayMs), isTrue);

      // Review 1 correct -> stage 1 (+3 days)
      const t1 = t0 + 1 * _dayMs;
      record = scheduler.onReviewCorrect(existing: record, nowMs: t1);
      expect(record.srsStage, 1);
      expect(record.nextReviewAt, t1 + 3 * _dayMs);
      expect(record.resolvedAt, isNull);

      // Review 2 correct -> stage 2 (+7 days)
      const t2 = t1 + 3 * _dayMs;
      record = scheduler.onReviewCorrect(existing: record, nowMs: t2);
      expect(record.srsStage, 2);
      expect(record.nextReviewAt, t2 + 7 * _dayMs);
      expect(record.resolvedAt, isNull);

      // Review 3 correct -> stage 3 (+14 days)
      const t3 = t2 + 7 * _dayMs;
      record = scheduler.onReviewCorrect(existing: record, nowMs: t3);
      expect(record.srsStage, 3);
      expect(record.nextReviewAt, t3 + 14 * _dayMs);
      expect(record.resolvedAt, isNull);

      // Review 4 correct -> stage 4 (+30 days)
      const t4 = t3 + 14 * _dayMs;
      record = scheduler.onReviewCorrect(existing: record, nowMs: t4);
      expect(record.srsStage, 4);
      expect(record.nextReviewAt, t4 + 30 * _dayMs);
      expect(record.resolvedAt, isNull);

      // Review 5 correct -> stage 5 & resolvedAt set!
      const t5 = t4 + 30 * _dayMs;
      record = scheduler.onReviewCorrect(existing: record, nowMs: t5);
      expect(record.srsStage, 5);
      expect(record.resolvedAt, t5);
      expect(scheduler.isResolved(record), isTrue);
      expect(scheduler.isDue(record, t5 + 100 * _dayMs), isFalse);
    });

    test('resets back to stage 0 (+1 day), clears resolvedAt, and deduplicates merged error_tags on wrong review',
        () {
      const t0 = 500 * _dayMs;
      const existing = MistakeRecord(
        id: 7,
        profileId: 'p1',
        questionId: 'q.g1s1.math.u01_kp01_001',
        kpId: 'sh54.g1.s1.math.u01.kp01',
        wrongAnswerJson: '["T3"]',
        errorTags: <String>['counting_off_by_one'],
        srsStage: 2,
        nextReviewAt: t0,
        resolvedAt: null,
        createdAt: t0 - 10 * _dayMs,
      );

      final reset = scheduler.onReviewWrong(
        existing: existing,
        wrongAnswerJson: '["T5"]',
        newErrorTags: const <String>[
          'make_ten_split_error',
          'counting_off_by_one',
        ],
        nowMs: t0,
      );
      expect(reset.id, 7);
      expect(reset.srsStage, 0);
      expect(reset.nextReviewAt, t0 + 1 * _dayMs);
      expect(reset.resolvedAt, isNull);
      expect(reset.wrongAnswerJson, '["T5"]');
      expect(
        reset.errorTags,
        <String>['counting_off_by_one', 'make_ten_split_error'],
      );
    });

    test('aggregates high-frequency error tags deterministically', () {
      final mistakes = <MistakeRecord>[
        const MistakeRecord(
          id: 1,
          profileId: 'p1',
          questionId: 'q1',
          kpId: 'kp1',
          wrongAnswerJson: '"A"',
          errorTags: <String>['counting_off_by_one', 'make_ten_split_error'],
          srsStage: 0,
          nextReviewAt: 100,
          createdAt: 10,
        ),
        const MistakeRecord(
          id: 2,
          profileId: 'p1',
          questionId: 'q2',
          kpId: 'kp1',
          wrongAnswerJson: '"B"',
          errorTags: <String>['counting_off_by_one'],
          srsStage: 1,
          nextReviewAt: 200,
          createdAt: 20,
        ),
        const MistakeRecord(
          id: 3,
          profileId: 'p1',
          questionId: 'q3',
          kpId: 'kp1',
          wrongAnswerJson: '"C"',
          errorTags: <String>['resolved_tag'],
          srsStage: 5,
          nextReviewAt: 300,
          resolvedAt: 250,
          createdAt: 30,
        ),
      ];

      final top = scheduler.topErrorTags(mistakes);
      expect(top, hasLength(2));
      expect(top.first.key, 'counting_off_by_one');
      expect(top.first.value, 2);
      expect(top.last.key, 'make_ten_split_error');
      expect(top.last.value, 1);
    });
  });

  group('MistakeDungeonAssembler (GameModeCompat, due-first backfill, interleaving, zero-mistake warmup)',
      () {
    test('filters incompatible gameplay types for magic_kitchen while all-subject station keeps all 11 types',
        () {
      final mistDungeon = pack.dungeonsById['dng.g1s1.math.u01_mistake_mist']!;
      const nowMs = 200 * _dayMs;

      // Chinese matching_pairs + Math fill_blank_tiles + Math single_choice_visual
      final mistakes = <MistakeRecord>[
        const MistakeRecord(
          id: 1,
          profileId: 'p1',
          questionId: 'q.g1s1.chinese.u01_kp01_001', // matching_pairs (incompatible with magic_kitchen)
          kpId: 'sh54.g1.s1.chinese.u01.kp01',
          wrongAnswerJson: '{}',
          errorTags: <String>['similar_char_confusion'],
          srsStage: 0,
          nextReviewAt: nowMs - _dayMs,
          createdAt: nowMs - 2 * _dayMs,
        ),
        const MistakeRecord(
          id: 2,
          profileId: 'p1',
          questionId: 'q.g1s1.math.u01_kp01_001', // fill_blank_tiles (compatible)
          kpId: 'sh54.g1.s1.math.u01.kp01',
          wrongAnswerJson: '["T3"]',
          errorTags: <String>['counting_off_by_one'],
          srsStage: 0,
          nextReviewAt: nowMs + _dayMs, // not yet due (same-day pending backfill!)
          createdAt: nowMs,
        ),
        const MistakeRecord(
          id: 3,
          profileId: 'p1',
          questionId: 'q.g1s1.math.u01_kp02_001', // single_choice_visual (compatible)
          kpId: 'sh54.g1.s1.math.u01.kp02',
          wrongAnswerJson: '"A"',
          errorTags: <String>['counting_off_by_one'],
          srsStage: 0,
          nextReviewAt: nowMs - 1000, // due!
          createdAt: nowMs - _dayMs,
        ),
      ];

      final kitchenResult = assembler.assembleForDungeon(
        dungeon: mistDungeon,
        mistakes: mistakes,
        questionsById: pack.questionsById,
        nowMs: nowMs,
        warmupFallbackPool: pack.questions,
      );
      expect(kitchenResult.isMistCleared, isFalse);
      expect(kitchenResult.totalAssembled, 2);
      expect(kitchenResult.dueCount, 1);
      expect(kitchenResult.pendingFillCount, 1);
      expect(kitchenResult.skippedIncompatibleCount, 1);
      expect(
        kitchenResult.questions.map((q) => q.questionId),
        containsAll(<String>[
          'q.g1s1.math.u01_kp02_001',
          'q.g1s1.math.u01_kp01_001',
        ]),
      );

      // All-subject Mistake Station includes Chinese matching_pairs + both Math items!
      final stationResult = assembler.assembleForAllActiveMistakes(
        mistakes: mistakes,
        questionsById: pack.questionsById,
        nowMs: nowMs,
        warmupFallbackPool: pack.questions,
      );
      expect(stationResult.totalAssembled, 3);
      expect(stationResult.dueCount, 2);
      expect(stationResult.pendingFillCount, 1);
      expect(stationResult.skippedIncompatibleCount, 0);
      expect(
        stationResult.questions.map((q) => q.questionId),
        contains('q.g1s1.chinese.u01_kp01_001'),
      );
    });

    test('caps at 5-8 questions (due first, then pending) and interleaves gameplay_type to avoid adjacent duplicates',
        () {
      const nowMs = 300 * _dayMs;
      final syntheticPool = <String, QuestionItem>{
        'q1': _makeQuestion(id: 'q1', gameplayType: 'fill_blank_tiles'),
        'q2': _makeQuestion(id: 'q2', gameplayType: 'fill_blank_tiles'),
        'q3': _makeQuestion(id: 'q3', gameplayType: 'fill_blank_tiles'),
        'q4': _makeQuestion(id: 'q4', gameplayType: 'fill_blank_tiles'),
        'q5': _makeQuestion(id: 'q5', gameplayType: 'single_choice_visual'),
        'q6': _makeQuestion(id: 'q6', gameplayType: 'single_choice_visual'),
        'q7': _makeQuestion(id: 'q7', gameplayType: 'true_false_visual'),
        'q8': _makeQuestion(id: 'q8', gameplayType: 'step_by_step_guided'),
        'q9': _makeQuestion(id: 'q9', gameplayType: 'multi_choice_visual'),
        'q10': _makeQuestion(id: 'q10', gameplayType: 'sorting_buckets'),
      };

      // 6 due mistakes (q1..q6) + 4 pending mistakes (q7..q10)
      final mistakes = <MistakeRecord>[
        for (var i = 1; i <= 6; i++)
          MistakeRecord(
            id: i,
            profileId: 'p1',
            questionId: 'q$i',
            kpId: 'sh54.g1.s1.math.u01.kp01',
            wrongAnswerJson: '"X"',
            srsStage: 0,
            nextReviewAt: nowMs - (10 - i) * 1000,
            createdAt: nowMs - _dayMs,
          ),
        for (var i = 7; i <= 10; i++)
          MistakeRecord(
            id: i,
            profileId: 'p1',
            questionId: 'q$i',
            kpId: 'sh54.g1.s1.math.u01.kp01',
            wrongAnswerJson: '"X"',
            srsStage: 0,
            nextReviewAt: nowMs + i * 1000,
            createdAt: nowMs,
          ),
      ];

      final res = assembler.assemble(
        gameModeKind: 'magic_kitchen',
        mistakes: mistakes,
        questionsById: syntheticPool,
        nowMs: nowMs,
        minQuestions: 5,
        maxQuestions: 8,
      );

      expect(res.totalAssembled, 8);
      expect(res.dueCount, 6);
      expect(res.pendingFillCount, 2);

      // Verify zero adjacent duplicate gameplay_types!
      for (var i = 1; i < res.questions.length; i++) {
        expect(
          res.questions[i].gameplayType,
          isNot(res.questions[i - 1].gameplayType),
          reason:
              'Adjacent questions at ${i - 1} & $i should interleave gameplay types',
        );
      }
    });

    test('returns isMistCleared == true with compatible warmup questions when zero active mistakes exist',
        () {
      final mistDungeon = pack.dungeonsById['dng.g1s1.math.u01_mistake_mist']!;
      const nowMs = 500 * _dayMs;

      // Only a resolved mistake exists -> treated as zero active mistakes.
      final mistakes = <MistakeRecord>[
        const MistakeRecord(
          id: 99,
          profileId: 'p1',
          questionId: 'q.g1s1.math.u01_kp01_001',
          kpId: 'sh54.g1.s1.math.u01.kp01',
          wrongAnswerJson: '["T3"]',
          srsStage: 5,
          nextReviewAt: nowMs + 30 * _dayMs,
          resolvedAt: nowMs - _dayMs,
          createdAt: nowMs - 60 * _dayMs,
        ),
      ];

      final res = assembler.assembleForDungeon(
        dungeon: mistDungeon,
        mistakes: mistakes,
        questionsById: pack.questionsById,
        nowMs: nowMs,
        warmupFallbackPool: pack.questions,
      );

      expect(res.isMistCleared, isTrue);
      expect(res.questions, isEmpty);
      expect(res.warmupQuestions, isNotEmpty);
      expect(res.warmupQuestions.length, lessThanOrEqualTo(3));
      for (final q in res.warmupQuestions) {
        expect(
          GameModeCompat.isCompatible('magic_kitchen', q.gameplayType),
          isTrue,
        );
      }
    });
  });
}
