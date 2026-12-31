import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/curriculum/textbook_directory.dart';
import '../providers/providers.dart';
import '../shared/theme/theme.dart';
import 'course_picker.dart';

enum LessonAction { preview, video, challenge }

typedef ChapterChoice = ({StudyLesson lesson, LessonAction action});

/// A bookmark is only a hint. It never grants access to a removed course.
final _bookmarkProvider = StateProvider<String?>((ref) {
  ref.watch(selectedCourseBookProvider);
  ref.watch(mapSubjectProvider);
  return null;
});

class ChapterButton extends ConsumerWidget {
  const ChapterButton({
    super.key,
    required this.book,
    required this.subject,
    required this.onSelected,
  });

  final CourseBook book;
  final String? subject;
  final ValueChanged<ChapterChoice> onSelected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return TactileGameButton(
      key: const ValueKey('course_chapters'),
      onPressed: () async {
        final result = await showDialog<ChapterChoice>(
          context: context,
          builder: (_) => _Directory(
            book: book,
            preferred: subject,
            bookmark: ref.read(_bookmarkProvider),
          ),
        );
        if (result == null || !context.mounted) return;
        ref.read(_bookmarkProvider.notifier).state =
            result.lesson.dungeon.dungeonId;
        onSelected(result);
      },
      backgroundColor: StudyBuddyColors.forestDeep,
      shadowColor: const Color(0xff12452e),
      borderRadius: 24,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      semanticLabel: '按单元找课',
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.auto_stories_rounded),
          SizedBox(width: 6),
          Text('按单元找课'),
        ],
      ),
    );
  }
}

class _Directory extends ConsumerStatefulWidget {
  const _Directory({
    required this.book,
    required this.preferred,
    required this.bookmark,
  });
  final CourseBook book;
  final String? preferred;
  final String? bookmark;
  @override
  ConsumerState<_Directory> createState() => _DirectoryState();
}

class _DirectoryState extends ConsumerState<_Directory> {
  String? _pickedSubject;
  String? _pickedLesson;
  final _markedChapter = GlobalKey();
  final _markedLesson = GlobalKey();

  @override
  void initState() {
    super.initState();
    if (widget.bookmark == null) return;
    // The last choice may be below the fold in either scrollable column.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      for (final key in [_markedChapter, _markedLesson]) {
        final item = key.currentContext;
        if (item != null) Scrollable.ensureVisible(item, alignment: 0.45);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final game = ref.watch(gameSessionControllerProvider).valueOrNull;
    final island = game?.currentIsland;
    if (game == null || island == null) return _empty();
    final pack = game.pack;
    final chapters = chaptersForBook(
      book: widget.book,
      scope: game.courseScope,
      dungeons: game
          .dungeonsOnIsland(island.islandId)
          .where(
            (d) =>
                game.capabilityFor(d.dungeonId).isPlayable &&
                game.unlockStatusFor(d.dungeonId).isUnlocked,
          ),
      units: pack.unitsById,
      materials: pack.materialsById,
      videos: pack.videosById,
    );
    if (chapters.isEmpty) return _empty();
    final subjects = chapters.map((c) => c.subject).toSet();
    final marked = _pickedLesson ?? widget.bookmark;
    final target = chapters
        .where((c) => c.lessons.any((l) => l.dungeon.dungeonId == marked))
        .firstOrNull;
    final subject =
        [
          _pickedSubject,
          target?.subject,
          widget.preferred,
        ].whereType<String>().where(subjects.contains).firstOrNull ??
        subjects.first;
    final list = chapters.where((c) => c.subject == subject).toList();
    final chapter = target?.subject == subject ? target! : list.first;
    final meta = CurriculumMetadataStyle.subjectMeta(subject);
    return Dialog(
      backgroundColor: StudyBuddyColors.creamCanvas,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1100, maxHeight: 680),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.auto_stories_rounded,
                    color: StudyBuddyColors.forestDeep,
                    size: 30,
                  ),
                  const SizedBox(width: 10),
                  Semantics(
                    header: true,
                    container: true,
                    child: Text(
                      bookLabel(widget.book.grade, widget.book.semester),
                      style: const TextStyle(
                        color: StudyBuddyColors.inkPrimary,
                        fontSize: 21,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (final code in subjects)
                            Padding(
                              padding: const EdgeInsets.only(right: 10),
                              child: _subjectButton(code, subject),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Semantics(
                    container: true,
                    child: TactileGameButton(
                      key: const ValueKey('chapter_close'),
                      onPressed: () => Navigator.pop(context),
                      backgroundColor: StudyBuddyColors.warmPaper,
                      foregroundColor: StudyBuddyColors.inkPrimary,
                      shadowColor: StudyBuddyColors.warmSand,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.arrow_back_rounded),
                          SizedBox(width: 6),
                          Text('返回地图'),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      flex: 32,
                      child: SingleChildScrollView(
                        key: ValueKey('chapter_titles_$subject'),
                        child: Column(
                          children: [
                            for (final c in list)
                              Padding(
                                key: c == target ? _markedChapter : null,
                                padding: const EdgeInsets.only(bottom: 10),
                                child: _chapterButton(c, chapter, meta, game),
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      flex: 68,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: StudyBuddyColors.warmPaper,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: StudyBuddyColors.outlineWarm,
                            width: 1.5,
                          ),
                        ),
                        child: SingleChildScrollView(
                          key: ValueKey(
                            'chapter_lessons_${chapter.lessons.first.dungeon.dungeonId}',
                          ),
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    meta.icon,
                                    color: meta.shadowColor,
                                    size: 24,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      chapter.title,
                                      style: const TextStyle(
                                        fontSize: 20,
                                        fontWeight: FontWeight.w900,
                                        color: StudyBuddyColors.inkPrimary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                [
                                  if (chapter.source.isNotEmpty) chapter.source,
                                  '${chapter.lessons.length} 节活动',
                                ].join('   ·   '),
                                style: const TextStyle(
                                  fontSize: 15,
                                  color: StudyBuddyColors.inkSecondary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              for (final lesson in chapter.lessons) ...[
                                const Divider(
                                  height: 26,
                                  color: StudyBuddyColors.warmSand,
                                ),
                                KeyedSubtree(
                                  key: lesson.dungeon.dungeonId == marked
                                      ? _markedLesson
                                      : null,
                                  child: _lesson(lesson, game),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _empty() => AlertDialog(
    title: const Text('这一册暂时没有开放的活动'),
    actions: [
      TactileGameButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('返回地图'),
      ),
    ],
  );

  Widget _subjectButton(String code, String current) {
    final selected = code == current;
    final meta = CurriculumMetadataStyle.subjectMeta(code);
    return Semantics(
      selected: selected,
      child: TactileGameButton(
        key: ValueKey('chapter_subject_$code'),
        onPressed: () => setState(() {
          _pickedSubject = code;
          _pickedLesson = '';
        }),
        backgroundColor: selected
            ? meta.softBgColor
            : StudyBuddyColors.warmPaper,
        shadowColor: selected ? meta.shadowColor : StudyBuddyColors.warmSand,
        foregroundColor: StudyBuddyColors.inkPrimary,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              selected ? Icons.check_circle_rounded : meta.icon,
              color: meta.shadowColor,
            ),
            const SizedBox(width: 7),
            Text(meta.label),
          ],
        ),
      ),
    );
  }

  Widget _chapterButton(
    StudyChapter item,
    StudyChapter active,
    SubjectVisualMeta meta,
    AppGameState game,
  ) {
    final id = item.lessons.first.dungeon.dungeonId;
    final selected = item == active;
    final done = item.lessons.every(
      (l) => game.dungeonProgressById[l.dungeon.dungeonId]?.isCleared ?? false,
    );
    return Semantics(
      selected: selected,
      child: TactileGameButton(
        key: ValueKey('chapter_pick_$id'),
        onPressed: () => setState(() {
          _pickedSubject = item.subject;
          _pickedLesson = id;
        }),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        backgroundColor: selected
            ? meta.softBgColor
            : StudyBuddyColors.warmPaper,
        shadowColor: selected ? meta.shadowColor : StudyBuddyColors.warmSand,
        foregroundColor: StudyBuddyColors.inkPrimary,
        borderRadius: 16,
        child: Row(
          children: [
            Expanded(child: Text(item.title)),
            const SizedBox(width: 6),
            Icon(
              done ? Icons.check_circle_rounded : Icons.chevron_right_rounded,
              color: done ? StudyBuddyColors.forestDeep : meta.shadowColor,
            ),
          ],
        ),
      ),
    );
  }

  Widget _lesson(StudyLesson lesson, AppGameState game) {
    final d = lesson.dungeon;
    final cleared = game.dungeonProgressById[d.dungeonId]?.isCleared ?? false;
    final caption = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          d.title,
          style: const TextStyle(
            fontWeight: FontWeight.w900,
            fontSize: 18,
            color: StudyBuddyColors.inkPrimary,
          ),
        ),
        if (lesson.unit != null && lesson.unit!.title != d.title) ...[
          const SizedBox(height: 4),
          Text(
            lesson.unit!.title,
            style: const TextStyle(
              fontSize: 15,
              color: StudyBuddyColors.inkSecondary,
            ),
          ),
        ],
      ],
    );
    Widget action(
      LessonAction type,
      String title,
      IconData icon,
      Color bg,
      Color shade,
      bool done,
    ) => TactileGameButton(
      key: ValueKey('chapter_${type.name}_${d.dungeonId}'),
      onPressed: () => Navigator.pop(context, (lesson: lesson, action: type)),
      semanticLabel: '${d.title}，$title${done ? '，已完成' : ''}',
      backgroundColor: bg,
      shadowColor: shade,
      borderRadius: 16,
      foregroundColor: type == LessonAction.challenge
          ? Colors.white
          : StudyBuddyColors.inkPrimary,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(done ? Icons.check_circle_rounded : icon, size: 20),
          const SizedBox(width: 5),
          Text(title),
        ],
      ),
    );
    final buttons = Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        if (lesson.materialId != null)
          action(
            LessonAction.preview,
            '预习',
            Icons.menu_book_rounded,
            StudyBuddyColors.starlightSoft,
            StudyBuddyColors.starlightDeep,
            game.isMaterialPreviewed(lesson.materialId!),
          ),
        if (lesson.videoId != null)
          action(
            LessonAction.video,
            '微课',
            Icons.smart_display_rounded,
            StudyBuddyColors.skySoft,
            StudyBuddyColors.skyDeep,
            game.isVideoCompleted(lesson.videoId!),
          ),
        action(
          LessonAction.challenge,
          cleared ? '再练' : '挑战',
          Icons.flag_rounded,
          StudyBuddyColors.forestEmerald,
          StudyBuddyColors.forestDeep,
          cleared,
        ),
      ],
    );
    return LayoutBuilder(
      builder: (context, bounds) {
        if (bounds.maxWidth < 530 ||
            MediaQuery.textScalerOf(context).scale(17) > 20) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [caption, const SizedBox(height: 10), buttons],
          );
        }
        return Row(
          children: [
            Expanded(child: caption),
            const SizedBox(width: 10),
            buttons,
          ],
        );
      },
    );
  }
}
