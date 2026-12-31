import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:study_buddy/app.dart';
import 'package:study_buddy/app_router.dart';
import 'package:study_buddy/data/audio/audio_voice_service.dart';
import 'package:study_buddy/domain/models/models.dart';
import 'package:study_buddy/features/island_map/course_picker.dart';
import 'package:study_buddy/features/providers/providers.dart';

import 'test_harness.dart';

const _library = String.fromEnvironment(
  'STUDY_BUDDY_GRADE_LIBRARY',
  defaultValue: 'assets/grade_library',
);
const _captureDir = String.fromEnvironment('STUDY_BUDDY_LAYOUT_CAPTURE');
Finder _key(String name) => find.byKey(ValueKey(name));

Future<void> _capture(WidgetTester t, String name) async {
  if (_captureDir.isEmpty) return;
  final box = t.renderObject<RenderRepaintBoundary>(_key('capture'));
  await t.runAsync(() async {
    final image = await box.toImage();
    try {
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      Directory(_captureDir).createSync(recursive: true);
      File('$_captureDir/$name.png')
          .writeAsBytesSync(data!.buffer.asUint8List());
    } finally {
      image.dispose();
    }
  });
}

Future<void> _tap(WidgetTester t, String key) async {
  final target = _key(key);
  expect(target.hitTestable(), findsOneWidget, reason: key);
  expect(t.getSize(target).shortestSide, greaterThanOrEqualTo(56), reason: key);
  await t.tap(target);
  await t.pumpAndSettle();
  expect(t.takeException(), isNull);
}

Future<ProviderContainer> _boot(
  WidgetTester t,
  Size size, {
  int grade = 3,
  bool prepare = false,
}) async {
  setTabletViewport(t, size: size);
  final db = createMemoryDriftBundle();
  addTearDown(db.close);
  await seedCompletedOnboardingProfile(db, grade: grade);
  var clock = 1700000000000;
  final overrides = buildTestOverrides(
    storage: db,
    voiceService: RecordingAudioVoiceService(),
    clock: () => ++clock,
  );
  var providers = ProviderContainer(overrides: overrides);
  await providers.read(gameSessionControllerProvider.future);
  final controller = providers.read(gameSessionControllerProvider.notifier);
  providers.read(parentGateTokenProvider.notifier).grantAccess();
  await controller.importExternalSbpBytes(
    File('$_library/sh-2026-g$grade-voyage.sbp').readAsBytesSync(),
  );
  if (prepare) {
    final game = providers.read(gameSessionControllerProvider).requireValue;
    final math = game
        .dungeonsOnIsland(game.currentIsland!.islandId)
        .where((d) => d.subject == 'math' && d.semester == 's1');
    final newer = math
        .skip(1)
        .firstWhere((d) => d.storyTriggers?.beforeStoryId == null);
    for (final stage in [math.first, newer]) {
      await controller.completePreviewMaterial(
        material: game.pack.materialsById[stage.previewMaterialIds.first]!,
      );
    }
    providers.dispose();
    providers = ProviderContainer(overrides: overrides);
    await providers.read(gameSessionControllerProvider.future);
  }
  addTearDown(providers.dispose);
  await t.pumpWidget(
    UncontrolledProviderScope(
      container: providers,
      child: const RepaintBoundary(
        key: ValueKey('capture'),
        child: StudyBuddyApp(),
      ),
    ),
  );
  await t.pumpAndSettle();
  expect(t.takeException(), isNull);
  return providers;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    for (final (family, path) in [
      ('Roboto', 'assets/fonts/Roboto-Regular.ttf'),
      ('Noto Sans SC', 'assets/fonts/NotoSansSC-Regular.otf'),
      ('MaterialIcons', 'fonts/MaterialIcons-Regular.otf'),
    ]) {
      final loader = FontLoader(family)..addFont(rootBundle.load(path));
      await loader.load();
    }
  });

  testWidgets('larger tablet text leaves map and search actions reachable', (
    t,
  ) async {
    t.platformDispatcher.textScaleFactorTestValue = 1.25;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    final providers = await _boot(t, const Size(1024, 528));
    final game = providers.read(gameSessionControllerProvider).requireValue;
    final stage = game
        .dungeonsOnIsland(game.currentIsland!.islandId)
        .firstWhere((d) => d.subject == 'math' && d.semester == 's1');
    await _capture(t, 'large-map');
    expect(find.text('去挑战').hitTestable(), findsOneWidget);
    await _tap(t, 'course_chapters');
    await _tap(t, 'chapter_source_textbook');
    await _capture(t, 'large-directory');
    final field = _key('chapter_search');
    final controller = t.widget<TextField>(field).controller!;
    await t.showKeyboard(field);
    t.view.viewInsets = const FakeViewPadding(bottom: 286);
    addTearDown(t.view.resetViewInsets);
    await t.pumpAndSettle();
    // A Chinese IME sends an editable syllable before committing the title.
    const composing = TextEditingValue(
      text: 'shan',
      selection: TextSelection.collapsed(offset: 4),
      composing: TextRange(start: 0, end: 4),
    );
    t.testTextInput.updateEditingValue(composing);
    await t.pumpAndSettle();
    expect(controller.value, composing);
    t.testTextInput.updateEditingValue(
      TextEditingValue(
        text: stage.title,
        selection: TextSelection.collapsed(offset: stage.title.length),
      ),
    );
    await t.pumpAndSettle();
    await _capture(t, 'large-keyboard');
    expect(
      _key('chapter_challenge_${stage.dungeonId}').hitTestable(),
      findsOneWidget,
    );
    await _tap(t, 'chapter_clear');
    expect(controller.text, isEmpty);
    expect(controller.value.composing, TextRange.empty);
    await _tap(t, 'chapter_done');
    t.view.resetViewInsets();
    await t.pumpAndSettle();
    await _tap(t, 'chapter_close');
  });

  for (final size in [const Size(1024, 528), const Size(1280, 800)]) {
    final width = size.width.toInt();
    testWidgets(
      'the current book resumes a prepared lesson after restart at $size',
      (t) async {
        final providers = await _boot(t, size, prepare: true);
        final game = providers.read(gameSessionControllerProvider).requireValue;
        final book = game
            .dungeonsOnIsland(game.currentIsland!.islandId)
            .where((d) => d.semester == 's1');
        final prepared = book.where(
          (d) => d.previewMaterialIds.any(game.isMaterialPreviewed),
        );
        expect(prepared, hasLength(2));
        final d = prepared.last;
        final cta = 'lesson_challenge_${d.dungeonId}';
        expect(_key(cta).hitTestable(), findsOneWidget);
        expect(find.text('已通关 0 / ${book.length}'), findsOneWidget);
        final area = t.getRect(
          _key('island_courses_${book.first.dungeonId}_${book.length}'),
        );
        for (final card in book.take(width == 1024 ? 3 : 4)) {
          final target = _key('map_node_${card.dungeonId}');
          expect(target.hitTestable(), findsOneWidget);
          expect(area.contains(t.getBottomRight(target)), isTrue);
        }
        await _capture(t, 'next-$width');
        await _tap(t, cta);
        final router = providers.read(appRouterProvider);
        expect(
          router.routeInformationProvider.value.uri.path,
          AppRoutes.dungeon(d.dungeonId),
        );
        router.go(AppRoutes.island);
        await t.pumpAndSettle();
        providers.read(mapSubjectProvider.notifier).state = 'chinese';
        await t.pumpAndSettle();
        expect(_key(cta), findsNothing);
        final chinese = book.where((d) => d.subject == 'chinese');
        expect(find.text('已通关 0 / ${chinese.length}'), findsOneWidget);
        final storage = await providers.read(storageBundleProvider.future);
        for (final lesson in chinese) {
          await storage.dungeons.upsertDungeonProgress(
            DungeonProgressRecord(
              profileId: game.profile!.id,
              dungeonId: lesson.dungeonId,
              clearCount: 1,
              bestStars: 2,
              unlocked: true,
            ),
          );
        }
        await providers.read(gameSessionControllerProvider.notifier).reload();
        await t.pumpAndSettle();
        expect(
          find.text('已通关 ${chinese.length} / ${chinese.length}'),
          findsOneWidget,
        );
        expect(find.text('去挑战'), findsNothing);
        expect(
          _key('map_node_${chinese.first.dungeonId}').hitTestable(),
          findsOneWidget,
        );
        await _capture(t, 'complete-$width');
        providers.read(parentGateTokenProvider.notifier).grantAccess();
        await providers
            .read(gameSessionControllerProvider.notifier)
            .saveParentSettings(
              game.settings!.copyWith(enabledSubjects: ['english']),
            );
        await t.pumpAndSettle();
        expect(_key(cta), findsNothing);
        await _tap(t, 'course_chapters');
        expect(_key('chapter_subject_math'), findsNothing);
        expect(_key('chapter_subject_english'), findsOneWidget);
      },
    );

    testWidgets(
      'search, soft keyboard, sources, no results and bookmarks at $size',
      (t) async {
        final providers = await _boot(t, size);
        final game = providers.read(gameSessionControllerProvider).requireValue;
        final upper = game
            .dungeonsOnIsland(game.currentIsland!.islandId)
            .where((d) => d.semester == 's1');
        final math = upper.where((d) => d.subject == 'math');
        final target = math.elementAt(1);
        final search = _key('chapter_search');
        await _capture(t, 'fresh-$width');
        await _tap(t, 'course_chapters');
        await _capture(t, 'directory-$width');
        await _tap(t, 'chapter_source_textbook');
        await t.enterText(search, game.pack.unitsById[target.unitId]!.title);
        await t.pumpAndSettle();
        expect(_key('chapter_challenge_${target.dungeonId}'), findsOneWidget);
        expect(_key('chapter_challenge_${math.first.dungeonId}'), findsNothing);
        t.view.viewInsets = const FakeViewPadding(bottom: 286);
        addTearDown(t.view.resetViewInsets);
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
        expect(search.hitTestable(), findsOneWidget);
        expect(
          _key('chapter_challenge_${target.dungeonId}').hitTestable(),
          findsOneWidget,
        );
        await _capture(t, 'keyboard-$width');
        t.view.resetViewInsets();
        await t.testTextInput.receiveAction(TextInputAction.search);
        await t.pumpAndSettle();
        await _capture(t, 'filtered-$width');
        await _tap(t, 'chapter_preview_${target.dungeonId}');
        final router = providers.read(appRouterProvider);
        expect(
          router.routeInformationProvider.value.uri.path,
          '/preview/${target.previewMaterialIds.first}',
        );
        router.go(AppRoutes.island);
        await t.pumpAndSettle();
        await _tap(t, 'course_chapters');
        expect(t.widget<TextField>(search).controller!.text, isEmpty);
        expect(
          _key('chapter_challenge_${target.dungeonId}').hitTestable(),
          findsOneWidget,
        );
        await t.enterText(search, '这不是一个课名');
        await t.pumpAndSettle();
        expect(_key('chapter_challenge_${target.dungeonId}'), findsNothing);
        await _capture(t, 'empty-$width');
        await _tap(t, 'chapter_reset');
        expect(t.widget<TextField>(search).controller!.text, isEmpty);
        await _tap(t, 'chapter_subject_literacy');
        await _tap(t, 'chapter_source_exploration');
        await _capture(t, 'explore-$width');
        final extra = upper.firstWhere(
          (d) =>
              d.subject == 'literacy' &&
              game.pack.unitsById[d.unitId]?.textbookChapterRef == '原创拓展',
        );
        await t.enterText(search, extra.title);
        await t.pumpAndSettle();
        expect(_key('chapter_challenge_${extra.dungeonId}'), findsOneWidget);
        await _tap(t, 'chapter_source_textbook');
        expect(_key('chapter_challenge_${extra.dungeonId}'), findsNothing);
        await _tap(t, 'chapter_clear');
        expect(t.widget<TextField>(search).controller!.text, isEmpty);
        await _tap(t, 'chapter_source_all');
        await _tap(t, 'chapter_close');
      },
    );

    testWidgets(
      'locked challenges and dynamic reviews are excluded from progress at $size',
      (t) async {
        final providers = await _boot(t, size, grade: 1);
        final game = providers.read(gameSessionControllerProvider).requireValue;
        final book = game
            .dungeonsOnIsland(game.currentIsland!.islandId)
            .where((d) => d.semester == 's1');
        final locked = book.firstWhere(
          (d) => !game.unlockStatusFor(d.dungeonId).isUnlocked,
        );
        final review = book.firstWhere(
          (d) => d.challengeSource.mode == 'dynamic_mistakes',
        );
        expect(_key('map_node_${locked.dungeonId}'), findsOneWidget);
        expect(_key('lesson_challenge_${locked.dungeonId}'), findsNothing);
        expect(_key('lesson_challenge_${review.dungeonId}'), findsNothing);
        final count = book
            .where(
              (d) =>
                  d.challengeSource.mode == 'fixed_questions' &&
                  game.unlockStatusFor(d.dungeonId).isUnlocked &&
                  game.capabilityFor(d.dungeonId).isPlayable,
            )
            .length;
        expect(find.text('已通关 0 / $count'), findsOneWidget);
        await _tap(t, 'course_chapters');
        await t.enterText(_key('chapter_search'), locked.title);
        await t.pumpAndSettle();
        expect(_key('chapter_challenge_${locked.dungeonId}'), findsNothing);
        expect(_key('chapter_reset'), findsOneWidget);
      },
    );
  }
}
