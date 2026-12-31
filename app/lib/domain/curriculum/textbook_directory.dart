import '../pack_models/pack_models.dart';
import '../video/video.dart';
import 'course_scope.dart';

class StudyLesson {
  const StudyLesson({
    required this.dungeon,
    required this.unit,
    required this.materialId,
    required this.videoId,
  });
  final Dungeon dungeon;
  final CurriculumUnit? unit;
  final String? materialId;
  final String? videoId;
}

class StudyChapter {
  const StudyChapter({
    required this.subject,
    required this.source,
    required this.title,
    required this.lessons,
  });

  final String subject;
  final String source;
  final String title;
  final List<StudyLesson> lessons;
}

const _last = 0x7fffffff;

typedef TheaterEntry = ({VideoLesson lesson, String? chapter});

/// Use only the already selected videos. Dedicated artwork and films come
/// first, without moving a lesson when its viewing history changes.
List<TheaterEntry> theaterProgram(
  Iterable<VideoLesson> videos,
  Iterable<CurriculumUnit> units,
) {
  final byPoint = {
    for (final unit in units)
      for (final point in unit.knowledgePoints) point.kpId: unit,
  };
  final illustrated = <TheaterEntry>[];
  final stories = <TheaterEntry>[];
  for (final lesson in videos) {
    if (!lesson.isPlayableForChild) continue;
    if (lesson.hasMp4ReadyStatus ||
        lesson.scenes.firstOrNull?.frameAsset?.isReady == true) {
      illustrated.add((lesson: lesson, chapter: null));
      continue;
    }

    // Do not infer a chapter from the video ID, an adjacent lesson or a
    // single matching point in a cross-unit review.
    final sources = lesson.kpIds.map((id) => byPoint[id]).toSet();
    final unit = sources.length == 1 ? sources.single : null;
    final ref = unit?.textbookChapterRef?.trim();
    final sameBook =
        unit != null &&
        unit.grade == lesson.grade &&
        unit.semester == lesson.semester &&
        unit.subject == lesson.subject;
    stories.add((
      lesson: lesson,
      chapter: sameBook && ref != null && ref.isNotEmpty ? ref : null,
    ));
  }
  return [...illustrated, ...stories];
}

final _unitNumber = RegExp(r'^(?:第|Unit\s*)?([0-9]+)', caseSensitive: false);
int _number(String title) =>
    int.tryParse(_unitNumber.firstMatch(title)?.group(1) ?? '') ?? _last;

/// Use the map's visible stages as the starting set. A missing chapter does
/// not make an old pack unusable. Cross-book or unrelated links are omitted.
List<StudyChapter> chaptersForBook({
  required CourseBook book,
  required CourseScope scope,
  required Iterable<Dungeon> dungeons,
  required Map<String, CurriculumUnit> units,
  required Map<String, LearningMaterial> materials,
  required Map<String, VideoLesson> videos,
}) {
  final grouped =
      <({String subject, String source, String title}), List<StudyLesson>>{};
  for (final d in dungeons) {
    if (d.grade != book.grade ||
        d.semester != book.semester ||
        !scope.allowsDungeon(d)) {
      continue;
    }
    bool same(int grade, String semester, String subject) =>
        d.grade == grade && d.semester == semester && d.subject == subject;
    bool related(List<String> ids) => d.kpIds.any(ids.contains);
    final candidate = units[d.unitId];
    final unit =
        candidate != null &&
            same(candidate.grade, candidate.semester, candidate.subject)
        ? candidate
        : null;
    final chapter = unit?.textbookChapterRef?.trim() ?? '';
    final separator = chapter.indexOf(' · ');
    final source = separator > 0 ? chapter.substring(0, separator) : '';
    final caption = separator > 0
        ? chapter.substring(separator + 3).trim()
        : chapter;
    final title = caption.isEmpty ? '更多活动' : caption;
    final lesson = StudyLesson(
      dungeon: d,
      unit: unit,
      materialId: d.previewMaterialIds.where((id) {
        final m = materials[id];
        return m != null &&
            m.slides.isNotEmpty &&
            same(m.grade, m.semester, m.subject) &&
            related(m.kpIds) &&
            scope.allowsMaterial(m);
      }).firstOrNull,
      videoId: d.videoIds.where((id) {
        final v = videos[id];
        return v != null &&
            same(v.grade, v.semester, v.subject) &&
            related(v.kpIds) &&
            VideoLessonSessionFsm.isVisibleToChildren(v) &&
            scope.allowsVideo(v);
      }).firstOrNull,
    );
    (grouped[(subject: d.subject, source: source, title: title)] ??= []).add(
      lesson,
    );
  }

  int order(StudyLesson lesson) => lesson.unit?.order ?? _last;
  bool hasReference(StudyChapter chapter) => chapter.lessons.any(
    (lesson) =>
        lesson.unit?.knowledgePoints.any(
          (point) => point.externalRefs.isNotEmpty,
        ) ??
        false,
  );
  int compareLessons(StudyLesson a, StudyLesson b) {
    final byOrder = order(a).compareTo(order(b));
    return byOrder != 0
        ? byOrder
        : a.dungeon.dungeonId.compareTo(b.dungeon.dungeonId);
  }

  // A book can contain several kinds of evidence and numbering schemes.
  // Compare numbers only within one subject/source. Keep the original
  // syllabus order for non-numbered chapters, including older books.
  final groups = <({String subject, String source}), List<StudyChapter>>{};
  final chapters =
      [
        for (final entry in grouped.entries)
          StudyChapter(
            subject: entry.key.subject,
            source: entry.key.source,
            title: entry.key.title,
            lessons: List.unmodifiable(entry.value..sort(compareLessons)),
          ),
      ]..sort((a, b) {
        // Pack load order and the starter's unit numbering should not decide
        // which subject or edition a family sees first after a restart.
        const subjects = {'math': 0, 'chinese': 1, 'english': 2, 'literacy': 3};
        final bySubject = (subjects[a.subject] ?? _last).compareTo(
          subjects[b.subject] ?? _last,
        );
        if (bySubject != 0) return bySubject;
        final linked = hasReference(a);
        if (linked != hasReference(b)) return linked ? -1 : 1;
        if (a.source.isEmpty != b.source.isEmpty) {
          return a.source.isEmpty ? 1 : -1;
        }
        if (order(a.lessons.first) == order(b.lessons.first)) {
          final number = _number(a.title).compareTo(_number(b.title));
          if (number != 0) return number;
        }
        return compareLessons(a.lessons.first, b.lessons.first);
      });
  for (final chapter in chapters) {
    (groups[(subject: chapter.subject, source: chapter.source)] ??= []).add(
      chapter,
    );
  }
  for (final list in groups.values) {
    list.sort((a, b) {
      final n = _number(a.title).compareTo(_number(b.title));
      return n != 0 ? n : compareLessons(a.lessons.first, b.lessons.first);
    });
  }
  return List.unmodifiable(groups.values.expand((list) => list));
}
