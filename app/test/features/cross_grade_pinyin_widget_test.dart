import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:study_buddy/data/audio/audio_voice_service.dart';
import 'package:study_buddy/features/homework_lab/homework_lab_screen.dart';
import 'package:study_buddy/features/play_session/play_session.dart';
import 'package:study_buddy/features/preview_guide/preview_guide_screen.dart';
import 'package:study_buddy/features/providers/providers.dart';
import 'package:study_buddy/features/shared/theme/theme.dart';
import 'package:study_buddy/features/story_theater/story_theater_screen.dart';
import 'package:study_buddy/features/video_theater/video_theater.dart';

import 'test_harness.dart';

Finder _key(String id) => find.byKey(ValueKey(id));

Future<void> _tap(WidgetTester t, String id) async {
  final button = _key(id);
  expect(button.hitTestable(), findsOneWidget, reason: id);
  expect(t.getSize(button).shortestSide, greaterThanOrEqualTo(56), reason: id);
  await t.tap(button);
  await t.pump();
  await t.pump(const Duration(milliseconds: 350));
  await t.pumpAndSettle();
  expect(t.takeException(), isNull, reason: id);
}

Future<ProviderContainer> _setup(WidgetTester t, int grade) async {
  setTabletViewport(t, size: const Size(1024, 528));
  final db = createMemoryDriftBundle();
  addTearDown(db.close);
  await seedCompletedOnboardingProfile(db, grade: grade);
  final c = ProviderContainer(
    overrides: buildTestOverrides(
      storage: db,
      voiceService: RecordingAudioVoiceService(),
    ),
  );
  addTearDown(c.dispose);
  await c.read(gameSessionControllerProvider.future);
  c.read(parentGateTokenProvider.notifier).grantAccess();
  for (final edition in [1, 5]) {
    final file = File('assets/grade_library/sh-2026-g$edition-voyage.sbp');
    await c
        .read(gameSessionControllerProvider.notifier)
        .importExternalSbpBytes(file.readAsBytesSync());
  }
  return c;
}

Future<void> _open(WidgetTester t, ProviderContainer c, Widget screen) async {
  await t.pumpWidget(
    UncontrolledProviderScope(
      container: c,
      child: MaterialApp(theme: buildStudyBuddyTheme(), home: screen),
    ),
  );
  await t.pumpAndSettle();
  expect(t.takeException(), isNull);
}

void main() {
  setUpAll(() async {
    for (final (family, path) in [
      ('Roboto', 'assets/fonts/Roboto-Regular.ttf'),
      ('Noto Sans SC', 'assets/fonts/NotoSansSC-Regular.otf'),
    ]) {
      final loader = FontLoader(family)..addFont(rootBundle.load(path));
      await loader.load();
    }
  });

  for (final (profile, title) in [(1, '上海时光长廊'), (5, '米粒的行李箱')]) {
    testWidgets('grade $profile reading $title sees pinyin controls only '
        'when its text is annotated', (t) async {
      final c = await _setup(t, profile);
      final game = c.read(gameSessionControllerProvider).requireValue;
      expect(game.showPinyinByDefault, profile == 1);
      final pack = game.pack;
      final story = pack.stories.singleWhere((s) => s.title == title);
      final entry = story.nodes.singleWhere(
        (s) => s.nodeId == story.entryNodeId,
      );
      final guide = pack.materials.singleWhere((m) => m.title == title);
      final slide = guide.slides.first;
      final question = pack.questionsById[guide.quickCheckQuestionIds.first]!;
      final annotated = guide.grade == 1;
      final toggle = annotated ? findsOneWidget : findsNothing;
      Future<void> check(String id, String text, String? pinyin) async {
        expect(find.text(text), findsWidgets, reason: id);
        expect(_key(id), toggle, reason: id);
        if (annotated) {
          expect(pinyin, isNotEmpty);
          expect(find.text(pinyin!), findsNothing, reason: id);
          await _tap(t, id);
          expect(find.text(pinyin), findsWidgets, reason: id);
        } else {
          expect(pinyin, isNull);
        }
      }

      await _open(t, c, StoryTheaterScreen(storyId: story.storyId));
      await check('story_pinyin_toggle_btn', entry.text, entry.pinyinText);
      await _tap(t, 'story_replay_voice_btn');

      await _open(t, c, PreviewGuideScreen(materialId: guide.materialId));
      await check(
        'preview_pinyin_toggle_btn',
        slide.bodyText,
        slide.pinyinText,
      );
      for (final _ in guide.slides) {
        await _tap(t, 'preview_next_slide_btn');
      }
      expect(_key('preview_quick_check_card'), findsOneWidget);
      expect(_key('preview_pinyin_toggle_btn'), toggle);
      if (annotated) {
        expect(find.text(question.prompt.pinyinText!), findsOneWidget);
      }

      await _open(t, c, PlaySessionScreen(dungeonId: story.triggerTargetId!));
      final playQuestion = t
          .widget<QuestionInteractionPanel>(
            find.byType(QuestionInteractionPanel),
          )
          .question;
      await check(
        'bridge_pinyin_toggle_btn',
        playQuestion.prompt.text,
        playQuestion.prompt.pinyinText,
      );
      await _tap(t, 'bridge_prompt_voice_btn');

      await _open(t, c, HomeworkLabScreen(initialKpId: guide.kpIds.first));
      await check(
        'homework_pinyin_btn',
        question.prompt.text,
        question.prompt.pinyinText,
      );

      await _open(
        t,
        c,
        VideoLessonPlayerScreen(videoId: guide.relatedVideoId!),
      );
      await check('video_pinyin_btn', slide.bodyText, slide.pinyinText);
      for (var i = 0; i < 3; i++) {
        await _tap(t, 'video_next_btn');
      }
      expect(_key('video_pause_check'), findsOneWidget);
      expect(_key('video_pinyin_btn'), toggle);
      if (annotated) {
        expect(find.text(question.prompt.pinyinText!), findsOneWidget);
      }
      await _tap(t, 'video_hint_btn');
      expect(_key('hint_ladder_panel'), findsOneWidget);
      expect(_key('video_pinyin_btn'), toggle);
      await _tap(t, 'video_repeat_question_btn');
    });
  }

  testWidgets('an unannotated review does not clear a manual reading choice', (
    t,
  ) async {
    final c = await _setup(t, 5);
    final pack = c.read(gameSessionControllerProvider).requireValue.pack;
    final story = pack.stories.singleWhere((s) => s.title == '米粒的行李箱');
    final firstYear = pack
        .questionsForDungeon(story.triggerTargetId!)
        .where((q) => q.gameplayType == 'single_choice_visual');
    final fifthYear = pack.questions.firstWhere(
      (q) => q.grade == 5 && q.gameplayType == 'single_choice_visual',
    );
    final questions = [firstYear.first, fifthYear, firstYear.last];
    expect(questions.first.questionId, isNot(questions.last.questionId));
    await _open(
      t,
      c,
      PlaySessionScreen(
        dungeonId: story.triggerTargetId!,
        overrideQuestions: questions,
      ),
    );
    const id = 'bridge_pinyin_toggle_btn';
    await _tap(t, id);
    for (final q in questions) {
      expect(find.text(q.prompt.text), findsOneWidget);
      if (q.grade == 5) {
        expect(_key(id), findsNothing);
      } else {
        expect(_key(id), findsOneWidget);
        expect(find.text(q.prompt.pinyinText!), findsOneWidget);
      }
      if (q == questions.last) break;
      final answer = 'answer_opt_${q.questionId}_${q.answer.value}';
      await t.ensureVisible(_key(answer));
      await t.pumpAndSettle();
      await _tap(t, answer);
      await _tap(t, 'bridge_next_question_btn');
    }
  });
}
