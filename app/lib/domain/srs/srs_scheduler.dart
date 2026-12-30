import '../models/domain_entities.dart';

/// Pure-Dart 5-stage spaced repetition (SRS-Lite) scheduler for local mistake
/// review records (`mistake_records`).
///
/// Interval schedule:
/// - Initial wrong answer -> `srsStage = 0`, `nextReviewAt = now + 1 day`, `resolvedAt = null`
/// - Review #1 first-try correct -> `srsStage = 1`, `nextReviewAt = now + 3 days`
/// - Review #2 first-try correct -> `srsStage = 2`, `nextReviewAt = now + 7 days`
/// - Review #3 first-try correct -> `srsStage = 3`, `nextReviewAt = now + 14 days`
/// - Review #4 first-try correct -> `srsStage = 4`, `nextReviewAt = now + 30 days`
/// - Review #5 first-try correct -> `srsStage = 5`, `resolvedAt = now` (mastered!)
/// - Any wrong answer during review -> resets `srsStage = 0`, `+1 day`, clears
///   `resolvedAt`, and merges deduplicated `errorTags`.
class SrsScheduler {
  const SrsScheduler();

  static const int kMsPerDay = 24 * 60 * 60 * 1000;

  /// Interval days indexed by `srsStage` (0..4). Reaching stage 5 resolves the mistake.
  static const List<int> kStageIntervalDays = <int>[1, 3, 7, 14, 30];

  static const int kResolvedStage = 5;

  /// Returns the review interval in days for a given [stage].
  int intervalDaysForStage(int stage) {
    if (stage <= 0) {
      return kStageIntervalDays.first;
    }
    if (stage >= kStageIntervalDays.length) {
      return kStageIntervalDays.last;
    }
    return kStageIntervalDays[stage];
  }

  /// True when the mistake has completed all 5 SRS review stages.
  bool isResolved(MistakeRecord record) =>
      record.resolvedAt != null || record.srsStage >= kResolvedStage;

  /// True when the mistake is unresolved and due for review at [nowMs].
  bool isDue(MistakeRecord record, int nowMs) =>
      !isResolved(record) && record.nextReviewAt <= nowMs;

  /// Creates a new stage-0 [MistakeRecord] due in `+1` day on first wrong answer.
  MistakeRecord createOnWrong({
    required String profileId,
    required String questionId,
    required String kpId,
    required String wrongAnswerJson,
    List<String> errorTags = const <String>[],
    required int nowMs,
  }) {
    return MistakeRecord(
      profileId: profileId,
      questionId: questionId,
      kpId: kpId,
      wrongAnswerJson: wrongAnswerJson,
      errorTags: mergeErrorTags(const <String>[], errorTags),
      srsStage: 0,
      nextReviewAt: nowMs + kStageIntervalDays[0] * kMsPerDay,
      resolvedAt: null,
      createdAt: nowMs,
    );
  }

  /// Advances an existing [MistakeRecord] by 1 SRS stage on first-attempt
  /// correct review. Marks `resolvedAt = nowMs` when reaching stage 5.
  MistakeRecord onReviewCorrect({
    required MistakeRecord existing,
    required int nowMs,
  }) {
    final baseStage = existing.srsStage < 0 ? 0 : existing.srsStage;
    final nextStage = baseStage + 1;

    if (nextStage >= kResolvedStage) {
      return existing.copyWith(
        srsStage: kResolvedStage,
        nextReviewAt: nowMs + kStageIntervalDays.last * kMsPerDay,
        resolvedAt: existing.resolvedAt ?? nowMs,
      );
    }

    final intervalDays = kStageIntervalDays[nextStage];
    return existing.copyWith(
      srsStage: nextStage,
      nextReviewAt: nowMs + intervalDays * kMsPerDay,
      clearResolvedAt: true,
    );
  }

  /// Resets an existing [MistakeRecord] back to `srsStage = 0` (`+1` day),
  /// clears `resolvedAt`, updates `wrongAnswerJson`, and merges deduplicated
  /// `errorTags` preserving insertion order.
  MistakeRecord onReviewWrong({
    required MistakeRecord existing,
    required String wrongAnswerJson,
    List<String> newErrorTags = const <String>[],
    required int nowMs,
  }) {
    return existing.copyWith(
      wrongAnswerJson: wrongAnswerJson,
      errorTags: mergeErrorTags(existing.errorTags, newErrorTags),
      srsStage: 0,
      nextReviewAt: nowMs + kStageIntervalDays[0] * kMsPerDay,
      clearResolvedAt: true,
    );
  }

  /// Order-preserving, trimmed deduplication of error tags.
  List<String> mergeErrorTags(List<String> existing, List<String> incoming) {
    final seen = <String>{};
    final merged = <String>[];
    for (final raw in <String>[...existing, ...incoming]) {
      final tag = raw.trim();
      if (tag.isNotEmpty && seen.add(tag)) {
        merged.add(tag);
      }
    }
    return List<String>.unmodifiable(merged);
  }

  /// Aggregates error tag frequencies across [mistakes] for Mistake Station
  /// analytics (defaults to unresolved active mistakes).
  Map<String, int> aggregateErrorTagFrequency(
    List<MistakeRecord> mistakes, {
    bool activeOnly = true,
  }) {
    final counts = <String, int>{};
    for (final m in mistakes) {
      if (activeOnly && isResolved(m)) {
        continue;
      }
      for (final tag in m.errorTags) {
        final trimmed = tag.trim();
        if (trimmed.isNotEmpty) {
          counts[trimmed] = (counts[trimmed] ?? 0) + 1;
        }
      }
    }
    return Map<String, int>.unmodifiable(counts);
  }

  /// Returns top high-frequency error tags sorted by count descending, then
  /// tag name ascending for deterministic display.
  List<MapEntry<String, int>> topErrorTags(
    List<MistakeRecord> mistakes, {
    bool activeOnly = true,
    int limit = 5,
  }) {
    final counts = aggregateErrorTagFrequency(
      mistakes,
      activeOnly: activeOnly,
    );
    final entries = counts.entries.toList()
      ..sort((a, b) {
        final byCount = b.value.compareTo(a.value);
        return byCount != 0 ? byCount : a.key.compareTo(b.key);
      });
    if (limit > 0 && entries.length > limit) {
      return List<MapEntry<String, int>>.unmodifiable(entries.sublist(0, limit));
    }
    return List<MapEntry<String, int>>.unmodifiable(entries);
  }
}
