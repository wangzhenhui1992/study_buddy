import 'package:material_ui/material_ui.dart';

import '../../../content_engine/pack_asset_source.dart';
import '../../../domain/dungeon/dungeon.dart';
import '../../../domain/pack_models/pack_models.dart';
import 'choice_renderers.dart';
import 'fill_blank_renderer.dart';
import 'matching_pairs_renderer.dart';
import 'ordering_sequence_renderer.dart';
import 'sorting_buckets_renderer.dart';
import 'speak_repeat_renderer.dart';
import 'spot_and_tap_renderer.dart';
import 'step_by_step_renderer.dart';

/// A reading aid exists only for text the current renderer actually displays.
/// Generic help labels or pronunciation data used by speech do not count.
extension QuestionPinyin on QuestionItem {
  bool hasDisplayPinyin({int? guidedStep}) {
    if (prompt.pinyinText?.trim().isNotEmpty == true) return true;
    bool annotated(ChoiceOption option) =>
        option.pinyin?.trim().isNotEmpty == true;
    switch (gameplayType) {
      case 'single_choice_visual':
      case 'multi_choice_visual':
      case 'audio_listen_pick':
        return interaction.options.any(annotated);
      case 'step_by_step_guided':
        final steps = interaction.steps;
        if (guidedStep == null) {
          return steps.any((step) => step.options.any(annotated));
        }
        return guidedStep >= 0 &&
            guidedStep < steps.length &&
            steps[guidedStep].options.any(annotated);
      default:
        return false;
    }
  }
}

/// Strategy-dispatched interactive question widget supporting ALL 11 declarative
/// child-friendly gameplay templates from `question-item.schema.json`:
/// 1. `single_choice_visual`
/// 2. `multi_choice_visual`
/// 3. `true_false_visual`
/// 4. `matching_pairs`
/// 5. `sorting_buckets`
/// 6. `ordering_sequence`
/// 7. `fill_blank_tiles`
/// 8. `audio_listen_pick`
/// 9. `speak_repeat` (100% offline self-assessment)
/// 10. `step_by_step_guided`
/// 11. `spot_and_tap`
class QuestionInteractionPanel extends StatelessWidget {
  const QuestionInteractionPanel({
    super.key,
    required this.question,
    required this.packRootPath,
    this.packLocation,
    required this.showPinyin,
    required this.isLockedCorrect,
    required this.lastSubmittedAnswer,
    required this.lastWasWrong,
    required this.retryShakeNonce,
    required this.onSubmitAnswer,
    this.onPlayListenAudio,
    this.onSpeakScript,
    this.lockedGuidedStepAnswers = const <String>[],
    this.lastGuidedStepEvaluation,
    this.onSubmitGuidedStep,
    this.onInteractionTap,
    this.fillBlankSubmitLabel = '放上木板',
    this.sideBySide = false,
  });

  final QuestionItem question;
  final String packRootPath;
  final PackLocation? packLocation;
  final bool showPinyin;
  final bool isLockedCorrect;
  final Object? lastSubmittedAnswer;
  final bool lastWasWrong;
  final int retryShakeNonce;
  final ValueChanged<Object?> onSubmitAnswer;
  final VoidCallback? onPlayListenAudio;
  final ValueChanged<VoiceScript>? onSpeakScript;
  final List<String> lockedGuidedStepAnswers;
  final GuidedStepEvaluation? lastGuidedStepEvaluation;
  final void Function(int stepIndex, String optionId)? onSubmitGuidedStep;
  final VoidCallback? onInteractionTap;
  final String fillBlankSubmitLabel;

  /// In a shallow dungeon viewport the prompt sits beside the activity.
  final bool sideBySide;

  @override
  Widget build(BuildContext context) {
    switch (question.gameplayType) {
      case 'fill_blank_tiles':
        return FillBlankTilesRenderer(
          question: question,
          isLockedCorrect: isLockedCorrect,
          lastSubmittedAnswer: lastSubmittedAnswer,
          lastWasWrong: lastWasWrong,
          retryShakeNonce: retryShakeNonce,
          onSubmitAnswer: onSubmitAnswer,
          submitLabel: fillBlankSubmitLabel,
          onTileTap: onInteractionTap,
        );
      case 'true_false_visual':
        return TrueFalseVisualRenderer(
          question: question,
          isLockedCorrect: isLockedCorrect,
          lastSubmittedAnswer: lastSubmittedAnswer,
          lastWasWrong: lastWasWrong,
          retryShakeNonce: retryShakeNonce,
          onSubmitAnswer: onSubmitAnswer,
        );
      case 'audio_listen_pick':
        return AudioListenPickRenderer(
          question: question,
          packRootPath: packRootPath,
          packLocation: packLocation,
          showPinyin: showPinyin,
          isLockedCorrect: isLockedCorrect,
          lastSubmittedAnswer: lastSubmittedAnswer,
          lastWasWrong: lastWasWrong,
          retryShakeNonce: retryShakeNonce,
          onSubmitAnswer: onSubmitAnswer,
          onPlayListenAudio:
              onPlayListenAudio ??
              () {
                final script =
                    question.prompt.listenAudio ?? question.prompt.voiceScript;
                onSpeakScript?.call(script);
              },
        );
      case 'multi_choice_visual':
        return MultiChoiceVisualRenderer(
          question: question,
          packRootPath: packRootPath,
          packLocation: packLocation,
          showPinyin: showPinyin,
          isLockedCorrect: isLockedCorrect,
          lastSubmittedAnswer: lastSubmittedAnswer,
          lastWasWrong: lastWasWrong,
          retryShakeNonce: retryShakeNonce,
          onSubmitAnswer: onSubmitAnswer,
          onSelectionChanged: onInteractionTap,
        );
      case 'ordering_sequence':
        return OrderingSequenceRenderer(
          question: question,
          sideBySide: sideBySide,
          packRootPath: packRootPath,
          packLocation: packLocation,
          isLockedCorrect: isLockedCorrect,
          lastWasWrong: lastWasWrong,
          retryShakeNonce: retryShakeNonce,
          onSubmitAnswer: onSubmitAnswer,
          onOrderChanged: onInteractionTap,
        );
      case 'matching_pairs':
        return MatchingPairsRenderer(
          question: question,
          sideBySide: sideBySide,
          packRootPath: packRootPath,
          packLocation: packLocation,
          isLockedCorrect: isLockedCorrect,
          lastWasWrong: lastWasWrong,
          retryShakeNonce: retryShakeNonce,
          onSubmitAnswer: onSubmitAnswer,
          onPairChanged: onInteractionTap,
        );
      case 'sorting_buckets':
        return SortingBucketsRenderer(
          question: question,
          packRootPath: packRootPath,
          packLocation: packLocation,
          isLockedCorrect: isLockedCorrect,
          lastWasWrong: lastWasWrong,
          retryShakeNonce: retryShakeNonce,
          onSubmitAnswer: onSubmitAnswer,
          onAssignmentChanged: onInteractionTap,
        );
      case 'step_by_step_guided':
        return StepByStepGuidedRenderer(
          question: question,
          packRootPath: packRootPath,
          packLocation: packLocation,
          showPinyin: showPinyin,
          isLockedCorrect: isLockedCorrect,
          retryShakeNonce: retryShakeNonce,
          onSubmitAnswer: onSubmitAnswer,
          lockedStepAnswers: lockedGuidedStepAnswers,
          lastStepEvaluation: lastGuidedStepEvaluation,
          onSubmitGuidedStep: onSubmitGuidedStep,
          onSpeakScript: onSpeakScript,
        );
      case 'spot_and_tap':
        return SpotAndTapRenderer(
          question: question,
          packRootPath: packRootPath,
          packLocation: packLocation,
          isLockedCorrect: isLockedCorrect,
          lastWasWrong: lastWasWrong,
          onSubmitAnswer: onSubmitAnswer,
          onHotspotTap: onInteractionTap,
        );
      case 'speak_repeat':
        return SpeakRepeatRenderer(
          question: question,
          isLockedCorrect: isLockedCorrect,
          onSubmitAnswer: onSubmitAnswer,
          onSpeakUtterance:
              onSpeakScript ??
              (_) {
                onPlayListenAudio?.call();
              },
          onMicTap: onInteractionTap,
        );
      case 'single_choice_visual':
      default:
        return SingleChoiceVisualRenderer(
          question: question,
          packRootPath: packRootPath,
          packLocation: packLocation,
          showPinyin: showPinyin,
          isLockedCorrect: isLockedCorrect,
          lastSubmittedAnswer: lastSubmittedAnswer,
          lastWasWrong: lastWasWrong,
          retryShakeNonce: retryShakeNonce,
          onSubmitAnswer: onSubmitAnswer,
        );
    }
  }
}
