import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:study_buddy/content_engine/content_engine.dart';
import 'package:study_buddy/data/packs/external_pack_store.dart';
import 'package:study_buddy/data/packs/grade_library.dart';
import 'package:study_buddy/data/storage/web_local_game_store.dart';
import 'package:study_buddy/domain/dungeon/dungeon.dart';
import 'package:study_buddy/domain/models/models.dart';
import 'package:study_buddy/domain/pack_models/pack_models.dart';
import 'package:study_buddy/domain/video/video.dart';

/// Construct inputs the widgets can actually submit. Missing choices must
/// fail before reaching the evaluator, even if they appear in the answer key.
Object _choose(QuestionItem q) {
  final key = q.answer.value!;
  final ui = q.interaction;
  switch (q.gameplayType) {
    case 'multi_choice_visual':
      return ui.options
          .where((o) => (key as List).contains(o.id))
          .map((o) => o.id)
          .toList();
    case 'matching_pairs':
      return {
        for (final left in ui.pairs)
          left.leftId: ui.pairs
              .singleWhere((r) => r.rightId == (key as Map)[left.leftId])
              .rightId,
      };
    case 'sorting_buckets':
      return {
        for (final item in ui.bucketItems)
          item.itemId: ui.buckets
              .singleWhere((b) => b.bucketId == item.targetBucketId)
              .bucketId,
      };
    case 'ordering_sequence':
      final ids = (key as List).cast<String>();
      expect(ids.toSet(), ui.sequenceItems.map((e) => e.itemId).toSet());
      return ids;
    case 'fill_blank_tiles':
      return [
        for (final id in key as List)
          ui.tileBank.singleWhere((o) => o.id == id).id,
      ];
    case 'step_by_step_guided':
      return [
        for (final step in ui.steps)
          step.options.singleWhere((o) => o.id == step.correctOptionId).id,
      ];
    case 'spot_and_tap':
      return ui.hotspots
          .where((o) => (key as List).contains(o.hotspotId))
          .map((o) => o.hotspotId)
          .toList();
    case 'speak_repeat':
      expect(ui.targetUtterance!.text.trim(), isNotEmpty);
      return true;
    default:
      return ui.options.singleWhere((o) => o.id == key).id;
  }
}

void _play(LoadedContentPack pack, Set<String> seen) {
  const game = PlaySessionFsm();
  const theater = VideoLessonSessionFsm();
  for (final dungeon in pack.dungeons) {
    final questions = pack.questionsForDungeon(dungeon.dungeonId);
    final video = pack.videosById[dungeon.videoIds.single]!;
    final pause = video.pauseCheckScenes.single;
    expect(pause.pauseQuestionId, questions.first.questionId);
    var film = theater.start(lesson: video, localMp4Available: false);
    for (var i = 0; i <= film.scenes.length && !film.isCompleted; i++) {
      if (film.isPausedForCheck) {
        expect(film.activePauseQuestionId, questions.first.questionId);
        expect(theater.nextScene(film), same(film));
        final answer = _choose(questions.first);
        expect(
          game.evaluator.evaluate(questions.first, answer).isCorrect,
          isTrue,
        );
        film = theater.completePauseCheck(film, film.activePauseSceneId!);
      } else {
        film = theater.nextScene(film);
      }
    }
    expect(film.isCompleted, isTrue, reason: video.videoId);
    expect(film.completionResult!.pauseCheckCorrectCount, 1);
    var stage = game.start(
      dungeon: dungeon,
      questions: questions,
      previousClearCount: 0,
    );
    for (final question in questions) {
      final id = question.questionId;
      expect(seen.add(id), isTrue, reason: id);
      expect(stage.currentQuestion.questionId, id);
      final input = _choose(question);
      expect(
        game.evaluator.evaluate(question, null).isCorrect,
        isFalse,
        reason: id,
      );
      final steps = question.interaction.steps;
      if (steps.isNotEmpty) {
        for (final (i, option) in (input as List<String>).indexed) {
          stage = game.submitGuidedStep(
            stage,
            stepIndex: i,
            selectedOptionId: option,
          );
        }
      } else {
        stage = game.submitAnswer(stage, input);
      }
      expect(stage.phase, PlaySessionPhase.feedbackCorrect, reason: id);
      stage = game.advanceAfterCorrect(
        stage,
        profileId: 'local-player',
        existingMasteryByKpId: const {},
        nowMs: 120000,
      );
    }
    expect(stage.isCompleted, isTrue);
    final receipt = stage.settlement!;
    expect(receipt.starsEarned, 3, reason: dungeon.dungeonId);
    expect(receipt.firstAttemptCorrectCount, questions.length);
    expect(receipt.recordedMistakes, isEmpty);
    expect(receipt.updatedKpMastery.keys, containsAll(dungeon.kpIds));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final (previous, version, expectedQuestions, limitMiB) in const [
    (String.fromEnvironment('STUDY_BUDDY_PREVIOUS_LIBRARY'), '1.0.0', 720, 1),
    (String.fromEnvironment('STUDY_BUDDY_ALIGNED_LIBRARY'), '1.1.0', 2149, 2),
  ]) {
    if (previous.isEmpty) continue;
    test(
      'upgrade all five v$version archives without changing a previous answer, star or SRS record',
      () async {
        final catalogue = GradeLibrary();
        final editions = await catalogue.readIndex();
        final builtin = await PackRepository(
          assetSource: FlutterPackAssetSource(),
        ).loadBuiltinPack();
        final kv = InMemoryKeyValueBackend();
        final store = ExternalPackStoreWeb(kvBackend: kv);
        final db = WebLocalGameStore(backend: kv);
        const child = 'practice';
        final archived = <String, LoadedContentPack>{};
        for (final book in editions) {
          final prior = await store.importSbpBytes(
            bytes: await File('$previous/${book.file}').readAsBytes(),
            builtinPack: builtin,
            storage: db,
          );
          final original = prior.installedPack;
          expect(original.manifest.version, version);
          archived[book.packId] = original;
          final first = original.dungeons.first;
          final q = original.questionsForDungeon(first.dungeonId).first;
          await db.dungeons.upsertDungeonProgress(
            DungeonProgressRecord(
              profileId: child,
              dungeonId: first.dungeonId,
              unlocked: true,
              bestStars: 2,
              clearCount: 1,
            ),
          );
          await db.dungeons.insertMistake(
            MistakeRecord(
              profileId: child,
              questionId: q.questionId,
              kpId: q.kpIds.first,
              wrongAnswerJson: '"prior-choice"',
              srsStage: 2,
              nextReviewAt: 1500,
              createdAt: 1000,
            ),
          );
        }
        expect(
          kv.read(kWebExternalPacksNamespace)!.length,
          lessThan(limitMiB * 1024 * 1024),
        );
        final history = await db.dungeons.listMistakes(child);
        for (final book in editions) {
          await store.importSbpBytes(
            bytes: await catalogue.readVerified(book),
            builtinPack: builtin,
            storage: db,
          );
        }
        final next = WebLocalGameStore(backend: kv);
        final loaded = await ExternalPackStoreWeb(kvBackend: kv)
            .loadInstalledExternalPacks(builtinPack: builtin, storage: next);
        expect(loaded.loadedPacks, hasLength(5));
        expect(
          (await next.dungeons.listMistakes(child)).map((m) => m.toJson()),
          history.map((m) => m.toJson()),
        );
        var questions = 0;
        for (final pack in loaded.loadedPacks) {
          final old = archived[pack.packId]!;
          expect(pack.manifest.version, '1.2.0');
          expect(pack.units.length, greaterThan(old.units.length));
          expect(
            (await next.dungeons.getDungeonProgress(
              child,
              old.dungeons.first.dungeonId,
            ))!.bestStars,
            2,
          );
          for (final q in old.questions) {
            final current = pack.questionsById[q.questionId]!;
            expect(current.kpIds, q.kpIds);
            expect(current.prompt.text, q.prompt.text);
            expect(current.answer.value, q.answer.value);
            questions++;
          }
        }
        expect(questions, expectedQuestions);
      },
      timeout: const Timeout(Duration(minutes: 3)),
    );
  }
  test('Five bundled editions reopen together, every pause and challenge can finish', () async {
    final catalogue = GradeLibrary();
    final editions = await catalogue.readIndex();
    final builtin = await PackRepository(assetSource: FlutterPackAssetSource())
        .loadBuiltinPack();
    final kv = InMemoryKeyValueBackend();
    final store = ExternalPackStoreWeb(kvBackend: kv);
    final db = WebLocalGameStore(backend: kv);
    expect(editions.map((e) => e.units), [131, 130, 170, 161, 140]);
    expect(editions.map((e) => e.questions), [580, 576, 792, 742, 659]);
    for (final book in editions.reversed) {
      expect(book.schoolNotes, hasLength(2));
      expect(book.schoolNotes.first, startsWith('上册'));
      expect(book.schoolNotes.last, startsWith('下册'));
      expect(book.version, '1.2.0');
      final result = await store.importSbpBytes(
        bytes: await catalogue.readVerified(book),
        builtinPack: builtin,
        storage: db,
      );
      final pack = result.installedPack;
      expect(pack.manifest.dependencies, [builtin.packId]);
      expect(pack.units.length, book.units);
      expect(pack.videos.length, book.units);
      expect(pack.dungeons.length, book.units);
      expect(pack.questions.length, book.questions);
      expect(pack.questions.every((q) => q.grade == book.grade), isTrue);
      if (book.grade == 3) {
        final math = pack.units.where(
          (u) => u.semester == 's2' && u.subject == 'math',
        );
        expect(math, hasLength(25));
        expect(
          math.where((u) => u.textbookChapterRef!.startsWith('过渡目录')),
          hasLength(5),
        );
        expect(
          math.where((u) => u.textbookChapterRef!.startsWith('课外探索')),
          hasLength(8),
        );
      }
    }
    final raw = kv.read(kWebExternalPacksNamespace)!;
    // The two historical budgets are checked above. The expanded library
    // must fit in 2.5 Mi code units and use less than 1 Ki per question.
    final total = editions.fold<int>(0, (n, e) => n + e.questions);
    expect(raw.length, lessThan(total * 1024));
    expect(raw.length, lessThan(2560 * 1024));
    final stored = jsonDecode(raw) as Map<String, dynamic>;
    for (final book in editions) {
      final value = stored[book.packId] as Map<String, dynamic>;
      expect(
        base64Decode(value['sbp_base64'] as String),
        await catalogue.readVerified(book),
      );
      expect(
        jsonEncode(value).length,
        lessThan(4 * ((book.size + 2) ~/ 3) + 512),
      );
    }
    expect(db.exportSnapshotJson(), isNot(contains('sbp_base64')));
    final snapshot = await ExternalPackStoreWeb(kvBackend: kv)
        .loadInstalledExternalPacks(
          builtinPack: builtin,
          storage: WebLocalGameStore(backend: kv),
        );
    expect(snapshot.loadedPacks, hasLength(5));
    final seen = <String>{};
    final types = <String>{};
    final domains = <String>{};
    for (final pack in snapshot.loadedPacks) {
      for (final term in ['s1', 's2']) {
        final questions = pack.questions.where((q) => q.semester == term);
        expect(questions.map((q) => q.subject).toSet(), {
          'math',
          'chinese',
          'literacy',
          'english',
        });
        types.addAll(questions.map((q) => q.gameplayType));
        domains.addAll(
          questions.map((q) => q.literacyDomain).whereType<String>(),
        );
      }
      _play(pack, seen);
    }
    expect(seen, hasLength(editions.fold<int>(0, (n, e) => n + e.questions)));
    expect(types, kSupportedGameplayTypes);
    expect(domains, hasLength(7));
    const cinema = String.fromEnvironment('STUDY_BUDDY_CINEMA_SBP');
    if (cinema.isNotEmpty) {
      final film = await store.importSbpBytes(
        bytes: await File(cinema).readAsBytes(),
        builtinPack: builtin,
        storage: db,
      );
      expect(
        kv.read(kWebExternalPacksNamespace)!.length,
        lessThan(3328 * 1024),
      );
      final cold = await ExternalPackStoreWeb(kvBackend: kv)
          .loadInstalledExternalPacks(
            builtinPack: builtin,
            storage: WebLocalGameStore(backend: kv),
          );
      expect(cold.loadedPacks.map((p) => p.packId).toSet(), {
        film.packId,
        ...editions.map((book) => book.packId),
      });
    }
  }, timeout: const Timeout(Duration(minutes: 4)));
}
