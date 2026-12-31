import 'package:material_ui/material_ui.dart';

import '../../../content_engine/pack_asset_source.dart';
import '../../../domain/dungeon/dungeon.dart';
import '../../../domain/pack_models/pack_models.dart';
import '../../shared/art/art.dart';
import '../../shared/theme/theme.dart';
import 'choice_renderers.dart';

/// Renders `step_by_step_guided` questions progressively:
/// - Completed prior steps stay visibly locked in emerald green (never reset).
/// - Active step displays its prompt, voice replay button, gentle `step_hint`
///   callout on wrong attempt, and responsive >= 72dp option cards.
/// - Supports both controlled [PlaySessionFsm.submitGuidedStep] wiring AND
///   standalone fallback evaluation via [QuestionEvaluator.evaluateGuidedStep].
class StepByStepGuidedRenderer extends StatefulWidget {
  const StepByStepGuidedRenderer({
    super.key,
    required this.question,
    required this.packRootPath,
    this.packLocation,
    required this.showPinyin,
    required this.isLockedCorrect,
    required this.retryShakeNonce,
    required this.onSubmitAnswer,
    this.lockedStepAnswers = const <String>[],
    this.lastStepEvaluation,
    this.onSubmitGuidedStep,
    this.onSpeakScript,
  });

  final QuestionItem question;
  final String packRootPath;
  final PackLocation? packLocation;
  final bool showPinyin;
  final bool isLockedCorrect;
  final int retryShakeNonce;
  final ValueChanged<Object?> onSubmitAnswer;
  final List<String> lockedStepAnswers;
  final GuidedStepEvaluation? lastStepEvaluation;
  final void Function(int stepIndex, String optionId)? onSubmitGuidedStep;
  final ValueChanged<VoiceScript>? onSpeakScript;

  @override
  State<StepByStepGuidedRenderer> createState() =>
      _StepByStepGuidedRendererState();
}

class _StepByStepGuidedRendererState extends State<StepByStepGuidedRenderer> {
  final QuestionEvaluator _localEvaluator = const QuestionEvaluator();
  List<String> _localLockedAnswers = <String>[];
  GuidedStepEvaluation? _localLastStepEval;
  int _localShakeNonce = 0;

  bool get _isControlled => widget.onSubmitGuidedStep != null;

  List<String> get _effectiveLockedAnswers =>
      _isControlled ? widget.lockedStepAnswers : _localLockedAnswers;

  GuidedStepEvaluation? get _effectiveLastEval =>
      _isControlled ? widget.lastStepEvaluation : _localLastStepEval;

  @override
  void didUpdateWidget(covariant StepByStepGuidedRenderer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.question.questionId != widget.question.questionId) {
      _localLockedAnswers = <String>[];
      _localLastStepEval = null;
      _localShakeNonce = 0;
    }
  }

  void _handleOptionTap(int stepIndex, ChoiceOption option) {
    if (widget.isLockedCorrect) {
      return;
    }
    if (_isControlled) {
      widget.onSubmitGuidedStep!(stepIndex, option.id);
      return;
    }

    final eval = _localEvaluator.evaluateGuidedStep(
      widget.question,
      stepIndex: stepIndex,
      selectedOptionId: option.id,
    );
    if (!eval.isCorrect) {
      setState(() {
        _localLastStepEval = eval;
        _localShakeNonce += 1;
      });
      widget.onSpeakScript?.call(eval.feedbackVoice);
      return;
    }

    final updated = List<String>.from(_localLockedAnswers);
    if (stepIndex < updated.length) {
      updated[stepIndex] = option.id;
    } else {
      updated.add(option.id);
    }
    setState(() {
      _localLockedAnswers = List<String>.unmodifiable(updated);
      _localLastStepEval = eval;
    });

    if (eval.isLastStep) {
      widget.onSubmitAnswer(updated);
    } else {
      final nextStep = widget.question.interaction.steps[stepIndex + 1];
      if (nextStep.voiceScript != null) {
        widget.onSpeakScript?.call(nextStep.voiceScript!);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final steps = widget.question.interaction.steps;
    if (steps.isEmpty) {
      return const SizedBox.shrink();
    }

    final locked = _effectiveLockedAnswers;
    final lastEval = _effectiveLastEval;
    final activeIndex =
        widget.isLockedCorrect ? steps.length : locked.length.clamp(0, steps.length);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // Completed locked steps
        for (var i = 0; i < locked.length && i < steps.length; i++) ...<Widget>[
          _buildCompletedStepRow(
            stepIndex: i,
            step: steps[i],
            selectedOptionId: locked[i],
          ),
          const SizedBox(height: 10),
        ],
        // Active current step
        if (activeIndex < steps.length && !widget.isLockedCorrect)
          _buildActiveStepCard(
            stepIndex: activeIndex,
            totalSteps: steps.length,
            step: steps[activeIndex],
            lastEval: lastEval,
          ),
      ],
    );
  }

  Widget _buildCompletedStepRow({
    required int stepIndex,
    required GuidedStep step,
    required String selectedOptionId,
  }) {
    final chosen = step.options.firstWhere(
      (o) => o.id == selectedOptionId,
      orElse: () => ChoiceOption(id: selectedOptionId, label: selectedOptionId),
    );
    return Container(
      key: ValueKey<String>(
        'guided_step_done_${widget.question.questionId}_$stepIndex',
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: StudyBuddyColors.forestSoft,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: StudyBuddyColors.forestEmerald, width: 2),
      ),
      child: Row(
        children: <Widget>[
          const Icon(
            Icons.check_circle_rounded,
            color: StudyBuddyColors.forestEmerald,
            size: 26,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              step.promptText,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: StudyBuddyColors.forestDeep,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
              decoration: BoxDecoration(
                color: StudyBuddyColors.forestEmerald,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                chosen.label,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActiveStepCard({
    required int stepIndex,
    required int totalSteps,
    required GuidedStep step,
    required GuidedStepEvaluation? lastEval,
  }) {
    final showStepHint = lastEval != null &&
        !lastEval.isCorrect &&
        lastEval.stepIndex == stepIndex;
    final wrongOptionId = showStepHint ? lastEval.submittedOptionId : null;
    final effectiveShake =
        _isControlled ? widget.retryShakeNonce : _localShakeNonce;

    return Container(
      key: ValueKey<String>(
        'guided_step_active_${widget.question.questionId}_$stepIndex',
      ),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: StudyBuddyColors.softParchment,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: StudyBuddyColors.skyBlue, width: 2.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: StudyBuddyColors.skyBlue,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '第 ${stepIndex + 1}/$totalSteps 步',
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  step.promptText,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    color: StudyBuddyColors.inkPrimary,
                  ),
                ),
              ),
              if (step.voiceScript != null) ...<Widget>[
                const SizedBox(width: 8),
                VoiceSpeakerButton(
                  key: ValueKey<String>(
                    'guided_step_voice_${widget.question.questionId}_$stepIndex',
                  ),
                  size: StudyBuddyColors.minButtonHeight,
                  onPressed: () => widget.onSpeakScript?.call(step.voiceScript!),
                ),
              ],
            ],
          ),
          if (showStepHint) ...<Widget>[
            const SizedBox(height: 10),
            Container(
              key: ValueKey<String>(
                'guided_step_hint_${widget.question.questionId}_$stepIndex',
              ),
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
                    Icons.tips_and_updates_rounded,
                    color: StudyBuddyColors.starlightDeep,
                    size: 22,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '本步小提示：${step.stepHint}',
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: StudyBuddyColors.inkPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              final cardWidth = computeResponsiveCardWidth(
                maxWidth: constraints.maxWidth,
                itemCount: step.options.length,
                spacing: 12,
                maxColumns: 3,
                minItemWidth: 190,
              );
              return Wrap(
                spacing: 12,
                runSpacing: 12,
                children: <Widget>[
                  for (final opt in step.options)
                    SizedBox(
                      width: cardWidth,
                      child: AnswerOptionCard(
                        key: ValueKey<String>(
                          'guided_opt_${widget.question.questionId}_${stepIndex}_${opt.id}',
                        ),
                        visualState: wrongOptionId == opt.id
                            ? AnswerCardVisualState.gentleRetry
                            : AnswerCardVisualState.idle,
                        shakeNonce: wrongOptionId == opt.id ? effectiveShake : 0,
                        debounceDuration: Duration.zero,
                        onTap: () => _handleOptionTap(stepIndex, opt),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: <Widget>[
                            if (opt.media != null) ...<Widget>[
                              PackArtworkView(
                                mediaRef: opt.media,
                                fallbackKey: opt.media!.path,
                                packRootPath: widget.packRootPath,
                                packLocation: widget.packLocation,
                                width: 46,
                                height: 46,
                                borderRadius: 10,
                              ),
                              const SizedBox(width: 8),
                            ],
                            Flexible(
                              child: PinyinTextDisplay(
                                text: opt.label,
                                pinyinText: opt.pinyin,
                                showPinyin: widget.showPinyin,
                                textAlign: TextAlign.center,
                                textStyle: const TextStyle(
                                  fontSize: 18.5,
                                  fontWeight: FontWeight.w900,
                                  color: StudyBuddyColors.inkPrimary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
