import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/curriculum/lesson_discovery.dart';
import '../../domain/curriculum/textbook_directory.dart';
import '../../domain/pack_models/pack_models.dart';
import '../providers/providers.dart';
import '../shared/theme/theme.dart';
import 'course_picker.dart';

enum LessonAction { preview, video, challenge }

typedef ChapterChoice = ({StudyLesson lesson, LessonAction action});

/// Both the directory and the next stop start from the same visible, playable
/// activities. The ordinary map also includes locked markers for exploration.
List<StudyChapter> availableChapters(
  AppGameState game,
  CourseBook book,
  Iterable<Dungeon> dungeons,
) => chaptersForBook(
  book: book,
  scope: game.courseScope,
  dungeons: dungeons.where(
    (d) =>
        d.grade == book.grade &&
        d.semester == book.semester &&
        game.capabilityFor(d.dungeonId).isPlayable &&
        game.unlockStatusFor(d.dungeonId).isUnlocked,
  ),
  units: game.pack.unitsById,
  materials: game.pack.materialsById,
  videos: game.pack.videosById,
);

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
  final _search = TextEditingController();
  LessonSource _source = LessonSource.all;
  final _markedChapter = GlobalKey();
  final _markedLesson = GlobalKey();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _filter(String subject, LessonSource source, {bool clear = false}) {
    // Keep the visible subject even if it came from a bookmark that no
    // longer matches. An empty search must not silently switch subjects.
    setState(() {
      _pickedSubject = subject;
      _pickedLesson = '';
      _source = source;
      if (clear) _search.clear();
    });
  }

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
    final chapters = availableChapters(
      game,
      widget.book,
      game.dungeonsOnIsland(island.islandId),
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
    final list = findLessons(
      chapters.where((c) => c.subject == subject),
      source: _source,
      query: _search.text,
    );
    final selected =
        list.where((r) => r.chapter == target).firstOrNull ?? list.firstOrNull;
    final chapter = selected?.chapter;
    final meta = CurriculumMetadataStyle.subjectMeta(subject);
    final keyboard = MediaQuery.viewInsetsOf(context).bottom > 0;
    return Dialog(
      backgroundColor: StudyBuddyColors.creamCanvas,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1100, maxHeight: 680),
        child: Padding(
          padding: EdgeInsets.all(keyboard ? 8 : 18),
          child: Column(
            children: [
              if (!keyboard) ...[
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
                const SizedBox(height: 12),
              ],
              _searchRow(
                meta,
                keyboard,
                list.fold<int>(0, (count, r) => count + r.lessons.length),
              ),
              const SizedBox(height: 12),
              if (chapter == null || selected == null)
                Expanded(child: _noMatches(meta, keyboard))
              else
                Expanded(
                  child: Row(
                    key: ValueKey((subject, _source, _search.text)),
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        flex: 32,
                        child: SingleChildScrollView(
                          key: ValueKey('chapter_titles_$subject'),
                          child: Column(
                            children: [
                              for (final match in list)
                                Padding(
                                  key: match.chapter == target
                                      ? _markedChapter
                                      : null,
                                  padding: const EdgeInsets.only(bottom: 10),
                                  child: _chapterButton(
                                    match.chapter,
                                    chapter,
                                    meta,
                                    game,
                                  ),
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
                            padding: EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: keyboard ? 8 : 16,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (!keyboard) ...[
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
                                ],
                                Text(
                                  [
                                    if (chapter.source.isNotEmpty)
                                      chapter.source,
                                    _search.text.trim().isEmpty
                                        ? '${chapter.lessons.length} 节活动'
                                        : '本单元匹配 ${selected.lessons.length} 节活动',
                                  ].join('   ·   '),
                                  style: const TextStyle(
                                    fontSize: 15,
                                    color: StudyBuddyColors.inkSecondary,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                for (final lesson in selected.lessons) ...[
                                  Divider(
                                    height: keyboard ? 14 : 26,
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

  Widget _searchRow(SubjectVisualMeta meta, bool keyboard, int matches) {
    final subject = meta.subjectCode;
    return Row(
      key: const ValueKey('chapter_search_row'),
      children: [
        Expanded(
          child: TextField(
            key: const ValueKey('chapter_search'),
            controller: _search,
            textInputAction: TextInputAction.search,
            autocorrect: false,
            enableSuggestions: false,
            enableIMEPersonalizedLearning: false,
            onChanged: (_) => _filter(subject, _source),
            onSubmitted: (_) => FocusScope.of(context).unfocus(),
            decoration: InputDecoration(
              hintText: '在${meta.label}里找课名、知识点或单元',
              hintStyle: const TextStyle(
                color: StudyBuddyColors.inkSecondary,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
              prefixIcon: const Icon(Icons.search_rounded),
              suffixText: _search.text.trim().isEmpty ? null : '共 $matches 节',
              suffixStyle: const TextStyle(
                color: StudyBuddyColors.forestDeep,
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
              constraints: const BoxConstraints(minHeight: 56),
              suffixIcon: _search.text.isEmpty
                  ? null
                  : IconButton(
                      key: const ValueKey('chapter_clear'),
                      tooltip: '清空关键词',
                      onPressed: () => _filter(subject, _source, clear: true),
                      icon: const Icon(Icons.cancel_rounded),
                    ),
              suffixIconConstraints: const BoxConstraints.tightFor(
                width: 56,
                height: 56,
              ),
            ),
          ),
        ),
        if (keyboard) ...[
          const SizedBox(width: 12),
          TactileGameButton(
            key: const ValueKey('chapter_done'),
            onPressed: () => FocusScope.of(context).unfocus(),
            child: const Text('看结果'),
          ),
        ] else
          for (final source in LessonSource.values) ...[
            const SizedBox(width: 12),
            _sourceButton(subject, source),
          ],
      ],
    );
  }

  Widget _sourceButton(String subject, LessonSource source) {
    final selected = source == _source;
    final (title, icon) = switch (source) {
      LessonSource.all => ('全部', Icons.apps_rounded),
      LessonSource.textbook => ('课本参考', Icons.menu_book_rounded),
      LessonSource.exploration => ('课外探索', Icons.explore_rounded),
    };
    return Semantics(
      selected: selected,
      child: TactileGameButton(
        key: ValueKey('chapter_source_${source.name}'),
        onPressed: () => _filter(subject, source),
        backgroundColor: selected
            ? StudyBuddyColors.forestDeep
            : StudyBuddyColors.warmPaper,
        shadowColor: selected
            ? const Color(0xff12452e)
            : StudyBuddyColors.warmSand,
        foregroundColor: selected ? Colors.white : StudyBuddyColors.inkPrimary,
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [Icon(icon), const SizedBox(width: 6), Text(title)],
        ),
      ),
    );
  }

  Widget _noMatches(SubjectVisualMeta meta, bool keyboard) => Center(
    child: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!keyboard) ...[
            const Icon(
              Icons.travel_explore_rounded,
              size: 46,
              color: StudyBuddyColors.forestDeep,
            ),
            const SizedBox(height: 8),
          ],
          Text(
            _search.text.trim().isEmpty
                ? '这一册还没有这类课程，看看其他课吧！'
                : '没找到合适的课，换个词试试吧！',
            style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 14),
          TactileGameButton(
            key: const ValueKey('chapter_reset'),
            onPressed: () {
              FocusScope.of(context).unfocus();
              _filter(meta.subjectCode, LessonSource.all, clear: true);
            },
            child: Text('查看全部${meta.label}课'),
          ),
        ],
      ),
    ),
  );

  Widget _subjectButton(String code, String current) {
    final selected = code == current;
    final meta = CurriculumMetadataStyle.subjectMeta(code);
    return Semantics(
      selected: selected,
      child: TactileGameButton(
        key: ValueKey('chapter_subject_$code'),
        onPressed: () => _filter(code, LessonSource.all, clear: true),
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
            MediaQuery.textScalerOf(context).scale(17) > 24) {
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
