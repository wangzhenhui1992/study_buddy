import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/packs/grade_library.dart';
import '../providers/providers.dart';
import '../shared/theme/theme.dart';

/// Pick a whole grade, without changing the child's selected term or profile.
class GradeLibraryShelf extends ConsumerStatefulWidget {
  const GradeLibraryShelf({
    super.key,
    required this.game,
    required this.busy,
    required this.install,
  });

  final AppGameState game;
  final bool busy;
  final ValueChanged<GradeEdition> install;

  @override
  ConsumerState<GradeLibraryShelf> createState() => _GradeLibraryShelfState();
}

class _GradeLibraryShelfState extends ConsumerState<GradeLibraryShelf> {
  int? _selected;

  @override
  Widget build(BuildContext context) {
    final editions = ref.watch(gradeEditionsProvider);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: StudyBuddyColors.forestSoft,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xffa4d5b2), width: 1.5),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
        child: editions.when(
          loading: () => const Text('正在读取随应用提供的课程…'),
          error: (_, _) => Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Text('暂时无法读取年级目录，仍可从本机导入。'),
              TextButton(
                key: const ValueKey('grade_retry'),
                onPressed: () => ref.invalidate(gradeEditionsProvider),
                style: TextButton.styleFrom(minimumSize: const Size(80, 56)),
                child: const Text('重新读取'),
              ),
            ],
          ),
          data: _books,
        ),
      ),
    );
  }

  Widget _books(List<GradeEdition> editions) {
    final current = _selected ?? widget.game.profile?.grade ?? 1;
    final book = editions.firstWhere((item) => item.grade == current);
    final installed = book.installedIn(widget.game.installedPacks);
    final owned = installed != null && book.matches(installed);
    final replacing = installed != null && !owned;
    final summary = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(
              Icons.menu_book_rounded,
              size: 25,
              color: StudyBuddyColors.forestDeep,
            ),
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                book.title,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  color: StudyBuddyColors.forestDeep,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          '上下册 · 四科 · ${book.units} 课 · ${book.questions} 题',
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
        const Text(
          '原创拓展，教材对应关系待复核。',
          style: TextStyle(fontSize: 14, color: StudyBuddyColors.inkSecondary),
        ),
      ],
    );
    final choices = Wrap(
      spacing: 7,
      runSpacing: 7,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (final item in editions) _choice(item.grade, current == item.grade),
        const SizedBox(width: 2),
        TactileGameButton(
          key: ValueKey('grade_install_${book.grade}'),
          minWidth: 122,
          onPressed: widget.busy || owned ? null : () => widget.install(book),
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(owned ? Icons.check_rounded : Icons.add_rounded, size: 22),
              const SizedBox(width: 5),
              Text(
                owned
                    ? '已安装'
                    : replacing
                    ? '切换版本'
                    : '安装课程',
              ),
            ],
          ),
        ),
      ],
    );
    return LayoutBuilder(
      builder: (context, bounds) {
        if (bounds.maxWidth < 845) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [summary, const SizedBox(height: 12), choices],
          );
        }
        return Row(
          children: [
            Expanded(child: summary),
            const SizedBox(width: 14),
            SizedBox(width: 555, child: choices),
          ],
        );
      },
    );
  }

  Widget _choice(int grade, bool selected) {
    return Semantics(
      selected: selected,
      child: OutlinedButton(
        key: ValueKey('grade_pick_$grade'),
        onPressed: widget.busy ? null : () => setState(() => _selected = grade),
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(72, 56),
          padding: const EdgeInsets.symmetric(horizontal: 8),
          backgroundColor: selected
              ? StudyBuddyColors.forestDeep
              : StudyBuddyColors.warmPaper,
          foregroundColor: selected
              ? Colors.white
              : StudyBuddyColors.inkPrimary,
          side: BorderSide(
            color: selected
                ? StudyBuddyColors.forestDeep
                : const Color(0xffb1cfb4),
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          visualDensity: VisualDensity.standard,
        ),
        child: Text(
          '$grade 年级',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
      ),
    );
  }
}
