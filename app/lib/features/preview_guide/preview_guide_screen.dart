import 'dart:async';
import 'dart:convert';

import 'package:collection/collection.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../content_engine/content_engine.dart';
import '../../data/audio/audio_voice_service.dart';
import '../../domain/dungeon/dungeon.dart';
import '../../domain/pack_models/pack_models.dart';
import '../island_map/course_unavailable.dart';
import '../providers/providers.dart';
import '../play_session/question_renderers/question_renderers.dart';
import '../shared/art/art.dart';
import '../shared/theme/theme.dart';

enum _PreviewPhase {
  slides,
  quickCheck,
  completed,
}

/// Interactive picture-book preview guide screen (`/preview/:materialId`).
///
/// Dynamically renders any `LearningMaterial` from the active content pack:
/// - Paginated illustrated cards (`PackArtworkView`) + Grade 1-2 default pinyin
/// - Auto & tap-to-hear `>= 56dp` voice narration
/// - All `interactive_action` types (`count_tap`, `tap_reveal`, `listen_repeat`,
///   `flip_card`, and drag/tap fallback `drag_try`)
/// - Embedded `quick_check_question_ids` micro-quiz reusing `QuestionInteractionPanel`
/// - Resilient `try / catch / finally` completion persistence & dynamic
///   one-tap jump to the matching unit dungeon.
class PreviewGuideScreen extends ConsumerStatefulWidget {
  const PreviewGuideScreen({
    super.key,
    required this.materialId,
    this.nextDungeonId,
    this.overrideMaterial,
  });

  final String materialId;
  final String? nextDungeonId;
  final LearningMaterial? overrideMaterial;

  @override
  ConsumerState<PreviewGuideScreen> createState() => _PreviewGuideScreenState();
}

class _PreviewGuideScreenState extends ConsumerState<PreviewGuideScreen> {
  PacingNotifier? _pacingNotifier;
  String? _initializedMaterialId;
  int _startedAtMs = 0;

  _PreviewPhase _phase = _PreviewPhase.slides;
  int _slideIndex = 0;
  bool? _showPinyinOverride;

  // Per-slide interactive action states
  final Set<String> _completedActionSlideIds = <String>{};
  final Map<String, int> _countTapValues = <String, int>{};
  final Set<String> _flippedCardSlideIds = <String>{};
  final Map<String, int> _listenRepeatPulses = <String, int>{};

  // Embedded quick-check state
  int _quickCheckIndex = 0;
  AnswerEvaluation? _quickCheckLastEval;
  bool _quickCheckLockedCorrect = false;
  int _quickCheckRetryShakeNonce = 0;
  List<String> _guidedStepAnswers = <String>[];
  GuidedStepEvaluation? _lastGuidedStepEval;
  final Set<String> _quickCheckWrongQuestionIds = <String>{};
  final Map<String, MistakeDraft> _quickCheckMistakeDrafts =
      <String, MistakeDraft>{};

  // Completion & celebration state
  int _sparkleNonce = 0;
  bool _isCompleting = false;
  String? _completionErrorMessage;
  PreviewCompletionPersistenceResult? _completionResult;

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
    super.dispose();
  }

  LearningMaterial? _resolveMaterial(LoadedContentPack pack) {
    return widget.overrideMaterial ?? pack.materialsById[widget.materialId];
  }

  List<QuestionItem> _resolveQuickCheckQuestions(
    LoadedContentPack pack,
    LearningMaterial material,
  ) {
    return List<QuestionItem>.unmodifiable(<QuestionItem>[
      for (final qId in material.quickCheckQuestionIds)
        if (pack.questionsById[qId] != null) pack.questionsById[qId]!,
    ]);
  }

  void _ensureInitialized(AppGameState gameState, LearningMaterial material) {
    if (_initializedMaterialId == material.materialId) {
      return;
    }
    _initializedMaterialId = material.materialId;
    _startedAtMs = ref.read(clockProvider)();
    _phase = _PreviewPhase.slides;
    _slideIndex = 0;
    _completedActionSlideIds.clear();
    _countTapValues.clear();
    _flippedCardSlideIds.clear();
    _listenRepeatPulses.clear();
    _quickCheckIndex = 0;
    _quickCheckLastEval = null;
    _quickCheckLockedCorrect = false;
    _quickCheckRetryShakeNonce = 0;
    _guidedStepAnswers = <String>[];
    _lastGuidedStepEval = null;
    _quickCheckWrongQuestionIds.clear();
    _quickCheckMistakeDrafts.clear();
    _isCompleting = false;
    _completionErrorMessage = null;
    _completionResult = null;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      final firstSlide = material.slides.firstOrNull;
      if (firstSlide != null) {
        _speak(firstSlide.voiceScript, gameState.pack.packRoot);
      } else {
        _speak(material.companionIntro, gameState.pack.packRoot);
      }
    });
  }

  // A slide can reference a quick check from a dependency of its own pack.
  PackLocation? _mediaLocation([QuestionItem? question]) {
    final pack = ref.read(gameSessionControllerProvider).valueOrNull?.pack;
    return question == null
        ? pack?.locationForMaterial(widget.materialId)
        : pack?.locationForQuestion(question.questionId);
  }

  void _speak(
    VoiceScript script,
    String packRoot, {
    QuestionItem? question,
    bool manual = false,
  }) {
    ref.readAloud(
      script,
      manual: manual,
      packRoot: packRoot,
      location: _mediaLocation(question),
    );
  }

  void _playSfx(SfxCue cue, String packRoot) {
    unawaited(
      ref.read(audioVoiceServiceProvider).playSfx(
            cue,
            packRootPath: packRoot,
            packLocation: _mediaLocation(),
          ),
    );
  }

  void _navigateBackOrHub() {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      if (router.canPop()) {
        router.pop();
      } else {
        router.go('/preview');
      }
      return;
    }
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  void _navigateToRoute(String route) {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      router.go(route);
    } else if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  void _triggerInteractiveAction({
    required MaterialSlide slide,
    required InteractiveAction action,
    required String packRoot,
  }) {
    final wasAlreadyCompleted =
        _completedActionSlideIds.contains(slide.slideId);
    setState(() {
      _completedActionSlideIds.add(slide.slideId);
      if (action.kind == 'count_tap') {
        final nextCount = ((_countTapValues[slide.slideId] ?? 0) + 1).clamp(1, 10);
        _countTapValues[slide.slideId] = nextCount;
      } else if (action.kind == 'flip_card') {
        if (_flippedCardSlideIds.contains(slide.slideId)) {
          _flippedCardSlideIds.remove(slide.slideId);
        } else {
          _flippedCardSlideIds.add(slide.slideId);
        }
      } else if (action.kind == 'listen_repeat') {
        _listenRepeatPulses[slide.slideId] =
            (_listenRepeatPulses[slide.slideId] ?? 0) + 1;
      }
      if (!wasAlreadyCompleted || action.kind == 'tap_reveal') {
        _sparkleNonce += 1;
      }
    });

    _playSfx(
      wasAlreadyCompleted ? SfxCue.tap : SfxCue.correct,
      packRoot,
    );

    if (action.kind == 'listen_repeat') {
      _speak(slide.voiceScript, packRoot, manual: true);
    } else {
      _speak(
        VoiceScript(
          text: action.feedbackText,
          locale: 'zh-CN',
          speed: 'slow',
          audioStatus: 'tts_only',
        ),
        packRoot,
      );
    }
  }

  void _goToSlide(
    int targetIndex,
    LearningMaterial material,
    String packRoot,
  ) {
    if (targetIndex < 0 || targetIndex >= material.slides.length) {
      return;
    }
    _playSfx(SfxCue.tap, packRoot);
    setState(() {
      _phase = _PreviewPhase.slides;
      _slideIndex = targetIndex;
      _completionErrorMessage = null;
    });
    _speak(material.slides[targetIndex].voiceScript, packRoot);
  }

  Future<void> _handleNextFromSlides({
    required AppGameState gameState,
    required LearningMaterial material,
    required List<QuestionItem> quickChecks,
  }) async {
    if (_slideIndex + 1 < material.slides.length) {
      _goToSlide(_slideIndex + 1, material, gameState.pack.packRoot);
      return;
    }

    if (quickChecks.isNotEmpty) {
      _playSfx(SfxCue.stageAdvance, gameState.pack.packRoot);
      setState(() {
        _phase = _PreviewPhase.quickCheck;
        _quickCheckIndex = 0;
        _quickCheckLastEval = null;
        _quickCheckLockedCorrect = false;
        _guidedStepAnswers = <String>[];
        _lastGuidedStepEval = null;
        _completionErrorMessage = null;
      });
      _speak(
        quickChecks.first.prompt.voiceScript,
        gameState.pack.packRoot,
        question: quickChecks.first,
      );
      return;
    }

    await _finishPreview(
      gameState: gameState,
      material: material,
      quickChecks: quickChecks,
    );
  }

  void _recordWrongQuickCheck({
    required QuestionItem question,
    required Object? submittedAnswer,
    required ErrorDiagnosis? diagnosis,
  }) {
    _quickCheckWrongQuestionIds.add(question.questionId);
    final existing = _quickCheckMistakeDrafts[question.questionId];
    final tags = <String>{
      if (existing != null) ...existing.errorTags,
      if (diagnosis != null && diagnosis.errorTag.isNotEmpty)
        diagnosis.errorTag,
    }.toList();
    _quickCheckMistakeDrafts[question.questionId] = MistakeDraft(
      questionId: question.questionId,
      kpId: question.kpIds.isNotEmpty ? question.kpIds.first : '',
      wrongAnswerJson: jsonEncode(submittedAnswer),
      errorTags: List<String>.unmodifiable(tags),
    );
  }

  void _handleQuickCheckSubmit(
    QuestionItem question,
    Object? answer,
    AppGameState gameState,
  ) {
    if (_quickCheckLockedCorrect) {
      return;
    }
    final eval = ref.read(questionEvaluatorProvider).evaluate(question, answer);
    setState(() {
      _quickCheckLastEval = eval;
      _completionErrorMessage = null;
      if (eval.isCorrect) {
        _quickCheckLockedCorrect = true;
        _sparkleNonce += 1;
      } else {
        _quickCheckRetryShakeNonce += 1;
        _recordWrongQuickCheck(
          question: question,
          submittedAnswer: eval.submittedAnswer,
          diagnosis: eval.matchedDiagnosis,
        );
      }
    });

    _playSfx(
      eval.isCorrect ? SfxCue.correct : SfxCue.gentleRetry,
      gameState.pack.packRoot,
    );
    _speak(eval.feedbackVoice, gameState.pack.packRoot, question: question);
  }

  void _handleQuickCheckGuidedStep(
    QuestionItem question,
    int stepIndex,
    String optionId,
    AppGameState gameState,
  ) {
    if (_quickCheckLockedCorrect) {
      return;
    }
    final stepEval = ref.read(questionEvaluatorProvider).evaluateGuidedStep(
          question,
          stepIndex: stepIndex,
          selectedOptionId: optionId,
        );

    if (!stepEval.isCorrect) {
      setState(() {
        _lastGuidedStepEval = stepEval;
        _quickCheckLastEval = AnswerEvaluation(
          questionId: question.questionId,
          isCorrect: false,
          submittedAnswer: optionId,
          feedbackText: stepEval.feedbackText,
          feedbackVoice: stepEval.feedbackVoice,
          matchedDiagnosis: stepEval.matchedDiagnosis,
        );
        _quickCheckRetryShakeNonce += 1;
        _recordWrongQuickCheck(
          question: question,
          submittedAnswer: optionId,
          diagnosis: stepEval.matchedDiagnosis,
        );
      });
      _playSfx(SfxCue.gentleRetry, gameState.pack.packRoot);
      _speak(stepEval.feedbackVoice, gameState.pack.packRoot, question: question);
      return;
    }

    final updated = List<String>.from(_guidedStepAnswers);
    if (stepIndex < updated.length) {
      updated[stepIndex] = optionId;
    } else {
      updated.add(optionId);
    }

    if (stepEval.isLastStep) {
      final fullEval =
          ref.read(questionEvaluatorProvider).evaluate(question, updated);
      setState(() {
        _guidedStepAnswers = List<String>.unmodifiable(updated);
        _lastGuidedStepEval = stepEval;
        _quickCheckLastEval = fullEval;
        _quickCheckLockedCorrect = fullEval.isCorrect;
        if (fullEval.isCorrect) {
          _sparkleNonce += 1;
        }
      });
      _playSfx(SfxCue.correct, gameState.pack.packRoot);
      _speak(fullEval.feedbackVoice, gameState.pack.packRoot, question: question);
    } else {
      setState(() {
        _guidedStepAnswers = List<String>.unmodifiable(updated);
        _lastGuidedStepEval = stepEval;
        _quickCheckLastEval = null;
      });
      _playSfx(SfxCue.correct, gameState.pack.packRoot);
      final nextStep = question.interaction.steps[stepIndex + 1];
      if (nextStep.voiceScript != null) {
        _speak(nextStep.voiceScript!, gameState.pack.packRoot, question: question);
      }
    }
  }

  Future<void> _handleNextFromQuickCheck({
    required AppGameState gameState,
    required LearningMaterial material,
    required List<QuestionItem> quickChecks,
  }) async {
    if (_isCompleting) {
      return;
    }
    if (_quickCheckIndex + 1 < quickChecks.length) {
      final nextIdx = _quickCheckIndex + 1;
      _playSfx(SfxCue.tap, gameState.pack.packRoot);
      setState(() {
        _quickCheckIndex = nextIdx;
        _quickCheckLastEval = null;
        _quickCheckLockedCorrect = false;
        _guidedStepAnswers = <String>[];
        _lastGuidedStepEval = null;
        _completionErrorMessage = null;
      });
      _speak(
        quickChecks[nextIdx].prompt.voiceScript,
        gameState.pack.packRoot,
        question: quickChecks[nextIdx],
      );
      return;
    }

    await _finishPreview(
      gameState: gameState,
      material: material,
      quickChecks: quickChecks,
    );
  }

  Future<void> _finishPreview({
    required AppGameState gameState,
    required LearningMaterial material,
    required List<QuestionItem> quickChecks,
  }) async {
    if (_isCompleting) {
      return;
    }
    setState(() {
      _isCompleting = true;
      _completionErrorMessage = null;
    });

    try {
      final nowMs = ref.read(clockProvider)();
      final durationSec =
          ((nowMs - _startedAtMs) / 1000).round().clamp(1, 3600);
      final totalQc = quickChecks.length;
      final firstTryCorrect = totalQc - _quickCheckWrongQuestionIds.length;
      final persisted = await ref
          .read(gameSessionControllerProvider.notifier)
          .completePreviewMaterial(
            material: material,
            quickCheckCorrectCount: firstTryCorrect.clamp(0, totalQc),
            quickCheckTotalCount: totalQc,
            durationSec: durationSec,
            quickCheckMistakes: _quickCheckMistakeDrafts.values.toList(),
          );
      if (!mounted) {
        return;
      }
      setState(() {
        _completionResult = persisted;
        _phase = _PreviewPhase.completed;
        _completionErrorMessage = null;
        _sparkleNonce += 1;
      });
      _playSfx(SfxCue.victory, gameState.pack.packRoot);
      _speak(
        const VoiceScript(
          text: '预习侦察大成功！你收获了探索经验和闪亮星尘，现在去挑战对应的冒险副本吧！',
          locale: 'zh-CN',
          speed: 'slow',
          audioStatus: 'tts_only',
        ),
        gameState.pack.packRoot,
      );
    } catch (_) {
      if (mounted) {
        _playSfx(SfxCue.gentleRetry, gameState.pack.packRoot);
        setState(() {
          _completionErrorMessage = '保存预习收获时遇到一点小波动，请再点一次按钮重试哦！';
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _isCompleting = false;
        });
      }
    }
  }

  /// Dynamically resolves the matching dungeon for [material] without any
  /// hardcoded IDs:
  /// 1. Explicit `?nextDungeon=<id>` query override if valid.
  /// 2. Dungeon declaring `material.materialId` in `preview_material_ids`.
  /// 3. Non-mistake dungeon sharing the same `unit_id` (resolved from `pack.units`).
  /// 4. Non-mistake dungeon overlapping any `kp_id`.
  Dungeon? _resolveMatchingDungeon(
    AppGameState gameState,
    LearningMaterial material,
  ) {
    final pack = gameState.pack;
    bool isEligible(Dungeon d) {
      final cap = gameState.capabilityFor(d.dungeonId);
      final unlock = gameState.unlockStatusFor(d.dungeonId);
      return cap.isPlayable && unlock.isUnlocked;
    }

    if (widget.nextDungeonId != null) {
      final explicit = pack.dungeonsById[widget.nextDungeonId!];
      if (explicit != null && isEligible(explicit)) {
        return explicit;
      }
    }

    final byPreviewRef = pack.dungeons.firstWhereOrNull(
      (d) =>
          d.previewMaterialIds.contains(material.materialId) && isEligible(d),
    );
    if (byPreviewRef != null) {
      return byPreviewRef;
    }

    final kpSet = material.kpIds.toSet();
    final matchedUnitIds = <String>{
      for (final u in pack.units)
        if (u.knowledgePoints.any((kp) => kpSet.contains(kp.kpId))) u.unitId,
    };

    if (matchedUnitIds.isNotEmpty) {
      final byUnit = pack.dungeons.firstWhereOrNull(
        (d) =>
            d.challengeSource.mode != 'dynamic_mistakes' &&
            d.unitId != null &&
            matchedUnitIds.contains(d.unitId) &&
            isEligible(d),
      );
      if (byUnit != null) {
        return byUnit;
      }
    }

    return pack.dungeons.firstWhereOrNull(
      (d) =>
          d.challengeSource.mode != 'dynamic_mistakes' &&
          d.kpIds.any(kpSet.contains) &&
          isEligible(d),
    );
  }

  void _enterMatchedDungeon(AppGameState gameState, Dungeon dungeon) {
    _playSfx(SfxCue.stageAdvance, gameState.pack.packRoot);
    final preStoryId = dungeon.storyTriggers?.beforeStoryId;
    if (preStoryId != null &&
        gameState.pack.storiesById.containsKey(preStoryId) &&
        !gameState.isStoryCompleted(preStoryId)) {
      _navigateToRoute(
        '/story/$preStoryId?next=/dungeon/${dungeon.dungeonId}',
      );
      return;
    }
    _navigateToRoute('/dungeon/${dungeon.dungeonId}');
  }

  @override
  Widget build(BuildContext context) {
    final asyncState = ref.watch(gameSessionControllerProvider);
    final gameState = asyncState.valueOrNull;
    final profile = gameState?.profile;

    if (gameState == null || profile == null) {
      return const Scaffold(
        backgroundColor: StudyBuddyColors.creamCanvas,
        body: Center(child: Text('正在打开绘本导学卡……')),
      );
    }

    final material = _resolveMaterial(gameState.pack);
    if (material != null && !gameState.courseScope.allowsMaterial(material)) {
      return const CourseUnavailable();
    }
    if (material == null) {
      return Scaffold(
        backgroundColor: StudyBuddyColors.creamCanvas,
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Text(
                '没有找到这份导学绘本哦',
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w900,
                  color: StudyBuddyColors.inkPrimary,
                ),
              ),
              const SizedBox(height: 16),
              TactileGameButton(
                onPressed: _navigateBackOrHub,
                child: const Text('返回导学列表'),
              ),
            ],
          ),
        ),
      );
    }

    _ensureInitialized(gameState, material);

    final quickChecks = _resolveQuickCheckQuestions(gameState.pack, material);
    final showPinyin = _showPinyinOverride ?? gameState.showPinyinByDefault;
    final companionId = profile.activeCompanionId;
    final evoStage = gameState.activeCompanionState?.evolutionStage ?? 1;

    if (_phase == _PreviewPhase.completed && _completionResult != null) {
      return _buildCompletionCelebrationView(
        gameState: gameState,
        material: material,
        result: _completionResult!,
        companionId: companionId,
        evolutionStage: evoStage,
        showPinyin: showPinyin,
      );
    }

    return Scaffold(
      backgroundColor: StudyBuddyColors.creamCanvas,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final compact = constraints.maxHeight < 650;
            return Stack(
              fit: StackFit.expand,
              children: <Widget>[
                Padding(
                  padding: EdgeInsets.all(compact ? 10 : 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      _buildTopBar(
                        material: material,
                        quickChecks: quickChecks,
                        showPinyin: showPinyin,
                        packRoot: gameState.pack.packRoot,
                        compact: compact,
                      ),
                      SizedBox(height: compact ? 8 : 12),
                      Expanded(
                        child: _phase == _PreviewPhase.slides
                            ? _buildSlideSpread(
                                gameState: gameState,
                                material: material,
                                slide: material.slides[_slideIndex],
                                companionId: companionId,
                                evolutionStage: evoStage,
                                showPinyin: showPinyin,
                                compact: compact,
                                maxWidth: constraints.maxWidth,
                              )
                            : _buildQuickCheckCard(
                                gameState: gameState,
                                material: material,
                                quickChecks: quickChecks,
                                question: quickChecks[_quickCheckIndex],
                                companionId: companionId,
                                showPinyin: showPinyin,
                                compact: compact,
                              ),
                      ),
                      if (_phase == _PreviewPhase.slides) ...<Widget>[
                        SizedBox(height: compact ? 8 : 12),
                        _buildSlideFooterNav(
                          gameState: gameState,
                          material: material,
                          quickChecks: quickChecks,
                          compact: compact,
                        ),
                      ],
                    ],
                  ),
                ),
                StarlightBurstOverlay(burstNonce: _sparkleNonce),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildTopBar({
    required LearningMaterial material,
    required List<QuestionItem> quickChecks,
    required bool showPinyin,
    required String packRoot,
    required bool compact,
  }) {
    final stepBadge = _phase == _PreviewPhase.slides
        ? '导学卡 ${_slideIndex + 1}/${material.slides.length}'
        : '微自测 ${_quickCheckIndex + 1}/${quickChecks.length}';
    final hasPinyin = _phase == _PreviewPhase.slides
        ? material.slides[_slideIndex].pinyinText?.trim().isNotEmpty == true
        : quickChecks[_quickCheckIndex].hasDisplayPinyin(
            guidedStep: _guidedStepAnswers.length,
          );

    return Row(
      children: <Widget>[
        TactileGameButton(
          key: const ValueKey<String>('preview_back_btn'),
          onPressed: () {
            _playSfx(SfxCue.tap, packRoot);
            _navigateBackOrHub();
          },
          minHeight: StudyBuddyColors.minButtonHeight,
          backgroundColor: StudyBuddyColors.softParchment,
          shadowColor: StudyBuddyColors.warmSand,
          foregroundColor: StudyBuddyColors.inkPrimary,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(Icons.arrow_back_rounded, size: 22),
              SizedBox(width: 4),
              Text('返回'),
            ],
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Container(
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 12 : 16,
              vertical: compact ? 8 : 10,
            ),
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
                    material.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: compact ? 16.5 : 18.5,
                      fontWeight: FontWeight.w900,
                      color: StudyBuddyColors.inkPrimary,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  key: const ValueKey<String>('preview_step_badge'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: _phase == _PreviewPhase.slides
                        ? StudyBuddyColors.skySoft
                        : StudyBuddyColors.starlightSoft,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    stepBadge,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w900,
                      color: _phase == _PreviewPhase.slides
                          ? StudyBuddyColors.skyDeep
                          : StudyBuddyColors.starlightDeep,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (hasPinyin) ...<Widget>[
          const SizedBox(width: 10),
          TactileGameButton(
            key: const ValueKey<String>('preview_pinyin_toggle_btn'),
            onPressed: () {
              _playSfx(SfxCue.tap, packRoot);
              setState(() => _showPinyinOverride = !showPinyin);
            },
            minHeight: StudyBuddyColors.minButtonHeight,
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

  Widget _buildSlideSpread({
    required AppGameState gameState,
    required LearningMaterial material,
    required MaterialSlide slide,
    required String companionId,
    required int evolutionStage,
    required bool showPinyin,
    required bool compact,
    required double maxWidth,
  }) {
    final packRoot = gameState.pack.packRoot;
    final artworkPane = _buildArtworkPane(
      material: material,
      slide: slide,
      companionId: companionId,
      evolutionStage: evolutionStage,
      packRoot: packRoot,
      location: gameState.pack.locationForMaterial(material.materialId),
      compact: compact,
    );
    final readingPane = _buildSlideReadingPane(
      slide: slide,
      showPinyin: showPinyin,
      packRoot: packRoot,
      compact: compact,
    );

    if (maxWidth < 740) {
      return SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            SizedBox(height: 220, child: artworkPane),
            const SizedBox(height: 12),
            readingPane,
          ],
        ),
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Expanded(flex: 44, child: artworkPane),
        SizedBox(width: compact ? 10 : 14),
        Expanded(flex: 56, child: readingPane),
      ],
    );
  }

  Widget _buildArtworkPane({
    required LearningMaterial material,
    required MaterialSlide slide,
    required String companionId,
    required int evolutionStage,
    required String packRoot,
    required PackLocation? location,
    required bool compact,
  }) {
    return Container(
      padding: EdgeInsets.all(compact ? 10 : 14),
      decoration: BoxDecoration(
        color: StudyBuddyColors.warmPaper,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: StudyBuddyColors.outlineWarm, width: 2.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Expanded(
            child: PackArtworkView(
              key: ValueKey<String>('preview_slide_art_${slide.slideId}'),
              mediaRef: slide.visual,
              fallbackKey:
                  slide.visual?.path ?? '${material.materialId}_${slide.slideId}',
              packRootPath: packRoot,
              packLocation: location,
              borderRadius: 20,
            ),
          ),
          if (slide.keyTakeaway != null) ...<Widget>[
            SizedBox(height: compact ? 8 : 10),
            Container(
              key: ValueKey<String>('preview_takeaway_${slide.slideId}'),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: StudyBuddyColors.starlightSoft,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: StudyBuddyColors.starlightGold,
                  width: 2,
                ),
              ),
              child: Row(
                children: <Widget>[
                  const Icon(
                    Icons.auto_awesome_rounded,
                    color: StudyBuddyColors.starlightDeep,
                    size: 22,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '小口诀：${slide.keyTakeaway!}',
                      style: TextStyle(
                        fontSize: compact ? 15 : 16.5,
                        fontWeight: FontWeight.w900,
                        color: StudyBuddyColors.inkPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (_slideIndex == 0) ...<Widget>[
            SizedBox(height: compact ? 6 : 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: StudyBuddyColors.forestSoft,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: <Widget>[
                  CompanionIllustration(
                    companionId: companionId,
                    expression: CompanionExpression.happy,
                    evolutionStage: evolutionStage,
                    size: compact ? 38 : 44,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      material.companionIntro.text,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: StudyBuddyColors.forestDeep,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  VoiceSpeakerButton(
                    key: const ValueKey<String>('preview_intro_voice_btn'),
                    size: StudyBuddyColors.minButtonHeight,
                    onPressed: () => _speak(material.companionIntro, packRoot, manual: true),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSlideReadingPane({
    required MaterialSlide slide,
    required bool showPinyin,
    required String packRoot,
    required bool compact,
  }) {
    final action = slide.interactiveAction;
    return Container(
      padding: EdgeInsets.all(compact ? 12 : 18),
      decoration: BoxDecoration(
        color: StudyBuddyColors.warmPaper,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: StudyBuddyColors.outlineWarm, width: 2.5),
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: <Widget>[
                VoiceSpeakerButton(
                  key: const ValueKey<String>('preview_slide_voice_btn'),
                  size: StudyBuddyColors.minButtonHeight,
                  onPressed: () => _speak(slide.voiceScript, packRoot, manual: true),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    slide.heading,
                    style: TextStyle(
                      fontSize: compact ? 20 : 23,
                      fontWeight: FontWeight.w900,
                      color: StudyBuddyColors.forestDeep,
                      height: 1.25,
                    ),
                  ),
                ),
              ],
            ),
            SizedBox(height: compact ? 10 : 14),
            Container(
              padding: EdgeInsets.all(compact ? 12 : 16),
              decoration: BoxDecoration(
                color: StudyBuddyColors.creamCanvas,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: StudyBuddyColors.outlineWarm,
                  width: 2,
                ),
              ),
              child: PinyinTextDisplay(
                key: ValueKey<String>('preview_slide_body_${slide.slideId}'),
                text: slide.bodyText,
                pinyinText: slide.pinyinText,
                showPinyin: showPinyin,
                textStyle: TextStyle(
                  fontSize: compact ? 17.5 : 19.5,
                  fontWeight: FontWeight.w800,
                  color: StudyBuddyColors.inkPrimary,
                  height: 1.45,
                ),
                pinyinStyle: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: StudyBuddyColors.forestEmerald,
                  height: 1.35,
                ),
              ),
            ),
            if (action != null) ...<Widget>[
              SizedBox(height: compact ? 10 : 14),
              _buildInteractiveActionCard(
                slide: slide,
                action: action,
                packRoot: packRoot,
                compact: compact,
              ),
            ],
            if (_completionErrorMessage != null) ...<Widget>[
              const SizedBox(height: 10),
              _buildErrorBanner(_completionErrorMessage!),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildInteractiveActionCard({
    required MaterialSlide slide,
    required InteractiveAction action,
    required String packRoot,
    required bool compact,
  }) {
    final isDone = _completedActionSlideIds.contains(slide.slideId);
    final countVal = _countTapValues[slide.slideId] ?? 0;
    final isFlipped = _flippedCardSlideIds.contains(slide.slideId);
    final listenPulse = _listenRepeatPulses[slide.slideId] ?? 0;

    return Container(
      key: ValueKey<String>('preview_action_card_${slide.slideId}'),
      padding: EdgeInsets.all(compact ? 12 : 14),
      decoration: BoxDecoration(
        color: isDone
            ? StudyBuddyColors.forestSoft
            : StudyBuddyColors.skySoft.withAlpha(180),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: isDone
              ? StudyBuddyColors.forestEmerald
              : StudyBuddyColors.skyDeep,
          width: 2.2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(
                _iconForActionKind(action.kind),
                color: isDone
                    ? StudyBuddyColors.forestDeep
                    : StudyBuddyColors.skyDeep,
                size: 24,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _titleForActionKind(action.kind),
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                    color: isDone
                        ? StudyBuddyColors.forestDeep
                        : StudyBuddyColors.skyDeep,
                  ),
                ),
              ),
              if (action.kind == 'count_tap' && countVal > 0)
                Container(
                  key: ValueKey<String>('preview_count_badge_${slide.slideId}'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: StudyBuddyColors.starlightGold,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '已数 $countVal / 10',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w900,
                      color: StudyBuddyColors.inkPrimary,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          if (action.kind == 'count_tap') ...<Widget>[
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                for (var i = 1; i <= 10; i++)
                  GestureDetector(
                    key: ValueKey<String>('preview_count_dot_${slide.slideId}_$i'),
                    onTap: () => _triggerInteractiveAction(
                      slide: slide,
                      action: action,
                      packRoot: packRoot,
                    ),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: i <= countVal
                            ? (i <= 6
                                ? StudyBuddyColors.starlightGold
                                : StudyBuddyColors.forestLeaf)
                            : StudyBuddyColors.warmPaper,
                        border: Border.all(
                          color: i <= countVal
                              ? StudyBuddyColors.forestDeep
                              : StudyBuddyColors.outlineWarm,
                          width: 2,
                        ),
                      ),
                      child: Center(
                        child: Text(
                          '$i',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w900,
                            color: i <= countVal && i > 6
                                ? Colors.white
                                : StudyBuddyColors.inkPrimary,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
          ] else if (action.kind == 'listen_repeat') ...<Widget>[
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                for (var i = 0; i < 7; i++)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    width: 10,
                    height: listenPulse == 0
                        ? 14.0
                        : (16.0 + ((i + listenPulse) % 4) * 8.0),
                    decoration: BoxDecoration(
                      color: isDone
                          ? StudyBuddyColors.forestEmerald
                          : StudyBuddyColors.skyDeep,
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
          ] else if (action.kind == 'flip_card') ...<Widget>[
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              child: Container(
                key: ValueKey<String>(
                  'preview_flip_face_${slide.slideId}_$isFlipped',
                ),
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isFlipped
                      ? StudyBuddyColors.starlightSoft
                      : StudyBuddyColors.warmPaper,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: isFlipped
                        ? StudyBuddyColors.starlightGold
                        : StudyBuddyColors.outlineWarm,
                    width: 2,
                  ),
                ),
                child: Text(
                  isFlipped ? action.feedbackText : '正面提示：点下方按钮翻开惊喜背面！',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w900,
                    color: StudyBuddyColors.inkPrimary,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
          ] else if (action.kind == 'drag_try') ...<Widget>[
            Row(
              children: <Widget>[
                Draggable<String>(
                  data: slide.slideId,
                  feedback: Material(
                    color: Colors.transparent,
                    child: _buildDragTokenChip('小星星'),
                  ),
                  childWhenDragging: Opacity(
                    opacity: 0.4,
                    child: _buildDragTokenChip('小星星'),
                  ),
                  child: _buildDragTokenChip('拖我试试'),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: DragTarget<String>(
                    onAcceptWithDetails: (_) => _triggerInteractiveAction(
                      slide: slide,
                      action: action,
                      packRoot: packRoot,
                    ),
                    builder: (context, candidateData, _) {
                      final hovering = candidateData.isNotEmpty;
                      return Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: hovering || isDone
                              ? StudyBuddyColors.starlightSoft
                              : StudyBuddyColors.warmPaper,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: hovering || isDone
                                ? StudyBuddyColors.starlightGold
                                : StudyBuddyColors.skyDeep,
                            width: 2,
                          ),
                        ),
                        child: Text(
                          isDone ? '放入成功！' : '拖到这里或点下方按钮体验',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: StudyBuddyColors.inkPrimary,
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
          ],
          TactileGameButton(
            key: ValueKey<String>('preview_action_btn_${slide.slideId}'),
            onPressed: () => _triggerInteractiveAction(
              slide: slide,
              action: action,
              packRoot: packRoot,
            ),
            minHeight: StudyBuddyColors.minButtonHeight,
            backgroundColor: isDone
                ? StudyBuddyColors.starlightGold
                : StudyBuddyColors.forestEmerald,
            shadowColor: isDone
                ? StudyBuddyColors.starlightDeep
                : StudyBuddyColors.forestDeep,
            foregroundColor:
                isDone ? StudyBuddyColors.inkPrimary : Colors.white,
            debounceDuration: Duration.zero,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Icon(
                  isDone
                      ? Icons.auto_awesome_rounded
                      : _iconForActionKind(action.kind),
                  size: 22,
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    action.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
          if (isDone && action.kind != 'flip_card') ...<Widget>[
            const SizedBox(height: 10),
            Container(
              key: ValueKey<String>('preview_action_feedback_${slide.slideId}'),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: StudyBuddyColors.warmPaper,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: StudyBuddyColors.forestEmerald,
                  width: 2,
                ),
              ),
              child: Row(
                children: <Widget>[
                  const Icon(
                    Icons.celebration_rounded,
                    color: StudyBuddyColors.starlightDeep,
                    size: 22,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      action.feedbackText,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                        color: StudyBuddyColors.forestDeep,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildDragTokenChip(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: StudyBuddyColors.starlightGold,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: StudyBuddyColors.starlightDeep, width: 2),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 14.5,
          fontWeight: FontWeight.w900,
          color: StudyBuddyColors.inkPrimary,
        ),
      ),
    );
  }

  IconData _iconForActionKind(String kind) {
    switch (kind) {
      case 'count_tap':
        return Icons.touch_app_rounded;
      case 'tap_reveal':
        return Icons.auto_fix_high_rounded;
      case 'listen_repeat':
        return Icons.record_voice_over_rounded;
      case 'flip_card':
        return Icons.flip_rounded;
      case 'drag_try':
        return Icons.open_with_rounded;
      default:
        return Icons.stars_rounded;
    }
  }

  String _titleForActionKind(String kind) {
    switch (kind) {
      case 'count_tap':
        return '动手数一数';
      case 'tap_reveal':
        return '点开小惊喜';
      case 'listen_repeat':
        return '听音跟着读';
      case 'flip_card':
        return '翻开知识卡';
      case 'drag_try':
        return '动手拖一拖';
      default:
        return '趣味小互动';
    }
  }

  Widget _buildSlideFooterNav({
    required AppGameState gameState,
    required LearningMaterial material,
    required List<QuestionItem> quickChecks,
    required bool compact,
  }) {
    final isLastSlide = _slideIndex + 1 >= material.slides.length;
    final nextLabel = !isLastSlide
        ? '下一张导学卡'
        : quickChecks.isNotEmpty
            ? '进入微自测（${quickChecks.length}题）'
            : (_isCompleting ? '正在保存收获…' : '完成预习侦察');

    return Row(
      children: <Widget>[
        if (_slideIndex > 0)
          TactileGameButton(
            key: const ValueKey<String>('preview_prev_slide_btn'),
            onPressed: () =>
                _goToSlide(_slideIndex - 1, material, gameState.pack.packRoot),
            minHeight: StudyBuddyColors.minButtonHeight,
            backgroundColor: StudyBuddyColors.softParchment,
            shadowColor: StudyBuddyColors.warmSand,
            foregroundColor: StudyBuddyColors.inkPrimary,
            debounceDuration: Duration.zero,
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Icon(Icons.chevron_left_rounded, size: 24),
                SizedBox(width: 4),
                Text('上一张'),
              ],
            ),
          )
        else
          const SizedBox(width: 112),
        Expanded(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              for (var i = 0; i < material.slides.length; i++)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  width: i == _slideIndex ? 26 : 12,
                  height: 12,
                  decoration: BoxDecoration(
                    color: i == _slideIndex
                        ? StudyBuddyColors.forestEmerald
                        : StudyBuddyColors.warmSand,
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
            ],
          ),
        ),
        TactileGameButton(
          key: const ValueKey<String>('preview_next_slide_btn'),
          onPressed: _isCompleting
              ? null
              : () => _handleNextFromSlides(
                    gameState: gameState,
                    material: material,
                    quickChecks: quickChecks,
                  ),
          minHeight: StudyBuddyColors.minButtonHeight,
          backgroundColor: isLastSlide
              ? StudyBuddyColors.warmCoral
              : StudyBuddyColors.forestEmerald,
          shadowColor: isLastSlide
              ? StudyBuddyColors.coralDeep
              : StudyBuddyColors.forestDeep,
          debounceDuration: Duration.zero,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(nextLabel),
              const SizedBox(width: 6),
              Icon(
                isLastSlide
                    ? Icons.rocket_launch_rounded
                    : Icons.chevron_right_rounded,
                size: 22,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildQuickCheckCard({
    required AppGameState gameState,
    required LearningMaterial material,
    required List<QuestionItem> quickChecks,
    required QuestionItem question,
    required String companionId,
    required bool showPinyin,
    required bool compact,
  }) {
    final packRoot = gameState.pack.packRoot;
    final location = gameState.pack.locationForQuestion(question.questionId);
    final isLastQc = _quickCheckIndex + 1 >= quickChecks.length;
    final eval = _quickCheckLastEval;
    final isWrong = eval != null && !eval.isCorrect && !_quickCheckLockedCorrect;

    return Container(
      key: const ValueKey<String>('preview_quick_check_card'),
      padding: EdgeInsets.all(compact ? 12 : 16),
      decoration: BoxDecoration(
        color: StudyBuddyColors.warmPaper,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: StudyBuddyColors.starlightGold, width: 2.5),
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: StudyBuddyColors.starlightSoft,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: <Widget>[
                  const Icon(
                    Icons.quiz_rounded,
                    color: StudyBuddyColors.starlightDeep,
                    size: 22,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '侦察微自测 · 第 ${_quickCheckIndex + 1}/${quickChecks.length} 题（试试刚学会的小秘诀！）',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                        color: StudyBuddyColors.inkPrimary,
                      ),
                    ),
                  ),
                  TactileGameButton(
                    key: const ValueKey<String>('preview_qc_back_slides_btn'),
                    onPressed: () =>
                        _goToSlide(0, material, gameState.pack.packRoot),
                    minHeight: 42,
                    minWidth: 96,
                    borderRadius: 14,
                    backgroundColor: StudyBuddyColors.warmPaper,
                    shadowColor: StudyBuddyColors.warmSand,
                    foregroundColor: StudyBuddyColors.inkPrimary,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    debounceDuration: Duration.zero,
                    child: const Text(
                      '回看卡片',
                      style: TextStyle(fontSize: 13.5),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: <Widget>[
                VoiceSpeakerButton(
                  key: const ValueKey<String>('preview_qc_voice_btn'),
                  size: StudyBuddyColors.minButtonHeight,
                  onPressed: () => _speak(
                    question.prompt.voiceScript,
                    packRoot,
                    question: question,
                    manual: true,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: PinyinTextDisplay(
                    text: question.prompt.text,
                    pinyinText: question.prompt.pinyinText,
                    showPinyin: showPinyin,
                    textStyle: TextStyle(
                      fontSize: compact ? 18 : 20,
                      fontWeight: FontWeight.w900,
                      color: StudyBuddyColors.inkPrimary,
                    ),
                  ),
                ),
                if (question.prompt.media != null) ...<Widget>[
                  const SizedBox(width: 12),
                  PackArtworkView(
                    mediaRef: question.prompt.media,
                    fallbackKey: question.prompt.media!.path,
                    packRootPath: packRoot,
                    packLocation: location,
                    width: compact ? 110 : 136,
                    height: compact ? 62 : 76,
                    borderRadius: 14,
                  ),
                ],
              ],
            ),
            if (isWrong) ...<Widget>[
              const SizedBox(height: 10),
              Container(
                key: const ValueKey<String>('preview_qc_retry_banner'),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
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
                      size: 42,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        eval.feedbackText,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: StudyBuddyColors.gentleRetryText,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (_completionErrorMessage != null) ...<Widget>[
              const SizedBox(height: 10),
              _buildErrorBanner(_completionErrorMessage!),
            ],
            if (_quickCheckLockedCorrect && eval != null) ...<Widget>[
              const SizedBox(height: 10),
              Container(
                key: const ValueKey<String>('preview_qc_correct_banner'),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: StudyBuddyColors.forestSoft,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: StudyBuddyColors.forestEmerald,
                    width: 2,
                  ),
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
                        eval.feedbackText,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: StudyBuddyColors.forestDeep,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    TactileGameButton(
                      key: const ValueKey<String>('preview_qc_next_btn'),
                      onPressed: _isCompleting
                          ? null
                          : () => _handleNextFromQuickCheck(
                                gameState: gameState,
                                material: material,
                                quickChecks: quickChecks,
                              ),
                      minHeight: StudyBuddyColors.minButtonHeight,
                      backgroundColor: isLastQc
                          ? StudyBuddyColors.warmCoral
                          : StudyBuddyColors.forestEmerald,
                      shadowColor: isLastQc
                          ? StudyBuddyColors.coralDeep
                          : StudyBuddyColors.forestDeep,
                      debounceDuration: Duration.zero,
                      child: Text(
                        _isCompleting
                            ? '正在保存收获…'
                            : (isLastQc ? '完成侦察领奖励' : '下一道微自测'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            SizedBox(height: compact ? 10 : 14),
            QuestionInteractionPanel(
              question: question,
              packRootPath: packRoot,
              packLocation: location,
              showPinyin: showPinyin,
              isLockedCorrect: _quickCheckLockedCorrect,
              lastSubmittedAnswer: eval?.submittedAnswer,
              lastWasWrong: isWrong,
              retryShakeNonce: _quickCheckRetryShakeNonce,
              fillBlankSubmitLabel: '确认填卡',
              lockedGuidedStepAnswers: _guidedStepAnswers,
              lastGuidedStepEvaluation: _lastGuidedStepEval,
              onSubmitAnswer: (ans) =>
                  _handleQuickCheckSubmit(question, ans, gameState),
              onSubmitGuidedStep: (stepIdx, optId) =>
                  _handleQuickCheckGuidedStep(
                question,
                stepIdx,
                optId,
                gameState,
              ),
              onPlayListenAudio: () {
                final audio =
                    question.prompt.listenAudio ?? question.prompt.voiceScript;
                _speak(audio, packRoot, question: question, manual: true);
              },
              onSpeakScript: (script) =>
                  _speak(script, packRoot, question: question, manual: true),
              onInteractionTap: () => _playSfx(SfxCue.tap, packRoot),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorBanner(String message) {
    return Container(
      key: const ValueKey<String>('preview_complete_error_banner'),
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
            size: 24,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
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

  Widget _buildCompletionCelebrationView({
    required AppGameState gameState,
    required LearningMaterial material,
    required PreviewCompletionPersistenceResult result,
    required String companionId,
    required int evolutionStage,
    required bool showPinyin,
  }) {
    final reviewOnly = gameState.currentIsland == null;
    final matchedDungeon =
        reviewOnly ? null : _resolveMatchingDungeon(gameState, material);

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
                      constraints: const BoxConstraints(maxWidth: 740),
                      child: Container(
                        key: const ValueKey<String>('preview_completion_view'),
                        padding: EdgeInsets.all(compact ? 18 : 26),
                        decoration: BoxDecoration(
                          color: StudyBuddyColors.warmPaper,
                          borderRadius: BorderRadius.circular(30),
                          border: Border.all(
                            color: StudyBuddyColors.starlightGold,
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
                                  size: compact ? 94 : 116,
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      PinyinTextDisplay(
                                        text: '预习侦察大成功！',
                                        pinyinText:
                                            'yù xí zhēn chá dà chéng gōng',
                                        showPinyin: showPinyin,
                                        textStyle: TextStyle(
                                          fontSize: compact ? 24 : 28,
                                          fontWeight: FontWeight.w900,
                                          color: StudyBuddyColors.forestDeep,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        '你已经掌握了「${material.title}」的小秘诀！',
                                        style: const TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w800,
                                          color: StudyBuddyColors.inkPrimary,
                                        ),
                                      ),
                                      if (result.quickCheckTotalCount >
                                          0) ...<Widget>[
                                        const SizedBox(height: 4),
                                        Text(
                                          '微自测一次答对：${result.quickCheckCorrectCount}/${result.quickCheckTotalCount} 题',
                                          style: const TextStyle(
                                            fontSize: 14.5,
                                            fontWeight: FontWeight.w800,
                                            color:
                                                StudyBuddyColors.inkSecondary,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            SizedBox(height: compact ? 14 : 20),
                            Wrap(
                              spacing: 12,
                              runSpacing: 10,
                              children: <Widget>[
                                _buildRewardBadge(
                                  key: const ValueKey<String>(
                                    'preview_reward_xp',
                                  ),
                                  icon: Icons.bolt_rounded,
                                  label: '+${result.xpUpdate.appliedXp} XP',
                                  bg: StudyBuddyColors.forestSoft,
                                  fg: StudyBuddyColors.forestDeep,
                                ),
                                _buildRewardBadge(
                                  key: const ValueKey<String>(
                                    'preview_reward_stardust',
                                  ),
                                  icon: Icons.auto_awesome_rounded,
                                  label: '+${result.stardustEarned} 星尘',
                                  bg: StudyBuddyColors.starlightSoft,
                                  fg: StudyBuddyColors.starlightDeep,
                                ),
                                if (result.bondUpdate != null)
                                  _buildRewardBadge(
                                    icon: Icons.favorite_rounded,
                                    label:
                                        '+${result.bondUpdate!.appliedBondDelta} 伙伴亲密度',
                                    bg: StudyBuddyColors.coralSoft,
                                    fg: StudyBuddyColors.coralDeep,
                                  ),
                              ],
                            ),
                            SizedBox(height: compact ? 18 : 24),
                            Wrap(
                              spacing: 12,
                              runSpacing: 12,
                              alignment: WrapAlignment.end,
                              children: <Widget>[
                                TactileGameButton(
                                  key: const ValueKey<String>(
                                    'preview_done_hub_btn',
                                  ),
                                  onPressed: reviewOnly
                                      ? _navigateBackOrHub
                                      : () => _navigateToRoute('/preview'),
                                  minHeight: StudyBuddyColors.minButtonHeight,
                                  backgroundColor:
                                      StudyBuddyColors.softParchment,
                                  shadowColor: StudyBuddyColors.warmSand,
                                  foregroundColor: StudyBuddyColors.inkPrimary,
                                  child: Text(reviewOnly ? '返回复习' : '返回导学列表'),
                                ),
                                TactileGameButton(
                                  key: const ValueKey<String>(
                                    'preview_done_map_btn',
                                  ),
                                  onPressed: () => _navigateToRoute('/island'),
                                  minHeight: StudyBuddyColors.minButtonHeight,
                                  backgroundColor: StudyBuddyColors.skySoft,
                                  shadowColor: StudyBuddyColors.skyDeep,
                                  foregroundColor: StudyBuddyColors.inkPrimary,
                                  child: const Text('返回地图'),
                                ),
                                if (matchedDungeon != null)
                                  TactileGameButton(
                                    key: const ValueKey<String>(
                                      'preview_go_dungeon_btn',
                                    ),
                                    onPressed: () => _enterMatchedDungeon(
                                      gameState,
                                      matchedDungeon,
                                    ),
                                    minHeight: StudyBuddyColors.minButtonHeight,
                                    backgroundColor:
                                        StudyBuddyColors.forestEmerald,
                                    shadowColor: StudyBuddyColors.forestDeep,
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: <Widget>[
                                        const Icon(
                                          Icons.play_arrow_rounded,
                                          size: 24,
                                        ),
                                        const SizedBox(width: 6),
                                        Text('去挑战${matchedDungeon.title}'),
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

  Widget _buildRewardBadge({
    Key? key,
    required IconData icon,
    required String label,
    required Color bg,
    required Color fg,
  }) {
    return Container(
      key: key,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: fg.withAlpha(110), width: 2),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, color: fg, size: 22),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w900,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}
