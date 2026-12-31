import 'dart:convert';
import 'dart:io';

import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:study_buddy/domain/dungeon/dungeon.dart';
import 'package:study_buddy/domain/pack_models/pack_models.dart';
import 'package:study_buddy/domain/sbp/sbp.dart';
import 'package:study_buddy/features/play_session/question_renderers/question_interaction_panel.dart';
import 'package:study_buddy/features/shared/theme/theme.dart';

import 'test_harness.dart';

const _library = String.fromEnvironment(
  'STUDY_BUDDY_GRADE_LIBRARY',
  defaultValue: 'assets/grade_library',
);

Iterable<QuestionItem> _readLessons() sync* {
  for (var grade = 1; grade <= 5; grade++) {
    final file = File('$_library/sh-2026-g$grade-voyage.sbp');
    final archive = const SbpArchiveCodec().decodeAndVerify(
      file.readAsBytesSync(),
    );
    final questions = [
      for (final path in archive.filesByPath.keys)
        if (path.startsWith('questions/') && path.endsWith('.json'))
          ...QuestionsDocument.fromJson(
            jsonDecode(archive.readUtf8File(path)!) as Map<String, dynamic>,
          ).questions,
    ];
    expect(questions, isNotEmpty, reason: file.path);
    yield* questions;
  }
}

Iterable<String> _labels(QuestionItem question, int step) sync* {
  final interaction = question.interaction;
  for (final option in [...interaction.options, ...interaction.tileBank]) {
    yield option.label;
  }
  for (final pair in interaction.pairs) {
    yield pair.leftLabel;
    yield pair.rightLabel;
  }
  for (final item in interaction.bucketItems) {
    yield item.label;
  }
  for (final bucket in interaction.buckets) {
    yield bucket.label;
  }
  for (final item in interaction.sequenceItems) {
    yield item.label;
  }
  for (final spot in interaction.hotspots) {
    yield spot.label;
  }
  if (interaction.targetUtterance != null) {
    yield interaction.targetUtterance!.text;
  }
  for (final prior in interaction.steps.take(step)) {
    yield prior.options.singleWhere((o) => o.id == prior.correctOptionId).label;
  }
  if (step < interaction.steps.length) {
    yield interaction.steps[step].promptText;
    yield* interaction.steps[step].options.map((o) => o.label);
  }
}

/// Check the rendered paragraphs, not just the input strings retained by Text.
/// Traverse each small panel once, regardless of the number of answer options.
void _checkLayout(WidgetTester t, QuestionItem q, int step) {
  final reason = '${q.questionId} step $step';
  final panel = t.element(find.byType(QuestionInteractionPanel));
  final labels = _labels(q, step).toSet();
  final targets = <String, Rect>{};
  final scene = panel.findRenderObject()! as RenderBox;
  final panelRect = scene.localToGlobal(Offset.zero) & scene.size;
  void check(Element e) {
    final widget = e.widget;
    if (widget is RichText) {
      final value = widget.text.toPlainText();
      if (labels.remove(value)) {
        final paragraph = e.renderObject! as RenderParagraph;
        final rect = paragraph.localToGlobal(Offset.zero) & paragraph.size;
        if (paragraph.didExceedMaxLines ||
            rect.width <= 0 ||
            rect.height <= 0 ||
            !panelRect.inflate(1).contains(rect.topLeft) ||
            !panelRect.inflate(1).contains(rect.bottomRight)) {
          fail('$reason has clipped text "$value" at $rect within $panelRect');
        }
      }
    }
    final key = widget.key;
    // The picture canvas itself owns the coordinate hit test. Only compare
    // actual answer and command targets to their peers.
    if (key is ValueKey<String> &&
        !key.value.startsWith('spot_canvas_') &&
        (widget is AnswerOptionCard ||
            widget is TactileGameButton ||
            widget is GestureDetector ||
            widget is IconButton ||
            widget is VoiceSpeakerButton)) {
      final box = e.findRenderObject()! as RenderBox;
      final rect = box.localToGlobal(Offset.zero) & box.size;
      // Measure in layout coordinates. Subtracting two fractional global
      // offsets after scrolling can turn an exact 56dp into 55.99999999999.
      if (box.size.shortestSide < 56) {
        fail('$reason has a small target ${key.value} of ${box.size} at $rect');
      }
      for (final target in targets.entries) {
        if (target.value.overlaps(rect)) {
          fail('$reason overlaps ${key.value} with ${target.key}');
        }
      }
      targets[key.value] = rect;
    }
    e.visitChildren(check);
  }

  panel.visitChildren(check);
  if (labels.isNotEmpty) fail('$reason is missing labels $labels');
  expect(t.takeException(), isNull, reason: reason);
}

typedef _Frame = ({QuestionItem q, int step});

Future<void> _tap(WidgetTester t, String key) async {
  final target = find.byKey(ValueKey(key));
  await t.ensureVisible(target);
  await t.pumpAndSettle();
  final size = t.getSize(target);
  expect(size.shortestSide, greaterThanOrEqualTo(56), reason: key);
  expect(target.hitTestable(), findsOneWidget, reason: key);
  await t.tap(target);
  await t.pumpAndSettle();
  expect(t.takeException(), isNull, reason: key);
}

Future<ValueNotifier<_Frame>> _mount(
  WidgetTester t,
  Size screen,
  QuestionItem initial, {
  ValueChanged<Object?>? onSubmit,
}) async {
  setTabletViewport(t, size: screen);
  final frame = ValueNotifier<_Frame>((q: initial, step: 0));
  addTearDown(frame.dispose);
  await t.pumpWidget(
    MaterialApp(
      theme: buildStudyBuddyTheme(),
      home: Scaffold(
        body: Center(
          // The lab's side list and prompt padding leave less width than
          // the ordinary full-width dungeon. The answer area scrolls vertically.
          child: SizedBox(
            width: screen.width - (screen.width <= 1024 ? 384 : 436),
            height: screen.height * 0.52,
            child: SingleChildScrollView(
              child: ValueListenableBuilder<_Frame>(
                valueListenable: frame,
                builder: (_, current, _) {
                  final q = current.q;
                  return QuestionInteractionPanel(
                    key: ValueKey(q.questionId),
                    question: q,
                    packRootPath: 'assets/grade_library',
                    showPinyin: q.grade <= 2,
                    isLockedCorrect: false,
                    lastSubmittedAnswer: null,
                    lastWasWrong: false,
                    retryShakeNonce: 0,
                    lockedGuidedStepAnswers: [
                      for (final step in q.interaction.steps.take(current.step))
                        step.correctOptionId,
                    ],
                    onSubmitGuidedStep: (_, _) {},
                    onSubmitAnswer: onSubmit ?? (_) {},
                  );
                },
              ),
            ),
          ),
        ),
      ),
    ),
  );
  return frame;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late final List<QuestionItem> questions;
  setUpAll(() async {
    questions = _readLessons().toList();
    expect(
      questions.map((q) => q.gameplayType).toSet(),
      GameModeCompat.allGameplayTypes,
    );
    for (final (family, file) in [
      ('Roboto', 'Roboto-Regular.ttf'),
      ('Noto Sans SC', 'NotoSansSC-Regular.otf'),
      ('Noto Sans Symbols 2', 'NotoSansSymbols2-Regular.ttf'),
    ]) {
      final bytes = File('assets/fonts/$file').readAsBytesSync();
      final loader = FontLoader(family)
        ..addFont(Future.value(ByteData.sublistView(bytes)));
      await loader.load();
    }
  });

  for (final size in [const Size(1024, 528), const Size(1280, 800)]) {
    testWidgets('all installed grade-pack choices are readable at $size', (
      t,
    ) async {
      final frame = await _mount(t, size, questions.first);
      for (final question in questions) {
        for (var step = 0; step <= question.interaction.steps.length; step++) {
          frame.value = (q: question, step: step);
          await t.pump();
          _checkLayout(t, question, step);
        }
      }
    });

    testWidgets(
      'long selections remain readable, movable and removable at $size',
      (t) async {
        QuestionItem longest(String type) {
          int width(QuestionItem q) => _labels(
            q,
            0,
          ).map((s) => s.length).reduce((a, b) => a > b ? a : b);
          return questions
              .where((q) => q.gameplayType == type)
              .reduce((a, b) => width(a) >= width(b) ? a : b);
        }

        final spot = longest('spot_and_tap');
        Object? submitted;
        final frame = await _mount(
          t,
          size,
          spot,
          onSubmit: (value) => submitted = value,
        );
        expect(
          find.byKey(ValueKey('spot_grid_${spot.questionId}')),
          findsOneWidget,
        );
        for (final id in spot.answer.value as List) {
          await _tap(t, 'spot_hotspot_${spot.questionId}_$id');
        }
        await _tap(t, 'spot_submit_btn_${spot.questionId}');
        expect(
          const QuestionEvaluator().evaluate(spot, submitted).isCorrect,
          isTrue,
        );

        final order = longest('ordering_sequence');
        frame.value = (q: order, step: 0);
        await t.pumpAndSettle();
        for (final item in order.interaction.sequenceItems) {
          await _tap(t, 'order_item_${order.questionId}_${item.itemId}');
        }
        _checkLayout(t, order, 0);
        await _tap(t, 'order_move_left_${order.questionId}_1');
        await _tap(t, 'order_move_right_${order.questionId}_0');
        await _tap(t, 'order_slot_${order.questionId}_0');

        final sort = longest('sorting_buckets');
        frame.value = (q: sort, step: 0);
        await t.pumpAndSettle();
        final item = sort.interaction.bucketItems.reduce(
          (a, b) => a.label.length >= b.label.length ? a : b,
        );
        for (final piece in sort.interaction.bucketItems) {
          await _tap(t, 'sort_item_${sort.questionId}_${piece.itemId}');
          await _tap(
            t,
            'sort_bucket_${sort.questionId}_${piece.targetBucketId}',
          );
        }
        expect(find.text(item.label), findsOneWidget);
        await _tap(t, 'sort_submit_btn_${sort.questionId}');
        expect(
          const QuestionEvaluator().evaluate(sort, submitted).isCorrect,
          isTrue,
        );
        await _tap(t, 'sort_placed_${sort.questionId}_${item.itemId}');
        expect(
          find.byKey(ValueKey('sort_item_${sort.questionId}_${item.itemId}')),
          findsOneWidget,
        );

        final fill = longest('fill_blank_tiles');
        frame.value = (q: fill, step: 0);
        await t.pumpAndSettle();
        final tile = fill.interaction.tileBank.reduce(
          (a, b) => a.label.length >= b.label.length ? a : b,
        );
        await _tap(t, 'fill_tile_${fill.questionId}_${tile.id}');
        expect(find.text(tile.label), findsNWidgets(2));
        await _tap(t, 'fill_blank_slot_${fill.questionId}_0');

        final multi = longest('multi_choice_visual');
        frame.value = (q: multi, step: 0);
        await t.pumpAndSettle();
        for (final id in multi.answer.value as List) {
          await _tap(t, 'multi_opt_${multi.questionId}_$id');
        }
        _checkLayout(t, multi, 0);
        await _tap(t, 'multi_submit_btn_${multi.questionId}');
        expect(
          const QuestionEvaluator().evaluate(multi, submitted).isCorrect,
          isTrue,
        );

        final audio = longest('audio_listen_pick');
        frame.value = (q: audio, step: 0);
        await t.pumpAndSettle();
        await _tap(t, 'audio_listen_play_btn_${audio.questionId}');
        final script = audio.prompt.listenAudio ?? audio.prompt.voiceScript;
        final replay = find.text('再听一遍：${script.text}');
        expect(
          t.renderObject<RenderParagraph>(replay).didExceedMaxLines,
          isFalse,
        );
      },
    );
  }
}
