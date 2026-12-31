import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/curriculum/course_scope.dart';
import '../providers/providers.dart';
import '../shared/theme/theme.dart';

export '../../domain/curriculum/course_scope.dart' show CourseBook, CourseShelf;

String bookLabel(int grade, String semester) =>
    '$grade 年级${semester == 's1' ? '上' : '下'}册';

/// Term selection is shared by the map, the theater, the picture-book shelf,
/// the lab and literacy. Only books that contain a visible activity are listed.
class CourseBookButton extends ConsumerWidget {
  const CourseBookButton({super.key, required this.shelf, this.onChange});

  final CourseShelf<Object> shelf;
  final VoidCallback? onChange;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final book = shelf.book;
    if (book == null) return const SizedBox.shrink();
    return _Picker<CourseBook>(
      id: 'book',
      title: '想看哪一册？',
      values: shelf.books,
      selected: book,
      label: (b) => bookLabel(b.grade, b.semester),
      keyOf: (b) => 'g${b.grade}${b.semester}',
      icon: (_) => Icons.menu_book_rounded,
      onSelected: (choice) {
        ref.read(selectedCourseBookProvider.notifier).state = choice;
        onChange?.call();
      },
    );
  }
}

final mapSubjectProvider = StateProvider<String?>((ref) {
  ref.watch(selectedCourseBookProvider);
  ref.watch(
    gameSessionControllerProvider.select(
      (state) => state.valueOrNull?.currentIsland?.islandId,
    ),
  );
  return null;
});

class MapSubjectButton extends ConsumerWidget {
  const MapSubjectButton({
    super.key,
    required this.subjects,
    required this.subject,
  });

  final List<String> subjects;
  final String? subject;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return _Picker<String>(
      id: 'subject',
      title: '想挑战哪一科？',
      values: ['all', ...subjects],
      selected: subject ?? 'all',
      keyOf: (s) => s,
      label: (s) =>
          s == 'all' ? '全部学科' : CurriculumMetadataStyle.subjectMeta(s).label,
      icon: (s) => s == 'all'
          ? Icons.grid_view_rounded
          : CurriculumMetadataStyle.subjectMeta(s).icon,
      onSelected: (s) =>
          ref.read(mapSubjectProvider.notifier).state = s == 'all' ? null : s,
    );
  }
}

/// A compact trigger with a scrollable grid of large targets. Ten books fit
/// in one landscape dialog without clipping longer island names in the HUD.
class _Picker<T extends Object> extends StatelessWidget {
  const _Picker({
    required this.id,
    required this.title,
    required this.values,
    required this.selected,
    required this.keyOf,
    required this.label,
    required this.icon,
    required this.onSelected,
  });

  final String id;
  final String title;
  final List<T> values;
  final T selected;
  final String Function(T) keyOf;
  final String Function(T) label;
  final IconData Function(T) icon;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    return TactileGameButton(
      key: ValueKey('course_${id}_picker'),
      onPressed: () async {
        final choice = await showDialog<T>(context: context, builder: _dialog);
        if (context.mounted && choice != null && choice != selected) {
          onSelected(choice);
        }
      },
      semanticLabel: '$title 当前${label(selected)}',
      backgroundColor: StudyBuddyColors.starlightSoft,
      shadowColor: StudyBuddyColors.starlightDeep,
      foregroundColor: StudyBuddyColors.inkPrimary,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      borderRadius: 24,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon(selected), size: 21, color: StudyBuddyColors.barkBrown),
          const SizedBox(width: 6),
          Text(label(selected)),
          const Icon(Icons.expand_more_rounded, size: 22),
        ],
      ),
    );
  }

  Widget _dialog(BuildContext context) {
    return Dialog(
      backgroundColor: StudyBuddyColors.creamCanvas,
      insetPadding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 670),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.explore_rounded,
                    size: 28,
                    color: StudyBuddyColors.forestDeep,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      title,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  TactileGameButton(
                    key: ValueKey('course_${id}_close'),
                    semanticLabel: '关闭选择',
                    onPressed: () => Navigator.pop(context),
                    backgroundColor: StudyBuddyColors.softParchment,
                    shadowColor: StudyBuddyColors.warmSand,
                    foregroundColor: StudyBuddyColors.inkPrimary,
                    padding: EdgeInsets.zero,
                    child: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Flexible(
                child: LayoutBuilder(
                  builder: (context, area) {
                    final cols = (area.maxWidth / 192).floor().clamp(1, 3);
                    return SingleChildScrollView(
                      padding: const EdgeInsets.only(bottom: 5),
                      child: Wrap(
                        alignment: WrapAlignment.center,
                        spacing: 12,
                        runSpacing: 12,
                        children: [
                          for (final value in values)
                            SizedBox(
                              width: (area.maxWidth - (cols - 1) * 12) / cols,
                              child: _option(context, value),
                            ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _option(BuildContext context, T value) {
    final active = selected == value;
    return Semantics(
      selected: active,
      child: TactileGameButton(
        key: ValueKey('course_${id}_${keyOf(value)}'),
        onPressed: () => Navigator.pop(context, value),
        backgroundColor: active
            ? StudyBuddyColors.forestSoft
            : StudyBuddyColors.warmPaper,
        shadowColor: active
            ? StudyBuddyColors.forestLeaf
            : StudyBuddyColors.warmSand,
        foregroundColor: StudyBuddyColors.inkPrimary,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              active ? Icons.check_circle_rounded : icon(value),
              color: StudyBuddyColors.forestDeep,
            ),
            const SizedBox(width: 8),
            Flexible(child: Text(label(value))),
          ],
        ),
      ),
    );
  }
}
