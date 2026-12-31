import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:study_buddy/domain/curriculum/course_scope.dart';
import 'package:study_buddy/domain/curriculum/lesson_discovery.dart';
import 'package:study_buddy/domain/curriculum/textbook_directory.dart';
import 'package:study_buddy/domain/pack_models/pack_models.dart';

void main() {
  const root = 'assets/packs/sh-2026-g1s1-starter';
  final raw = Directory('$root/dungeons').listSync().whereType<File>().first;
  final base =
      jsonDecode(raw.readAsStringSync())['dungeons'][0] as Map<String, dynamic>;
  final unit =
      jsonDecode(File('$root/curriculum.json').readAsStringSync())['units'][0]
          as Map<String, dynamic>;

  StudyLesson lesson(String id, {bool review = false}) => StudyLesson(
    dungeon: Dungeon.fromJson({
      ...base,
      'dungeon_id': id,
      'title': '营地$id',
      'challenge_source': {
        ...base['challenge_source'] as Map<String, dynamic>,
        if (review) 'mode': 'dynamic_mistakes',
      },
    }),
    unit: CurriculumUnit.fromJson({...unit, 'title': '灯塔畔的$id'}),
    materialId: 'guide$id',
    videoId: 'movie$id',
  );

  final a = lesson('A');
  final b = lesson('B');
  final c = lesson('C');
  StudyChapter chapter(
    String source,
    String title,
    List<StudyLesson> lessons,
  ) => StudyChapter(
    subject: 'math',
    source: source,
    title: title,
    lessons: lessons,
  );

  final mapped = chapter('沪教目录参考', '第 2 单元 色彩', [a, b]);
  final other = chapter('课外探索', '城市观察', [c]);

  test('the pack chapter separator keeps exploration distinct from a school source', () {
    for (final label in ['原创拓展', '课外探索 · 城市观察', '原创拓展 · 动手做']) {
      final parsed = chaptersForBook(
        book: (grade: 1, semester: 's1'),
        scope: const CourseScope(questions: {}),
        dungeons: [a.dungeon],
        units: {
          a.dungeon.unitId!: CurriculumUnit.fromJson({
            ...unit,
            'textbook_chapter_ref': label,
          }),
        },
        materials: const {},
        videos: const {},
      );
      expect(findLessons(parsed, source: LessonSource.textbook), isEmpty);
      expect(
        findLessons(
          parsed,
          source: LessonSource.exploration,
        ).single.chapter.title,
        label.split(' · ').last,
      );
    }
  });

  test('search keeps chapter order and limits a topic match to its lesson', () {
    final chapters = [mapped, other];
    List<String> titles(String query) => findLessons(
      chapters,
      query: query,
    ).expand((r) => r.lessons).map((l) => l.dungeon.title).toList();
    expect(titles(' 第2单元 '), ['营地A', '营地B']);
    expect(titles('营地 a'), ['营地A']);
    expect(titles('灯塔畔的b'), ['营地B']);
    expect(titles('课外探索'), ['营地C']);
    expect(titles(a.unit!.knowledgePoints.first.title), ['营地A', '营地B', '营地C']);
    expect(titles('  '), ['营地A', '营地B', '营地C']);
    expect(titles('其他课'), isEmpty);
    expect(mapped.lessons, [a, b]);
  });

  test(
    'only identified sources are filtered, keeping old activities in all',
    () {
      final sources = [
        mapped,
        chapter('过渡目录', '单元', [a]),
        chapter('沪教主题参考', 'Unit 2', [b]),
        chapter('统编语文参考', '单元', [c]),
        chapter('人教英语主题', '单元', [a]),
        chapter('科学主题', '单元', [a]),
        chapter('道德与法治主题', '单元', [a]),
        other,
        chapter('', '原创拓展', [a]),
        chapter('原创拓展', '动手做', [a]),
        chapter('自定义', '主题', [a]),
        chapter('', '更多活动', [a]),
      ];
      Iterable<StudyChapter> selected(LessonSource value) =>
          findLessons(sources, source: value).map((r) => r.chapter);
      expect(selected(LessonSource.all), sources);
      expect(selected(LessonSource.textbook), sources.take(7));
      expect(selected(LessonSource.exploration), sources.sublist(7, 10));
      expect(
        findLessons(sources, source: LessonSource.textbook, query: '城市观察'),
        isEmpty,
      );
    },
  );

  test(
    'unfinished preparation outranks new lessons and skips dynamic review',
    () {
      final chapters = [
        chapter('', '更多活动', [lesson('R', review: true)]),
        mapped,
        other,
      ];
      LessonPlan plan({
        List<String> cleared = const [],
        List<(String, String)> recent = const [],
        Set<(String, String)> completed = const {},
      }) => planLessons(
        chapters,
        isCleared: cleared.contains,
        recentActivities: recent,
        completedActivities: completed,
      );
      expect(plan(), (next: a, prepared: false, cleared: 0, total: 3));
      const history = [
        ('preview', 'guideR'),
        ('preview', 'movieA'),
        ('video_lesson', 'movieC'),
        ('preview', 'guideB'),
      ];
      expect(plan(recent: history), (
        next: c,
        prepared: true,
        cleared: 0,
        total: 3,
      ));
      expect(plan(recent: history, cleared: ['C']).next, b);
      expect(plan(completed: {('preview', 'guideB')}).next, b);
      expect(plan(cleared: ['A', 'B', 'C']), (
        next: null,
        prepared: false,
        cleared: 3,
        total: 3,
      ));
      expect(plan(cleared: ['A', 'C'], recent: history), (
        next: b,
        prepared: true,
        cleared: 2,
        total: 3,
      ));
    },
  );
}
