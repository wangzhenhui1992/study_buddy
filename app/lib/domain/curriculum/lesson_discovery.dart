import 'textbook_directory.dart';

enum LessonSource { all, textbook, exploration }

/// Keep the real chapter (including its stable bookmark and completion state)
/// even when a keyword only matches a single lesson inside it.
typedef LessonMatch = ({StudyChapter chapter, List<StudyLesson> lessons});

/// The public pack format also permits free text and chapters without a
/// source. Only the known authoring labels are evidence for these filters.
LessonSource? _sourceOf(StudyChapter chapter) => switch (chapter.source) {
  '沪教目录参考' ||
  '过渡目录' ||
  '沪教主题参考' ||
  '统编语文参考' ||
  '人教英语主题' ||
  '科学主题' ||
  '道德与法治主题' => LessonSource.textbook,
  '原创拓展' || '课外探索' => LessonSource.exploration,
  '' when chapter.title == '原创拓展' => LessonSource.exploration,
  _ => null,
};

final _spaces = RegExp(r'\s+');
String _normalize(String value) => value.toLowerCase().replaceAll(_spaces, '');

/// Search the current book and subject only. Avoid searching unrelated points
/// from a shared unit or using question text, hints or answers as keywords.
List<LessonMatch> findLessons(
  Iterable<StudyChapter> chapters, {
  LessonSource source = LessonSource.all,
  String query = '',
}) {
  final term = _normalize(query);
  bool matches(String? text) => text != null && _normalize(text).contains(term);
  bool matchesLesson(StudyLesson lesson) {
    final dungeon = lesson.dungeon;
    final unit = lesson.unit;
    if (matches(dungeon.title) || matches(unit?.title)) return true;
    return unit?.knowledgePoints.any(
          (kp) =>
              dungeon.kpIds.contains(kp.kpId) &&
              (matches(kp.title) || matches(kp.kidFriendlyTitle)),
        ) ??
        false;
  }

  final result = <LessonMatch>[];
  for (final chapter in chapters) {
    if (source != LessonSource.all && _sourceOf(chapter) != source) continue;
    final all =
        term.isEmpty || matches(chapter.source) || matches(chapter.title);
    final lessons = all
        ? chapter.lessons
        : chapter.lessons.where(matchesLesson).toList();
    if (lessons.isNotEmpty) result.add((chapter: chapter, lessons: lessons));
  }
  return result;
}

typedef LessonPlan = ({
  StudyLesson? next,
  bool prepared,
  int cleared,
  int total,
});

/// Use the same unlocked, playable chapters as the directory. Dynamic review
/// is a separate, changing queue and does not count as an unfinished lesson.
/// The recent session window runs newest first. For older activity, fall back
/// to curriculum order using the persistent completion keys.
LessonPlan planLessons(
  Iterable<StudyChapter> chapters, {
  required bool Function(String) isCleared,
  required Iterable<(String, String)> recentActivities,
  required Set<(String, String)> completedActivities,
}) {
  StudyLesson? first;
  final byActivity = <(String, String), StudyLesson>{};
  var total = 0;
  var cleared = 0;
  for (final lesson in chapters.expand((chapter) => chapter.lessons)) {
    final d = lesson.dungeon;
    if (d.challengeSource.mode != 'fixed_questions') continue;
    total++;
    if (isCleared(d.dungeonId)) {
      cleared++;
      continue;
    }
    first ??= lesson;
    if (lesson.materialId case final id?) {
      byActivity.putIfAbsent(('preview', id), () => lesson);
    }
    if (lesson.videoId case final id?) {
      byActivity.putIfAbsent(('video_lesson', id), () => lesson);
    }
  }

  final recent = recentActivities
      .map((key) => byActivity[key])
      .nonNulls
      .firstOrNull;
  final prepared =
      recent ??
      byActivity.entries
          .where((entry) => completedActivities.contains(entry.key))
          .firstOrNull
          ?.value;
  return (
    next: prepared ?? first,
    prepared: prepared != null,
    cleared: cleared,
    total: total,
  );
}
