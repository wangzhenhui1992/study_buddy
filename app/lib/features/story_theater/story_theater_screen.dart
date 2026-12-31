import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../content_engine/content_engine.dart';
import '../../data/audio/audio_voice_service.dart';
import '../../domain/pack_models/pack_models.dart';
import '../../domain/story/story_player_fsm.dart';
import '../island_map/course_unavailable.dart';
import '../providers/providers.dart';
import '../shared/art/art.dart';
import '../shared/theme/theme.dart';

/// Declarative offline branching story theater driving any [StoryChapter]
/// from `LoadedContentPack` via [StoryPlayerFsm].
///
/// Features:
/// - Warm picture-book stage with expression-reactive companion illustration
/// - Grade 1-2 default `pinyin_text` display with toggle
/// - Auto-play & >= 56dp replay speaker button via [AudioVoiceService]
/// - >= 72dp 2-choose-1 branching buttons
/// - Celebratory unlocked `storybook_page` card on chapter completion
class StoryTheaterScreen extends ConsumerStatefulWidget {
  const StoryTheaterScreen({
    super.key,
    required this.storyId,
    this.nextRoute,
  });

  final String storyId;
  final String? nextRoute;

  @override
  ConsumerState<StoryTheaterScreen> createState() => _StoryTheaterScreenState();
}

class _StoryTheaterScreenState extends ConsumerState<StoryTheaterScreen> {
  StoryPlayerState? _storyState;
  String? _initializedStoryId;
  bool? _showPinyinOverride;
  bool _isSavingCompletion = false;
  String? _saveErrorMessage;
  StoryCompletionPersistenceResult? _completionResult;
  int _sparkleNonce = 0;

  void _ensureInitialized(AppGameState gameState) {
    if (_initializedStoryId == widget.storyId && _storyState != null) {
      return;
    }
    final chapter = gameState.pack.storiesById[widget.storyId];
    if (chapter == null) {
      return;
    }
    final fsm = ref.read(storyPlayerFsmProvider);
    final initial = fsm.start(chapter);
    _initializedStoryId = widget.storyId;
    _storyState = initial;
    _completionResult = null;
    _isSavingCompletion = false;
    _saveErrorMessage = null;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      _speak(initial.currentNode.voiceScript, gameState.pack);
    });
  }

  void _speak(VoiceScript script, LoadedContentPack pack) {
    unawaited(
      ref.read(audioVoiceServiceProvider).speak(
            script,
            packRootPath: pack.packRoot,
            packLocation: pack.locationForStory(widget.storyId),
          ),
    );
  }

  Future<void> _handleAdvance(AppGameState gameState) async {
    final current = _storyState;
    if (current == null || _isSavingCompletion) {
      return;
    }
    final fsm = ref.read(storyPlayerFsmProvider);
    final next = fsm.advance(current);
    await _applyTransition(next, gameState);
  }

  Future<void> _handleSelectChoice(
    StoryChoice choice,
    AppGameState gameState,
  ) async {
    final current = _storyState;
    if (current == null || _isSavingCompletion) {
      return;
    }
    final fsm = ref.read(storyPlayerFsmProvider);
    final next = fsm.selectChoice(current, choice.choiceId);
    await _applyTransition(next, gameState);
  }

  Future<void> _applyTransition(
    StoryPlayerState next,
    AppGameState gameState,
  ) async {
    if (next.isCompleted && next.completionSummary != null) {
      setState(() {
        _isSavingCompletion = true;
        _saveErrorMessage = null;
      });
      try {
        final result = await ref
            .read(gameSessionControllerProvider.notifier)
            .completeStory(summary: next.completionSummary!);
        if (!mounted) {
          return;
        }
        if (result.unlockedPage != null) {
          setState(() {
            _storyState = next;
            _completionResult = result;
            _saveErrorMessage = null;
            _sparkleNonce += 1;
          });
          _speak(result.unlockedPage!.voiceScript, gameState.pack);
        } else {
          setState(() {
            _storyState = next;
            _saveErrorMessage = null;
          });
          _navigateAfterStory(next.chapter);
        }
      } catch (_) {
        unawaited(
          ref.read(audioVoiceServiceProvider).playSfx(
                SfxCue.gentleRetry,
                packRootPath: gameState.pack.packRoot,
                packLocation: gameState.pack.locationForStory(widget.storyId),
              ),
        );
        if (mounted) {
          setState(() {
            _saveErrorMessage = '保存冒险绘本时遇到一点小波动，请再点一次「完成故事」试试哦！';
          });
        }
      } finally {
        if (mounted) {
          setState(() {
            _isSavingCompletion = false;
          });
        }
      }
      return;
    }

    setState(() {
      _storyState = next;
      _saveErrorMessage = null;
      if (next.currentNode.expression == CompanionExpression.celebrate) {
        _sparkleNonce += 1;
      }
    });
    _speak(next.currentNode.voiceScript, gameState.pack);
  }

  void _navigateAfterStory(StoryChapter chapter) {
    final candidateNext = widget.nextRoute;
    if (candidateNext != null && candidateNext.startsWith('/')) {
      context.go(candidateNext);
      return;
    }
    if (chapter.triggerType == 'dungeon_pre' &&
        chapter.triggerTargetId != null &&
        chapter.triggerTargetId!.isNotEmpty) {
      context.go('/dungeon/${chapter.triggerTargetId}');
      return;
    }
    context.go('/island');
  }

  String _resolveSpeakerArtKey(StoryNode node, AppGameState gameState) {
    if (node.speakerId != null && node.speakerId!.isNotEmpty) {
      return node.speakerId!;
    }
    return gameState.profile?.activeCompanionId ??
        gameState.pack.starterCompanions.first.companionId;
  }

  String _resolveBackdropKey(StoryChapter chapter, StoryNode node) {
    if (node.background != null && node.background!.path.isNotEmpty) {
      return node.background!.path;
    }
    for (final n in chapter.nodes) {
      if (n.background != null && n.background!.path.isNotEmpty) {
        return n.background!.path;
      }
    }
    return chapter.storybookPage?.visual.path ?? chapter.storyId;
  }

  @override
  Widget build(BuildContext context) {
    final asyncState = ref.watch(gameSessionControllerProvider);
    final gameState = asyncState.valueOrNull;
    if (gameState == null) {
      return const Scaffold(
        backgroundColor: StudyBuddyColors.creamCanvas,
        body: Center(child: Text('正在翻开故事绘本……')),
      );
    }

    final chapter = gameState.pack.storiesById[widget.storyId];
    final dungeon = gameState.pack.dungeonsById[chapter?.triggerTargetId];
    if (dungeon != null && !gameState.courseScope.allowsDungeon(dungeon)) {
      return const CourseUnavailable();
    }
    _ensureInitialized(gameState);
    final storyState = _storyState;
    if (chapter == null || storyState == null) {
      return Scaffold(
        backgroundColor: StudyBuddyColors.creamCanvas,
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Text('未找到这个故事章节'),
              const SizedBox(height: 16),
              TactileGameButton(
                onPressed: () => context.go('/island'),
                child: const Text('返回冒险地图'),
              ),
            ],
          ),
        ),
      );
    }

    final showPinyin = _showPinyinOverride ?? gameState.showPinyinByDefault;
    final node = storyState.currentNode;
    final speakerArtKey = _resolveSpeakerArtKey(node, gameState);
    final companionEvo = gameState.activeCompanionState?.evolutionStage ?? 1;
    final unlockedPage = _completionResult?.unlockedPage;

    return Scaffold(
      backgroundColor: StudyBuddyColors.creamCanvas,
      body: SafeArea(
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            LayoutBuilder(
              builder: (context, constraints) {
                final compact = constraints.maxHeight < 650;
                return Padding(
                  padding: EdgeInsets.all(compact ? 12 : 18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      _buildTopBar(
                        chapter: chapter,
                        storyState: storyState,
                        showPinyin: showPinyin,
                        allowBack: chapter.triggerType != 'onboarding_intro',
                      ),
                      SizedBox(height: compact ? 10 : 14),
                      // Upper illustrated picture-book theater stage
                      Expanded(
                        flex: compact ? 46 : 50,
                        child: _buildTheaterStage(
                          chapter: chapter,
                          node: node,
                          speakerArtKey: speakerArtKey,
                          evolutionStage: companionEvo,
                          pack: gameState.pack,
                        ),
                      ),
                      SizedBox(height: compact ? 10 : 14),
                      // Lower picture-book dialogue & choice panel
                      Expanded(
                        flex: compact ? 54 : 50,
                        child: _buildDialogueCard(
                          node: node,
                          showPinyin: showPinyin,
                          gameState: gameState,
                          compact: compact,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
            if (unlockedPage != null)
              _buildStorybookUnlockedOverlay(
                chapter: chapter,
                page: unlockedPage,
                bondDelta: _completionResult?.summary.totalBondDelta ?? 0,
                pack: gameState.pack,
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBar({
    required StoryChapter chapter,
    required StoryPlayerState storyState,
    required bool showPinyin,
    required bool allowBack,
  }) {
    return Row(
      children: <Widget>[
        if (allowBack) ...<Widget>[
          TactileGameButton(
            key: const ValueKey<String>('story_back_btn'),
            onPressed: () => context.go('/island'),
            backgroundColor: StudyBuddyColors.softParchment,
            shadowColor: StudyBuddyColors.warmSand,
            foregroundColor: StudyBuddyColors.inkPrimary,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Icon(Icons.arrow_back_rounded, size: 22),
                SizedBox(width: 4),
                Text('地图'),
              ],
            ),
          ),
          const SizedBox(width: 12),
        ],
        Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: StudyBuddyColors.warmPaper,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: StudyBuddyColors.outlineWarm,
                width: 2,
              ),
            ),
            child: Row(
              children: <Widget>[
                const Icon(
                  Icons.auto_stories_rounded,
                  color: StudyBuddyColors.forestEmerald,
                  size: 24,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    chapter.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: StudyBuddyColors.inkPrimary,
                    ),
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: StudyBuddyColors.starlightSoft,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '第 ${storyState.stepIndex} 幕',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: StudyBuddyColors.inkPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (storyState.currentNode.pinyinText?.trim().isNotEmpty == true) ...<Widget>[
          const SizedBox(width: 12),
          TactileGameButton(
            key: const ValueKey<String>('story_pinyin_toggle_btn'),
            onPressed: () {
              setState(() {
                _showPinyinOverride = !showPinyin;
              });
            },
            backgroundColor: showPinyin
                ? StudyBuddyColors.forestSoft
                : StudyBuddyColors.softParchment,
            shadowColor: showPinyin
                ? StudyBuddyColors.forestLeaf
                : StudyBuddyColors.warmSand,
            foregroundColor: StudyBuddyColors.inkPrimary,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            debounceDuration: Duration.zero,
            child: Text(showPinyin ? '拼音：开' : '拼音：关'),
          ),
        ],
      ],
    );
  }

  Widget _buildTheaterStage({
    required StoryChapter chapter,
    required StoryNode node,
    required String speakerArtKey,
    required int evolutionStage,
    required LoadedContentPack pack,
  }) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: StudyBuddyColors.outlineWarm, width: 3),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(23),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final artSize = (constraints.maxHeight * 0.84).clamp(112.0, 220.0);
            return Stack(
              fit: StackFit.expand,
              children: <Widget>[
                PackArtworkView(
                  mediaRef: node.background,
                  fallbackKey: _resolveBackdropKey(chapter, node),
                  packRootPath: pack.packRoot,
                  packLocation: pack.locationForStory(chapter.storyId),
                  borderRadius: 0,
                ),
                // Gentle vignette framing bottom edge
                Align(
                  alignment: Alignment.bottomCenter,
                  child: Container(
                    height: 32,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: <Color>[
                          Colors.transparent,
                          StudyBuddyColors.creamCanvas.withAlpha(110),
                        ],
                      ),
                    ),
                  ),
                ),
                Center(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 220),
                    child: CompanionIllustration(
                      key: ValueKey<String>(
                        'story_actor_${speakerArtKey}_${node.expression.wireValue}',
                      ),
                      companionId: speakerArtKey,
                      expression: node.expression,
                      evolutionStage: evolutionStage,
                      size: artSize,
                    ),
                  ),
                ),
                StarlightBurstOverlay(
                  burstNonce: _sparkleNonce,
                  includeHearts: true,
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildDialogueCard({
    required StoryNode node,
    required bool showPinyin,
    required AppGameState gameState,
    required bool compact,
  }) {
    return Container(
      padding: EdgeInsets.all(compact ? 14 : 20),
      decoration: BoxDecoration(
        color: StudyBuddyColors.warmPaper,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: StudyBuddyColors.outlineWarm, width: 2.5),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: StudyBuddyColors.warmSand,
            offset: Offset(0, 4),
            blurRadius: 0,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                decoration: BoxDecoration(
                  color: node.speakerType == 'narrator'
                      ? StudyBuddyColors.lavenderTint
                      : StudyBuddyColors.starlightSoft,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: node.speakerType == 'narrator'
                        ? StudyBuddyColors.lavenderSoft
                        : StudyBuddyColors.starlightGold,
                    width: 2,
                  ),
                ),
                child: Text(
                  node.speakerName,
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                    color: StudyBuddyColors.inkPrimary,
                  ),
                ),
              ),
              const Spacer(),
              VoiceSpeakerButton(
                key: const ValueKey<String>('story_replay_voice_btn'),
                label: '听一遍',
                size: StudyBuddyColors.minButtonHeight,
                onPressed: () => _speak(node.voiceScript, gameState.pack),
              ),
            ],
          ),
          SizedBox(height: compact ? 8 : 12),
          Expanded(
            child: SingleChildScrollView(
              child: PinyinTextDisplay(
                text: node.text,
                pinyinText: node.pinyinText,
                showPinyin: showPinyin,
                textStyle: TextStyle(
                  fontSize: compact ? 19 : 22,
                  fontWeight: FontWeight.w800,
                  color: StudyBuddyColors.inkPrimary,
                  height: 1.38,
                ),
              ),
            ),
          ),
          if (_saveErrorMessage != null) ...<Widget>[
            SizedBox(height: compact ? 6 : 8),
            _buildSaveErrorBanner(_saveErrorMessage!),
          ],
          SizedBox(height: compact ? 8 : 12),
          if (node.hasChoices)
            Row(
              children: <Widget>[
                for (var i = 0; i < node.choices.length; i++) ...<Widget>[
                  if (i > 0) const SizedBox(width: 12),
                  Expanded(
                    child: TactileGameButton(
                      key: ValueKey<String>(
                        'story_choice_${node.choices[i].choiceId}',
                      ),
                      onPressed: _isSavingCompletion
                          ? null
                          : () => _handleSelectChoice(
                                node.choices[i],
                                gameState,
                              ),
                      minHeight: StudyBuddyColors.minAnswerCardHeight,
                      backgroundColor: i.isEven
                          ? StudyBuddyColors.forestEmerald
                          : StudyBuddyColors.warmCoral,
                      shadowColor: i.isEven
                          ? StudyBuddyColors.forestDeep
                          : StudyBuddyColors.coralDeep,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: <Widget>[
                          Flexible(
                            child: Text(
                              node.choices[i].label,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          if (node.choices[i].bondDelta > 0) ...<Widget>[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withAlpha(45),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                '+${node.choices[i].bondDelta}♥',
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            )
          else
            Align(
              alignment: Alignment.centerRight,
              child: TactileGameButton(
                key: const ValueKey<String>('story_continue_btn'),
                onPressed: _isSavingCompletion
                    ? null
                    : () => _handleAdvance(gameState),
                minHeight: 60,
                minWidth: 180,
                backgroundColor: node.isEnding
                    ? StudyBuddyColors.warmCoral
                    : StudyBuddyColors.forestEmerald,
                shadowColor: node.isEnding
                    ? StudyBuddyColors.coralDeep
                    : StudyBuddyColors.forestDeep,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      _isSavingCompletion
                          ? '正在保存故事…'
                          : (node.isEnding ? '完成故事' : '继续'),
                      style: const TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Icon(
                      node.isEnding
                          ? Icons.auto_awesome_rounded
                          : Icons.arrow_forward_rounded,
                      size: 24,
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildSaveErrorBanner(String message) {
    return Container(
      key: const ValueKey<String>('story_save_error_banner'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: StudyBuddyColors.coralSoft,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: StudyBuddyColors.warmCoral, width: 2),
      ),
      child: Row(
        children: <Widget>[
          const Icon(
            Icons.refresh_rounded,
            color: StudyBuddyColors.coralDeep,
            size: 22,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: StudyBuddyColors.coralDeep,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStorybookUnlockedOverlay({
    required StoryChapter chapter,
    required StorybookPage page,
    required int bondDelta,
    required LoadedContentPack pack,
  }) {
    return Container(
      color: StudyBuddyColors.inkPrimary.withAlpha(130),
      alignment: Alignment.center,
      padding: const EdgeInsets.all(20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 620, maxHeight: 500),
        child: Container(
          key: const ValueKey<String>('storybook_unlocked_modal'),
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: StudyBuddyColors.warmPaper,
            borderRadius: BorderRadius.circular(30),
            border: Border.all(
              color: StudyBuddyColors.starlightGold,
              width: 3.5,
            ),
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    const Icon(
                      Icons.auto_stories_rounded,
                      color: StudyBuddyColors.starlightDeep,
                      size: 30,
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        '新冒险绘本页已收藏！',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                          color: StudyBuddyColors.inkPrimary,
                        ),
                      ),
                    ),
                    if (bondDelta > 0)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: StudyBuddyColors.coralSoft,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Text(
                          '亲密度 +$bondDelta',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: StudyBuddyColors.coralDeep,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: <Widget>[
                    PackArtworkView(
                      mediaRef: page.visual,
                      fallbackKey: page.pageId,
                      packRootPath: pack.packRoot,
                      packLocation: pack.locationForStory(chapter.storyId),
                      width: 170,
                      height: 130,
                      borderRadius: 20,
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            page.title,
                            style: const TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w900,
                              color: StudyBuddyColors.inkPrimary,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            page.summaryText,
                            style: const TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w600,
                              color: StudyBuddyColors.inkSecondary,
                              height: 1.45,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Row(
                  children: <Widget>[
                    VoiceSpeakerButton(
                      key: const ValueKey<String>(
                        'storybook_modal_replay_btn',
                      ),
                      label: '朗读绘本页',
                      onPressed: () => _speak(page.voiceScript, pack),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TactileGameButton(
                        key: const ValueKey<String>(
                          'storybook_modal_continue_btn',
                        ),
                        onPressed: () => _navigateAfterStory(chapter),
                        minHeight: 60,
                        backgroundColor: StudyBuddyColors.forestEmerald,
                        shadowColor: StudyBuddyColors.forestDeep,
                        child: const Text(
                          '收进树屋 · 出发冒险',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
