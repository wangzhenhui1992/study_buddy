import '../dungeon/game_mode_compat.dart';
import '../models/domain_entities.dart';
import '../pack_models/pack_models.dart';
import '../srs/srs_scheduler.dart';

/// A book is identified by its curriculum metadata, never by a pack ID.
/// The starter and an extension may contribute rows to the same book.
typedef CourseBook = ({int grade, String semester});

/// Select one book without reordering lessons within it. A missing selection
/// (uninstall, subject change) falls back to the child's current book, then the
/// other semester of that grade, then the earliest available book.
class CourseShelf<T> {
  const CourseShelf._(this.books, this.book, this.items);

  factory CourseShelf.of(
    Iterable<T> rows,
    CourseBook Function(T) bookOf, {
    required CourseBook preferred,
    CourseBook? selection,
  }) {
    final byBook = <CourseBook, List<T>>{};
    for (final row in rows) {
      (byBook[bookOf(row)] ??= <T>[]).add(row);
    }
    final books = byBook.keys.toList()
      ..sort((a, b) {
        final grade = a.grade.compareTo(b.grade);
        return grade != 0 ? grade : a.semester.compareTo(b.semester);
      });
    final book = byBook.containsKey(selection)
        ? selection
        : byBook.containsKey(preferred)
        ? preferred
        : books.where((b) => b.grade == preferred.grade).firstOrNull ??
              books.firstOrNull;
    return CourseShelf._(
      List.unmodifiable(books),
      book,
      List<T>.unmodifiable(byBook[book] ?? <T>[]),
    );
  }

  final List<CourseBook> books;
  final CourseBook? book;
  final List<T> items;
}

enum ReviewAvailability { ready, mastered, offShelf, paused }

/// One visibility policy for shelves, direct routes, review queues and quests.
/// Grade and semester are navigation preferences. Subject switches are limits.
class CourseScope {
  const CourseScope({required this.questions, this.enabledSubjects});

  final Map<String, QuestionItem> questions;
  final List<String>? enabledSubjects;

  bool allowsSubject(String subject) =>
      enabledSubjects?.contains(subject) ?? true;
  bool allowsQuestion(QuestionItem question) =>
      allowsSubject(question.subject) &&
      GameModeCompat.isGameplayTypeSupported(question.gameplayType);

  ReviewAvailability reviewAvailability(MistakeRecord record) {
    if (const SrsScheduler().isResolved(record)) {
      return ReviewAvailability.mastered;
    }
    final question = questions[record.questionId];
    if (question == null ||
        !GameModeCompat.isGameplayTypeSupported(question.gameplayType)) {
      return ReviewAvailability.offShelf;
    }
    return allowsSubject(question.subject)
        ? ReviewAvailability.ready
        : ReviewAvailability.paused;
  }

  /// Reject a reference to a disabled subject even when an imported lesson
  /// has a different subject label. Missing media/questions retain the normal
  /// per-player fallback instead of exposing a blocked question.
  bool _allowsLink(String? questionId) {
    final linked = questions[questionId];
    return linked == null || allowsQuestion(linked);
  }

  bool allowsMaterial(LearningMaterial material) =>
      allowsSubject(material.subject) &&
      material.quickCheckQuestionIds.every(_allowsLink);

  bool allowsVideo(VideoLesson video) =>
      allowsSubject(video.subject) &&
      video.scenes.every((scene) => _allowsLink(scene.pauseQuestionId));

  bool allowsDungeon(Dungeon dungeon) =>
      allowsSubject(dungeon.subject) &&
      dungeon.challengeSource.questionIds.every(_allowsLink);
}
