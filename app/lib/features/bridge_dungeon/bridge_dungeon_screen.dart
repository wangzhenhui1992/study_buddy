import 'dart:async';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/dungeon/dungeon.dart';
import '../../domain/pack_models/pack_models.dart';
import '../providers/providers.dart';
import '../shared/art/art.dart';
import '../shared/theme/theme.dart';
import 'dungeon_settlement_view.dart';
import 'question_interaction_panel.dart';

/// Magic Bridge (`bridge_builder`) gameplay shell screen:
/// - Top progress & speaker/hint bar (>= 56dp controls)
/// - Upper interactive `MagicBridgeStageCanvas` lighting up rainbow planks &
///   hopping the active companion across the creek
/// - Lower question prompt + gentle feedback + 4 M1 gameplay interaction cards
/// - Atomic local settlement & optional `victory_story_id` handoff
class BridgeDungeonScreen extends ConsumerStatefulWidget {
  const BridgeDungeonScreen({
    super.key,
    required this.dungeonId,
    this.overrideDungeon,
    this.overrideQuestions,
    this.deterministicSeed,
  });

  final String dungeonId;

  /// Optional test-only override allowing isolated verification of any
  /// declarative question (e.g., `audio_listen_pick`) inside the stage shell.
  final Dungeon? overrideDungeon;
  final List<QuestionItem>? overrideQuestions;
  final int? deterministicSeed;

  @override
  ConsumerState<BridgeDungeonScreen> createState() =>
      _BridgeDungeonScreenState();
}

class _BridgeDungeonScreenState extends ConsumerState<BridgeDungeonScreen> {
  PlaySessionState? _session;
  String? _initializedDungeonId;
  bool? _showPinyinOverride;
  int _sparkleNonce = 0;
  int _retryShakeNonce = 0;
  bool _isSettling = false;
  DungeonSettlementPersistenceResult? _settlementResult;

  void _ensureSessionStarted(AppGameState gameState) {
    if (_initializedDungeonId == widget.dungeonId && _session != null) {
      return;
    }
    final dungeon =
        widget.overrideDungeon ?? gameState.pack.dungeonsById[widget.dungeonId];
    if (dungeon == null) {
      return;
    }
    final questions = widget.overrideQuestions ??
        gameState.pack.questionsForDungeon(dungeon.dungeonId);
    if (questions.isEmpty) {
      return;
    }

    final prevClearCount =
        gameState.dungeonProgressById[dungeon.dungeonId]?.clearCount ?? 0;
    final nowMs = ref.read(clockProvider)();
    final initial = ref.read(playSessionFsmProvider).start(
          dungeon: dungeon,
          questions: questions,
          previousClearCount: prevClearCount,
          activeCompanionHasMaterialBoost:
              gameState.activeCompanionHasMaterialBoost,
          startedAtMs: nowMs,
        );

    _initializedDungeonId = widget.dungeonId;
    _session = initial;
    _settlementResult = null;
    _isSettling = false;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      _speakQuestionPrompt(initial.currentQuestion, gameState.pack.packRoot);
    });
  }

  void _speakQuestionPrompt(QuestionItem question, String packRoot) {
    unawaited(
      ref.read(audioVoiceServiceProvider).speak(
            question.prompt.voiceScript,
            packRootPath: packRoot,
          ),
    );
  }

  void _handleSubmitAnswer(Object? answer, AppGameState gameState) {
    final current = _session;
    if (current == null ||
        current.isCompleted ||
        current.phase == PlaySessionPhase.feedbackCorrect) {
      return;
    }

    final next =
        ref.read(playSessionFsmProvider).submitAnswer(current, answer);
    final eval = next.lastEvaluation;

    setState(() {
      _session = next;
      if (eval != null && eval.isCorrect) {
        _sparkleNonce += 1;
      } else {
        _retryShakeNonce += 1;
      }
    });

    if (eval != null) {
      unawaited(
        ref.read(audioVoiceServiceProvider).speak(
              eval.feedbackVoice,
              packRootPath: gameState.pack.packRoot,
            ),
      );
    }
  }

  void _handleRequestHint(AppGameState gameState) {
    final current = _session;
    if (current == null) {
      return;
    }
    final next = ref.read(playSessionFsmProvider).requestHint(current);
    setState(() {
      _session = next;
    });
    final hint = next.activeHint;
    if (hint != null) {
      unawaited(
        ref.read(audioVoiceServiceProvider).speak(
              hint.voiceScript,
              packRootPath: gameState.pack.packRoot,
            ),
      );
    }
  }

  Future<void> _handleAdvanceAfterCorrect(AppGameState gameState) async {
    final current = _session;
    final profile = gameState.profile;
    if (current == null ||
        profile == null ||
        current.phase != PlaySessionPhase.feedbackCorrect ||
        _isSettling) {
      return;
    }

    final nowMs = ref.read(clockProvider)();
    final next = ref.read(playSessionFsmProvider).advanceAfterCorrect(
          current,
          profileId: profile.id,
          existingMasteryByKpId: gameState.kpMasteryById,
          nowMs: nowMs,
          random: widget.deterministicSeed == null
              ? null
              : Random(widget.deterministicSeed!),
        );

    if (next.isCompleted && next.settlement != null) {
      setState(() {
        _session = next;
        _isSettling = true;
      });
      final persisted = await ref
          .read(gameSessionControllerProvider.notifier)
          .settleDungeonSession(
            dungeon: next.dungeon,
            settlement: next.settlement!,
          );
      if (!mounted) {
        return;
      }
      setState(() {
        _isSettling = false;
        _settlementResult = persisted;
      });
      unawaited(
        ref.read(audioVoiceServiceProvider).speak(
              next.dungeon.companionDialogue.victory,
              packRootPath: gameState.pack.packRoot,
            ),
      );
      return;
    }

    setState(() {
      _session = next;
    });
    _speakQuestionPrompt(next.currentQuestion, gameState.pack.packRoot);
  }

  Future<void> _confirmExitToMap() async {
    final shouldLeave = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return Dialog(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  const Text(
                    '要暂时返回地图吗？',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      color: StudyBuddyColors.inkPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    '彩虹木桥就差一点点就能修好啦，随时都可以再回来哦！',
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w600,
                      color: StudyBuddyColors.inkSecondary,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: TactileGameButton(
                          onPressed: () =>
                              Navigator.of(dialogContext).pop(false),
                          backgroundColor: StudyBuddyColors.forestEmerald,
                          shadowColor: StudyBuddyColors.forestDeep,
                          child: const Text('继续修桥'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TactileGameButton(
                          key: const ValueKey<String>(
                            'bridge_confirm_exit_btn',
                          ),
                          onPressed: () =>
                              Navigator.of(dialogContext).pop(true),
                          backgroundColor: StudyBuddyColors.softParchment,
                          shadowColor: StudyBuddyColors.warmSand,
                          foregroundColor: StudyBuddyColors.inkPrimary,
                          child: const Text('返回地图'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );

    if (shouldLeave == true && mounted) {
      context.go('/island');
    }
  }

  @override
  Widget build(BuildContext context) {
    final asyncState = ref.watch(gameSessionControllerProvider);
    final gameState = asyncState.valueOrNull;
    final profile = gameState?.profile;

    if (gameState == null || profile == null) {
      return const Scaffold(
        backgroundColor: StudyBuddyColors.creamCanvas,
        body: Center(child: Text('正在搭建魔法木桥舞台……')),
      );
    }

    _ensureSessionStarted(gameState);

    final session = _session;
    if (session == null) {
      return Scaffold(
        backgroundColor: StudyBuddyColors.creamCanvas,
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Text('这关暂时没有可挑战的题目'),
              const SizedBox(height: 16),
              TactileGameButton(
                onPressed: () => context.go('/island'),
                child: const Text('返回地图'),
              ),
            ],
          ),
        ),
      );
    }

    final companionId = profile.activeCompanionId;
    final evoStage = gameState.activeCompanionState?.evolutionStage ?? 1;

    if (_settlementResult != null) {
      final result = _settlementResult!;
      final victoryStoryId = result.settlement.victoryStoryId;
      final hasVictoryStory = victoryStoryId != null &&
          gameState.pack.storiesById.containsKey(victoryStoryId);

      return DungeonSettlementView(
        dungeon: session.dungeon,
        pack: gameState.pack,
        profile: profile,
        companionId: companionId,
        evolutionStage: evoStage,
        result: result,
        onReplayVictoryVoice: () {
          unawaited(
            ref.read(audioVoiceServiceProvider).speak(
                  session.dungeon.companionDialogue.victory,
                  packRootPath: gameState.pack.packRoot,
                ),
              );
        },
        onContinue: () {
          if (hasVictoryStory) {
            context.go('/story/$victoryStoryId?next=/island');
          } else {
            context.go('/island');
          }
        },
      );
    }

    final showPinyin = _showPinyinOverride ?? gameState.showPinyinByDefault;
    final question = session.currentQuestion;
    final isCorrectPhase = session.phase == PlaySessionPhase.feedbackCorrect;
    final isRetryPhase = session.phase == PlaySessionPhase.feedbackRetry;

    return Scaffold(
      backgroundColor: StudyBuddyColors.creamCanvas,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final compact = constraints.maxHeight < 650;
            return Padding(
              padding: EdgeInsets.all(compact ? 10 : 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  _buildTopBar(
                    session: session,
                    showPinyin: showPinyin,
                    gameState: gameState,
                    compact: compact,
                  ),
                  SizedBox(height: compact ? 8 : 12),
                  // Upper Magic Bridge stage (~36-40%)
                  Expanded(
                    flex: compact ? 34 : 38,
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(26),
                        border: Border.all(
                          color: StudyBuddyColors.outlineWarm,
                          width: 2.5,
                        ),
                      ),
                      child: MagicBridgeStageCanvas(
                        totalPlanks: session.totalQuestions,
                        builtPlanks: session.planksBuiltCount,
                        companionId: companionId,
                        companionExpression: session.companionExpression,
                        evolutionStage: evoStage,
                        sparkleNonce: _sparkleNonce,
                      ),
                    ),
                  ),
                  SizedBox(height: compact ? 8 : 12),
                  // Lower interactive question & feedback card (~60-66%)
                  Expanded(
                    flex: compact ? 66 : 62,
                    child: Container(
                      padding: EdgeInsets.all(compact ? 12 : 16),
                      decoration: BoxDecoration(
                        color: StudyBuddyColors.warmPaper,
                        borderRadius: BorderRadius.circular(26),
                        border: Border.all(
                          color: StudyBuddyColors.outlineWarm,
                          width: 2.5,
                        ),
                      ),
                      child: SingleChildScrollView(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            _buildQuestionPromptRow(
                              question: question,
                              showPinyin: showPinyin,
                              packRoot: gameState.pack.packRoot,
                              compact: compact,
                            ),
                            if (session.activeHint != null &&
                                !isCorrectPhase) ...<Widget>[
                              const SizedBox(height: 8),
                              _buildHintBanner(session.activeHint!),
                            ],
                            if (isRetryPhase &&
                                session.lastEvaluation != null) ...<Widget>[
                              const SizedBox(height: 8),
                              _buildGentleRetryBanner(
                                companionId: companionId,
                                feedbackText:
                                    session.lastEvaluation!.feedbackText,
                              ),
                            ],
                            if (isCorrectPhase &&
                                session.lastEvaluation != null) ...<Widget>[
                              const SizedBox(height: 8),
                              _buildCorrectFeedbackBanner(
                                session: session,
                                gameState: gameState,
                              ),
                            ],
                            SizedBox(height: compact ? 10 : 14),
                            QuestionInteractionPanel(
                              question: question,
                              packRootPath: gameState.pack.packRoot,
                              showPinyin: showPinyin,
                              isLockedCorrect: isCorrectPhase,
                              lastSubmittedAnswer:
                                  session.lastEvaluation?.submittedAnswer,
                              lastWasWrong: isRetryPhase,
                              retryShakeNonce: _retryShakeNonce,
                              onSubmitAnswer: (ans) =>
                                  _handleSubmitAnswer(ans, gameState),
                              onPlayListenAudio: () {
                                final audio = question.prompt.listenAudio ??
                                    question.prompt.voiceScript;
                                unawaited(
                                  ref.read(audioVoiceServiceProvider).speak(
                                        audio,
                                        packRootPath: gameState.pack.packRoot,
                                      ),
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildTopBar({
    required PlaySessionState session,
    required bool showPinyin,
    required AppGameState gameState,
    required bool compact,
  }) {
    final hasMoreHints = session.currentQuestion.hintLadder.any(
      (h) => h.level > session.revealedHintLevel,
    );

    return Row(
      children: <Widget>[
        TactileGameButton(
          key: const ValueKey<String>('bridge_exit_btn'),
          onPressed: _confirmExitToMap,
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
        const SizedBox(width: 10),
        Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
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
                Expanded(
                  child: Text(
                    session.dungeon.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: compact ? 16.5 : 18,
                      fontWeight: FontWeight.w900,
                      color: StudyBuddyColors.inkPrimary,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    for (var i = 0; i < session.totalQuestions; i++)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2),
                        child: Icon(
                          i < session.planksBuiltCount
                              ? Icons.star_rounded
                              : Icons.star_border_rounded,
                          color: i < session.planksBuiltCount
                              ? StudyBuddyColors.starlightGold
                              : StudyBuddyColors.outlineWarm,
                          size: 24,
                        ),
                      ),
                    const SizedBox(width: 6),
                    Text(
                      '${session.planksBuiltCount}/${session.totalQuestions} 块木板',
                      key: const ValueKey<String>('bridge_plank_progress_text'),
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: StudyBuddyColors.forestDeep,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 10),
        if (hasMoreHints && session.phase != PlaySessionPhase.feedbackCorrect)
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: TactileGameButton(
              key: const ValueKey<String>('bridge_hint_btn'),
              onPressed: () => _handleRequestHint(gameState),
              backgroundColor: StudyBuddyColors.starlightSoft,
              shadowColor: StudyBuddyColors.starlightGold,
              foregroundColor: StudyBuddyColors.inkPrimary,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(
                    Icons.lightbulb_rounded,
                    color: StudyBuddyColors.starlightDeep,
                    size: 22,
                  ),
                  SizedBox(width: 4),
                  Text('小提示'),
                ],
              ),
            ),
          ),
        TactileGameButton(
          key: const ValueKey<String>('bridge_pinyin_toggle_btn'),
          onPressed: () => setState(() => _showPinyinOverride = !showPinyin),
          backgroundColor: showPinyin
              ? StudyBuddyColors.forestSoft
              : StudyBuddyColors.softParchment,
          shadowColor: showPinyin
              ? StudyBuddyColors.forestLeaf
              : StudyBuddyColors.warmSand,
          foregroundColor: StudyBuddyColors.inkPrimary,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          debounceDuration: Duration.zero,
          child: Text(showPinyin ? '拼音开' : '拼音关'),
        ),
      ],
    );
  }

  Widget _buildQuestionPromptRow({
    required QuestionItem question,
    required bool showPinyin,
    required String packRoot,
    required bool compact,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        VoiceSpeakerButton(
          key: const ValueKey<String>('bridge_prompt_voice_btn'),
          size: StudyBuddyColors.minButtonHeight,
          onPressed: () => _speakQuestionPrompt(question, packRoot),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: PinyinTextDisplay(
            text: question.prompt.text,
            pinyinText: question.prompt.pinyinText,
            showPinyin: showPinyin,
            textStyle: TextStyle(
              fontSize: compact ? 18.5 : 21,
              fontWeight: FontWeight.w900,
              color: StudyBuddyColors.inkPrimary,
              height: 1.32,
            ),
          ),
        ),
        if (question.prompt.media != null) ...<Widget>[
          const SizedBox(width: 12),
          PackArtworkView(
            mediaRef: question.prompt.media,
            fallbackKey: question.prompt.media!.path,
            packRootPath: packRoot,
            width: compact ? 118 : 148,
            height: compact ? 64 : 78,
            borderRadius: 16,
          ),
        ],
      ],
    );
  }

  Widget _buildHintBanner(HintStep hint) {
    return Container(
      key: const ValueKey<String>('bridge_hint_banner'),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: StudyBuddyColors.starlightSoft,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: StudyBuddyColors.starlightGold, width: 2),
      ),
      child: Row(
        children: <Widget>[
          const Icon(
            Icons.lightbulb_rounded,
            color: StudyBuddyColors.starlightDeep,
            size: 24,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '线索提示：${hint.text}',
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: StudyBuddyColors.inkPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGentleRetryBanner({
    required String companionId,
    required String feedbackText,
  }) {
    return Container(
      key: const ValueKey<String>('bridge_gentle_retry_banner'),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: StudyBuddyColors.gentleRetryBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: StudyBuddyColors.gentleRetryBorder,
          width: 2,
        ),
      ),
      child: Row(
        children: <Widget>[
          CompanionIllustration(
            companionId: companionId,
            expression: CompanionExpression.encourage,
            size: 46,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              feedbackText,
              style: const TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w800,
                color: StudyBuddyColors.gentleRetryText,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCorrectFeedbackBanner({
    required PlaySessionState session,
    required AppGameState gameState,
  }) {
    final isLastQuestion = session.currentIndex + 1 >= session.totalQuestions;
    return Container(
      key: const ValueKey<String>('bridge_correct_feedback_banner'),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: StudyBuddyColors.forestSoft,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: StudyBuddyColors.forestEmerald, width: 2),
      ),
      child: Row(
        children: <Widget>[
          const Icon(
            Icons.auto_awesome_rounded,
            color: StudyBuddyColors.starlightDeep,
            size: 28,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              session.lastEvaluation!.feedbackText,
              style: const TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w800,
                color: StudyBuddyColors.forestDeep,
              ),
            ),
          ),
          const SizedBox(width: 12),
          TactileGameButton(
            key: const ValueKey<String>('bridge_next_question_btn'),
            onPressed: _isSettling
                ? null
                : () => _handleAdvanceAfterCorrect(gameState),
            minHeight: StudyBuddyColors.minButtonHeight,
            backgroundColor: isLastQuestion
                ? StudyBuddyColors.warmCoral
                : StudyBuddyColors.forestEmerald,
            shadowColor: isLastQuestion
                ? StudyBuddyColors.coralDeep
                : StudyBuddyColors.forestDeep,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(isLastQuestion ? '打开对岸宝箱' : '下一块木板'),
                const SizedBox(width: 6),
                Icon(
                  isLastQuestion
                      ? Icons.card_giftcard_rounded
                      : Icons.arrow_forward_rounded,
                  size: 22,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
