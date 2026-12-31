import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:study_buddy/domain/curriculum/course_scope.dart';
import 'package:study_buddy/domain/curriculum/textbook_directory.dart';
import 'package:study_buddy/domain/pack_models/pack_models.dart';

Map<String, dynamic> _first(String name) {
  const path = 'assets/packs/sh-2026-g1s1-starter';
  final file = name == 'units'
      ? File('$path/curriculum.json')
      : Directory('$path/$name')
            .listSync()
            .whereType<File>()
            .firstWhere((file) => file.path.endsWith('.json'));
  return (jsonDecode(file.readAsStringSync())[name] as List).first
      as Map<String, dynamic>;
}

void main() {
  final dungeonJson = _first('dungeons');
  final unitJson = _first('units');
  final videoJson = _first('videos');
  final materialJson = _first('materials');
  Dungeon dungeon(
    String id, {
    String subject = 'math',
    String semester = 's1',
  }) => Dungeon.fromJson({
    ...dungeonJson,
    'dungeon_id': id,
    'unit_id': id,
    'subject': subject,
    'semester': semester,
  });
  CurriculumUnit unit(String id, int order, String? title) =>
      CurriculumUnit.fromJson({
        ...unitJson,
        'unit_id': id,
        'order': order,
        'textbook_chapter_ref': title,
      });
  test(
    'theater keeps source order within groups and never guesses a chapter',
    () {
      final first = unit('first', 1, '目录参考 · 1');
      final point = first.knowledgePoints.first.kpId;
      VideoLesson video(
        String id, {
        String status = 'storyboard_ready',
        String? art,
        List<String>? ids,
        String semester = 's1',
        String subject = 'math',
      }) => VideoLesson.fromJson({
        ...videoJson,
        'video_id': id,
        'production_status': status,
        'semester': semester,
        'subject': subject,
        'kp_ids': ids ?? [point],
        'scenes': [
          {
            ...videoJson['scenes'][0],
            'frame_asset': art == null
                ? null
                : {
                    'status': art,
                    'path': 'assets/images/sample.webp',
                    'alt_text': '插画',
                  },
          },
        ],
      });
      final rows = theaterProgram(
        [
          video('one', art: 'planned'),
          video('hidden', status: 'draft_script', art: 'ready'),
          video('picture', art: 'ready'),
          video('two'),
          video('movie', status: 'verified'),
          video('otherBook', semester: 's2'),
          video('otherSubject', subject: 'english'),
          video('unknown', ids: [point, 'missing']),
        ],
        [first],
      );
      expect(rows.map((item) => item.lesson.videoId), [
        'picture',
        'movie',
        'one',
        'two',
        'otherBook',
        'otherSubject',
        'unknown',
      ]);
      expect(rows.map((item) => item.chapter), [
        null,
        null,
        first.textbookChapterRef,
        first.textbookChapterRef,
        null,
        null,
        null,
      ]);
    },
  );

  List<StudyChapter> chapters(
    List<Dungeon> stages,
    List<CurriculumUnit> units, {
    List<String>? enabled,
    List<LearningMaterial> materials = const [],
    List<VideoLesson> videos = const [],
  }) => chaptersForBook(
    book: (grade: 1, semester: 's1'),
    scope: CourseScope(questions: const {}, enabledSubjects: enabled),
    dungeons: stages,
    units: {for (final u in units) u.unitId: u},
    materials: {for (final m in materials) m.materialId: m},
    videos: {for (final v in videos) v.videoId: v},
  );

  test('numeric units precede 10 and lessons use curriculum order, not the stable ID', () {
    final rows = chapters(
      [dungeon('a'), dungeon('b'), dungeon('c')],
      [
        unit('a', 1, '主题参考 · Unit 10 Places'),
        unit('b', 4, '主题参考 · Unit 2 Animals'),
        unit('c', 3, '主题参考 · Unit 2 Animals'),
      ],
    );
    expect(rows.map((r) => r.title), ['Unit 2 Animals', 'Unit 10 Places']);
    expect(rows.first.source, '主题参考');
    expect(rows.first.lessons.map((l) => l.dungeon.dungeonId), ['c', 'b']);
  });

  test('a mixed shelf starts with mapped chapters and keeps older activities accessible', () {
    final stages = [
      dungeon('old'),
      dungeon('other', subject: 'literacy'),
      dungeon('mapped'),
    ];
    final units = [
      unit('old', 1, '一年级第一学期 · 第3单元 旧课'),
      unit('mapped', 1, '沪教目录参考 · 2 认识图形'),
    ];
    for (final order in [stages, stages.reversed.toList()]) {
      final rows = chapters(order, units);
      expect(rows.map((r) => r.subject), ['math', 'math', 'literacy']);
      expect(rows.map((r) => r.title), ['2 认识图形', '第3单元 旧课', '更多活动']);
    }
  });

  test('term and subject restrictions survive missing, stale and overlapping chapters', () {
    final stages = [
      dungeon('a'),
      dungeon('b', subject: 'english'),
      dungeon('c', semester: 's2'),
      dungeon('d'),
      dungeon('e'),
    ];
    final units = [
      unit('a', 1, '同名单元'),
      unit('d', 2, null),
      CurriculumUnit.fromJson({
        ...unitJson,
        'unit_id': 'e',
        'subject': 'english',
        'textbook_chapter_ref': '其他学科',
      }),
    ];
    final rows = chapters(stages, units, enabled: ['math']);
    expect(rows.expand((r) => r.lessons).map((l) => l.dungeon.dungeonId), [
      'a',
      'd',
      'e',
    ]);
    expect(rows.last.title, '更多活动');
    expect(rows.map((r) => r.title), isNot(contains('其他学科')));
    expect(chapters(stages, units, enabled: []), isEmpty);
  });

  test('only resolvable, same-course materials and playable videos can be launched', () {
    StudyLesson read(Map<String, dynamic> m, Map<String, dynamic> v) =>
        chapters(
          [dungeon('a')],
          [],
          materials: [LearningMaterial.fromJson(m)],
          videos: [VideoLesson.fromJson(v)],
        ).single.lessons.single;
    final full = read(materialJson, videoJson);
    expect(full.materialId, materialJson['material_id']);
    expect(full.videoId, videoJson['video_id']);
    final draft = read(
      {...materialJson, 'semester': 's2'},
      {...videoJson, 'production_status': 'draft_script'},
    );
    expect(draft.materialId, isNull);
    expect(draft.videoId, isNull);
    final foreign = read(
      {...materialJson, 'subject': 'english'},
      {
        ...videoJson,
        'kp_ids': ['unrelated'],
      },
    );
    expect(foreign.materialId, isNull);
    expect(foreign.videoId, isNull);
  });
}
