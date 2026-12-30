import 'package:collection/collection.dart';

import '../pack_models/pack_models.dart';

/// Gameplay templates implemented in M1.
const Set<String> kM1SupportedGameplayTypes = <String>{
  'single_choice_visual',
  'true_false_visual',
  'audio_listen_pick',
  'fill_blank_tiles',
};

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

/// Pure-Dart question answer evaluator and gentle misconception matcher.
class QuestionEvaluator {
  const QuestionEvaluator();

  static const String _defaultGentleRetryText =
      '差一点点哦！别着急，仔细再看一看题目，你可以再试一次！';

  bool isGameplayTypeSupported(String gameplayType) =>
      kM1SupportedGameplayTypes.contains(gameplayType);

  AnswerEvaluation evaluate(QuestionItem question, Object? submittedAnswer) {
    if (!isGameplayTypeSupported(question.gameplayType)) {
      throw UnsupportedError(
        'Gameplay type "${question.gameplayType}" is not supported in M1',
      );
    }

    final normalizedSubmission = _normalizeSubmission(
      question.gameplayType,
      submittedAnswer,
    );
    final isCorrect = _matchesCanonicalAnswer(
      gameplayType: question.gameplayType,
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

  Object? _normalizeSubmission(String gameplayType, Object? submitted) {
    if (gameplayType == 'fill_blank_tiles') {
      if (submitted is String) {
        return List<String>.unmodifiable(<String>[submitted.trim()]);
      }
      if (submitted is List) {
        return List<String>.unmodifiable(
          submitted.map((item) => item.toString().trim()),
        );
      }
      return const <String>[];
    }
    if (submitted is String) {
      return submitted.trim();
    }
    return submitted;
  }

  bool _matchesCanonicalAnswer({
    required String gameplayType,
    required Object? expected,
    required Object? submitted,
  }) {
    if (gameplayType == 'fill_blank_tiles') {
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

    if (expected == null || submitted == null) {
      return false;
    }
    return expected.toString().trim() == submitted.toString().trim();
  }

  ErrorDiagnosis? _matchDiagnosis(QuestionItem question, Object? submitted) {
    if (question.errorDiagnosis.isEmpty) {
      return null;
    }
    for (final diag in question.errorDiagnosis) {
      if (diag.triggerValue != null &&
          _valuesEqual(diag.triggerValue, submitted)) {
        return diag;
      }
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
    if (a is String && b is List && b.length == 1) {
      return a.trim() == b.first.toString().trim();
    }
    if (b is String && a is List && a.length == 1) {
      return b.trim() == a.first.toString().trim();
    }
    return a?.toString().trim() == b?.toString().trim();
  }
}
