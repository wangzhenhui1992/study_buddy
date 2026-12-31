import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../content_engine/content_engine.dart';
import '../../data/audio/audio_voice_service.dart';
import '../../domain/dungeon/dungeon.dart';
import '../../domain/pack_models/pack_models.dart';
import '../play_session/hint_ladder_panel.dart';
import '../play_session/question_renderers/question_renderers.dart';
import '../providers/providers.dart';
import '../shared/art/art.dart';
import '../shared/theme/theme.dart';
import 'theater_art.dart';

/// Owns transient input for a single scene. Session-wide attempts and solved
/// scenes stay in the player FSM so rewinding cannot reopen a solved check.
class VideoPauseCheck extends ConsumerStatefulWidget {
  const VideoPauseCheck({
    super.key,
    required this.question,
    required this.location,
    required this.companionId,
    required this.showPinyin,
    required this.voiceAutoPlay,
    required this.onWrong,
    required this.onHintUnlocked,
    required this.onSolved,
  });

  final QuestionItem question;
  final PackLocation location;
  final String companionId;
  final bool showPinyin;
  final bool voiceAutoPlay;
  final ValueChanged<AnswerEvaluation> onWrong;
  final VoidCallback onHintUnlocked;
  final VoidCallback onSolved;

  @override
  ConsumerState<VideoPauseCheck> createState() => _VideoPauseCheckState();
}

class _VideoPauseCheckState extends ConsumerState<VideoPauseCheck> {
  AnswerEvaluation? _answer;
  GuidedStepEvaluation? _step;
  List<String> _lockedSteps = const [];
  Timer? _celebration;
  int _retry = 0;
  int _hintLevel = 0;
  final _hintsScroll = ScrollController();

  bool get _solved => _answer?.isCorrect == true;
  QuestionItem get _question => widget.question;

  @override
  void dispose() {
    _celebration?.cancel();
    _hintsScroll.dispose();
    super.dispose();
  }

  void _speak(VoiceScript script) {
    unawaited(
      ref
          .read(audioVoiceServiceProvider)
          .speak(script, packLocation: widget.location),
    );
  }

  void _effect(SfxCue cue) {
    unawaited(
      ref
          .read(audioVoiceServiceProvider)
          .playSfx(cue, packLocation: widget.location),
    );
  }

  void _submit(Object? answer) {
    if (_solved) return;
    _feedback(ref.read(questionEvaluatorProvider).evaluate(_question, answer));
  }

  void _submitStep(int index, String optionId) {
    if (_solved || index != _lockedSteps.length) return;
    final result = ref
        .read(questionEvaluatorProvider)
        .evaluateGuidedStep(
          _question,
          stepIndex: index,
          selectedOptionId: optionId,
        );
    _step = result;
    if (!result.isCorrect) {
      _feedback(
        AnswerEvaluation(
          questionId: _question.questionId,
          isCorrect: false,
          submittedAnswer: optionId,
          feedbackText: result.feedbackText,
          feedbackVoice: result.feedbackVoice,
          matchedDiagnosis: result.matchedDiagnosis,
        ),
      );
      return;
    }
    _lockedSteps = [..._lockedSteps, optionId];
    if (result.isLastStep) {
      _submit(_lockedSteps);
    } else {
      setState(() => _answer = null);
      _effect(SfxCue.correct);
      final next = _question.interaction.steps[index + 1].voiceScript;
      if (next != null && widget.voiceAutoPlay) _speak(next);
    }
  }

  void _feedback(AnswerEvaluation answer) {
    setState(() {
      _answer = answer;
      if (!answer.isCorrect) _retry++;
    });
    _effect(_solved ? SfxCue.correct : SfxCue.gentleRetry);
    if (widget.voiceAutoPlay) _speak(answer.feedbackVoice);
    if (_solved) {
      _celebration = Timer(const Duration(milliseconds: 650), widget.onSolved);
    } else {
      widget.onWrong(answer);
    }
  }

  void _hint() {
    if (_solved) return;
    final next = HintLadderUtils.nextLockedHint(
      _question.hintLadder,
      _hintLevel,
    );
    if (next == null) return;
    setState(() => _hintLevel = next.level);
    widget.onHintUnlocked();
    _effect(SfxCue.hint);
    if (widget.voiceAutoPlay) _speak(next.voiceScript);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _hintsScroll.hasClients) {
        _hintsScroll.animateTo(
          _hintsScroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final prompt = _question.prompt;
    final hints = _question.hintLadder;
    final showPinyin = widget.showPinyin && _question.hasDisplayPinyin();
    final assist = Column(
      children: [
        if (prompt.media != null)
          SizedBox(
            height: _hintLevel == 0 ? 154 : 90,
            width: double.infinity,
            child: PackArtworkView(
              packLocation: widget.location,
              mediaRef: prompt.media,
              fallbackKey: prompt.media!.path,
              fit: BoxFit.contain,
            ),
          )
        else
          CompanionIllustration(
            companionId: widget.companionId,
            expression: _solved
                ? CompanionExpression.celebrate
                : CompanionExpression.thinking,
            size: _hintLevel == 0 ? 124 : 90,
          ),
        const SizedBox(height: 12),
        if (hints.isNotEmpty)
          HintLadderTriggerButton(
            key: const ValueKey('video_hint_btn'),
            hintLadder: hints,
            revealedHintLevel: _hintLevel,
            showPinyin: showPinyin,
            isHighlighted: _answer?.isCorrect == false,
            enabled:
                !_solved &&
                HintLadderUtils.nextLockedHint(hints, _hintLevel) != null,
            debounceDuration: const Duration(milliseconds: 300),
            onPressed: _hint,
          ),
        if (_hintLevel > 0) ...[
          const SizedBox(height: 10),
          HintLadderPanel(
            hintLadder: hints,
            revealedHintLevel: _hintLevel,
            showPinyin: showPinyin,
            onSpeakHint: _speak,
            onRequestNextHint: _solved ? null : _hint,
            compact: true,
            companionId: widget.companionId,
          ),
        ],
      ],
    );
    final exercise = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: PinyinTextDisplay(
                text: prompt.text,
                pinyinText: prompt.pinyinText,
                showPinyin: showPinyin,
              ),
            ),
            const SizedBox(width: 12),
            TactileGameButton(
              key: const ValueKey('video_repeat_question_btn'),
              onPressed: () => _speak(prompt.voiceScript),
              semanticLabel: '再听一次题目',
              padding: const EdgeInsets.all(8),
              backgroundColor: theaterPlum,
              shadowColor: theaterInk,
              child: const Icon(Icons.volume_up_rounded),
            ),
          ],
        ),
        const SizedBox(height: 16),
        QuestionInteractionPanel(
          question: _question,
          packRootPath: widget.location.rootPath,
          packLocation: widget.location,
          showPinyin: showPinyin,
          isLockedCorrect: _solved,
          lastSubmittedAnswer: _answer?.submittedAnswer,
          lastWasWrong: _answer?.isCorrect == false,
          retryShakeNonce: _retry,
          onSubmitAnswer: _submit,
          onSpeakScript: _speak,
          fillBlankSubmitLabel: '确定',
          onSubmitGuidedStep: _submitStep,
          lockedGuidedStepAnswers: _lockedSteps,
          lastGuidedStepEvaluation: _step,
        ),
        if (_answer != null) ...[
          const SizedBox(height: 14),
          Semantics(
            liveRegion: true,
            child: Container(
              key: const ValueKey('video_check_feedback'),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _solved
                    ? StudyBuddyColors.forestSoft
                    : StudyBuddyColors.gentleRetryBg,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Text(
                _answer!.feedbackText,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: _solved
                      ? StudyBuddyColors.forestDeep
                      : StudyBuddyColors.gentleRetryText,
                ),
              ),
            ),
          ),
        ],
      ],
    );
    return Stack(
      key: const ValueKey('video_pause_check'),
      fit: StackFit.expand,
      children: [
        Container(
          decoration: BoxDecoration(
            color: StudyBuddyColors.warmPaper,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: StudyBuddyColors.warmSand, width: 2),
          ),
          padding: const EdgeInsets.all(16),
          child: LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth < 750) {
                return SingleChildScrollView(
                  controller: _hintsScroll,
                  child: Column(
                    children: [exercise, const SizedBox(height: 12), assist],
                  ),
                );
              }
              return Row(
                children: [
                  Expanded(
                    flex: 4,
                    child: SingleChildScrollView(
                      controller: _hintsScroll,
                      child: assist,
                    ),
                  ),
                  const VerticalDivider(
                    width: 36,
                    color: StudyBuddyColors.warmSand,
                  ),
                  Expanded(
                    flex: 6,
                    child: SingleChildScrollView(
                      primary: false,
                      child: exercise,
                    ),
                  ),
                ],
              );
            },
          ),
        ),
        if (_solved) const StarlightBurstOverlay(burstNonce: 1),
      ],
    );
  }
}
