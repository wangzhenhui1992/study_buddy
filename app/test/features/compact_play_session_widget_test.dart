import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:study_buddy/data/audio/audio_voice_service.dart';
import 'package:study_buddy/domain/pack_models/pack_models.dart';
import 'package:study_buddy/features/play_session/play_session.dart';
import 'package:study_buddy/features/providers/providers.dart';
import 'package:study_buddy/features/shared/theme/theme.dart';

import 'test_harness.dart';

// The ordinary suite reads the shipped grade packs. Release QA can also run
// the same checks on the separately built illustrated cinema adventure.
const _cinema = String.fromEnvironment('STUDY_BUDDY_CINEMA_SBP');
const _captureDir = String.fromEnvironment('STUDY_BUDDY_LAYOUT_CAPTURE');
const _small = Size(1024, 528);
Finder _key(String key) => find.byKey(ValueKey(key));

Future<void> _capture(WidgetTester t, String name) async {
  if (_captureDir.isEmpty) return;
  // Real asset decoding happens outside the test's virtual animation clock.
  final context = t.element(_key('capture'));
  for (final image in t.widgetList<Image>(find.byType(Image))) {
    await t.runAsync(
      () => precacheImage(
        image.image,
        context,
      ).timeout(const Duration(seconds: 3)),
    );
  }
  await t.pumpAndSettle();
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

Future<List<QuestionItem>> _mount(
  WidgetTester t,
  Size size, {
  bool longOrder = false,
}) async {
  setTabletViewport(t, size: size);
  final db = createMemoryDriftBundle();
  addTearDown(db.close);
  await seedCompletedOnboardingProfile(db);
  final providers = ProviderContainer(
    overrides: buildTestOverrides(
      storage: db,
      voiceService: RecordingAudioVoiceService(),
    ),
  );
  addTearDown(providers.dispose);
  await providers.read(gameSessionControllerProvider.future);
  final cinema = _cinema.isNotEmpty && !longOrder;
  final selectedGrade = longOrder ? 3 : 2;
  final path = cinema
      ? _cinema
      : 'assets/grade_library/sh-2026-g$selectedGrade-voyage.sbp';
  providers.read(parentGateTokenProvider.notifier).grantAccess();
  await providers
      .read(gameSessionControllerProvider.notifier)
      .importExternalSbpBytes(File(path).readAsBytesSync());
  final game = providers.read(gameSessionControllerProvider).requireValue;
  final dungeon = game.pack.dungeons.firstWhere(
    (d) =>
        d.gameMode?.kind == 'bridge_builder' &&
        game.pack
            .questionsForDungeon(d.dungeonId)
            .any((q) => q.gameplayType == 'ordering_sequence'),
  );
  final grade = game.pack.questions.where((q) => q.grade == selectedGrade);
  final questions = cinema
      ? game.pack.questionsForDungeon(dungeon.dungeonId)
      : <QuestionItem>[
          if (longOrder)
            grade.firstWhere(
              (q) =>
                  q.interaction.sequenceItems.length == 4 &&
                  q.interaction.sequenceItems.any(
                    (item) => item.label.length > 5,
                  ),
            )
          else
            grade.firstWhere(
              (q) =>
                  q.subject == 'math' &&
                  q.interaction.sequenceItems.length == 3,
            ),
          grade.firstWhere(
            (q) => q.subject == 'math' && q.interaction.pairs.length == 3,
          ),
          if (!longOrder)
            grade.firstWhere(
              (q) => q.subject == 'math' && q.interaction.tileBank.length == 3,
            ),
        ];
  await t.pumpWidget(
    UncontrolledProviderScope(
      container: providers,
      child: MaterialApp(
        theme: buildStudyBuddyTheme(),
        home: RepaintBoundary(
          key: const ValueKey('capture'),
          child: PlaySessionScreen(
            dungeonId: dungeon.dungeonId,
            overrideQuestions: cinema ? null : questions,
          ),
        ),
      ),
    ),
  );
  await t.pumpAndSettle();
  expect(t.takeException(), isNull);
  return questions;
}

ScrollController _scroll(WidgetTester t) => t
    .widget<SingleChildScrollView>(_key('session_question_scroll'))
    .controller!;

void _visible(WidgetTester t, Finder target) {
  final view = t.getRect(_key('session_question_scroll')).inflate(.01);
  final rect = t.getRect(target);
  expect(
    view.contains(rect.topLeft) && view.contains(rect.bottomRight),
    isTrue,
    reason: '$target at $rect outside $view',
  );
}

Future<void> _tap(WidgetTester t, String key, {bool scroll = false}) async {
  final target = _key(key);
  if (scroll) {
    await t.ensureVisible(target);
    await t.pumpAndSettle();
  }
  expect(target.hitTestable(), findsOneWidget, reason: key);
  expect(t.getSize(target).shortestSide, greaterThanOrEqualTo(56), reason: key);
  await t.tap(target);
  await t.pumpAndSettle();
  expect(t.takeException(), isNull, reason: key);
}

void _checkShortQuestion(WidgetTester t, QuestionItem q) {
  final id = q.questionId;
  final order = q.gameplayType == 'ordering_sequence';
  expect(_key('session_split_problem'), findsOneWidget);
  expect(_scroll(t).offset, 0);
  expect(_scroll(t).position.maxScrollExtent, 0);
  expect(_key('session_scroll_down'), findsNothing);
  _visible(t, find.text(q.prompt.text));
  if (q.prompt.pinyinText != null) _visible(t, find.text(q.prompt.pinyinText!));
  _visible(t, _key('bridge_prompt_voice_btn'));
  for (var i = 0; i < q.interaction.sequenceItems.length; i++) {
    final slot = _key('order_slot_${id}_$i');
    _visible(t, slot);
    expect(t.getSize(slot).shortestSide, greaterThanOrEqualTo(56));
  }
  final bounds = <Rect>[];
  for (final key in [
    for (final item in q.interaction.sequenceItems)
      'order_item_${id}_${item.itemId}',
    for (final pair in q.interaction.pairs) ...[
      'match_left_${id}_${pair.leftId}',
      'match_right_${id}_${pair.rightId}',
    ],
  ]) {
    final target = _key(key);
    _visible(t, target);
    expect(target.hitTestable(), findsOneWidget, reason: key);
    expect(t.getSize(target).height, greaterThanOrEqualTo(72));
    final rect = t.getRect(target);
    expect(bounds.any(rect.inflate(11.99).overlaps), isFalse, reason: key);
    bounds.add(rect);
  }
  _visible(t, _key('${order ? 'order' : 'match'}_submit_btn_$id'));
  expect(_key('hint_ladder_trigger_btn').hitTestable(), findsOneWidget);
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

  testWidgets('three-item ordering and matching fit the 1024 × 528 play area '
      'from prompt to confirmation and continue', (t) async {
    final questions = await _mount(t, _small);
    final seen = <String>{};
    for (final q in questions) {
      final id = q.questionId;
      final answer = q.answer.value;
      expect(
        t
            .widget<QuestionInteractionPanel>(
              find.byType(QuestionInteractionPanel),
            )
            .question
            .questionId,
        id,
      );
      switch (q.gameplayType) {
        case 'ordering_sequence':
          expect(q.interaction.sequenceItems, hasLength(3));
          _checkShortQuestion(t, q);
          await _capture(t, 'order');
          final slots = answer as List;
          await _tap(t, 'order_item_${id}_${slots.first}');
          await _tap(t, 'order_slot_${id}_0');
          for (final slot in slots) {
            await _tap(t, 'order_item_${id}_$slot');
            _checkShortQuestion(t, q);
          }
          _visible(t, _key('order_move_right_${id}_1'));
          await _capture(t, 'order-ready');
          await _tap(t, 'order_submit_btn_$id');
          seen.add('order');
        case 'matching_pairs':
          expect(q.interaction.pairs, hasLength(3));
          _checkShortQuestion(t, q);
          await _capture(t, 'match');
          final first = q.interaction.pairs.first;
          await _tap(t, 'match_right_${id}_${first.rightId}');
          await _tap(t, 'match_left_${id}_${first.leftId}');
          await _tap(t, 'match_clear_btn_$id');
          for (final pair in q.interaction.pairs) {
            await _tap(t, 'match_left_${id}_${pair.leftId}');
            await _tap(t, 'match_right_${id}_${pair.rightId}');
            _checkShortQuestion(t, q);
          }
          await _capture(t, 'match-ready');
          await _tap(t, 'match_submit_btn_$id');
          seen.add('match');
        case 'fill_blank_tiles':
          expect(_key('session_split_problem'), findsNothing);
          expect(_scroll(t).position.maxScrollExtent, 0);
          for (final tile in q.interaction.tileBank) {
            _visible(t, _key('fill_tile_${id}_${tile.id}'));
          }
          for (final tile in answer as List) {
            await _tap(t, 'fill_tile_${id}_$tile');
          }
          await _capture(t, 'fill-ready');
          await _tap(t, 'fill_blank_submit_btn_$id');
          expect(_scroll(t).position.maxScrollExtent, 0);
          for (final tile in q.interaction.tileBank) {
            _visible(t, _key('fill_tile_${id}_${tile.id}'));
          }
          seen.add('fill');
        case 'true_false_visual':
          await _tap(t, 'answer_tf_${id}_$answer', scroll: true);
        case 'single_choice_visual':
          await _tap(t, 'answer_opt_${id}_$answer', scroll: true);
        default:
          fail('Unexpected interaction at $id');
      }
      expect(_scroll(t).offset, 0);
      _visible(t, _key('bridge_next_question_btn'));
      _visible(t, _key('bridge_correct_feedback_banner'));
      _visible(t, find.text(q.prompt.text));
      if (q.gameplayType == 'matching_pairs' ||
          q.gameplayType == 'ordering_sequence') {
        await _capture(
          t,
          q.gameplayType == 'matching_pairs' ? 'match-solved' : 'order-solved',
        );
      } else {
        await _capture(t, 'solved-${questions.indexOf(q) + 1}');
      }
      if (q != questions.last) await _tap(t, 'bridge_next_question_btn');
    }
    expect(seen, {'order', 'match', 'fill'});
  });

  for (final size in [_small, const Size(1280, 800)]) {
    testWidgets('long sequences stay accessible, keep choices across hints '
        'and scroll to feedback at $size', (t) async {
      final q = (await _mount(t, size, longOrder: true)).first;
      final ids = q.answer.value as List;
      final id = q.questionId;
      expect(
        _key('session_split_problem'),
        size == _small ? findsOneWidget : findsNothing,
      );
      await _tap(t, 'order_item_${id}_${ids.first}', scroll: true);
      await _tap(t, 'hint_ladder_trigger_btn');
      expect(_key('hint_ladder_panel'), findsOneWidget);
      await _tap(t, 'hint_ladder_collapse_btn', scroll: true);
      expect(_key('order_clear_btn_$id'), findsOneWidget);
      for (final item in ids.skip(1)) {
        await _tap(t, 'order_item_${id}_$item', scroll: true);
      }
      if (size == _small) {
        expect(_scroll(t).position.maxScrollExtent, greaterThan(0));
        _scroll(t).jumpTo(0);
        await t.pumpAndSettle();
        await _capture(t, 'order-long');
        for (var page = 0; page < 8 && _scroll(t).position.extentAfter > 0; page++) {
          final before = _scroll(t).offset;
          await _tap(t, 'session_scroll_down');
          expect(_scroll(t).offset, greaterThan(before));
        }
        expect(_scroll(t).position.extentAfter, 0);
        expect(_key('session_scroll_down'), findsNothing);
        _visible(t, _key('order_submit_btn_$id'));
      }
      await _tap(t, 'order_move_right_${id}_1', scroll: true);
      await _tap(t, 'order_submit_btn_$id', scroll: true);
      expect(_scroll(t).offset, 0);
      _visible(t, _key('bridge_gentle_retry_banner'));
      if (size == _small) {
        expect(_key('session_scroll_down').hitTestable(), findsOneWidget);
      }
      if (size == _small) await _capture(t, 'order-retry');
      await _tap(t, 'order_move_left_${id}_2', scroll: true);
      await _tap(t, 'order_submit_btn_$id', scroll: true);
      expect(_scroll(t).offset, 0);
      _visible(t, _key('bridge_next_question_btn'));
      expect(_key('session_scroll_down'), findsNothing);
      if (size == _small) await _capture(t, 'order-long-solved');
    });
  }
}
