import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:study_buddy/app.dart';
import 'package:study_buddy/app_router.dart';
import 'package:study_buddy/data/audio/audio_voice_service.dart';
import 'package:study_buddy/domain/dungeon/dungeon.dart';
import 'package:study_buddy/domain/models/models.dart';
import 'package:study_buddy/domain/quests/quests.dart';
import 'package:study_buddy/domain/srs/srs.dart';
import 'package:study_buddy/features/play_session/question_renderers/question_interaction_panel.dart';
import 'package:study_buddy/features/providers/providers.dart';

import 'test_harness.dart';

const _library = String.fromEnvironment(
  'STUDY_BUDDY_GRADE_LIBRARY',
  defaultValue: 'assets/grade_library',
);
File _file(int grade) => File('$_library/sh-2026-g$grade-voyage.sbp');

Finder _key(String name) => find.byKey(ValueKey(name));

Future<void> _tap(WidgetTester t, String key) async {
  final button = _key(key);
  expect(button, findsOneWidget, reason: key);
  await t.ensureVisible(button);
  await t.pumpAndSettle();
  expect(button.hitTestable(), findsOneWidget, reason: key);
  expect(t.getSize(button).height, greaterThanOrEqualTo(56), reason: key);
  await t.tap(button);
  await t.pumpAndSettle();
  expect(t.takeException(), isNull, reason: key);
}

Future<ProviderContainer> _boot(
  WidgetTester t,
  Size size,
  List<int> grades, {
  bool restart = false,
  String cinema = '',
  int Function()? clock,
}) async {
  setTabletViewport(t, size: size);
  final db = createMemoryDriftBundle();
  addTearDown(db.close);
  await seedCompletedOnboardingProfile(db, grade: 3);
  final overrides = buildTestOverrides(
    storage: db,
    voiceService: RecordingAudioVoiceService(),
    clock: clock,
  );
  var providers = ProviderContainer(overrides: overrides);
  addTearDown(providers.dispose);
  final initial = await providers.read(gameSessionControllerProvider.future);
  final controller = providers.read(gameSessionControllerProvider.notifier);
  providers.read(parentGateTokenProvider.notifier).grantAccess();
  await controller.saveParentSettings(initial.settings!, semester: 's2');
  for (final grade in grades) {
    await controller.importExternalSbpBytes(_file(grade).readAsBytesSync());
  }
  if (cinema.isNotEmpty) {
    await controller.importExternalSbpBytes(File(cinema).readAsBytesSync());
  }
  if (restart) {
    // Retain only local persistence, discarding the app's entire provider tree.
    providers.dispose();
    providers = ProviderContainer(overrides: overrides);
    addTearDown(providers.dispose);
    await providers.read(gameSessionControllerProvider.future);
  }
  await t.pumpWidget(
    UncontrolledProviderScope(
      container: providers,
      child: const StudyBuddyApp(),
    ),
  );
  await t.pumpAndSettle();
  expect(t.takeException(), isNull);
  return providers;
}

void main() {
  testWidgets('after restart all ten books expose every installed stage '
      'and fixed challenges enter a compatible session', (t) async {
    final providers = await _boot(t, const Size(1024, 528), [
      5,
      2,
      1,
      4,
      3,
    ], restart: true);
    AppGameState game() =>
        providers.read(gameSessionControllerProvider).requireValue;
    final controller = providers.read(gameSessionControllerProvider.notifier);
    final fsm = providers.read(playSessionFsmProvider);
    expect(game().currentIsland!.grade, 3);
    expect(find.text('3 年级下册'), findsOneWidget);
    final visited = <String>{};
    final pack = game().pack;
    expect(game().allIslands.map((i) => i.grade), [1, 2, 3, 4, 5]);
    for (final island in game().allIslands) {
      await controller.selectIsland(island.islandId);
      await t.pumpAndSettle();
      for (final term in ['s2', 's1']) {
        if (term == 's1') {
          await _tap(t, 'course_book_picker');
          await _tap(t, 'course_book_g${island.grade}s1');
        }
        final rows = pack
            .dungeonsOnIsland(island.islandId)
            .where((d) => d.semester == term);
        expect(rows, isNotEmpty);
        final bounds = <Rect>[];
        for (final d in rows) {
          final card = _key('map_node_${d.dungeonId}');
          expect(card, findsOneWidget, reason: d.dungeonId);
          final rect = t.getRect(card);
          expect(bounds.any(rect.overlaps), isFalse, reason: d.dungeonId);
          bounds.add(rect);
          expect(visited.add(d.dungeonId), isTrue, reason: d.dungeonId);
          expect(game().capabilityFor(d.dungeonId).isPlayable, isTrue);
          if (d.challengeSource.mode != 'fixed_questions') continue;
          final questions = pack.questionsForDungeon(d.dungeonId);
          expect(
            questions.map((q) => q.questionId),
            d.challengeSource.questionIds,
            reason: d.dungeonId,
          );
          for (final q in questions) {
            expect(
              GameModeCompat.isCompatible(d.gameMode?.kind, q.gameplayType),
              isTrue,
              reason: '${d.dungeonId} / ${q.questionId}',
            );
          }
          final session = fsm.start(
            dungeon: d,
            questions: questions,
            previousClearCount: 0,
          );
          expect(
            session.currentQuestion.questionId,
            questions.first.questionId,
          );
        }
        final last = _key('map_node_${rows.last.dungeonId}');
        await t.ensureVisible(last);
        await t.pumpAndSettle();
        expect(last.hitTestable(), findsOneWidget);
        expect(t.takeException(), isNull);
      }
    }
    expect(visited, pack.dungeons.map((d) => d.dungeonId).toSet());
    // Updating the child's book through the parent panel also leaves a
    // manually selected island, returning to the profile's new book.
    providers.read(parentGateTokenProvider.notifier).grantAccess();
    await controller.saveParentSettings(game().settings!, semester: 's1');
    await t.pumpAndSettle();
    expect(game().currentIsland!.grade, 3);
    expect(find.text('3 年级上册'), findsOneWidget);
  });

  for (final size in [const Size(1024, 528), const Size(1280, 800)]) {
    testWidgets(
      'theater opens the first illustrated lesson without scrolling at $size',
      (t) async {
        const cinema = String.fromEnvironment('STUDY_BUDDY_CINEMA_SBP');
        final providers = await _boot(
          t,
          size,
          [1],
          cinema: cinema,
          restart: true,
        );
        final game = providers.read(gameSessionControllerProvider).requireValue;
        expect(game.currentIsland, isNull);
        await providers
            .read(gameSessionControllerProvider.notifier)
            .selectIsland(game.allIslands.single.islandId);
        await t.pumpAndSettle();
        await _tap(t, 'island_dock_videos_btn');
        await _tap(t, 'course_book_picker');
        await _tap(t, 'course_book_g1s1');
        await _tap(t, 'video_filter_math');
        final lessons = game.playableVideos.where(
          (v) => v.grade == 1 && v.semester == 's1' && v.subject == 'math',
        );
        expect(lessons.length, greaterThan(25));
        final first = cinema.isEmpty
            ? lessons.first
            : lessons.singleWhere(
                (v) => v.scenes.first.frameAsset?.isReady == true,
              );
        final ticket = _key('video_card_${first.videoId}');
        final ordinary = _key('video_chapter_${lessons.first.videoId}');
        expect(ordinary.hitTestable(), findsOneWidget);
        expect(t.widget<Text>(ordinary).data, contains('10以内'));
        expect(ticket.hitTestable(), findsOneWidget);
        expect(t.getTopLeft(ticket).dx, lessThan(50));
        expect(t.getBottomRight(ticket).dy, lessThan(size.height));
        await t.tap(ticket);
        await t.pumpAndSettle();
        expect(
          providers
              .read(appRouterProvider)
              .routeInformationProvider
              .value
              .uri
              .path,
          AppRoutes.video(first.videoId),
        );
        expect(t.takeException(), isNull);
      },
    );

    testWidgets(
      'chapter picker reaches linked activities and remembers the unit at $size',
      (t) async {
        final providers = await _boot(t, size, [3]);
        final game = providers.read(gameSessionControllerProvider).requireValue;
        final router = providers.read(appRouterProvider);
        final rows = game.dungeonsOnIsland(game.currentIsland!.islandId);
        final math = rows
            .where((d) => d.semester == 's2' && d.subject == 'math')
            .toList();
        final lesson = math.firstWhere(
          (d) => d.storyTriggers?.beforeStoryId == null,
        );
        String? chapter(String? id) =>
            game.pack.unitsById[id]?.textbookChapterRef;
        final title = chapter(lesson.unitId)!;
        final others = math.where((d) => chapter(d.unitId) == title).toList()
          ..sort(
            (a, b) => game.pack.unitsById[a.unitId]!.order.compareTo(
              game.pack.unitsById[b.unitId]!.order,
            ),
          );
        final id = lesson.dungeonId;
        await _tap(t, 'course_chapters');
        expect(find.bySemanticsLabel('返回地图'), findsOneWidget);
        await _tap(t, 'chapter_subject_math');
        await _tap(t, 'chapter_pick_${others.first.dungeonId}');
        expect(find.text(title.split(' · ').last), findsWidgets);
        expect(find.text(lesson.title), findsWidgets);
        await _tap(t, 'chapter_preview_$id');
        expect(
          router.routeInformationProvider.value.uri.path,
          '/preview/${lesson.previewMaterialIds.single}',
        );
        router.go(AppRoutes.island);
        await t.pumpAndSettle();
        await _tap(t, 'course_chapters');
        await _tap(t, 'chapter_video_$id');
        expect(
          router.routeInformationProvider.value.uri.path,
          AppRoutes.video(lesson.videoIds.single),
        );
        router.go(AppRoutes.island);
        await t.pumpAndSettle();
        await _tap(t, 'course_chapters');
        await _tap(t, 'chapter_challenge_$id');
        expect(
          router.routeInformationProvider.value.uri.path,
          AppRoutes.dungeon(id),
        );
        expect(
          t
              .widget<QuestionInteractionPanel>(
                find.byType(QuestionInteractionPanel),
              )
              .question
              .questionId,
          lesson.challengeSource.questionIds.first,
        );
        router.go(AppRoutes.island);
        await t.pumpAndSettle();
        await _tap(t, 'course_book_picker');
        await _tap(t, 'course_book_g3s1');
        await _tap(t, 'course_chapters');
        expect(_key('chapter_challenge_$id'), findsNothing);
        await _tap(t, 'chapter_subject_english');
        expect(find.textContaining('How do you feel?'), findsWidgets);
        await _tap(t, 'chapter_subject_literacy');
        expect(find.textContaining('How do you feel?'), findsNothing);
        await _tap(t, 'chapter_close');
      },
    );

    testWidgets(
      'all five islands, both semesters and subject shelves at $size',
      (t) async {
        final providers = await _boot(t, size, [5, 2, 1, 4, 3]);
        AppGameState game() =>
            providers.read(gameSessionControllerProvider).requireValue;
        final pack = game().pack;
        expect(game().allIslands.map((i) => i.grade), [1, 2, 3, 4, 5]);
        expect(game().currentIsland!.grade, 3);
        expect(find.text('3 年级下册'), findsOneWidget);
        final map = game().dungeonsOnIsland(game().currentIsland!.islandId);
        for (final d in map) {
          expect(
            _key('map_node_${d.dungeonId}'),
            d.semester == 's2' ? findsOneWidget : findsNothing,
          );
        }
        await _tap(t, 'course_subject_picker');
        await _tap(t, 'course_subject_chinese');
        final lesson = map.lastWhere(
          (d) => d.semester == 's2' && d.subject == 'chinese',
        );
        expect(_key('map_node_${lesson.dungeonId}'), findsOneWidget);
        final other = map.firstWhere(
          (d) => d.semester == 's2' && d.subject == 'english',
        );
        expect(_key('map_node_${other.dungeonId}'), findsNothing);
        await _tap(t, 'map_node_${lesson.dungeonId}');
        final panels = find.byType(QuestionInteractionPanel);
        expect(
          t.widget<QuestionInteractionPanel>(panels).question.questionId,
          lesson.challengeSource.questionIds.first,
        );
        final router = providers.read(appRouterProvider);
        router.go(AppRoutes.island);
        await t.pumpAndSettle();
        expect(_key('map_node_${other.dungeonId}'), findsNothing);
        await _tap(t, 'course_book_picker');
        await _tap(t, 'course_book_g3s1');
        final upper = map.firstWhere(
          (d) => d.subject == 'chinese' && d.semester == 's1',
        );
        expect(_key('map_node_${upper.dungeonId}'), findsOneWidget);
        await _tap(t, 'island_dock_preview_btn');
        await _tap(t, 'preview_filter_chinese');
        expect(
          _key('preview_material_card_${upper.previewMaterialIds.first}'),
          findsOneWidget,
        );
        expect(
          _key('preview_material_card_${lesson.previewMaterialIds.first}'),
          findsNothing,
        );
        await _tap(t, 'preview_hub_videos_btn');
        await _tap(t, 'video_filter_chinese');
        expect(_key('video_card_${upper.videoIds.first}'), findsOneWidget);
        await _tap(t, 'course_book_picker');
        await _tap(t, 'course_book_g5s2');
        final fifth = pack.videos.firstWhere(
          (v) => v.grade == 5 && v.semester == 's2' && v.subject == 'chinese',
        );
        expect(_key('video_card_${fifth.videoId}'), findsOneWidget);
        await _tap(t, 'video_hub_back_btn');
        await _tap(t, 'preview_hub_back_map_btn');
        await _tap(t, 'island_dock_homework_btn');
        await _tap(t, 'homework_subject_chinese');
        final question = t.widget<QuestionInteractionPanel>(panels).question;
        expect(
          (question.grade, question.semester, question.subject),
          (5, 's2', 'chinese'),
        );
        await _tap(t, 'course_book_picker');
        await _tap(t, 'course_book_g1s1');
        expect(t.widget<QuestionInteractionPanel>(panels).question.grade, 1);
        await _tap(t, 'homework_back_map_btn');
        await _tap(t, 'island_switch_btn');
        await _tap(t, 'island_option_${game().allIslands.first.islandId}');
        expect(find.text('1 年级下册'), findsOneWidget);
        await _tap(t, 'island_dock_literacy_btn');
        expect(_key('course_book_picker'), findsOneWidget);
        final literacy = pack.materials.firstWhere(
          (m) => m.grade == 1 && m.semester == 's2' && m.subject == 'literacy',
        );
        expect(
          _key('literacy_material_${literacy.materialId}'),
          findsOneWidget,
        );
        await _tap(t, 'literacy_back_map_btn');
        await _tap(t, 'course_book_picker');
        await _tap(t, 'course_book_g1s1');
        final forest = game().dungeonsOnIsland(game().currentIsland!.islandId);
        expect(forest.length, greaterThanOrEqualTo(30));
        final bounds = <Rect>[];
        for (final d in forest.where((d) => d.semester == 's1')) {
          final card = _key('map_node_${d.dungeonId}');
          expect(card, findsOneWidget);
          final rect = t.getRect(card);
          expect(rect.height, greaterThanOrEqualTo(72));
          expect(bounds.any(rect.overlaps), isFalse);
          bounds.add(rect);
        }
        final last = forest.lastWhere((d) => d.semester == 's1');
        await t.ensureVisible(_key('map_node_${last.dungeonId}'));
        await t.pumpAndSettle();
        expect(
          _key('map_node_${last.dungeonId}').hitTestable(),
          findsOneWidget,
        );
        expect(_key('island_parent_gate_btn').hitTestable(), findsOneWidget);

        // Subject switches apply even to previously selected courses, on
        // every shelf and at both tablet sizes.
        final controller = providers.read(
          gameSessionControllerProvider.notifier,
        );
        providers.read(parentGateTokenProvider.notifier).grantAccess();
        await controller.saveParentSettings(
          game().settings!.copyWith(enabledSubjects: ['english', 'chinese']),
        );
        await t.pumpAndSettle();
        for (final d in forest.where((d) => d.subject == 'math')) {
          expect(_key('map_node_${d.dungeonId}'), findsNothing);
        }
        await _tap(t, 'course_subject_picker');
        expect(_key('course_subject_math'), findsNothing);
        expect(_key('course_subject_literacy'), findsNothing);
        await _tap(t, 'course_subject_close');
        await _tap(t, 'course_chapters');
        expect(_key('chapter_subject_math'), findsNothing);
        expect(_key('chapter_subject_literacy'), findsNothing);
        expect(_key('chapter_subject_english'), findsOneWidget);
        await _tap(t, 'chapter_close');
        await _tap(t, 'island_dock_preview_btn');
        expect(_key('preview_filter_math'), findsNothing);
        expect(_key('preview_filter_english'), findsOneWidget);
        await _tap(t, 'preview_hub_videos_btn');
        expect(_key('video_filter_math'), findsNothing);
        expect(_key('video_filter_english'), findsOneWidget);
        await _tap(t, 'video_hub_back_btn');
        await _tap(t, 'preview_hub_back_map_btn');
        await _tap(t, 'island_dock_homework_btn');
        expect(_key('homework_subject_math'), findsNothing);
        expect(_key('homework_subject_english'), findsOneWidget);
        expect(t.takeException(), isNull);
      },
    );
  }

  testWidgets('only installed and enabled questions are counted or practiced, '
      'and restoring a pack immediately resumes its SRS records', (t) async {
    final providers = await _boot(t, const Size(1024, 528), [3]);
    AppGameState game() =>
        providers.read(gameSessionControllerProvider).requireValue;
    final controller = providers.read(gameSessionControllerProvider.notifier);
    final router = providers.read(appRouterProvider);
    final db = await providers.read(storageBundleProvider.future);
    final original = game().settings!;
    final d = game().pack.dungeons.firstWhere(
      (d) => d.grade == 3 && d.semester == 's1' && d.subject == 'chinese',
    );
    final question = game().pack.questionsForDungeon(d.dungeonId).first;
    final id = question.questionId;
    final packId = game().pack.ownerPackIdForEntity(id)!;
    await db.dungeons.insertMistake(
      MistakeRecord(
        profileId: game().profile!.id,
        questionId: id,
        kpId: question.kpIds.first,
        srsStage: 2,
        nextReviewAt: 1650000100000,
        createdAt: 1650000000000,
        wrongAnswerJson: '"A"',
        errorTags: ['off_shelf'],
      ),
    );
    await controller.reload();
    await t.pumpAndSettle();
    expect(game().activeMistakeCount, 1);
    final history = game().mistakes.single.toJson();
    await _tap(t, 'island_dock_mistakes_btn');
    expect(_key('mistake_card_$id'), findsOneWidget);
    await _tap(t, 'mistake_practice_lab_$id');
    final panels = find.byType(QuestionInteractionPanel);
    expect(t.widget<QuestionInteractionPanel>(panels).question.questionId, id);
    await _tap(t, 'homework_back_map_btn');

    providers.read(parentGateTokenProvider.notifier).grantAccess();
    await controller.saveParentSettings(
      original.copyWith(enabledSubjects: ['english']),
    );
    await t.pumpAndSettle();
    expect(game().mistakes.single.toJson(), history);
    expect(game().pausedMistakeCount, 1);
    expect(game().activeMistakes, isEmpty);
    expect(game().dueMistakesAt(1800000000000), isEmpty);
    expect(game().capabilityFor(d.dungeonId).isPlayable, isFalse);
    expect(game().unlockStatusFor(d.dungeonId).isUnlocked, isFalse);
    expect(
      game().availableMaterials.every((m) => m.subject == 'english'),
      isTrue,
    );
    expect(
      game().practiceQuestions.every((q) => q.subject == 'english'),
      isTrue,
    );
    expect(game().playableVideos.every((v) => v.subject == 'english'), isTrue);
    expect(_key('island_dock_literacy_btn'), findsNothing);
    expect(_key('island_dock_mistakes_badge'), findsNothing);
    await _tap(t, 'island_dock_mistakes_btn');
    expect(_key('mistake_station_dungeon_btn'), findsNothing);
    expect(_key('mistake_station_clear_all_btn'), findsNothing);
    expect(_key('mistake_saved_notice'), findsOneWidget);
    expect(find.textContaining('暂时休息'), findsOneWidget);
    await _tap(t, 'mistake_empty_warmup_btn');
    expect(find.text('迷雾已全部清空！'), findsNothing);
    await _tap(t, 'mist_cleared_warmup_btn');
    final warmup = t.widget<QuestionInteractionPanel>(panels).question;
    expect(
      (warmup.subject, warmup.grade, warmup.semester),
      ('english', 3, 's2'),
    );

    for (final route in [
      AppRoutes.dungeon(d.dungeonId),
      AppRoutes.story(d.storyTriggers!.beforeStoryId!),
      AppRoutes.literacy,
      '/homework?subject=chinese&kpId=${question.kpIds.first}',
      '/preview/${d.previewMaterialIds.first}',
      AppRoutes.video(d.videoIds.first),
    ]) {
      router.go(route);
      await t.pumpAndSettle();
      expect(_key('course_unavailable'), findsOneWidget, reason: route);
      expect(
        _key('course_unavailable_back').hitTestable(),
        findsOneWidget,
        reason: route,
      );
      expect(panels, findsNothing, reason: route);
      expect(_key('video_storyboard'), findsNothing);
      expect(_key('preview_next_slide_btn'), findsNothing);
      expect(t.takeException(), isNull, reason: route);
    }
    router.go(AppRoutes.mistakes);
    await t.pumpAndSettle();
    providers.read(parentGateTokenProvider.notifier).grantAccess();
    await controller.saveParentSettings(original);
    await t.pumpAndSettle();
    expect(_key('mistake_card_$id'), findsOneWidget);
    providers.read(parentGateTokenProvider.notifier).grantAccess();
    await controller.uninstallExternalPack(packId);
    await t.pumpAndSettle();
    expect(game().mistakes.single.toJson(), history);
    expect(game().offShelfMistakes.single.questionId, id);
    expect(game().activeMistakes, isEmpty);
    expect(game().dueMistakesAt(1800000000000), isEmpty);
    expect(_key('mistake_card_$id'), findsNothing);
    expect(_key('mistake_station_clear_all_btn'), findsNothing);
    expect(_key('mistake_empty_warmup_btn'), findsNothing);
    expect(_key('mistake_saved_notice'), findsOneWidget);
    expect(find.textContaining('装回原课程包'), findsOneWidget);
    expect(find.text('迷雾已全部清空！'), findsNothing);

    providers.read(parentGateTokenProvider.notifier).grantAccess();
    await controller.importExternalSbpBytes(_file(3).readAsBytesSync());
    await t.pumpAndSettle();
    expect(game().mistakes.single.toJson(), history);
    expect(game().offShelfMistakes, isEmpty);
    expect(game().activeMistakeCount, 1);
    expect(game().dueMistakesAt(1800000000000).single.srsStage, 2);
    expect(_key('mistake_saved_notice'), findsNothing);
    expect(_key('mistake_card_$id'), findsOneWidget);
    await _tap(t, 'mistake_station_clear_all_btn');
    expect(t.widget<QuestionInteractionPanel>(panels).question.questionId, id);
  });

  testWidgets('mixed saved and live mistakes keep one badge and a warmup '
      'cannot spend a review quest', (t) async {
    var now = 1700000000000;
    final providers = await _boot(
      t,
      const Size(1024, 528),
      [],
      clock: () => now,
    );
    final controller = providers.read(gameSessionControllerProvider.notifier);
    final db = await providers.read(storageBundleProvider.future);
    AppGameState game() =>
        providers.read(gameSessionControllerProvider).requireValue;
    final settings = game().settings!;
    await controller.selectIsland(game().allIslands.single.islandId);
    await t.pumpAndSettle();
    final profileId = game().profile!.id;
    final questions = game().pack.questions;
    final review = questions.firstWhere((q) => q.subject == 'math');
    final paused = questions.firstWhere((q) => q.subject == 'chinese');
    final warmup = questions.firstWhere((q) => q.subject == 'english');
    for (final (id, kp) in [
      (review.questionId, review.kpIds.first),
      (paused.questionId, paused.kpIds.first),
      ('missing.question', 'missing.skill'),
    ]) {
      await db.dungeons.insertMistake(
        MistakeRecord(
          profileId: profileId,
          questionId: id,
          kpId: kp,
          nextReviewAt: now,
          createdAt: now,
          wrongAnswerJson: '"A"',
          errorTags: ['tag_$id'],
        ),
      );
    }
    now += SrsScheduler.kMsPerDay;
    providers.read(parentGateTokenProvider.notifier).grantAccess();
    await controller.saveParentSettings(
      settings.copyWith(enabledSubjects: ['math', 'english']),
    );
    await t.pumpAndSettle();
    expect(game().mistakes, hasLength(3));
    expect(game().activeMistakes.single.questionId, review.questionId);
    expect(game().pausedMistakeCount, 1);
    expect(game().offShelfMistakes.single.questionId, 'missing.question');
    expect(_key('island_dock_mistakes_badge'), findsOneWidget);
    await _tap(t, 'island_dock_mistakes_btn');
    expect(_key('mistake_saved_notice'), findsOneWidget);
    expect(_key('mistake_card_${review.questionId}'), findsOneWidget);
    expect(_key('mistake_card_${paused.questionId}'), findsNothing);
    expect(_key('mistake_error_tag_tag_missing.question'), findsNothing);
    expect(_key('mistake_station_clear_all_btn').hitTestable(), findsOneWidget);
    Iterable<DailyQuestRecord> reviewQuests() => game().dailyQuests.where(
      (q) =>
          game().resolvedQuestTemplatesById[q.templateId]?.triggerScenario ==
          QuestTriggerScenarios.mistakeReview,
    );
    expect(reviewQuests().single.progressCount, 0);

    // The same stage can represent an ordinary warmup or a real SRS review.
    Future<void> settle(String id) async {
      final question = questions.singleWhere((q) => q.questionId == id);
      final dungeon = MistakeDungeonAssembler.buildAllSubjectStationDungeon(
        subject: question.subject,
      );
      final fsm = providers.read(playSessionFsmProvider);
      final started = fsm.start(
        dungeon: dungeon,
        questions: [question],
        previousClearCount: 0,
        activeMistakesByQuestionId: game().activeMistakesByQuestionId,
        startedAtMs: now,
      );
      now += 20000;
      final completed = fsm.advanceAfterCorrect(
        fsm.submitAnswer(started, question.answer.value),
        profileId: profileId,
        existingMasteryByKpId: game().kpMasteryById,
        nowMs: now,
      );
      await controller.settleDungeonSession(
        dungeon: dungeon,
        settlement: completed.settlement!,
      );
      await t.pumpAndSettle();
    }

    await controller.saveParentSettings(
      settings.copyWith(enabledSubjects: ['english']),
    );
    expect(game().activeMistakes, isEmpty);
    await settle(warmup.questionId);
    expect(game().recentSessions.first.scenarioType, 'consolidation');
    expect(reviewQuests().single.progressCount, 0);
    await controller.saveParentSettings(
      settings.copyWith(enabledSubjects: ['math', 'english']),
    );
    await settle(review.questionId);
    expect(game().recentSessions.first.scenarioType, 'mistake_review');
    expect(reviewQuests().single.progressCount, 1);
    expect(game().activeMistakes.single.srsStage, 1);
    now += SrsScheduler.kMsPerDay;
    providers.read(parentGateTokenProvider.notifier).grantAccess();
    await controller.saveParentSettings(
      settings.copyWith(enabledSubjects: ['english']),
    );
    expect(reviewQuests(), isEmpty);
    expect(t.takeException(), isNull);
  });
}
