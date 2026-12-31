import 'package:material_ui/material_ui.dart';

import '../../content_engine/content_engine.dart';
import '../../domain/pack_models/pack_models.dart';
import '../../domain/video/video.dart';
import '../providers/providers.dart';
import '../shared/art/art.dart';
import '../shared/theme/theme.dart';
import 'theater_art.dart';

class VideoPlaybackStage extends StatelessWidget {
  const VideoPlaybackStage({
    super.key,
    required this.session,
    required this.pack,
    required this.showPinyin,
    required this.onTogglePinyin,
    required this.onBack,
    required this.onTogglePlayback,
    required this.onReplay,
    required this.onGoTo,
    required this.onSeek,
    this.media,
    this.question,
  });

  final VideoLessonSessionState session;
  final LoadedContentPack pack;
  final bool showPinyin;
  final VoidCallback onTogglePinyin;
  final VoidCallback onBack;
  final VoidCallback onTogglePlayback;
  final VoidCallback onReplay;
  final ValueChanged<int> onGoTo;
  final ValueChanged<int> onSeek;
  final Widget? media;
  final Widget? question;

  @override
  Widget build(BuildContext context) {
    final index = session.currentSceneIndex;
    final last = index + 1 == session.scenes.length;
    final narrow = MediaQuery.sizeOf(context).width < 650;
    return Column(
      children: [
        Row(
          children: [
            _Button(
              'video_player_back_btn',
              '剧场',
              Icons.arrow_back_rounded,
              onBack,
              compact: narrow,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                question == null ? session.lesson.title : '互动小问  ·  一起试一试',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 23,
                  color: theaterInk,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Semantics(
              toggled: showPinyin,
              child: _Button(
                'video_pinyin_btn',
                '拼音',
                showPinyin ? Icons.check_circle_rounded : Icons.circle_outlined,
                onTogglePinyin,
                compact: narrow,
                highlighted: showPinyin,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Expanded(
          child:
              question ??
              (media != null
                  ? _Movie(
                      media: media!,
                      session: session,
                      showPinyin: showPinyin,
                    )
                  : _Storybook(
                      session: session,
                      pack: pack,
                      showPinyin: showPinyin,
                    )),
        ),
        _Timeline(session: session, onSeek: question == null ? onSeek : null),
        if (question == null)
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 12,
            runSpacing: 8,
            children: [
              _Button(
                'video_prev_btn',
                '上一镜',
                Icons.skip_previous_rounded,
                session.canGoPreviousScene ? () => onGoTo(index - 1) : null,
                compact: narrow,
              ),
              _Button(
                'video_replay_btn',
                '重听',
                Icons.replay_rounded,
                onReplay,
                compact: narrow,
              ),
              _Button(
                'video_play_pause_btn',
                session.isPlaying ? '暂停' : '播放',
                session.isPlaying
                    ? Icons.pause_rounded
                    : Icons.play_arrow_rounded,
                onTogglePlayback,
                highlighted: true,
                compact: narrow,
              ),
              _Button(
                'video_next_btn',
                last ? '看完啦' : '下一镜',
                last ? Icons.stars_rounded : Icons.skip_next_rounded,
                () => onGoTo(index + 1),
                compact: narrow,
              ),
            ],
          ),
      ],
    );
  }
}

class _Button extends StatelessWidget {
  const _Button(
    this.id,
    this.label,
    this.icon,
    this.action, {
    this.compact = false,
    this.highlighted = false,
  });
  final String id;
  final String label;
  final IconData icon;
  final VoidCallback? action;
  final bool compact;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    return TactileGameButton(
      key: ValueKey(id),
      semanticLabel: label,
      onPressed: action,
      padding: EdgeInsets.symmetric(horizontal: compact ? 8 : 18, vertical: 8),
      backgroundColor: highlighted ? theaterPlum : StudyBuddyColors.warmPaper,
      foregroundColor: highlighted ? Colors.white : theaterInk,
      shadowColor: highlighted ? theaterInk : StudyBuddyColors.warmSand,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 26),
          if (!compact) ...[const SizedBox(width: 6), Text(label)],
        ],
      ),
    );
  }
}

class _Storybook extends StatelessWidget {
  const _Storybook({
    required this.session,
    required this.pack,
    required this.showPinyin,
  });
  final VideoLessonSessionState session;
  final LoadedContentPack pack;
  final bool showPinyin;

  @override
  Widget build(BuildContext context) {
    final scene = session.currentScene;
    final (beat, pronunciation) = switch (scene.beatType) {
      'hook' => ('听故事', 'tīng gù shi'),
      'pause_check' || 'worked_example' => ('试一试', 'shì yi shì'),
      'summary_chant' => ('记一记', 'jì yi jì'),
      _ => ('看一看', 'kàn yi kàn'),
    };
    final illustration = TheaterFrame(
      child: AnimatedSwitcher(
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 250),
        child: SizedBox.expand(
          key: ValueKey(scene.sceneId),
          child: TheaterPicture(
            lesson: session.lesson,
            scene: scene,
            pack: pack,
          ),
        ),
      ),
    );
    final page = SingleChildScrollView(
      key: ValueKey(scene.sceneId),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PinyinTextDisplay(
            text: beat,
            pinyinText: pronunciation,
            showPinyin: showPinyin,
            textStyle: const TextStyle(
              color: theaterPlum,
              fontSize: 18,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            scene.onScreenText,
            style: const TextStyle(
              fontSize: 26,
              color: theaterInk,
              fontWeight: FontWeight.w900,
              height: 1.25,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            scene.narration.text,
            key: const ValueKey('video_narration'),
            style: const TextStyle(
              fontSize: 20,
              color: StudyBuddyColors.inkPrimary,
              fontWeight: FontWeight.w600,
              height: 1.6,
            ),
          ),
          if (showPinyin) _Pronunciation(scene),
          if (session.fallbackReason != null) ...[
            const SizedBox(height: 18),
            Text(
              session.fallbackReason!,
              key: const ValueKey('video_fallback'),
              style: const TextStyle(
                fontSize: 15,
                color: StudyBuddyColors.forestDeep,
              ),
            ),
          ],
        ],
      ),
    );
    return LayoutBuilder(
      key: const ValueKey('video_storyboard'),
      builder: (context, size) {
        if (size.maxWidth < 680) {
          return Column(
            children: [
              Expanded(child: illustration),
              Expanded(child: page),
            ],
          );
        }
        return Row(
          children: [
            Expanded(flex: 3, child: illustration),
            const SizedBox(width: 12),
            Expanded(flex: 2, child: page),
          ],
        );
      },
    );
  }
}

class _Pronunciation extends StatelessWidget {
  const _Pronunciation(this.scene);
  final VideoScene scene;

  @override
  Widget build(BuildContext context) {
    final hints = scene.narration.pinyinHints;
    if (hints.isEmpty) return const SizedBox.shrink();
    return Text(
      hints.map((hint) => '${hint.char} ${hint.pinyin}').join('   '),
      style: const TextStyle(
        color: StudyBuddyColors.forestDeep,
        fontWeight: FontWeight.bold,
      ),
    );
  }
}

class _Movie extends StatelessWidget {
  const _Movie({
    required this.media,
    required this.session,
    required this.showPinyin,
  });
  final Widget media;
  final VideoLessonSessionState session;
  final bool showPinyin;

  @override
  Widget build(BuildContext context) {
    final cue = session.currentSubtitle;
    return ClipRRect(
      key: const ValueKey('video_mp4'),
      borderRadius: BorderRadius.circular(24),
      child: ColoredBox(
        color: theaterInk,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Center(child: media),
            if (cue != null)
              Align(
                alignment: Alignment.bottomCenter,
                child: FractionallySizedBox(
                  widthFactor: .92,
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xED302954),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: SingleChildScrollView(
                      primary: false,
                      child: Column(
                        children: [
                          if (showPinyin &&
                              session
                                  .currentScene
                                  .narration
                                  .pinyinHints
                                  .isNotEmpty)
                            ColoredBox(
                              color: theaterCream,
                              child: _Pronunciation(session.currentScene),
                            ),
                          Text(
                            cue.combinedText,
                            key: const ValueKey('video_subtitle'),
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              height: 1.4,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Timeline extends StatelessWidget {
  const _Timeline({required this.session, required this.onSeek});
  final VideoLessonSessionState session;
  final ValueChanged<int>? onSeek;

  @override
  Widget build(BuildContext context) {
    final scenes = session.scenes;
    final index = session.currentSceneIndex;
    final label =
        '${lessonTime(session.positionMs ~/ 1000)} / ${lessonTime(session.totalDurationMs ~/ 1000)}';
    return SizedBox(
      height: 56,
      child: Row(
        children: [
          Text(
            '第 ${index + 1} / ${scenes.length} 镜',
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              color: theaterPlum,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: SizedBox.expand(
              child: LayoutBuilder(
                builder: (context, size) {
                  void seek(Offset position) {
                    final fraction = (position.dx / size.maxWidth).clamp(0, 1);
                    onSeek?.call((session.totalDurationMs * fraction).round());
                  }

                  return Semantics(
                    label: '播放进度',
                    value: label,
                    child: GestureDetector(
                      key: const ValueKey('video_progress'),
                      behavior: HitTestBehavior.opaque,
                      onTapUp: onSeek == null
                          ? null
                          : (tap) => seek(tap.localPosition),
                      onHorizontalDragEnd: onSeek == null
                          ? null
                          : (drag) => seek(drag.localPosition),
                      child: Row(
                        children: [
                          for (int i = 0; i < scenes.length; i++)
                            Expanded(
                              flex: scenes[i].durationMs.clamp(
                                1,
                                session.totalDurationMs,
                              ),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 2,
                                ),
                                child: LinearProgressIndicator(
                                  key: ValueKey(scenes[i].sceneId),
                                  value:
                                      ((session.positionMs -
                                                  scenes[i].startMs) /
                                              scenes[i].durationMs)
                                          .clamp(0, 1),
                                  minHeight: i == index ? 14 : 9,
                                  borderRadius: BorderRadius.circular(10),
                                  backgroundColor: i == index
                                      ? StudyBuddyColors.lavenderSoft
                                      : StudyBuddyColors.warmSand,
                                  color: i == index
                                      ? theaterPlum
                                      : StudyBuddyColors.forestEmerald,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          const SizedBox(width: 12),
          Text(
            label,
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              color: theaterInk,
            ),
          ),
        ],
      ),
    );
  }
}

class VideoCompletionCard extends StatelessWidget {
  const VideoCompletionCard({
    super.key,
    required this.lesson,
    required this.reward,
    required this.onBack,
    required this.onIsland,
  });
  final VideoLesson lesson;
  final PreviewCompletionPersistenceResult reward;
  final VoidCallback onBack;
  final VoidCallback onIsland;

  @override
  Widget build(BuildContext context) {
    final bond = reward.bondUpdate?.appliedBondDelta ?? 0;
    return Stack(
      key: const ValueKey('video_completion'),
      fit: StackFit.expand,
      children: [
        Center(
          child: SingleChildScrollView(
            child: Container(
              constraints: const BoxConstraints(maxWidth: 640),
              decoration: BoxDecoration(
                color: StudyBuddyColors.warmPaper,
                borderRadius: BorderRadius.circular(30),
                border: Border.all(color: StudyBuddyColors.warmSand, width: 2),
              ),
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CompanionIllustration(
                    companionId: lesson.styleGuide.hostCompanionId,
                    expression: CompanionExpression.celebrate,
                    size: 138,
                  ),
                  const Text(
                    '故事看完啦！',
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w900,
                      color: theaterPlum,
                    ),
                  ),
                  Text(lesson.title, textAlign: TextAlign.center),
                  const SizedBox(height: 22),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 20,
                    runSpacing: 10,
                    children: [
                      _Prize(
                        Icons.auto_awesome_rounded,
                        '经验 +${reward.xpUpdate.appliedXp}',
                      ),
                      _Prize(
                        Icons.stars_rounded,
                        '星尘 +${reward.stardustEarned}',
                      ),
                      if (bond > 0) _Prize(Icons.favorite_rounded, '羁绊 +$bond'),
                    ],
                  ),
                  const SizedBox(height: 26),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 12,
                    runSpacing: 10,
                    children: [
                      _Button(
                        'video_to_hub_btn',
                        '返回剧场',
                        Icons.theaters_rounded,
                        onBack,
                      ),
                      _Button(
                        'video_to_island_btn',
                        '回地图',
                        Icons.map_rounded,
                        onIsland,
                        highlighted: true,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
        const StarlightBurstOverlay(burstNonce: 1, includeHearts: true),
      ],
    );
  }
}

class _Prize extends StatelessWidget {
  const _Prize(this.icon, this.label);
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: StudyBuddyColors.starlightDeep),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: theaterInk,
          ),
        ),
      ],
    );
  }
}
