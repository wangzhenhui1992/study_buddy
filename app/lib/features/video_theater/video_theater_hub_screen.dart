import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/curriculum/textbook_directory.dart';
import '../../domain/video/video.dart';
import '../island_map/course_picker.dart';
import '../providers/providers.dart';
import '../shared/theme/theme.dart';
import 'theater_art.dart';

class VideoTheaterHubScreen extends ConsumerStatefulWidget {
  const VideoTheaterHubScreen({super.key, this.fromPreview = false});

  final bool fromPreview;

  @override
  ConsumerState<VideoTheaterHubScreen> createState() =>
      _VideoTheaterHubScreenState();
}

class _VideoTheaterHubScreenState extends ConsumerState<VideoTheaterHubScreen> {
  String? _subject;

  @override
  Widget build(BuildContext context) {
    final game = ref.watch(gameSessionControllerProvider).valueOrNull;
    if (game == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final shelf = CourseShelf.of(
      game.playableVideos,
      (v) => (grade: v.grade, semester: v.semester),
      preferred: game.preferredBook,
      selection: ref.watch(selectedCourseBookProvider),
    );
    final videos = shelf.items;
    final subjects = videos.map((video) => video.subject).toSet();
    final selected = subjects.contains(_subject) ? _subject : null;
    final filtered = theaterProgram(
      videos.where((lesson) => selected == null || lesson.subject == selected),
      game.pack.units,
    );
    final watched = videos
        .where((v) => game.isVideoCompleted(v.videoId))
        .length;
    final showPinyin = game.showPinyinByDefault;
    return Scaffold(
      key: const ValueKey('video_hub'),
      backgroundColor: StudyBuddyColors.creamCanvas,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Row(
                children: [
                  TactileGameButton(
                    key: const ValueKey('video_hub_back_btn'),
                    onPressed: () =>
                        context.go(widget.fromPreview ? '/preview' : '/island'),
                    backgroundColor: StudyBuddyColors.warmPaper,
                    shadowColor: StudyBuddyColors.warmSand,
                    foregroundColor: theaterInk,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.arrow_back_rounded),
                        const SizedBox(width: 6),
                        Text(widget.fromPreview ? '预习' : '地图'),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Center(
                      child: PinyinTextDisplay(
                        text: '微课剧场',
                        pinyinText: 'wēi kè jù chǎng',
                        showPinyin: showPinyin,
                        textAlign: TextAlign.center,
                        textStyle: const TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w900,
                          color: theaterInk,
                        ),
                      ),
                    ),
                  ),
                  if (MediaQuery.sizeOf(context).width >= 480)
                    Row(
                      children: [
                        const Icon(
                          Icons.stars_rounded,
                          color: StudyBuddyColors.starlightDeep,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '看过 $watched/${videos.length}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            color: theaterInk,
                          ),
                        ),
                      ],
                    ),
                ],
              ),
              const SizedBox(height: 12),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    if (shelf.books.length > 1) ...[
                      CourseBookButton(shelf: shelf),
                      const SizedBox(width: 6),
                    ],
                    for (final code in [null, ...subjects])
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: _SubjectButton(
                          subject: code,
                          selected: code == selected,
                          onPressed: () => setState(() => _subject = code),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Expanded(
                child: filtered.isEmpty
                    ? const Center(child: Text('小剧场在准备新故事，先回地图看看吧！'))
                    : LayoutBuilder(
                        builder: (context, size) {
                          final featured =
                              filtered.length == 1 && size.maxWidth >= 760;
                          final columns = featured
                              ? 1
                              : (size.maxWidth / 342).floor().clamp(1, 4);
                          return GridView.builder(
                            key: ValueKey((shelf.book, selected)),
                            padding: const EdgeInsets.only(bottom: 10),
                            itemCount: filtered.length,
                            gridDelegate:
                                SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: columns,
                                  mainAxisExtent: featured
                                      ? (size.maxHeight - 10).clamp(310, 540)
                                      : 310,
                                  crossAxisSpacing: 16,
                                  mainAxisSpacing: 16,
                                ),
                            itemBuilder: (context, i) {
                              final entry = filtered[i];
                              return _LessonTicket(
                                entry: entry,
                                game: game,
                                featured: featured,
                                open: () => context.go(
                                  '/video/${Uri.encodeComponent(entry.lesson.videoId)}${widget.fromPreview ? '?from=preview' : ''}',
                                ),
                              );
                            },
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
}

class _SubjectButton extends StatelessWidget {
  const _SubjectButton({
    required this.subject,
    required this.selected,
    required this.onPressed,
  });
  final String? subject;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final meta = subject == null
        ? null
        : CurriculumMetadataStyle.subjectMeta(subject!);
    return Semantics(
      selected: selected,
      child: TactileGameButton(
        key: ValueKey('video_filter_${subject ?? 'all'}'),
        backgroundColor: selected ? theaterPlum : StudyBuddyColors.warmPaper,
        shadowColor: selected ? theaterInk : StudyBuddyColors.warmSand,
        foregroundColor: selected ? Colors.white : theaterInk,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
        onPressed: onPressed,
        child: Row(
          children: [
            Icon(meta?.icon ?? Icons.movie_filter_rounded),
            const SizedBox(width: 7),
            Text(meta?.label ?? '全部'),
          ],
        ),
      ),
    );
  }
}

class _LessonTicket extends StatelessWidget {
  const _LessonTicket({
    required this.entry,
    required this.game,
    required this.featured,
    required this.open,
  });
  final TheaterEntry entry;
  final AppGameState game;
  final bool featured;
  final VoidCallback open;

  @override
  Widget build(BuildContext context) {
    final lesson = entry.lesson;
    final meta = CurriculumMetadataStyle.subjectMeta(lesson.subject);
    final watched = game.isVideoCompleted(lesson.videoId);
    final picture = TheaterFrame(
      child: TheaterPicture(
        lesson: lesson,
        scene: lesson.scenes.first,
        pack: game.pack,
        poster: true,
      ),
    );
    final checks = lesson.pauseCheckScenes.length;
    final details = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Icon(meta.icon, size: 20, color: meta.shadowColor),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                '${meta.label} · ${bookLabel(lesson.grade, lesson.semester)}',
                style: TextStyle(
                  color: meta.shadowColor,
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            if (watched)
              Text(
                '✓ 看过啦',
                key: ValueKey('video_watched_${lesson.videoId}'),
                style: const TextStyle(
                  color: StudyBuddyColors.forestDeep,
                  fontWeight: FontWeight.w800,
                ),
              ),
          ],
        ),
        SizedBox(height: featured ? 14 : 6),
        Text(
          lesson.title,
          maxLines: featured ? 3 : 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: theaterInk,
            fontWeight: FontWeight.w900,
            fontSize: featured ? 26 : 20,
            height: 1.3,
          ),
        ),
        if (entry.chapter case final chapter?) ...[
          const SizedBox(height: 4),
          Text(
            chapter,
            key: ValueKey('video_chapter_${lesson.videoId}'),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: StudyBuddyColors.inkSecondary,
              fontWeight: FontWeight.w600,
              fontSize: 15,
              height: 1.25,
            ),
          ),
        ],
        SizedBox(height: featured ? 16 : 8),
        Row(
          children: [
            const Icon(
              Icons.schedule_rounded,
              color: StudyBuddyColors.inkSecondary,
              size: 19,
            ),
            const SizedBox(width: 5),
            Text(lessonTime(lesson.totalDurationSec)),
            if (checks > 0) ...[
              const SizedBox(width: 16),
              const Icon(
                Icons.chat_bubble_outline_rounded,
                color: StudyBuddyColors.inkSecondary,
                size: 18,
              ),
              const SizedBox(width: 5),
              Text('$checks 个小问'),
            ],
          ],
        ),
        if (featured) ...[
          const SizedBox(height: 26),
          TactileGameButton(
            key: ValueKey('video_open_${lesson.videoId}'),
            backgroundColor: StudyBuddyColors.starlightGold,
            foregroundColor: theaterInk,
            shadowColor: StudyBuddyColors.starlightDeep,
            onPressed: open,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  watched ? Icons.replay_rounded : Icons.play_arrow_rounded,
                  size: 28,
                ),
                Text(watched ? '再看一遍' : '开始观看'),
              ],
            ),
          ),
        ],
      ],
    );
    return Material(
      color: StudyBuddyColors.warmPaper,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(30),
        side: const BorderSide(color: StudyBuddyColors.outlineWarm, width: 2),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: ValueKey('video_card_${lesson.videoId}'),
        onTap: open,
        child: Padding(
          padding: EdgeInsets.all(featured ? 22 : 14),
          child: featured
              ? Row(
                  children: [
                    Expanded(flex: 3, child: picture),
                    const SizedBox(width: 30),
                    Expanded(
                      flex: 2,
                      child: SingleChildScrollView(child: details),
                    ),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          picture,
                          const Positioned(
                            right: 15,
                            bottom: 9,
                            child: Icon(
                              Icons.play_circle_fill_rounded,
                              color: theaterCream,
                              size: 48,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    details,
                  ],
                ),
        ),
      ),
    );
  }
}
