import 'dart:async';

import 'package:collection/collection.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../content_engine/content_engine.dart';
import '../../data/audio/audio_voice_service.dart';
import '../../domain/dungeon/dungeon.dart';
import '../../domain/pack_models/pack_models.dart';
import '../island_map/course_picker.dart';
import '../island_map/course_unavailable.dart';
import '../play_session/hint_ladder_panel.dart';
import '../play_session/question_renderers/question_renderers.dart';
import '../providers/providers.dart';
import '../shared/art/art.dart';
import '../shared/theme/theme.dart';

typedef _FailedAttempt = ({AnswerEvaluation evaluation, int hintLevel});

/// Independent Homework Lab ("学伴实验室" — `/homework`) supporting subject &
/// knowledge-point filtering across every question in the loaded content pack,
/// reusing [QuestionInteractionPanel] and progressive 3-level [HintLadderPanel],
/// showing full `error_diagnosis` (`kid_feedback` + `remediation_tip` +
/// recommended guide card jump), and persisting attempts & mistakes immediately
/// via `recordPracticeAttempt`.
class HomeworkLabScreen extends ConsumerStatefulWidget {
  const HomeworkLabScreen({
    super.key,
    this.initialSubject,
    this.initialKpId,
  });

  final String? initialSubject;
  final String? initialKpId;

  @override
  ConsumerState<HomeworkLabScreen> createState() => _HomeworkLabScreenState();
}

class _HomeworkLabScreenState extends ConsumerState<HomeworkLabScreen> {
  final ScrollController _workbenchScrollController = ScrollController();

  bool _filtersInitialized = false;
  CourseBook? _linkedBook;
  String _selectedSubject = 'all';
  String? _selectedKpId;
  String? _activeQuestionId;
  bool? _showPinyinOverride;

  // Active question practice state
  int _revealedHintLevel = 0;
  bool _isHintPanelExpanded = true;
  AnswerEvaluation? _lastEvaluation;
  bool _isLockedCorrect = false;
  int _retryShakeNonce = 0;
  int _sparkleNonce = 0;
  List<String> _guidedStepAnswers = <String>[];
  GuidedStepEvaluation? _lastGuidedStepEval;

  // Attempt persistence state
  Object? _savingAttempt;
  _FailedAttempt? _failedAttempt;
  bool _mistakeSavedForCurrentQuestion = false;
  final Set<String> _sessionSolvedIds = <String>{};

  @override
  void dispose() {
    _workbenchScrollController.dispose();
    super.dispose();
  }

  void _ensureFiltersInitialized(List<QuestionItem> questions) {
    if (_filtersInitialized) {
      return;
    }
    _filtersInitialized = true;
    if (widget.initialSubject != null &&
        widget.initialSubject!.isNotEmpty &&
        questions.any((q) => q.subject == widget.initialSubject)) {
      _selectedSubject = widget.initialSubject!;
    }
    // A review link can point to a skill in another semester.
    if (widget.initialKpId != null) {
      final linked = questions.firstWhereOrNull(
        (q) => q.kpIds.contains(widget.initialKpId) &&
            (_selectedSubject == 'all' || q.subject == _selectedSubject),
      );
      if (linked != null) {
        _selectedKpId = widget.initialKpId;
        _linkedBook = (grade: linked.grade, semester: linked.semester);
      }
    }
  }

  List<QuestionItem> _filteredQuestions(List<QuestionItem> questions) {
    return questions.where((q) {
      if (_selectedSubject != 'all' && q.subject != _selectedSubject) {
        return false;
      }
      if (_selectedKpId != null && !q.kpIds.contains(_selectedKpId)) {
        return false;
      }
      return true;
    }).toList(growable: false);
  }

  void _resetWorkbench(String? questionId) {
    _activeQuestionId = questionId;
    _revealedHintLevel = 0;
    _isHintPanelExpanded = true;
    _lastEvaluation = null;
    _isLockedCorrect = false;
    _guidedStepAnswers = <String>[];
    _lastGuidedStepEval = null;
    _savingAttempt = null;
    _failedAttempt = null;
    _mistakeSavedForCurrentQuestion = false;
  }

  void _selectQuestion(QuestionItem question, String packRoot, {bool speak = true}) {
    setState(() => _resetWorkbench(question.questionId));
    _scrollWorkbenchToTop();
    if (speak) {
      _speak(question.prompt.voiceScript, packRoot);
    }
  }

  void _resetCurrentQuestion(QuestionItem question, String packRoot) {
    _playSfx(SfxCue.tap, packRoot);
    _selectQuestion(question, packRoot, speak: false);
  }

  void _scrollWorkbenchToTop() {
    if (_workbenchScrollController.hasClients &&
        _workbenchScrollController.offset > 0) {
      unawaited(
        _workbenchScrollController.animateTo(
          0,
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
        ),
      );
    }
  }

  PackLocation? get _activeQuestionLocation {
    final id = _activeQuestionId;
    final pack = ref.read(gameSessionControllerProvider).valueOrNull?.pack;
    return id == null ? null : pack?.locationForQuestion(id);
  }

  void _speak(VoiceScript script, String packRoot, {bool manual = false}) {
    ref.readAloud(
      script,
      manual: manual,
      packRoot: packRoot,
      location: _activeQuestionLocation,
    );
  }

  void _playSfx(SfxCue cue, String packRoot) {
    unawaited(
      ref.read(audioVoiceServiceProvider).playSfx(
            cue,
            packRootPath: packRoot,
            packLocation: _activeQuestionLocation,
          ),
    );
  }

  void _navigateToRoute(String route, {bool push = false}) {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      if (push) {
        unawaited(router.push(route));
      } else {
        router.go(route);
      }
    } else if (!push && Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  Future<void> _persistAttempt({
    required QuestionItem question,
    required AnswerEvaluation evaluation,
    required String packRoot,
    int? hintLevel,
  }) async {
    // Switching questions, starting over or submitting again replaces the
    // feedback target. The older attempt can still finish in storage.
    final token = Object();
    final usedHints = hintLevel ?? _revealedHintLevel;
    bool current() => mounted && identical(_savingAttempt, token);
    setState(() {
      _savingAttempt = token;
      _failedAttempt = null;
      _mistakeSavedForCurrentQuestion = false;
    });
    try {
      final savedMistake = await ref
          .read(gameSessionControllerProvider.notifier)
          .recordPracticeAttempt(
            question: question,
            evaluation: evaluation,
            maxHintLevelUsed: usedHints,
          );
      if (!current()) return;
      setState(() {
        _mistakeSavedForCurrentQuestion = savedMistake != null;
        _savingAttempt = null;
      });
    } catch (_) {
      if (!current()) return;
      setState(() {
        _failedAttempt = (evaluation: evaluation, hintLevel: usedHints);
        _savingAttempt = null;
      });
      _playSfx(SfxCue.gentleRetry, packRoot);
    }
  }

  void _handleSubmitAnswer(
    QuestionItem question,
    Object? answer,
    AppGameState gameState,
  ) {
    if (_isLockedCorrect) {
      return;
    }
    final eval = ref.read(questionEvaluatorProvider).evaluate(question, answer);
    setState(() {
      _lastEvaluation = eval;
      if (eval.isCorrect) {
        _isLockedCorrect = true;
        _sparkleNonce += 1;
        _sessionSolvedIds.add(question.questionId);
      } else {
        _retryShakeNonce += 1;
      }
    });

    _playSfx(
      eval.isCorrect ? SfxCue.correct : SfxCue.gentleRetry,
      gameState.pack.packRoot,
    );
    _speak(eval.feedbackVoice, gameState.pack.packRoot);

    unawaited(
      _persistAttempt(
        question: question,
        evaluation: eval,
        packRoot: gameState.pack.packRoot,
      ),
    );
  }

  void _handleSubmitGuidedStep(
    QuestionItem question,
    int stepIndex,
    String optionId,
    AppGameState gameState,
  ) {
    if (_isLockedCorrect) {
      return;
    }
    final stepEval = ref.read(questionEvaluatorProvider).evaluateGuidedStep(
          question,
          stepIndex: stepIndex,
          selectedOptionId: optionId,
        );

    if (!stepEval.isCorrect) {
      final wrongEval = AnswerEvaluation(
        questionId: question.questionId,
        isCorrect: false,
        submittedAnswer: optionId,
        feedbackText: stepEval.feedbackText,
        feedbackVoice: stepEval.feedbackVoice,
        matchedDiagnosis: stepEval.matchedDiagnosis,
      );
      setState(() {
        _lastGuidedStepEval = stepEval;
        _lastEvaluation = wrongEval;
        _retryShakeNonce += 1;
      });
      _playSfx(SfxCue.gentleRetry, gameState.pack.packRoot);
      _speak(stepEval.feedbackVoice, gameState.pack.packRoot);
      unawaited(
        _persistAttempt(
          question: question,
          evaluation: wrongEval,
          packRoot: gameState.pack.packRoot,
        ),
      );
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
        _lastEvaluation = fullEval;
        _isLockedCorrect = fullEval.isCorrect;
        if (fullEval.isCorrect) {
          _sparkleNonce += 1;
          _sessionSolvedIds.add(question.questionId);
        }
      });
      _playSfx(SfxCue.correct, gameState.pack.packRoot);
      _speak(fullEval.feedbackVoice, gameState.pack.packRoot);
      unawaited(
        _persistAttempt(
          question: question,
          evaluation: fullEval,
          packRoot: gameState.pack.packRoot,
        ),
      );
    } else {
      setState(() {
        _guidedStepAnswers = List<String>.unmodifiable(updated);
        _lastGuidedStepEval = stepEval;
        _lastEvaluation = null;
      });
      _playSfx(SfxCue.correct, gameState.pack.packRoot);
      final nextStep = question.interaction.steps[stepIndex + 1];
      if (nextStep.voiceScript != null) {
        _speak(nextStep.voiceScript!, gameState.pack.packRoot);
      }
    }
  }

  void _handleRequestHint(QuestionItem question, String packRoot) {
    if (_isLockedCorrect) {
      return;
    }
    final nextHint = HintLadderUtils.nextLockedHint(
      question.hintLadder,
      _revealedHintLevel,
    );
    if (nextHint != null) {
      setState(() {
        _revealedHintLevel = nextHint.level;
        _isHintPanelExpanded = true;
      });
      _playSfx(SfxCue.hint, packRoot);
      _speak(nextHint.voiceScript, packRoot);
      _scrollWorkbenchToTop();
      return;
    }

    if (_revealedHintLevel > 0) {
      setState(() {
        _isHintPanelExpanded = !_isHintPanelExpanded;
      });
      _playSfx(SfxCue.tap, packRoot);
    }
  }

  LearningMaterial? _recommendedMaterialFor(
    LoadedContentPack pack,
    QuestionItem question,
    ErrorDiagnosis? diagnosis,
  ) {
    final directId = diagnosis?.recommendedMaterialId;
    if (directId != null && pack.materialsById.containsKey(directId)) {
      return pack.materialsById[directId];
    }
    for (final diag in question.errorDiagnosis) {
      final id = diag.recommendedMaterialId;
      if (id != null && pack.materialsById.containsKey(id)) {
        return pack.materialsById[id];
      }
    }
    for (final kpId in question.kpIds) {
      final matched = pack.materialsForKp(kpId).firstOrNull;
      if (matched != null) {
        return matched;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final asyncState = ref.watch(gameSessionControllerProvider);
    final gameState = asyncState.valueOrNull;
    final profile = gameState?.profile;

    if (gameState == null || profile == null) {
      return const Scaffold(
        backgroundColor: StudyBuddyColors.creamCanvas,
        body: Center(child: Text('正在开启学伴实验室……')),
      );
    }

    final pack = gameState.pack;
    if (widget.initialSubject != null &&
        widget.initialSubject != 'all' &&
        !gameState.courseScope.allowsSubject(widget.initialSubject!)) {
      return const CourseUnavailable();
    }
    final available = gameState.practiceQuestions;
    _ensureFiltersInitialized(available);
    final selection = ref.watch(selectedCourseBookProvider);
    final shelf = CourseShelf.of(
      available,
      (q) => (grade: q.grade, semester: q.semester),
      preferred: gameState.preferredBook,
      selection: _linkedBook ?? selection,
    );
    final questions = shelf.items;

    final companionId = profile.activeCompanionId;
    final evoStage = gameState.activeCompanionState?.evolutionStage ?? 1;

    final availableSubjects = <String>{
      for (final s in CurriculumMetadataStyle.kPreferredSubjectOrder)
        if (questions.any((q) => q.subject == s)) s,
      for (final q in questions)
        if (!CurriculumMetadataStyle.kPreferredSubjectOrder.contains(q.subject))
          q.subject,
    }.toList();

    if (!availableSubjects.contains(_selectedSubject)) _selectedSubject = 'all';
    final subjectQuestions = _selectedSubject == 'all'
        ? questions
        : questions.where((q) => q.subject == _selectedSubject).toList();
    final availableKpIds = <String>{
      for (final q in subjectQuestions) ...q.kpIds,
    }.toList();
    if (_selectedKpId != null && !availableKpIds.contains(_selectedKpId)) {
      _selectedKpId = null;
    }

    final filtered = _filteredQuestions(questions);
    final activeQuestion = filtered.firstWhereOrNull(
          (q) => q.questionId == _activeQuestionId,
        ) ??
        filtered.firstOrNull;
    if (_activeQuestionId != activeQuestion?.questionId) {
      _resetWorkbench(activeQuestion?.questionId);
    }

    final hasPinyin = activeQuestion?.hasDisplayPinyin(
          guidedStep: _guidedStepAnswers.length,
        ) ??
        false;
    final showPinyin = hasPinyin &&
        (_showPinyinOverride ?? gameState.showPinyinByDefault);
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
                  padding: EdgeInsets.all(compact ? 8 : 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      _buildTopBar(
                        pack: pack,
                        questionCount: questions.length,
                        gameState: gameState,
                        hasPinyin: hasPinyin,
                        showPinyin: showPinyin,
                        compact: compact,
                      ),
                      SizedBox(height: compact ? 6 : 10),
                      _buildFilterRow(
                        pack: pack,
                        shelf: shelf,
                        availableSubjects: availableSubjects,
                        availableKpIds: availableKpIds,
                        compact: compact,
                      ),
                      SizedBox(height: compact ? 6 : 10),
                      Expanded(
                        key: ValueKey((shelf.book, _selectedSubject, _selectedKpId)),
                        child: activeQuestion == null
                            ? _buildEmptyFilterState()
                            : Row(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: <Widget>[
                                  SizedBox(
                                    width: compact ? 276 : 316,
                                    child: _buildQuestionListPane(
                                      pack: pack,
                                      gameState: gameState,
                                      questions: filtered,
                                      activeQuestion: activeQuestion,
                                      compact: compact,
                                    ),
                                  ),
                                  SizedBox(width: compact ? 8 : 12),
                                  Expanded(
                                    child: _buildPracticeWorkbench(
                                      pack: pack,
                                      gameState: gameState,
                                      questions: filtered,
                                      question: activeQuestion,
                                      companionId: companionId,
                                      evolutionStage: evoStage,
                                      showPinyin: showPinyin,
                                      compact: compact,
                                    ),
                                  ),
                                ],
                              ),
                      ),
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
    required LoadedContentPack pack,
    required int questionCount,
    required AppGameState gameState,
    required bool hasPinyin,
    required bool showPinyin,
    required bool compact,
  }) {
    return Row(
      children: <Widget>[
        TactileGameButton(
          key: const ValueKey<String>('homework_back_map_btn'),
          onPressed: () {
            _playSfx(SfxCue.tap, pack.packRoot);
            _navigateToRoute('/island');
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
              Text('地图'),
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
                const Icon(
                  Icons.science_rounded,
                  color: StudyBuddyColors.starlightDeep,
                  size: 26,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: PinyinTextDisplay(
                    text: '学伴实验室 · 作业辅导',
                    pinyinText: 'xué bàn shí yàn shì · zuò yè fǔ dǎo',
                    showPinyin: showPinyin,
                    textStyle: TextStyle(
                      fontSize: compact ? 17 : 19,
                      fontWeight: FontWeight.w900,
                      color: StudyBuddyColors.inkPrimary,
                    ),
                    pinyinStyle: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: StudyBuddyColors.forestEmerald,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: StudyBuddyColors.starlightSoft,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    '题库 $questionCount 题',
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w900,
                      color: StudyBuddyColors.inkPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 8),
        if (gameState.activeMistakeCount > 0) ...<Widget>[
          TactileGameButton(
            key: const ValueKey<String>('homework_go_mistakes_btn'),
            onPressed: () {
              _playSfx(SfxCue.tap, pack.packRoot);
              _navigateToRoute('/mistakes');
            },
            minHeight: StudyBuddyColors.minButtonHeight,
            backgroundColor: StudyBuddyColors.coralSoft,
            shadowColor: StudyBuddyColors.warmCoral,
            foregroundColor: StudyBuddyColors.coralDeep,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const Icon(Icons.auto_fix_high_rounded, size: 20),
                const SizedBox(width: 4),
                Text('错题站 (${gameState.activeMistakeCount})'),
              ],
            ),
          ),
          const SizedBox(width: 8),
        ],
        if (hasPinyin) ...<Widget>[
          TactileGameButton(
            key: const ValueKey<String>('homework_pinyin_btn'),
            onPressed: () {
              _playSfx(SfxCue.tap, pack.packRoot);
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
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            debounceDuration: Duration.zero,
            child: Text(showPinyin ? '拼音开' : '拼音关'),
          ),
        ],
      ],
    );
  }

  Widget _buildFilterRow({
    required LoadedContentPack pack,
    required CourseShelf<QuestionItem> shelf,
    required List<String> availableSubjects,
    required List<String> availableKpIds,
    required bool compact,
  }) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: <Widget>[
          if (shelf.books.length > 1) ...[
            CourseBookButton(
              shelf: shelf,
              onChange: () => setState(() {
                _linkedBook = null;
                _selectedKpId = null;
              }),
            ),
            const SizedBox(width: 12),
          ],
          TactileGameButton(
            key: const ValueKey<String>('homework_subject_all'),
            onPressed: () {
              _playSfx(SfxCue.tap, pack.packRoot);
              setState(() {
                _selectedSubject = 'all';
                _selectedKpId = null;
              });
            },
            minHeight: StudyBuddyColors.minButtonHeight,
            backgroundColor: _selectedSubject == 'all'
                ? StudyBuddyColors.forestEmerald
                : StudyBuddyColors.warmPaper,
            shadowColor: _selectedSubject == 'all'
                ? StudyBuddyColors.forestDeep
                : StudyBuddyColors.warmSand,
            foregroundColor: _selectedSubject == 'all'
                ? Colors.white
                : StudyBuddyColors.inkPrimary,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            debounceDuration: Duration.zero,
            child: Text('全部 (${shelf.items.length})'),
          ),
          const SizedBox(width: 8),
          for (final subject in availableSubjects) ...<Widget>[
            Builder(
              builder: (context) {
                final meta = CurriculumMetadataStyle.subjectMeta(subject);
                final count =
                    shelf.items.where((q) => q.subject == subject).length;
                final selected = _selectedSubject == subject;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: TactileGameButton(
                    key: ValueKey<String>('homework_subject_$subject'),
                    onPressed: () {
                      _playSfx(SfxCue.tap, pack.packRoot);
                      setState(() {
                        _selectedSubject = subject;
                        _selectedKpId = null;
                      });
                    },
                    minHeight: StudyBuddyColors.minButtonHeight,
                    backgroundColor:
                        selected ? meta.accentColor : meta.softBgColor,
                    shadowColor: selected ? meta.shadowColor : meta.accentColor,
                    foregroundColor:
                        selected ? Colors.white : StudyBuddyColors.inkPrimary,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    debounceDuration: Duration.zero,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Icon(meta.icon, size: 19),
                        const SizedBox(width: 6),
                        Text('${meta.label} ($count)'),
                      ],
                    ),
                  ),
                );
              },
            ),
          ],
          if (_selectedSubject != 'all' && availableKpIds.length > 1) ...<Widget>[
            Container(
              height: 30,
              width: 2,
              margin: const EdgeInsets.symmetric(horizontal: 4),
              color: StudyBuddyColors.outlineWarm,
            ),
            const SizedBox(width: 4),
            for (final kpId in availableKpIds) ...<Widget>[
              Builder(
                builder: (context) {
                  final kp = pack.knowledgePointsById[kpId];
                  final selected = _selectedKpId == kpId;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: TactileGameButton(
                      key: ValueKey<String>('homework_kp_$kpId'),
                      onPressed: () {
                        _playSfx(SfxCue.tap, pack.packRoot);
                        setState(() {
                          _selectedKpId = selected ? null : kpId;
                        });
                      },
                      minHeight: StudyBuddyColors.minButtonHeight,
                      backgroundColor: selected
                          ? StudyBuddyColors.starlightGold
                          : StudyBuddyColors.warmPaper,
                      shadowColor: selected
                          ? StudyBuddyColors.starlightDeep
                          : StudyBuddyColors.warmSand,
                      foregroundColor: StudyBuddyColors.inkPrimary,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      debounceDuration: Duration.zero,
                      child: Text(
                        kp?.kidFriendlyTitle ?? kpId,
                        style: const TextStyle(fontSize: 14),
                      ),
                    ),
                  );
                },
              ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildQuestionListPane({
    required LoadedContentPack pack,
    required AppGameState gameState,
    required List<QuestionItem> questions,
    required QuestionItem activeQuestion,
    required bool compact,
  }) {
    final activeMistakesMap = gameState.activeMistakesByQuestionId;
    return Container(
      padding: EdgeInsets.all(compact ? 8 : 10),
      decoration: BoxDecoration(
        color: StudyBuddyColors.warmPaper,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: StudyBuddyColors.outlineWarm, width: 2.2),
      ),
      child: ListView.separated(
        key: const ValueKey<String>('homework_question_list'),
        itemCount: questions.length,
        separatorBuilder: (_, _) => const SizedBox(height: 8),
        itemBuilder: (context, index) {
          final q = questions[index];
          final isSelected = q.questionId == activeQuestion.questionId;
          final subjectMeta = CurriculumMetadataStyle.subjectMeta(q.subject);
          final hasMistake = activeMistakesMap.containsKey(q.questionId);
          final isSolvedNow = _sessionSolvedIds.contains(q.questionId);

          return GestureDetector(
            key: ValueKey<String>('homework_q_item_${q.questionId}'),
            onTap: () {
              _playSfx(SfxCue.tap, pack.packRoot);
              _selectQuestion(q, pack.packRoot);
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 140),
              constraints: const BoxConstraints(
                minHeight: StudyBuddyColors.minButtonHeight,
              ),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: isSelected
                    ? subjectMeta.softBgColor
                    : StudyBuddyColors.creamCanvas,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: isSelected
                      ? subjectMeta.accentColor
                      : StudyBuddyColors.outlineWarm,
                  width: isSelected ? 2.5 : 1.8,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: subjectMeta.accentColor,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '${subjectMeta.label} · ${bookLabel(q.grade, q.semester)}',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      const Spacer(),
                      if (isSolvedNow)
                        const Icon(
                          Icons.check_circle_rounded,
                          size: 18,
                          color: StudyBuddyColors.forestEmerald,
                        )
                      else if (hasMistake)
                        const Icon(
                          Icons.cloud_rounded,
                          size: 18,
                          color: StudyBuddyColors.warmCoral,
                        ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Text(
                    q.prompt.text,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: StudyBuddyColors.inkPrimary,
                      height: 1.28,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _saveError(
    _FailedAttempt failed,
    QuestionItem question,
    String packRoot,
  ) {
    return Container(
      key: const ValueKey('homework_save_error_banner'),
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: StudyBuddyColors.coralSoft,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          const Expanded(
            child: Text(
              '这次练习没存好，点一下就能再试，不用重新答题。',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: StudyBuddyColors.coralDeep,
              ),
            ),
          ),
          const SizedBox(width: 10),
          TactileGameButton(
            key: const ValueKey('homework_retry_save_btn'),
            onPressed: () {
              if (!mounted || _failedAttempt != failed) return;
              unawaited(_persistAttempt(
                question: question,
                evaluation: failed.evaluation,
                hintLevel: failed.hintLevel,
                packRoot: packRoot,
              ));
            },
            child: const Text('重试保存'),
          ),
        ],
      ),
    );
  }

  Widget _buildPracticeWorkbench({
    required LoadedContentPack pack,
    required AppGameState gameState,
    required List<QuestionItem> questions,
    required QuestionItem question,
    required String companionId,
    required int evolutionStage,
    required bool showPinyin,
    required bool compact,
  }) {
    final eval = _lastEvaluation;
    final isWrong = eval != null && !eval.isCorrect && !_isLockedCorrect;
    final matchedDiag = eval?.matchedDiagnosis ??
        (isWrong ? question.errorDiagnosis.firstOrNull : null);
    final recommendation = isWrong
        ? _recommendedMaterialFor(pack, question, matchedDiag)
        : null;
    final recommendedMat = recommendation != null &&
            gameState.canOpenGuide(recommendation)
        ? recommendation
        : null;
    final currentIdx =
        questions.indexWhere((q) => q.questionId == question.questionId);
    final nextQuestion = (currentIdx >= 0 && currentIdx + 1 < questions.length)
        ? questions[currentIdx + 1]
        : null;
    final kpTitle = question.kpIds.isNotEmpty
        ? (pack.knowledgePointsById[question.kpIds.first]?.kidFriendlyTitle ??
            '')
        : '';
    final showHintFooter =
        question.hintLadder.isNotEmpty && !_isLockedCorrect;

    return Container(
      padding: EdgeInsets.fromLTRB(
        compact ? 12 : 16,
        compact ? 10 : 14,
        compact ? 12 : 16,
        compact ? 8 : 12,
      ),
      decoration: BoxDecoration(
        color: StudyBuddyColors.warmPaper,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: StudyBuddyColors.outlineWarm, width: 2.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (_failedAttempt case final failed?)
            _saveError(failed, question, pack.packRoot),
          Expanded(
            child: SingleChildScrollView(
              controller: _workbenchScrollController,
              key: const ValueKey<String>('homework_workbench_scroll'),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  if (kpTitle.isNotEmpty) ...<Widget>[
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: <Widget>[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: StudyBuddyColors.forestSoft,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            '知识点：$kpTitle',
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w900,
                              color: StudyBuddyColors.forestDeep,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: StudyBuddyColors.softParchment,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            CurriculumMetadataStyle.gameplayTypeLabel(
                              question.gameplayType,
                            ),
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: StudyBuddyColors.inkSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                  ],
                  // Prompt Row
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: <Widget>[
                      VoiceSpeakerButton(
                        key: const ValueKey<String>('homework_prompt_voice_btn'),
                        size: StudyBuddyColors.minButtonHeight,
                        onPressed: () =>
                            _speak(question.prompt.voiceScript, pack.packRoot, manual: true),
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
                            height: 1.32,
                          ),
                        ),
                      ),
                      if (question.prompt.media != null) ...<Widget>[
                        const SizedBox(width: 10),
                        PackArtworkView(
                          mediaRef: question.prompt.media,
                          fallbackKey: question.prompt.media!.path,
                          packRootPath: pack.packRoot,
                          packLocation:
                              pack.locationForQuestion(question.questionId),
                          width: compact ? 104 : 132,
                          height: compact ? 60 : 74,
                          borderRadius: 14,
                        ),
                      ],
                    ],
                  ),
                  // Progressive 3-level Hint Ladder Panel (reused!)
                  if (_revealedHintLevel > 0 &&
                      _isHintPanelExpanded &&
                      !_isLockedCorrect) ...<Widget>[
                    const SizedBox(height: 10),
                    HintLadderPanel(
                      hintLadder: question.hintLadder,
                      revealedHintLevel: _revealedHintLevel,
                      showPinyin: showPinyin,
                      hintL1Penalty: false,
                      companionId: companionId,
                      compact: compact,
                      onSpeakHint: (script) => _speak(script, pack.packRoot, manual: true),
                      onRequestNextHint: HintLadderUtils.nextLockedHint(
                                question.hintLadder,
                                _revealedHintLevel,
                              ) !=
                              null
                          ? () => _handleRequestHint(question, pack.packRoot)
                          : null,
                      onCollapse: () {
                        _playSfx(SfxCue.tap, pack.packRoot);
                        setState(() => _isHintPanelExpanded = false);
                      },
                    ),
                  ],
                  // Full Error Diagnosis + Remediation Tip + Guide Card Jump!
                  if (isWrong) ...<Widget>[
                    const SizedBox(height: 10),
                    _buildDiagnosisAndRemediationCard(
                      companionId: companionId,
                      evolutionStage: evolutionStage,
                      feedbackText: eval.feedbackText,
                      diagnosis: matchedDiag,
                      recommendedMaterial: recommendedMat,
                      packRoot: pack.packRoot,
                    ),
                  ],
                  if (_isLockedCorrect && eval != null) ...<Widget>[
                    const SizedBox(height: 10),
                    _buildCorrectBanner(
                      question: question,
                      nextQuestion: nextQuestion,
                      feedbackText: eval.feedbackText,
                      packRoot: pack.packRoot,
                    ),
                  ],
                  SizedBox(height: compact ? 10 : 14),
                  QuestionInteractionPanel(
                    question: question,
                    packRootPath: pack.packRoot,
                    packLocation: pack.locationForQuestion(question.questionId),
                    showPinyin: showPinyin,
                    isLockedCorrect: _isLockedCorrect,
                    lastSubmittedAnswer: eval?.submittedAnswer,
                    lastWasWrong: isWrong,
                    retryShakeNonce: _retryShakeNonce,
                    fillBlankSubmitLabel: '检验答案',
                    lockedGuidedStepAnswers: _guidedStepAnswers,
                    lastGuidedStepEvaluation: _lastGuidedStepEval,
                    onSubmitAnswer: (ans) =>
                        _handleSubmitAnswer(question, ans, gameState),
                    onSubmitGuidedStep: (stepIdx, optId) =>
                        _handleSubmitGuidedStep(
                      question,
                      stepIdx,
                      optId,
                      gameState,
                    ),
                    onPlayListenAudio: () {
                      final audio = question.prompt.listenAudio ??
                          question.prompt.voiceScript;
                      _speak(audio, pack.packRoot, manual: true);
                    },
                    onSpeakScript: (script) => _speak(script, pack.packRoot, manual: true),
                    onInteractionTap: () => _playSfx(SfxCue.tap, pack.packRoot),
                  ),
                ],
              ),
            ),
          ),
          if (showHintFooter) ...<Widget>[
            SizedBox(height: compact ? 6 : 8),
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    _savingAttempt != null
                        ? '正在记录本次练习……'
                        : (_revealedHintLevel == 0
                            ? '遇到卡壳？点右边「伙伴提示」逐级启发，不直接剧透答案！'
                            : '已展开至第 $_revealedHintLevel 级提示，跟着方法再试试看！'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: compact ? 13 : 14,
                      fontWeight: FontWeight.w800,
                      color: StudyBuddyColors.inkSecondary,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                HintLadderTriggerButton(
                  key: const ValueKey<String>('homework_hint_trigger_btn'),
                  hintLadder: question.hintLadder,
                  revealedHintLevel: _revealedHintLevel,
                  showPinyin: showPinyin,
                  isPanelExpanded: _isHintPanelExpanded,
                  hintL1Penalty: false,
                  onPressed: () => _handleRequestHint(question, pack.packRoot),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildDiagnosisAndRemediationCard({
    required String companionId,
    required int evolutionStage,
    required String feedbackText,
    required ErrorDiagnosis? diagnosis,
    required LearningMaterial? recommendedMaterial,
    required String packRoot,
  }) {
    return Container(
      key: const ValueKey<String>('homework_diagnosis_card'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: StudyBuddyColors.gentleRetryBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: StudyBuddyColors.gentleRetryBorder,
          width: 2.2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              CompanionIllustration(
                companionId: companionId,
                expression: CompanionExpression.encourage,
                evolutionStage: evolutionStage,
                size: 46,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  feedbackText,
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w900,
                    color: StudyBuddyColors.gentleRetryText,
                  ),
                ),
              ),
            ],
          ),
          if (diagnosis != null &&
              diagnosis.remediationTip.trim().isNotEmpty) ...<Widget>[
            const SizedBox(height: 8),
            Container(
              key: const ValueKey<String>('homework_remediation_tip'),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: StudyBuddyColors.warmPaper,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: StudyBuddyColors.skyBlue,
                  width: 2,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      const Icon(
                        Icons.auto_stories_rounded,
                        size: 19,
                        color: StudyBuddyColors.skyDeep,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '补救小方法（${CurriculumMetadataStyle.errorTagLabel(diagnosis.errorTag)}）',
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w900,
                          color: StudyBuddyColors.skyDeep,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    diagnosis.remediationTip,
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                      color: StudyBuddyColors.inkPrimary,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 8),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: WrapAlignment.spaceBetween,
            children: <Widget>[
              if (_mistakeSavedForCurrentQuestion)
                Container(
                  key: const ValueKey<String>('homework_mistake_saved_badge'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: StudyBuddyColors.coralSoft,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(
                        Icons.cloud_done_rounded,
                        size: 16,
                        color: StudyBuddyColors.coralDeep,
                      ),
                      SizedBox(width: 5),
                      Text(
                        '已收入错题清雾站，稍后帮你巩固！',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w900,
                          color: StudyBuddyColors.coralDeep,
                        ),
                      ),
                    ],
                  ),
                ),
              if (recommendedMaterial != null)
                TactileGameButton(
                  key: const ValueKey<String>('homework_open_material_btn'),
                  onPressed: () {
                    _playSfx(SfxCue.tap, packRoot);
                    _navigateToRoute(
                      '/preview/${recommendedMaterial.materialId}',
                      push: true,
                    );
                  },
                  minHeight: StudyBuddyColors.minButtonHeight,
                  backgroundColor: StudyBuddyColors.starlightSoft,
                  shadowColor: StudyBuddyColors.starlightGold,
                  foregroundColor: StudyBuddyColors.inkPrimary,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  debounceDuration: Duration.zero,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      const Icon(
                        Icons.menu_book_rounded,
                        size: 20,
                        color: StudyBuddyColors.starlightDeep,
                      ),
                      const SizedBox(width: 6),
                      Text('去看导学卡 · ${recommendedMaterial.title}'),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCorrectBanner({
    required QuestionItem question,
    required QuestionItem? nextQuestion,
    required String feedbackText,
    required String packRoot,
  }) {
    return Container(
      key: const ValueKey<String>('homework_correct_banner'),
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
              feedbackText,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: StudyBuddyColors.forestDeep,
              ),
            ),
          ),
          const SizedBox(width: 10),
          TactileGameButton(
            key: const ValueKey<String>('homework_retry_again_btn'),
            onPressed: () => _resetCurrentQuestion(question, packRoot),
            minHeight: StudyBuddyColors.minButtonHeight,
            backgroundColor: StudyBuddyColors.warmPaper,
            shadowColor: StudyBuddyColors.warmSand,
            foregroundColor: StudyBuddyColors.inkPrimary,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            debounceDuration: Duration.zero,
            child: const Text('再练一次'),
          ),
          if (nextQuestion != null) ...<Widget>[
            const SizedBox(width: 8),
            TactileGameButton(
              key: const ValueKey<String>('homework_next_question_btn'),
              onPressed: () {
                _playSfx(SfxCue.tap, packRoot);
                _selectQuestion(nextQuestion, packRoot);
              },
              minHeight: StudyBuddyColors.minButtonHeight,
              backgroundColor: StudyBuddyColors.forestEmerald,
              shadowColor: StudyBuddyColors.forestDeep,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              debounceDuration: Duration.zero,
              child: const Text('下一题'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildEmptyFilterState() {
    return Center(
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: StudyBuddyColors.warmPaper,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: StudyBuddyColors.outlineWarm, width: 2),
        ),
        child: const Text(
          '当前筛选条件下还没有题目，换个学科标签看看吧！',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: StudyBuddyColors.inkSecondary,
          ),
        ),
      ),
    );
  }
}
