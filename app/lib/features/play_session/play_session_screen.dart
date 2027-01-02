import 'dart:async';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../content_engine/content_engine.dart';
import '../../domain/dungeon/dungeon.dart';
import '../../domain/models/models.dart';
import '../../domain/pack_models/pack_models.dart';
import '../../domain/srs/srs.dart';
import '../../data/audio/audio_voice_service.dart';
import '../bridge_dungeon/dungeon_settlement_view.dart';
import '../island_map/course_unavailable.dart';
import '../mistake_station/review_availability.dart';
import '../providers/providers.dart';
import '../shared/art/art.dart';
import '../shared/theme/theme.dart';
import 'hint_ladder_panel.dart';
import 'question_renderers/question_renderers.dart';
import 'stages/stages.dart';

/// Unified strategy-dispatched dungeon & mistake-clearing play session screen:
/// - Upper stage dynamically dispatched via [GameModeStageFactory] across all
///   5 light-game shells (`bridge_builder`, `magic_kitchen`, `bubble_sorting`,
///   `boss_beam_battle`, `treasure_hunt`) + v1.0 `standard_adventure` fallback.
/// - Lower interactive card supporting ALL 11 declarative gameplay types
///   (including `step_by_step_guided` step-by-step evaluation).
/// - Pinned bottom-right `>= 56dp` "伙伴提示" entry button + progressive 3-level
///   [HintLadderPanel] (`L1 free no-star-penalty -> L2 -> L3`).
/// - Offline rule-based [AdaptiveDirector] coaching bubble on 2 consecutive
///   wrong attempts with direct L1 unlock and optional recommended guide card.
/// - Dynamic mistake assembly via [MistakeDungeonAssembler] (both `dynamic_mistakes`
///   dungeons and cross-subject `isAllMistakesStation: true`), with a warm
///   "迷雾已全部清空！" celebration + optional warmup when zero mistakes remain.
/// - Interactive [SfxCue] audio cues & resilient `try / catch / finally`
///   settlement persistence protection.
class PlaySessionScreen extends ConsumerStatefulWidget {
  const PlaySessionScreen({
    super.key,
    this.dungeonId,
    this.isAllMistakesStation = false,
    this.overrideDungeon,
    this.overrideQuestions,
    this.overrideMistakeRecords,
    this.deterministicSeed,
    this.onOpenMaterial,
  }) : assert(
          isAllMistakesStation || dungeonId != null || overrideDungeon != null,
          'PlaySessionScreen requires dungeonId, overrideDungeon, or isAllMistakesStation=true',
        );

  final String? dungeonId;

  /// When true, dynamically assembles all unresolved mistakes across every
  /// subject and all 11 gameplay types (`/mistake-session`).
  final bool isAllMistakesStation;

  /// Optional override for isolated testing or warmup sessions.
  final Dungeon? overrideDungeon;
  final List<QuestionItem>? overrideQuestions;
  final List<MistakeRecord>? overrideMistakeRecords;
  final int? deterministicSeed;

  /// Optional callback invoked when the child taps a recommended guide card
  /// from [AdaptiveDirectorBubble].
  final ValueChanged<String>? onOpenMaterial;

  @override
  ConsumerState<PlaySessionScreen> createState() => _PlaySessionScreenState();
}

class _PlaySessionScreenState extends ConsumerState<PlaySessionScreen> {
  final ScrollController _questionScrollController = ScrollController();
  final _moreQuestionBelow = ValueNotifier(false);

  PacingNotifier? _pacingNotifier;
  PlaySessionState? _session;
  String? _initializedSessionKey;
  Dungeon? _mistClearedDungeon;
  MistakeAssemblyResult? _mistClearedAssembly;
  bool? _showPinyinOverride;
  bool _isHintPanelExpanded = true;
  int _sparkleNonce = 0;
  int _retryShakeNonce = 0;
  bool _isSettling = false;
  String? _settlementErrorMessage;
  DungeonSettlementPersistenceResult? _settlementResult;

  @override
  void initState() {
    super.initState();
    _pacingNotifier = ref.read(pacingNotifierProvider.notifier);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      _pacingNotifier?.setInActivePlaySession(true, sessionToken: this);
    });
  }

  @override
  void dispose() {
    final pacingNotifier = _pacingNotifier;
    _pacingNotifier = null;
    if (pacingNotifier != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        pacingNotifier.setInActivePlaySession(false, sessionToken: this);
      });
    }
    _questionScrollController.dispose();
    _moreQuestionBelow.dispose();
    super.dispose();
  }

  String get _sessionKey => widget.isAllMistakesStation
      ? '__all_mistakes_station__'
      : (widget.overrideDungeon?.dungeonId ?? widget.dungeonId ?? '');

  void _ensureSessionStarted(AppGameState gameState) {
    if (_initializedSessionKey == _sessionKey &&
        (_session != null || _mistClearedDungeon != null)) {
      return;
    }

    final profile = gameState.profile;
    if (profile == null) {
      return;
    }

    final nowMs = ref.read(clockProvider)();
    final activeMistakesList =
        widget.overrideMistakeRecords ?? gameState.activeMistakes;
    Dungeon? dungeon = widget.overrideDungeon ??
        gameState.pack.dungeonsById[widget.dungeonId];
    final isReview = widget.isAllMistakesStation ||
        dungeon?.challengeSource.mode == 'dynamic_mistakes';
    final warmups = isReview
        ? gameState.warmupQuestions(ref.read(selectedCourseBookProvider))
        : const <QuestionItem>[];
    if (widget.isAllMistakesStation) {
      final focus = gameState.pack.questionsById[
          activeMistakesList.firstOrNull?.questionId] ?? warmups.firstOrNull;
      dungeon = widget.overrideDungeon ??
          MistakeDungeonAssembler.buildAllSubjectStationDungeon(
            grade: focus?.grade ?? profile.grade,
            semester: focus?.semester ?? profile.semester,
            subject: focus?.subject ??
                gameState.settings?.enabledSubjects.firstOrNull ??
                'math',
            kpIds: activeMistakesList.map((m) => m.kpId).toSet().toList(),
            availableRewards: gameState.pack.rewardsById.values.toList(),
          );
    }
    if (dungeon == null) {
      return;
    }

    List<QuestionItem> questions;
    Map<String, MistakeRecord> activeMistakesMap = <String, MistakeRecord>{
      for (final m in activeMistakesList) m.questionId: m,
    };

    if (widget.overrideQuestions != null) {
      questions = widget.overrideQuestions!;
    } else if (isReview) {
      final assembler = ref.read(mistakeDungeonAssemblerProvider);
      final assembly = widget.isAllMistakesStation
          ? assembler.assembleForAllActiveMistakes(
              mistakes: activeMistakesList,
              questionsById: gameState.pack.questionsById,
              nowMs: nowMs,
              warmupFallbackPool: warmups,
            )
          : assembler.assembleForDungeon(
              dungeon: dungeon,
              mistakes: activeMistakesList,
              questionsById: gameState.pack.questionsById,
              nowMs: nowMs,
              warmupFallbackPool: warmups,
            );
      if (assembly.isMistCleared) {
        _initializedSessionKey = _sessionKey;
        _mistClearedDungeon = dungeon;
        _mistClearedAssembly = assembly;
        _session = null;
        _settlementResult = null;
        _settlementErrorMessage = null;
        _isSettling = false;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || _mistClearedAssembly != assembly) return;
          _playSfx(SfxCue.victory, gameState.pack.packRoot);
          _speakScript(
            _emptyReviewScript(gameState, assembly),
            gameState.pack.packRoot,
          );
        });
        return;
      }
      questions = assembly.questions;
      activeMistakesMap = assembly.mistakeRecordsByQuestionId;
    } else {
      questions = gameState.pack.questionsForDungeon(dungeon.dungeonId);
    }

    if (questions.isEmpty) {
      return;
    }

    final prevClearCount =
        gameState.dungeonProgressById[dungeon.dungeonId]?.clearCount ?? 0;
    final initial = ref.read(playSessionFsmProvider).start(
          dungeon: dungeon,
          questions: questions,
          previousClearCount: prevClearCount,
          activeCompanionHasMaterialBoost:
              gameState.activeCompanionHasMaterialBoost,
          hasLeafShieldSkill: gameState.hasBossLeafShield,
          equipmentBonuses: gameState.effectiveBonuses,
          activeMistakesByQuestionId: activeMistakesMap,
          startedAtMs: nowMs,
        );

    _initializedSessionKey = _sessionKey;
    _mistClearedDungeon = null;
    _mistClearedAssembly = null;
    _session = initial;
    _settlementResult = null;
    _settlementErrorMessage = null;
    _isSettling = false;
    _isHintPanelExpanded = true;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      _speakQuestion(initial.currentQuestion, gameState.pack);
    });
  }

  void _startWarmupFromClearedMist(AppGameState gameState) {
    final dungeon = _mistClearedDungeon;
    final warmup = _mistClearedAssembly?.warmupQuestions ?? const <QuestionItem>[];
    if (dungeon == null || warmup.isEmpty) {
      return;
    }
    final nowMs = ref.read(clockProvider)();
    final prevClearCount =
        gameState.dungeonProgressById[dungeon.dungeonId]?.clearCount ?? 0;
    final initial = ref.read(playSessionFsmProvider).start(
          dungeon: dungeon,
          questions: warmup,
          previousClearCount: prevClearCount,
          activeCompanionHasMaterialBoost:
              gameState.activeCompanionHasMaterialBoost,
          hasLeafShieldSkill: gameState.hasBossLeafShield,
          equipmentBonuses: gameState.effectiveBonuses,
          startedAtMs: nowMs,
        );

    setState(() {
      _mistClearedDungeon = null;
      _mistClearedAssembly = null;
      _session = initial;
      _settlementResult = null;
      _settlementErrorMessage = null;
      _isHintPanelExpanded = true;
    });
    _playSfx(SfxCue.stageAdvance, gameState.pack.packRoot);
    _speakQuestion(initial.currentQuestion, gameState.pack);
  }

  void _speakScript(
    VoiceScript script,
    String packRoot, {
    PackLocation? location,
    bool manual = false,
  }) {
    ref.readAloud(
      script,
      manual: manual,
      packRoot: packRoot,
      location: location,
    );
  }

  void _playSfx(SfxCue cue, String packRoot) {
    final dungeonId = _session?.dungeon.dungeonId ?? widget.dungeonId;
    final pack = ref.read(gameSessionControllerProvider).valueOrNull?.pack;
    unawaited(
      ref.read(audioVoiceServiceProvider).playSfx(
            cue,
            packRootPath: packRoot,
            packLocation: dungeonId == null
                ? null
                : pack?.locationForDungeon(dungeonId),
          ),
    );
  }

  // A review session may alternate between questions from different packs.
  void _speakQuestion(
    QuestionItem question,
    LoadedContentPack pack, {
    VoiceScript? script,
    bool manual = false,
  }) {
    _speakScript(
      script ?? question.prompt.voiceScript,
      pack.packRoot,
      location: pack.locationForQuestion(question.questionId),
      manual: manual,
    );
  }

  void _handleSubmitAnswer(Object? answer, AppGameState gameState) {
    final current = _session;
    if (current == null ||
        current.isCompleted ||
        current.phase == PlaySessionPhase.feedbackCorrect) {
      return;
    }

    final next = ref.read(playSessionFsmProvider).submitAnswer(current, answer);
    final eval = next.lastEvaluation;

    setState(() {
      _session = next;
      _settlementErrorMessage = null;
      if (eval != null && eval.isCorrect) {
        _sparkleNonce += 1;
      } else {
        _retryShakeNonce += 1;
      }
    });

    if (eval != null) {
      _scrollQuestionToTop();
      if (eval.isCorrect) {
        _playSfx(
          next.isBossBattle ? SfxCue.beamHit : SfxCue.correct,
          gameState.pack.packRoot,
        );
        _playSfx(SfxCue.stageAdvance, gameState.pack.packRoot);
      } else {
        _playSfx(SfxCue.gentleRetry, gameState.pack.packRoot);
      }
      _speakQuestion(
        current.currentQuestion,
        gameState.pack,
        script: eval.feedbackVoice,
      );
    }
  }

  void _handleSubmitGuidedStep(
    int stepIndex,
    String optionId,
    AppGameState gameState,
  ) {
    final current = _session;
    if (current == null ||
        current.isCompleted ||
        current.phase == PlaySessionPhase.feedbackCorrect) {
      return;
    }

    final next = ref.read(playSessionFsmProvider).submitGuidedStep(
          current,
          stepIndex: stepIndex,
          selectedOptionId: optionId,
        );

    final isFullCorrect = next.phase == PlaySessionPhase.feedbackCorrect;
    final isRetry = next.phase == PlaySessionPhase.feedbackRetry;

    setState(() {
      _session = next;
      _settlementErrorMessage = null;
      if (isFullCorrect) {
        _sparkleNonce += 1;
      } else if (isRetry) {
        _retryShakeNonce += 1;
      }
    });

    if (isFullCorrect || isRetry) _scrollQuestionToTop();
    if (isFullCorrect) {
      _playSfx(
        next.isBossBattle ? SfxCue.beamHit : SfxCue.correct,
        gameState.pack.packRoot,
      );
      _playSfx(SfxCue.stageAdvance, gameState.pack.packRoot);
      if (next.lastEvaluation != null) {
        _speakQuestion(
          current.currentQuestion,
          gameState.pack,
          script: next.lastEvaluation!.feedbackVoice,
        );
      }
    } else if (isRetry) {
      _playSfx(SfxCue.gentleRetry, gameState.pack.packRoot);
      final voice = next.lastEvaluation?.feedbackVoice ??
          next.lastGuidedStepEvaluation?.feedbackVoice;
      if (voice != null) {
        _speakQuestion(current.currentQuestion, gameState.pack, script: voice);
      }
    } else {
      // Intermediate guided step solved -> encourage & voice next step!
      _playSfx(SfxCue.correct, gameState.pack.packRoot);
      final nextStepIdx = next.currentGuidedStepAnswers.length;
      final steps = next.currentQuestion.interaction.steps;
      if (nextStepIdx < steps.length && steps[nextStepIdx].voiceScript != null) {
        _speakQuestion(
          current.currentQuestion,
          gameState.pack,
          script: steps[nextStepIdx].voiceScript!,
        );
      }
    }
  }

  void _handleRequestHint(AppGameState gameState) {
    final current = _session;
    if (current == null ||
        current.isCompleted ||
        current.phase == PlaySessionPhase.feedbackCorrect) {
      return;
    }

    if (current.hasMoreHints) {
      final next = ref.read(playSessionFsmProvider).requestHint(current);
      setState(() {
        _session = next;
        _isHintPanelExpanded = true;
      });
      _playSfx(SfxCue.hint, gameState.pack.packRoot);
      final hint = next.activeHint;
      if (hint != null) {
        _speakQuestion(current.currentQuestion, gameState.pack, script: hint.voiceScript);
      }
      _scrollQuestionToTop();
      return;
    }

    if (current.revealedHints.isNotEmpty) {
      setState(() {
        _isHintPanelExpanded = !_isHintPanelExpanded;
      });
      _playSfx(SfxCue.tap, gameState.pack.packRoot);
      if (_isHintPanelExpanded) {
        _scrollQuestionToTop();
      }
    }
  }

  void _handleDismissDirector(AppGameState gameState) {
    final current = _session;
    if (current == null) {
      return;
    }
    _playSfx(SfxCue.tap, gameState.pack.packRoot);
    setState(() {
      _session =
          ref.read(playSessionFsmProvider).dismissDirectorSuggestion(current);
    });
  }

  // Neither turning a page nor changing the hint panel should rebuild an
  // interaction in progress. Only the small footer action watches this flag.
  Widget _questionScrollbar({required Widget child}) {
    bool update(ScrollMetrics metrics, int depth) {
      if (depth == 0 && metrics.axis == Axis.vertical) {
        _moreQuestionBelow.value = metrics.extentAfter > 0.5;
      }
      return false;
    }

    return NotificationListener<ScrollMetricsNotification>(
      onNotification: (n) => update(n.metrics, n.depth),
      child: NotificationListener<ScrollUpdateNotification>(
        onNotification: (n) => update(n.metrics, n.depth),
        child: RawScrollbar(
          controller: _questionScrollController,
          thumbVisibility: true,
          interactive: false,
          thickness: 6,
          radius: const Radius.circular(6),
          thumbColor: StudyBuddyColors.forestLeaf,
          child: child,
        ),
      ),
    );
  }

  void _showMoreQuestion() {
    if (!_questionScrollController.hasClients) return;
    final view = _questionScrollController.position;
    // Keep a little overlap so a child can still see the previous choice.
    final next = min(
      view.maxScrollExtent,
      view.pixels + view.viewportDimension * .85,
    );
    if (MediaQuery.disableAnimationsOf(context)) {
      view.jumpTo(next);
    } else {
      unawaited(
        view.animateTo(
          next,
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOut,
        ),
      );
    }
  }

  void _scrollQuestionToTop() {
    if (_questionScrollController.hasClients &&
        _questionScrollController.offset > 0) {
      unawaited(
        _questionScrollController.animateTo(
          0,
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
        ),
      );
    }
  }

  bool _hasPreviewRoute(List<RouteBase> routes) {
    for (final route in routes) {
      if (route is GoRoute && route.path.startsWith('/preview/')) {
        return true;
      }
      if (route.routes.isNotEmpty && _hasPreviewRoute(route.routes)) {
        return true;
      }
    }
    return false;
  }

  Future<void> _handleOpenRecommendedMaterial(
    String materialId,
    AppGameState gameState,
  ) async {
    final material = gameState.pack.materialsById[materialId];
    if (material == null || !gameState.courseScope.allowsMaterial(material)) return;
    _playSfx(SfxCue.tap, gameState.pack.packRoot);
    if (widget.onOpenMaterial != null) {
      widget.onOpenMaterial!(materialId);
      return;
    }

    final router = GoRouter.maybeOf(context);
    if (router != null &&
        gameState.canOpenGuide(material) &&
        _hasPreviewRoute(router.configuration.routes)) {
      unawaited(router.push('/preview/$materialId'));
      return;
    }

    if (!mounted) {
      return;
    }
    final showPinyin = _showPinyinOverride ?? gameState.showPinyinByDefault;
    final firstSlide =
        material.slides.isNotEmpty ? material.slides.first : null;
    if (firstSlide != null) {
      _speakScript(
        firstSlide.voiceScript,
        gameState.pack.packRoot,
        location: gameState.pack.locationForMaterial(materialId),
      );
    }

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return Dialog(
          key: const ValueKey<String>('quick_guide_preview_dialog'),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        const Icon(
                          Icons.menu_book_rounded,
                          color: StudyBuddyColors.forestEmerald,
                          size: 28,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            material.title,
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w900,
                              color: StudyBuddyColors.inkPrimary,
                            ),
                          ),
                        ),
                        if (firstSlide != null)
                          VoiceSpeakerButton(
                            size: StudyBuddyColors.minButtonHeight,
                            onPressed: () => _speakScript(
                              firstSlide.voiceScript,
                              gameState.pack.packRoot,
                              manual: true,
                              location:
                                  gameState.pack.locationForMaterial(materialId),
                            ),
                          ),
                      ],
                    ),
                    if (firstSlide != null) ...<Widget>[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: StudyBuddyColors.creamCanvas,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: StudyBuddyColors.outlineWarm,
                            width: 2,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              firstSlide.heading,
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w900,
                                color: StudyBuddyColors.forestDeep,
                              ),
                            ),
                            const SizedBox(height: 6),
                            PinyinTextDisplay(
                              text: firstSlide.bodyText,
                              pinyinText: firstSlide.pinyinText,
                              showPinyin: showPinyin,
                              textStyle: const TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w700,
                                color: StudyBuddyColors.inkPrimary,
                                height: 1.4,
                              ),
                            ),
                            if (firstSlide.keyTakeaway != null) ...<Widget>[
                              const SizedBox(height: 10),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: StudyBuddyColors.starlightSoft,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  '小口诀：${firstSlide.keyTakeaway!}',
                                  style: const TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w900,
                                    color: StudyBuddyColors.inkPrimary,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    TactileGameButton(
                      key: const ValueKey<String>(
                        'quick_guide_preview_close_btn',
                      ),
                      onPressed: () => Navigator.of(dialogContext).pop(),
                      backgroundColor: StudyBuddyColors.forestEmerald,
                      shadowColor: StudyBuddyColors.forestDeep,
                      child: const Text('我明白啦，继续挑战'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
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
          existingMistakesByQuestionId: current.activeMistakesByQuestionId,
          nowMs: nowMs,
          random: widget.deterministicSeed == null
              ? null
              : Random(widget.deterministicSeed!),
        );

    if (next.isCompleted && next.settlement != null) {
      setState(() {
        _isSettling = true;
        _settlementErrorMessage = null;
      });
      try {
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
          _session = next;
          _settlementResult = persisted;
          _settlementErrorMessage = null;
        });
        _playSfx(SfxCue.victory, gameState.pack.packRoot);
        _speakScript(
          next.dungeon.companionDialogue.victory,
          gameState.pack.packRoot,
          location: gameState.pack.locationForDungeon(next.dungeon.dungeonId),
        );
      } catch (_) {
        if (mounted) {
          _playSfx(SfxCue.gentleRetry, gameState.pack.packRoot);
          setState(() {
            _settlementErrorMessage = '保存这次冒险收获时遇到一点小波动，请再点一次按钮重试哦！';
          });
          _scrollQuestionToTop();
        }
      } finally {
        if (mounted) {
          setState(() {
            _isSettling = false;
          });
        }
      }
      return;
    }

    _playSfx(SfxCue.tap, gameState.pack.packRoot);
    setState(() {
      _session = next;
      _isHintPanelExpanded = true;
      _settlementErrorMessage = null;
    });
    _scrollQuestionToTop();
    _speakQuestion(next.currentQuestion, gameState.pack);
  }

  void _navigateToRoute(String route) {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      router.go(route);
    } else if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  Future<void> _confirmExitToMap(String? modeKind) async {
    final continueLabel = GameModeStageFactory.continueDialogLabel(modeKind);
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
                    '冒险就差一点点就能完成啦，随时都可以再回来哦！',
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
                          child: Text(continueLabel),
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
      _navigateToRoute('/island');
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
        body: Center(child: Text('正在搭建星光冒险舞台……')),
      );
    }

    // Validate the route before starting the FSM or speaking the first prompt.
    final dungeon = widget.overrideDungeon ?? gameState.pack.dungeonsById[widget.dungeonId];
    final scope = gameState.courseScope;
    if ((!widget.isAllMistakesStation &&
            (dungeon == null || !scope.allowsDungeon(dungeon))) ||
        (_initializedSessionKey == _sessionKey && _session != null &&
            !_session!.questions.every(scope.allowsQuestion))) {
      return const CourseUnavailable();
    }
    _ensureSessionStarted(gameState);

    final companionId = profile.activeCompanionId;
    final evoStage = gameState.activeCompanionState?.evolutionStage ?? 1;
    final preferPinyin = _showPinyinOverride ?? gameState.showPinyinByDefault;

    // Warm zero-mistake celebration view (never crashes on empty mistake pools)
    if (_mistClearedDungeon != null && _mistClearedAssembly != null) {
      return _buildMistClearedCelebrationView(
        dungeon: _mistClearedDungeon!,
        assembly: _mistClearedAssembly!,
        gameState: gameState,
        companionId: companionId,
        evolutionStage: evoStage,
        showPinyin: preferPinyin,
      );
    }

    final session = _session;
    if (session == null) {
      return Scaffold(
        backgroundColor: StudyBuddyColors.creamCanvas,
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Text(
                '这关暂时没有可挑战的题目',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: StudyBuddyColors.inkPrimary,
                ),
              ),
              const SizedBox(height: 16),
              TactileGameButton(
                onPressed: () => _navigateToRoute('/island'),
                child: const Text('返回地图'),
              ),
            ],
          ),
        ),
      );
    }

    if (_settlementResult != null) {
      final result = _settlementResult!;
      final victoryStoryId = result.settlement.victoryStoryId;
      final hasPendingVictoryStory = victoryStoryId != null &&
          gameState.pack.storiesById.containsKey(victoryStoryId) &&
          !gameState.isStoryCompleted(victoryStoryId);

      return DungeonSettlementView(
        dungeon: session.dungeon,
        pack: gameState.pack,
        profile: profile,
        companionId: companionId,
        evolutionStage: evoStage,
        result: result,
        showVictoryStory: hasPendingVictoryStory,
        onReplayVictoryVoice: () {
          _speakScript(
            session.dungeon.companionDialogue.victory,
            gameState.pack.packRoot,
            manual: true,
            location:
                gameState.pack.locationForDungeon(session.dungeon.dungeonId),
          );
        },
        onContinue: () {
          if (hasPendingVictoryStory) {
            _navigateToRoute('/story/$victoryStoryId?next=/island');
          } else {
            _navigateToRoute('/island');
          }
        },
      );
    }

    final question = session.currentQuestion;
    final hasPinyin = question.hasDisplayPinyin(
      guidedStep: session.currentGuidedStepAnswers.length,
    );
    final showPinyin = hasPinyin && preferPinyin;
    final isCorrectPhase = session.phase == PlaySessionPhase.feedbackCorrect;
    final isRetryPhase = session.phase == PlaySessionPhase.feedbackRetry;
    final showHintFooter =
        question.hintLadder.isNotEmpty && !isCorrectPhase;
    final recommendedMatId = session.directorSuggestion.recommendedMaterialId;
    final linked = recommendedMatId == null
        ? null
        : gameState.pack.materialsById[recommendedMatId];
    final recommendedMat = linked != null && scope.allowsMaterial(linked) ? linked : null;

    return Scaffold(
      backgroundColor: StudyBuddyColors.creamCanvas,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final compact = constraints.maxHeight < 650;
            final shallowTablet = compact && constraints.maxWidth >= 1000;
            final sideBySide = shallowTablet &&
                (question.gameplayType == 'ordering_sequence' ||
                    question.gameplayType == 'matching_pairs');
            final tiles = question.interaction.tileBank;
            final shortFill = shallowTablet &&
                question.gameplayType == 'fill_blank_tiles' &&
                tiles.length <= 4 &&
                tiles.every((tile) => tile.label.length <= 5);
            // Keep three rows of 72dp cards or the equation and its tiles
            // visible when system bars leave just 528dp for play.
            final compactActivity = sideBySide || shortFill;
            final stageFlex = compactActivity && constraints.maxHeight < 570
                ? 23
                : compact ? 30 : 35;
            final prompt = _buildQuestionPromptRow(
              question: question,
              showPinyin: showPinyin,
              pack: gameState.pack,
              compact: compact,
              sideBySide: sideBySide,
            );
            final interaction = QuestionInteractionPanel(
              question: question,
              sideBySide: sideBySide,
              packRootPath: gameState.pack.packRoot,
              packLocation: gameState.pack
                  .locationForQuestion(question.questionId),
              showPinyin: showPinyin,
              isLockedCorrect: isCorrectPhase,
              lastSubmittedAnswer:
                  session.lastEvaluation?.submittedAnswer,
              lastWasWrong: isRetryPhase,
              retryShakeNonce: _retryShakeNonce,
              fillBlankSubmitLabel:
                  GameModeStageFactory.fillBlankSubmitLabel(
                session.dungeon.gameMode?.kind,
              ),
              lockedGuidedStepAnswers:
                  session.currentGuidedStepAnswers,
              lastGuidedStepEvaluation:
                  session.lastGuidedStepEvaluation,
              onSubmitAnswer: (ans) =>
                  _handleSubmitAnswer(ans, gameState),
              onSubmitGuidedStep: (stepIdx, optId) =>
                  _handleSubmitGuidedStep(
                stepIdx,
                optId,
                gameState,
              ),
              onPlayListenAudio: () {
                final audio =
                    question.prompt.listenAudio ??
                        question.prompt.voiceScript;
                _speakQuestion(
                  question,
                  gameState.pack,
                  script: audio,
                  manual: true,
                );
              },
              onSpeakScript: (script) => _speakQuestion(
                question,
                gameState.pack,
                script: script,
                manual: true,
              ),
              onInteractionTap: () => _playSfx(
                SfxCue.tap,
                gameState.pack.packRoot,
              ),
            );
            return Padding(
              padding: EdgeInsets.all(compact ? 8 : 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  _buildTopBar(
                    session: session,
                    hasPinyin: hasPinyin,
                    showPinyin: showPinyin,
                    gameState: gameState,
                    compact: compact,
                  ),
                  SizedBox(height: compact ? 6 : 10),
                  // Upper light-game stage (strategy dispatched)
                  Expanded(
                    flex: stageFlex,
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(26),
                        border: Border.all(
                          color: StudyBuddyColors.outlineWarm,
                          width: 2.5,
                        ),
                      ),
                      child: GameModeStageFactory.buildStage(
                        session: session,
                        companionId: companionId,
                        evolutionStage: evoStage,
                        sparkleNonce: _sparkleNonce,
                        packRootPath: gameState.pack.packRoot,
                        packLocation: gameState.pack.locationForDungeon(
                          session.dungeon.dungeonId,
                        ),
                        equippedPetGearId: gameState.activePetGearId,
                      ),
                    ),
                  ),
                  SizedBox(height: compact ? 6 : 10),
                  // Lower interactive question card + pinned bottom-right Hint Ladder trigger
                  Expanded(
                    flex: 100 - stageFlex,
                    child: Container(
                      padding: EdgeInsets.fromLTRB(
                        compact ? 12 : 16,
                        compact ? 10 : 14,
                        compact ? 12 : 16,
                        compact ? 8 : 12,
                      ),
                      decoration: BoxDecoration(
                        color: StudyBuddyColors.warmPaper,
                        borderRadius: BorderRadius.circular(26),
                        border: Border.all(
                          color: StudyBuddyColors.outlineWarm,
                          width: 2.5,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          Expanded(
                            child: _questionScrollbar(
                              child: SingleChildScrollView(
                                key: const ValueKey('session_question_scroll'),
                                controller: _questionScrollController,
                                padding: EdgeInsets.only(
                                  // Keep the scroll cue beside short-screen
                                  // answer cards and illustrations.
                                  right: compact ? 12 : 0,
                                  bottom: sideBySide ? 3 : 0,
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: <Widget>[
                                    if (!sideBySide) prompt,
                                    if (session.directorSuggestion.hasSuggestion &&
                                        !isCorrectPhase) ...<Widget>[
                                      const SizedBox(height: 8),
                                      AdaptiveDirectorBubble(
                                        suggestion: session.directorSuggestion,
                                        companionId: companionId,
                                        showPinyin: showPinyin,
                                        recommendedMaterialTitle:
                                            recommendedMat?.title,
                                        onOpenL1Hint: () =>
                                            _handleRequestHint(gameState),
                                        onOpenMaterial: recommendedMat != null
                                            ? () =>
                                                _handleOpenRecommendedMaterial(
                                                  recommendedMat.materialId,
                                                  gameState,
                                                )
                                            : null,
                                        onDismiss: () =>
                                            _handleDismissDirector(gameState),
                                      ),
                                    ],
                                    if (session.revealedHints.isNotEmpty &&
                                        _isHintPanelExpanded &&
                                        !isCorrectPhase) ...<Widget>[
                                      const SizedBox(height: 8),
                                      HintLadderPanel(
                                        hintLadder: question.hintLadder,
                                        revealedHintLevel:
                                            session.revealedHintLevel,
                                        showPinyin: showPinyin,
                                        hintL1Penalty:
                                            session.dungeon.starRules.hintL1Penalty,
                                        companionId: companionId,
                                        compact: compact,
                                        onSpeakHint: (script) => _speakQuestion(
                                          question,
                                          gameState.pack,
                                          script: script,
                                          manual: true,
                                        ),
                                        onRequestNextHint: session.hasMoreHints
                                            ? () => _handleRequestHint(gameState)
                                            : null,
                                        onCollapse: () {
                                          _playSfx(
                                            SfxCue.tap,
                                            gameState.pack.packRoot,
                                          );
                                          setState(() {
                                            _isHintPanelExpanded = false;
                                          });
                                        },
                                      ),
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
                                    if (_settlementErrorMessage != null) ...<Widget>[
                                      const SizedBox(height: 8),
                                      _buildSettlementErrorBanner(
                                        _settlementErrorMessage!,
                                      ),
                                    ],
                                    if (isCorrectPhase &&
                                        session.lastEvaluation != null) ...<Widget>[
                                      if (!sideBySide) const SizedBox(height: 8),
                                      _buildCorrectFeedbackBanner(
                                        session: session,
                                        gameState: gameState,
                                        compact: compactActivity,
                                      ),
                                    ],
                                    if (!sideBySide ||
                                        isCorrectPhase ||
                                        isRetryPhase ||
                                        session.directorSuggestion.hasSuggestion ||
                                        (session.revealedHints.isNotEmpty &&
                                            _isHintPanelExpanded))
                                      SizedBox(height: compact ? 8 : 12),
                                    if (sideBySide)
                                      Row(
                                        key: const ValueKey('session_split_problem'),
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          SizedBox(width: 266, child: prompt),
                                          const SizedBox(width: 16),
                                          Expanded(child: interaction),
                                        ],
                                      )
                                    else
                                      interaction,
                                  ],
                                ),
                              ),
                            ),
                          ),
                          if (showHintFooter) ...<Widget>[
                            SizedBox(height: compact ? 4 : 8),
                            Row(
                              children: <Widget>[
                                Expanded(
                                  child: _buildHintFooterStatus(
                                    session: session,
                                    compact: compact,
                                  ),
                                ),
                                ValueListenableBuilder<bool>(
                                  valueListenable: _moreQuestionBelow,
                                  builder: (_, more, button) => more
                                      ? button!
                                      : const SizedBox.shrink(),
                                  child: Padding(
                                    padding: const EdgeInsets.only(left: 12),
                                    child: TactileGameButton(
                                      key: const ValueKey('session_scroll_down'),
                                      onPressed: _showMoreQuestion,
                                      backgroundColor: StudyBuddyColors.skySoft,
                                      foregroundColor: const Color(0xff15577a),
                                      shadowColor: StudyBuddyColors.skyDeep,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 16,
                                        vertical: 8,
                                      ),
                                      child: const Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(Icons.arrow_downward_rounded),
                                          SizedBox(width: 6),
                                          Text('往下看'),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                HintLadderTriggerButton(
                                  key: const ValueKey<String>(
                                    'hint_ladder_trigger_btn',
                                  ),
                                  hintLadder: question.hintLadder,
                                  revealedHintLevel: session.revealedHintLevel,
                                  isHighlighted: session
                                      .directorSuggestion
                                      .shouldHighlightHintButton,
                                  showPinyin: showPinyin,
                                  isPanelExpanded: _isHintPanelExpanded,
                                  hintL1Penalty:
                                      session.dungeon.starRules.hintL1Penalty,
                                  onPressed: () =>
                                      _handleRequestHint(gameState),
                                ),
                              ],
                            ),
                          ],
                        ],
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

  Widget _buildHintFooterStatus({
    required PlaySessionState session,
    required bool compact,
  }) {
    final totalHints = session.currentQuestion.hintLadder.length;
    if (session.revealedHints.isEmpty) {
      return Text(
        session.dungeon.starRules.hintL1Penalty
            ? '遇到小难题时，点右边「伙伴提示」试试看！'
            : '小贴士：L1 免费启发不扣满星哦！',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: compact ? 13 : 14,
          fontWeight: FontWeight.w700,
          color: StudyBuddyColors.inkSecondary,
        ),
      );
    }

    return Text(
      _isHintPanelExpanded
          ? '已解锁 ${session.revealedHints.length}/$totalHints 级提示，跟着线索再试试吧！'
          : '提示已收起（已解锁 ${session.revealedHints.length}/$totalHints 级），点右侧可展开',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: compact ? 13 : 14,
        fontWeight: FontWeight.w800,
        color: StudyBuddyColors.forestDeep,
      ),
    );
  }

  VoiceScript _emptyReviewScript(AppGameState game, MistakeAssemblyResult assembly) {
    final saved = reviewGuidance(game);
    return VoiceScript(
      text: saved.isNotEmpty
          ? saved
          : assembly.skippedIncompatibleCount > 0
          ? '这关没有待练题，其他题可以去错题清雾站复习。'
          : '迷雾已全部清空！你把错题都打败啦，真是太棒的小探险家！',
      locale: 'zh-CN', speed: 'slow', audioStatus: 'tts_only',
    );
  }

  Widget _buildMistClearedCelebrationView({
    required Dungeon dungeon,
    required MistakeAssemblyResult assembly,
    required AppGameState gameState,
    required String companionId,
    required int evolutionStage,
    required bool showPinyin,
  }) {
    final hasWarmup = assembly.warmupQuestions.isNotEmpty;
    final saved = savedReviewNotice(gameState);
    final allClear = saved.isEmpty && assembly.skippedIncompatibleCount == 0;
    final celebrationScript = _emptyReviewScript(gameState, assembly);

    return Scaffold(
      backgroundColor: StudyBuddyColors.creamCanvas,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final compact = constraints.maxHeight < 650;
            return Stack(
              fit: StackFit.expand,
              children: <Widget>[
                Center(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.all(compact ? 14 : 24),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 720),
                      child: Container(
                        key: const ValueKey<String>(
                          'mist_cleared_celebration_view',
                        ),
                        padding: EdgeInsets.all(compact ? 18 : 26),
                        decoration: BoxDecoration(
                          color: StudyBuddyColors.warmPaper,
                          borderRadius: BorderRadius.circular(30),
                          border: Border.all(
                            color: StudyBuddyColors.forestLeaf,
                            width: 3,
                          ),
                          boxShadow: const <BoxShadow>[
                            BoxShadow(
                              color: StudyBuddyColors.warmSand,
                              offset: Offset(0, 6),
                              blurRadius: 0,
                            ),
                          ],
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            Row(
                              children: <Widget>[
                                CompanionIllustration(
                                  companionId: companionId,
                                  expression: CompanionExpression.celebrate,
                                  evolutionStage: evolutionStage,
                                  size: compact ? 96 : 120,
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      PinyinTextDisplay(
                                        text: allClear ? '迷雾已全部清空！' : '这关暂时没有待练题',
                                        pinyinText: allClear
                                            ? 'mí wù yǐ quán bù qīng kōng'
                                            : 'zhè guān zàn shí méi yǒu dài liàn tí',
                                        showPinyin: showPinyin,
                                        textStyle: TextStyle(
                                          fontSize: compact ? 24 : 28,
                                          fontWeight: FontWeight.w900,
                                          color: StudyBuddyColors.forestDeep,
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        saved.isNotEmpty
                                            ? saved
                                            : hasWarmup
                                            ? '可以回地图继续探险，或者来一组轻松巩固热身！'
                                            : '回到地图，去看看其他冒险吧！',
                                        style: const TextStyle(
                                          fontSize: 15.5,
                                          fontWeight: FontWeight.w700,
                                          color: StudyBuddyColors.inkPrimary,
                                          height: 1.4,
                                        ),
                                      ),
                                      if (assembly.skippedIncompatibleCount >
                                          0) ...<Widget>[
                                        const SizedBox(height: 8),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 6,
                                          ),
                                          decoration: BoxDecoration(
                                            color: StudyBuddyColors.skySoft,
                                            borderRadius:
                                                BorderRadius.circular(12),
                                          ),
                                          child: Text(
                                            '另外还有 ${assembly.skippedIncompatibleCount} 道其他题型的错题，可在错题清雾站全学科挑战中一起复习哦！',
                                            style: const TextStyle(
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.w800,
                                              color: StudyBuddyColors.skyDeep,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 10),
                                VoiceSpeakerButton(
                                  size: StudyBuddyColors.minButtonHeight,
                                  onPressed: () => _speakScript(
                                    celebrationScript,
                                    gameState.pack.packRoot,
                                    manual: true,
                                  ),
                                ),
                              ],
                            ),
                            SizedBox(height: compact ? 18 : 24),
                            Wrap(
                              spacing: 14,
                              runSpacing: 12,
                              alignment: WrapAlignment.end,
                              children: <Widget>[
                                TactileGameButton(
                                  key: const ValueKey<String>(
                                    'mist_cleared_back_map_btn',
                                  ),
                                  onPressed: () => _navigateToRoute('/island'),
                                  minHeight: StudyBuddyColors.minButtonHeight,
                                  backgroundColor:
                                      StudyBuddyColors.softParchment,
                                  shadowColor: StudyBuddyColors.warmSand,
                                  foregroundColor: StudyBuddyColors.inkPrimary,
                                  child: const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: <Widget>[
                                      Icon(Icons.map_rounded, size: 22),
                                      SizedBox(width: 6),
                                      Text('返回地图'),
                                    ],
                                  ),
                                ),
                                if (hasWarmup)
                                  TactileGameButton(
                                    key: const ValueKey<String>(
                                      'mist_cleared_warmup_btn',
                                    ),
                                    onPressed: () =>
                                        _startWarmupFromClearedMist(gameState),
                                    minHeight: StudyBuddyColors.minButtonHeight,
                                    backgroundColor:
                                        StudyBuddyColors.forestEmerald,
                                    shadowColor: StudyBuddyColors.forestDeep,
                                    child: const Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: <Widget>[
                                        Icon(
                                          Icons.auto_awesome_rounded,
                                          size: 22,
                                        ),
                                        SizedBox(width: 6),
                                        Text('巩固热身'),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                const StarlightBurstOverlay(burstNonce: 1, includeHearts: true),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildTopBar({
    required PlaySessionState session,
    required bool hasPinyin,
    required bool showPinyin,
    required AppGameState gameState,
    required bool compact,
  }) {
    final progressText = GameModeStageFactory.progressLabel(session);

    return Row(
      children: <Widget>[
        TactileGameButton(
          key: const ValueKey<String>('bridge_exit_btn'),
          onPressed: () => _confirmExitToMap(session.dungeon.gameMode?.kind),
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
                    for (var i = 0; i < min(session.totalQuestions, 8); i++)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 1.5),
                        child: Icon(
                          i < session.solvedCount
                              ? Icons.star_rounded
                              : Icons.star_border_rounded,
                          color: i < session.solvedCount
                              ? StudyBuddyColors.starlightGold
                              : StudyBuddyColors.outlineWarm,
                          size: compact ? 22 : 24,
                        ),
                      ),
                    const SizedBox(width: 6),
                    Text(
                      progressText,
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
        if (hasPinyin) ...<Widget>[
          const SizedBox(width: 10),
          TactileGameButton(
            key: const ValueKey<String>('bridge_pinyin_toggle_btn'),
            onPressed: () {
              _playSfx(SfxCue.tap, gameState.pack.packRoot);
              setState(() => _showPinyinOverride = !showPinyin);
            },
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
      ],
    );
  }

  Widget _buildQuestionPromptRow({
    required QuestionItem question,
    required bool showPinyin,
    required LoadedContentPack pack,
    required bool compact,
    required bool sideBySide,
  }) {
    final voice = VoiceSpeakerButton(
      key: const ValueKey<String>('bridge_prompt_voice_btn'),
      size: StudyBuddyColors.minButtonHeight,
      onPressed: () => _speakQuestion(question, pack, manual: true),
    );
    final label = PinyinTextDisplay(
      text: question.prompt.text,
      pinyinText: question.prompt.pinyinText,
      showPinyin: showPinyin,
      textAlign: sideBySide ? TextAlign.center : TextAlign.start,
      textStyle: TextStyle(
        fontSize: compact ? 18 : 20.5,
        fontWeight: FontWeight.w900,
        color: StudyBuddyColors.inkPrimary,
        height: 1.32,
      ),
    );
    final media = question.prompt.media;
    final picture = media == null
        ? null
        : PackArtworkView(
            mediaRef: media,
            fallbackKey: media.path,
            packRootPath: pack.packRoot,
            packLocation: pack.locationForQuestion(question.questionId),
            width: sideBySide ? 152 : compact ? 112 : 144,
            height: sideBySide ? 81 : compact ? 60 : 76,
            borderRadius: 16,
          );
    if (sideBySide) {
      return Container(
        constraints: const BoxConstraints(minHeight: 222),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: StudyBuddyColors.skySoft.withAlpha(160),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                voice,
                if (picture != null) ...[const SizedBox(width: 12), picture],
              ],
            ),
            const SizedBox(height: 12),
            label,
          ],
        ),
      );
    }
    return Row(
      children: [
        voice,
        const SizedBox(width: 12),
        Expanded(child: label),
        if (picture != null) ...[const SizedBox(width: 12), picture],
      ],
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
            size: 44,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              feedbackText,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: StudyBuddyColors.gentleRetryText,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSettlementErrorBanner(String errorMessage) {
    return Container(
      key: const ValueKey<String>('play_session_settlement_error_banner'),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: StudyBuddyColors.coralSoft,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: StudyBuddyColors.warmCoral, width: 2),
      ),
      child: Row(
        children: <Widget>[
          const Icon(
            Icons.refresh_rounded,
            color: StudyBuddyColors.coralDeep,
            size: 26,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              errorMessage,
              style: const TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w800,
                color: StudyBuddyColors.coralDeep,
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
    required bool compact,
  }) {
    final isLastQuestion = session.currentIndex + 1 >= session.totalQuestions;
    final ctaLabel = _isSettling
        ? '正在保存收获…'
        : GameModeStageFactory.nextStepCta(session, isLast: isLastQuestion);

    return Container(
      key: const ValueKey<String>('bridge_correct_feedback_banner'),
      padding: EdgeInsets.symmetric(horizontal: 14, vertical: compact ? 3 : 10),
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
                fontSize: 15,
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
                Text(ctaLabel),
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
