import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:study_buddy/domain/curriculum/course_scope.dart';
import 'package:study_buddy/domain/models/models.dart';
import 'package:study_buddy/domain/pack_models/pack_models.dart';

MistakeRecord _record(String id) => MistakeRecord(
  profileId: 'child',
  questionId: id,
  kpId: 'skill',
  wrongAnswerJson: '"A"',
  nextReviewAt: 2,
  createdAt: 1,
);

void main() {
  const first = (grade: 1, semester: 's1');
  const upper = (grade: 4, semester: 's1');
  const lower = (grade: 4, semester: 's2');

  test('book selection keeps pack order, prefers current semester, recovers '
      'when a selected book is no longer present', () {
    final rows = [first, lower, upper, lower];
    CourseShelf<CourseBook> shelf(
      List<CourseBook> source, [
      CourseBook? selection,
    ]) => CourseShelf.of(
      source,
      (b) => b,
      preferred: lower,
      selection: selection,
    );
    final current = shelf(rows);
    expect(current.books, [first, upper, lower]);
    expect(current.book, lower);
    expect(current.items, [lower, lower]);
    expect(shelf(rows, first).items, [first]);
    expect(shelf([first, upper], lower).book, upper);
    final missing = shelf([first], upper);
    expect(missing.books, [first]);
    expect(missing.book, isNull);
    expect(missing.items, isEmpty);
    expect(shelf([first]).items, isEmpty);
    expect(shelf([first], first).items, [first]);
    expect(shelf([]).items, isEmpty);
    expect(shelf([]).book, isNull);
  });

  test(
    'disabled subjects and uninstalled questions are ineligible for review',
    () {
      const enabled = CourseScope(enabledSubjects: ['math'], questions: {});
      expect(enabled.allowsSubject('math'), isTrue);
      expect(enabled.allowsSubject('english'), isFalse);
      final missing = _record('missing');
      expect(enabled.reviewAvailability(missing), ReviewAvailability.offShelf);
      expect(
        enabled.reviewAvailability(missing.copyWith(srsStage: 5)),
        ReviewAvailability.mastered,
      );
      expect(
        const CourseScope(
          enabledSubjects: [],
          questions: {},
        ).allowsSubject('math'),
        isFalse,
      );
      expect(const CourseScope(questions: {}).allowsSubject('math'), isTrue);
    },
  );

  test('a differently labelled lesson cannot reveal a disabled question', () {
    List<Map<String, dynamic>> rows(String name) {
      final dir = Directory('assets/packs/sh-2026-g1s1-starter/$name');
      final file = dir.listSync().whereType<File>().singleWhere(
        (f) => f.path.endsWith('.json'),
      );
      final root = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
      return (root[name] as List).cast<Map<String, dynamic>>();
    }

    final questions = {
      for (final q in rows('questions').map(QuestionItem.fromJson))
        q.questionId: q,
    };
    final scope = CourseScope(
      questions: questions,
      enabledSubjects: ['english'],
    );
    final unrestricted = CourseScope(questions: questions);
    final dungeon = Dungeon.fromJson({
      ...rows('dungeons').first,
      'subject': 'english',
    });
    final material = LearningMaterial.fromJson({
      ...rows('materials').first,
      'subject': 'english',
    });
    final video = VideoLesson.fromJson({
      ...rows('videos').first,
      'subject': 'english',
    });
    expect(unrestricted.allowsDungeon(dungeon), isTrue);
    expect(unrestricted.allowsMaterial(material), isTrue);
    expect(unrestricted.allowsVideo(video), isTrue);
    expect(scope.allowsDungeon(dungeon), isFalse);
    expect(scope.allowsMaterial(material), isFalse);
    expect(scope.allowsVideo(video), isFalse);
    expect(
      scope.reviewAvailability(
        _record(dungeon.challengeSource.questionIds.first),
      ),
      ReviewAvailability.paused,
    );
    final english = questions.values.firstWhere((q) => q.subject == 'english');
    expect(
      scope.reviewAvailability(_record(english.questionId)),
      ReviewAvailability.ready,
    );
  });
}
