import 'dart:math' as math;

import 'package:collection/collection.dart';

import '../pack_models/pack_models.dart';
import 'game_mode_compat.dart';

/// All 11 interactive gameplay templates implemented in the pure-Dart evaluator.
const Set<String> kSupportedGameplayTypes = GameModeCompat.allGameplayTypes;

/// Immutable result of evaluating a single child submission against a [QuestionItem].
class AnswerEvaluation {
  const AnswerEvaluation({
    required this.questionId,
    required this.isCorrect,
    required this.submittedAnswer,
    required this.feedbackText,
    required this.feedbackVoice,
    this.matchedDiagnosis,
  });

  final String questionId;
  final bool isCorrect;
  final Object? submittedAnswer;
  final String feedbackText;
  final VoiceScript feedbackVoice;
  final ErrorDiagnosis? matchedDiagnosis;
}

/// Immutable result of evaluating a single step inside a `step_by_step_guided`
/// question without resetting previous completed steps.
class GuidedStepEvaluation {
  const GuidedStepEvaluation({
    required this.questionId,
    required this.stepIndex,
    required this.stepId,
    required this.isCorrect,
    required this.submittedOptionId,
    required this.stepHint,
    required this.feedbackText,
    required this.feedbackVoice,
    required this.isLastStep,
    this.matchedDiagnosis,
  });

  final String questionId;
  final int stepIndex;
  final String stepId;
  final bool isCorrect;
  final String submittedOptionId;
  final String stepHint;
  final String feedbackText;
  final VoiceScript feedbackVoice;
  final bool isLastStep;
  final ErrorDiagnosis? matchedDiagnosis;
}

/// Pure-Dart question answer evaluator and gentle misconception matcher
/// covering all 11 child-friendly interactive gameplay types 100% offline.
class QuestionEvaluator {
  const QuestionEvaluator();

  static const String _defaultGentleRetryText =
      '差一点点哦！别着急，仔细再看一看题目，你可以再试一次！';

  static const String _defaultStepCorrectText = '这一步答对啦！我们继续下一步吧！';

  bool isGameplayTypeSupported(String gameplayType) =>
      GameModeCompat.isGameplayTypeSupported(gameplayType);

  AnswerEvaluation evaluate(QuestionItem question, Object? submittedAnswer) {
    if (!isGameplayTypeSupported(question.gameplayType)) {
      throw UnsupportedError(
        'Gameplay type "${question.gameplayType}" is not supported',
      );
    }

    final normalizedSubmission = _normalizeSubmission(
      question.gameplayType,
      submittedAnswer,
    );
    final isCorrect = _matchesCanonicalAnswer(
      question: question,
      expected: question.answer.value,
      submitted: normalizedSubmission,
    );

    if (isCorrect) {
      return AnswerEvaluation(
        questionId: question.questionId,
        isCorrect: true,
        submittedAnswer: normalizedSubmission,
        feedbackText: question.answer.explanationForKid,
        feedbackVoice: question.answer.explanationVoice,
      );
    }

    final diagnosis = _matchDiagnosis(question, normalizedSubmission);
    final feedbackText = diagnosis?.kidFeedback ?? _defaultGentleRetryText;
    return AnswerEvaluation(
      questionId: question.questionId,
      isCorrect: false,
      submittedAnswer: normalizedSubmission,
      feedbackText: feedbackText,
      feedbackVoice: VoiceScript(
        text: feedbackText,
        locale: 'zh-CN',
        speed: 'slow',
        audioStatus: 'tts_only',
      ),
      matchedDiagnosis: diagnosis,
    );
  }

  /// Evaluates a single step inside a `step_by_step_guided` question.
  /// On a wrong choice, matches `error_diagnosis` by the wrong option ID and
  /// always surfaces the step's gentle `stepHint` so previous steps stay locked.
  GuidedStepEvaluation evaluateGuidedStep(
    QuestionItem question, {
    required int stepIndex,
    required String selectedOptionId,
  }) {
    if (question.gameplayType != 'step_by_step_guided') {
      throw ArgumentError.value(
        question.gameplayType,
        'question.gameplayType',
        'evaluateGuidedStep only applies to step_by_step_guided questions',
      );
    }
    final steps = question.interaction.steps;
    if (stepIndex < 0 || stepIndex >= steps.length) {
      throw RangeError.index(stepIndex, steps, 'stepIndex');
    }

    final step = steps[stepIndex];
    final normalizedOption = selectedOptionId.trim();
    final isCorrect = normalizedOption == step.correctOptionId.trim();
    final isLastStep = stepIndex == steps.length - 1;

    if (isCorrect) {
      final feedbackText = isLastStep
          ? question.answer.explanationForKid
          : _defaultStepCorrectText;
      final feedbackVoice = isLastStep
          ? question.answer.explanationVoice
          : const VoiceScript(
              text: _defaultStepCorrectText,
              locale: 'zh-CN',
              speed: 'slow',
              audioStatus: 'tts_only',
            );
      return GuidedStepEvaluation(
        questionId: question.questionId,
        stepIndex: stepIndex,
        stepId: step.stepId,
        isCorrect: true,
        submittedOptionId: normalizedOption,
        stepHint: step.stepHint,
        feedbackText: feedbackText,
        feedbackVoice: feedbackVoice,
        isLastStep: isLastStep,
      );
    }

    final diagnosis = _matchExactOrFallbackDiagnosis(
      question,
      normalizedOption,
      allowFallback: false,
    );
    final feedbackText = diagnosis?.kidFeedback ?? step.stepHint;
    return GuidedStepEvaluation(
      questionId: question.questionId,
      stepIndex: stepIndex,
      stepId: step.stepId,
      isCorrect: false,
      submittedOptionId: normalizedOption,
      stepHint: step.stepHint,
      feedbackText: feedbackText,
      feedbackVoice: VoiceScript(
        text: feedbackText,
        locale: 'zh-CN',
        speed: 'slow',
        audioStatus: 'tts_only',
      ),
      isLastStep: isLastStep,
      matchedDiagnosis: diagnosis ??
          question.errorDiagnosis.firstWhereOrNull(
            (d) => d.triggerValue == null,
          ),
    );
  }

  /// Pure-Dart Euclidean hit-testing for `spot_and_tap` percentage coordinates.
  /// Returns the closest [TapHotspot] containing `(tapXPct, tapYPct)` within
  /// its `radiusPct`, or `null` if no hotspot was hit.
  TapHotspot? hitTestHotspot(
    QuestionItem question, {
    required double tapXPct,
    required double tapYPct,
  }) {
    TapHotspot? closest;
    var bestDistance = double.infinity;
    for (final hotspot in question.interaction.hotspots) {
      final dx = tapXPct - hotspot.xPct;
      final dy = tapYPct - hotspot.yPct;
      final distance = math.sqrt(dx * dx + dy * dy);
      if (distance <= hotspot.radiusPct && distance < bestDistance) {
        bestDistance = distance;
        closest = hotspot;
      }
    }
    return closest;
  }

  Object? _normalizeSubmission(String gameplayType, Object? submitted) {
    switch (gameplayType) {
      case 'fill_blank_tiles':
      case 'ordering_sequence':
      case 'step_by_step_guided':
        return _normalizeOrderedStringList(submitted);
      case 'multi_choice_visual':
      case 'spot_and_tap':
        return _normalizeUniqueStringList(submitted);
      case 'matching_pairs':
      case 'sorting_buckets':
        return _normalizeStringMap(submitted);
      case 'speak_repeat':
        return _normalizeSpeakRepeat(submitted);
      case 'true_false_visual':
        if (submitted is bool) {
          return submitted;
        }
        if (submitted is String) {
          return submitted.trim();
        }
        return submitted;
      case 'single_choice_visual':
      case 'audio_listen_pick':
      default:
        if (submitted is String) {
          return submitted.trim();
        }
        return submitted;
    }
  }

  List<String> _normalizeOrderedStringList(Object? submitted) {
    if (submitted is String) {
      final trimmed = submitted.trim();
      return trimmed.isEmpty
          ? const <String>[]
          : List<String>.unmodifiable(<String>[trimmed]);
    }
    if (submitted is Iterable) {
      return List<String>.unmodifiable(
        submitted.map((item) => item.toString().trim()),
      );
    }
    return const <String>[];
  }

  List<String> _normalizeUniqueStringList(Object? submitted) {
    final seen = <String>{};
    final result = <String>[];
    if (submitted is String) {
      final trimmed = submitted.trim();
      if (trimmed.isNotEmpty) {
        result.add(trimmed);
      }
    } else if (submitted is Iterable) {
      for (final item in submitted) {
        final trimmed = item.toString().trim();
        if (trimmed.isNotEmpty && seen.add(trimmed)) {
          result.add(trimmed);
        }
      }
    }
    return List<String>.unmodifiable(result);
  }

  Map<String, String> _normalizeStringMap(Object? submitted) {
    if (submitted is! Map) {
      return const <String, String>{};
    }
    final normalized = <String, String>{};
    for (final entry in submitted.entries) {
      final key = entry.key?.toString().trim() ?? '';
      final value = entry.value?.toString().trim() ?? '';
      if (key.isNotEmpty && value.isNotEmpty) {
        normalized[key] = value;
      }
    }
    return Map<String, String>.unmodifiable(normalized);
  }

  /// Offline self-assessment normalization for `speak_repeat`:
  /// - `true` or non-empty trimmed String or `{confirmed: true}` -> confirmed
  /// - `false`, `null`, empty String, or `{confirmed: false}` -> not confirmed
  Object? _normalizeSpeakRepeat(Object? submitted) {
    if (submitted is bool) {
      return submitted;
    }
    if (submitted is String) {
      return submitted.trim();
    }
    if (submitted is Map) {
      final confirmed = submitted['confirmed'] == true ||
          submitted['completed'] == true ||
          submitted['self_assessed'] == true;
      return confirmed;
    }
    return false;
  }

  bool _matchesCanonicalAnswer({
    required QuestionItem question,
    required Object? expected,
    required Object? submitted,
  }) {
    switch (question.gameplayType) {
      case 'fill_blank_tiles':
      case 'ordering_sequence':
      case 'step_by_step_guided':
        return _matchesOrderedList(expected, submitted);
      case 'multi_choice_visual':
      case 'spot_and_tap':
        return _matchesUnorderedSet(expected, submitted);
      case 'matching_pairs':
      case 'sorting_buckets':
        return _matchesKeyValueMap(expected, submitted);
      case 'speak_repeat':
        return _matchesSpeakRepeat(submitted);
      case 'true_false_visual':
        return _matchesTrueFalse(expected, submitted);
      case 'single_choice_visual':
      case 'audio_listen_pick':
      default:
        if (expected == null || submitted == null) {
          return false;
        }
        return expected.toString().trim() == submitted.toString().trim();
    }
  }

  bool _matchesOrderedList(Object? expected, Object? submitted) {
    if (expected is! List || submitted is! List) {
      return false;
    }
    if (expected.length != submitted.length) {
      return false;
    }
    for (var i = 0; i < expected.length; i++) {
      if (expected[i].toString().trim() != submitted[i].toString().trim()) {
        return false;
      }
    }
    return true;
  }

  bool _matchesUnorderedSet(Object? expected, Object? submitted) {
    final expectedSet = _toStringSet(expected);
    final submittedSet = _toStringSet(submitted);
    if (expectedSet.isEmpty || expectedSet.length != submittedSet.length) {
      return false;
    }
    return expectedSet.containsAll(submittedSet);
  }

  Set<String> _toStringSet(Object? value) {
    if (value is String) {
      final trimmed = value.trim();
      return trimmed.isEmpty ? const <String>{} : <String>{trimmed};
    }
    if (value is Iterable) {
      return value
          .map((e) => e.toString().trim())
          .where((e) => e.isNotEmpty)
          .toSet();
    }
    return const <String>{};
  }

  bool _matchesKeyValueMap(Object? expected, Object? submitted) {
    if (expected is! Map || submitted is! Map) {
      return false;
    }
    final expectedNorm = _normalizeStringMap(expected);
    final submittedNorm = _normalizeStringMap(submitted);
    if (expectedNorm.isEmpty || expectedNorm.length != submittedNorm.length) {
      return false;
    }
    for (final entry in expectedNorm.entries) {
      if (submittedNorm[entry.key] != entry.value) {
        return false;
      }
    }
    return true;
  }

  bool _matchesSpeakRepeat(Object? submitted) {
    if (submitted is bool) {
      return submitted;
    }
    if (submitted is String) {
      return submitted.trim().isNotEmpty;
    }
    return false;
  }

  bool _matchesTrueFalse(Object? expected, Object? submitted) {
    if (expected == null || submitted == null) {
      return false;
    }
    if (expected is bool && submitted is bool) {
      return expected == submitted;
    }
    final expStr = expected.toString().trim();
    final subStr = submitted.toString().trim();
    if (expStr == subStr) {
      return true;
    }
    final expBool = _parseBoolAlias(expStr);
    final subBool = _parseBoolAlias(subStr);
    if (expBool != null && subBool != null) {
      return expBool == subBool;
    }
    return false;
  }

  bool? _parseBoolAlias(String value) {
    switch (value.toLowerCase()) {
      case 't':
      case 'true':
        return true;
      case 'f':
      case 'false':
        return false;
      default:
        return null;
    }
  }

  ErrorDiagnosis? _matchDiagnosis(QuestionItem question, Object? submitted) {
    if (question.errorDiagnosis.isEmpty) {
      return null;
    }

    // 1. Direct trigger match (supports unordered set for multi_choice/spot_and_tap).
    final direct = _matchExactOrFallbackDiagnosis(
      question,
      submitted,
      allowFallback: false,
    );
    if (direct != null) {
      return direct;
    }

    // 2. For `step_by_step_guided`, check the first mismatched step's option ID
    // (e.g., starter pack `q.g1s1.math.u01_kp02_002` defines triggers `"MINUS"`, `"N7"`).
    if (question.gameplayType == 'step_by_step_guided' &&
        submitted is List &&
        question.answer.value is List) {
      final expectedList = question.answer.value! as List;
      final minLen = math.min(expectedList.length, submitted.length);
      for (var i = 0; i < minLen; i++) {
        final expVal = expectedList[i].toString().trim();
        final subVal = submitted[i].toString().trim();
        if (expVal != subVal) {
          final stepMatch = _matchExactOrFallbackDiagnosis(
            question,
            subVal,
            allowFallback: false,
          );
          if (stepMatch != null) {
            return stepMatch;
          }
        }
      }
    }

    // 3. For `multi_choice_visual` & `spot_and_tap`, allow single-option trigger match
    // when the child selected a known distractor ID.
    if ((question.gameplayType == 'multi_choice_visual' ||
            question.gameplayType == 'spot_and_tap') &&
        submitted is List) {
      final expectedSet = _toStringSet(question.answer.value);
      final wrongPicks = submitted
          .map((e) => e.toString().trim())
          .where((id) => !expectedSet.contains(id));
      for (final wrongId in wrongPicks) {
        final pickMatch = _matchExactOrFallbackDiagnosis(
          question,
          wrongId,
          allowFallback: false,
        );
        if (pickMatch != null) {
          return pickMatch;
        }
      }
    }

    // 4. Generic fallback diagnosis (trigger_value == null, else first diagnosis).
    return question.errorDiagnosis
            .firstWhereOrNull((d) => d.triggerValue == null) ??
        question.errorDiagnosis.first;
  }

  ErrorDiagnosis? _matchExactOrFallbackDiagnosis(
    QuestionItem question,
    Object? submitted, {
    required bool allowFallback,
  }) {
    final unordered = question.gameplayType == 'multi_choice_visual' ||
        question.gameplayType == 'spot_and_tap';
    for (final diag in question.errorDiagnosis) {
      if (diag.triggerValue == null) {
        continue;
      }
      if (unordered && diag.triggerValue is List && submitted is List) {
        if (_matchesUnorderedSet(diag.triggerValue, submitted)) {
          return diag;
        }
      } else if (_valuesEqual(diag.triggerValue, submitted)) {
        return diag;
      }
    }
    if (!allowFallback) {
      return null;
    }
    return question.errorDiagnosis
            .firstWhereOrNull((d) => d.triggerValue == null) ??
        question.errorDiagnosis.first;
  }

  bool _valuesEqual(Object? a, Object? b) {
    if (a is List && b is List) {
      if (a.length != b.length) {
        return false;
      }
      for (var i = 0; i < a.length; i++) {
        if (!_valuesEqual(a[i], b[i])) {
          return false;
        }
      }
      return true;
    }
    if (a is Map && b is Map) {
      return _matchesKeyValueMap(a, b);
    }
    if (a is String && b is List && b.length == 1) {
      return a.trim() == b.first.toString().trim();
    }
    if (b is String && a is List && a.length == 1) {
      return b.trim() == a.first.toString().trim();
    }
    return a?.toString().trim() == b?.toString().trim();
  }
}
