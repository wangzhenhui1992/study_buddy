part of 'pack_parser.dart';

final _questionIdPattern = RegExp(r'^q\.[a-z0-9]+(\.[a-z0-9_-]+){2,6}$');
final _optionIdPattern = RegExp(r'^[A-Z0-9_-]{1,16}$');
final _blankPattern = RegExp(r'_{2,}');

/// Keep the interactions accepted at import consistent with question-item.schema,
/// content-kit's answer checks and the submissions the renderers can actually emit.
void _validateQuestionInteraction(
  QuestionItem q, {
  required String sourceFile,
}) {
  final input = q.interaction;
  final answer = q.answer.value;

  Never fail(String reason) => throw PackFormatException(
    'Question "${q.questionId}" (${q.gameplayType}): $reason',
    sourceFile: sourceFile,
  );

  // Duplicate ids would collapse selection sets, map entries or widget keys.
  Set<String> ids(String field, Iterable<(String, String)> entries, int limit) {
    final seen = <String>{};
    for (final (id, label) in entries) {
      if (id.isEmpty || id.trim() != id || !seen.add(id)) {
        fail('$field requires unique, non-blank ids');
      }
      if (label.trim().isEmpty) fail('$field contains an empty label');
    }
    if (seen.length < 2 || seen.length > limit) {
      fail('$field requires 2 to $limit entries');
    }
    return seen;
  }

  Set<String> choices(String field, List<ChoiceOption> options, int limit) {
    final values = ids(field, options.map((o) => (o.id, o.label)), limit);
    if (!values.every(_optionIdPattern.hasMatch)) {
      fail('$field contains an invalid option id');
    }
    return values;
  }

  void checkList(Set<String> valid, {int? count, bool allowRepeats = false}) {
    if (answer is! List ||
        answer.isEmpty ||
        (count != null && answer.length != count) ||
        !answer.every(valid.contains) ||
        (!allowRepeats && answer.toSet().length != answer.length)) {
      fail(
        'answer.value must be a non-empty list of selectable ids with the correct size and multiplicity',
      );
    }
  }

  void checkMap(Map<String, String> expected) {
    if (answer is! Map ||
        answer.length != expected.length ||
        expected.entries.any((pair) => answer[pair.key] != pair.value)) {
      fail('answer.value must match the entire interaction mapping');
    }
  }

  if (!_questionIdPattern.hasMatch(q.questionId)) fail('invalid question_id');
  if (q.prompt.text.trim().isEmpty) fail('prompt.text cannot be empty');

  switch (q.gameplayType) {
    case 'single_choice_visual':
    case 'true_false_visual':
    case 'audio_listen_pick':
      final options = choices('interaction.options', input.options, 6);
      if (answer is! String || !options.contains(answer)) {
        fail('answer.value must be an id in interaction.options');
      }
      if (q.gameplayType == 'audio_listen_pick' &&
          (q.prompt.listenAudio?.text.trim().isEmpty ?? true)) {
        fail('audio_listen_pick requires prompt.listen_audio');
      }
    case 'multi_choice_visual':
      checkList(choices('interaction.options', input.options, 6));
    case 'matching_pairs':
      ids('pairs.left_id', input.pairs.map((p) => (p.leftId, p.leftLabel)), 6);
      ids(
        'pairs.right_id',
        input.pairs.map((p) => (p.rightId, p.rightLabel)),
        6,
      );
      checkMap({for (final pair in input.pairs) pair.leftId: pair.rightId});
    case 'sorting_buckets':
      final buckets = ids(
        'buckets',
        input.buckets.map((b) => (b.bucketId, b.label)),
        4,
      );
      ids(
        'bucket_items',
        input.bucketItems.map((i) => (i.itemId, i.label)),
        10,
      );
      if (input.bucketItems.any(
        (item) => !buckets.contains(item.targetBucketId),
      )) {
        fail('bucket_items contains an unknown target_bucket_id');
      }
      checkMap({
        for (final item in input.bucketItems) item.itemId: item.targetBucketId,
      });
    case 'ordering_sequence':
      final items = ids(
        'sequence_items',
        input.sequenceItems.map((i) => (i.itemId, i.label)),
        8,
      );
      checkList(items, count: items.length);
    case 'fill_blank_tiles':
      final template = input.templateText;
      if (template == null || template.trim().isEmpty) {
        fail('fill_blank_tiles requires template_text');
      }
      // FillBlankTilesRenderer creates one slot for each run of underscores,
      // or one trailing slot without a marker. A tile may be tapped repeatedly.
      final blanks = _blankPattern.allMatches(template).length;
      checkList(
        choices('tile_bank', input.tileBank, 10),
        count: blanks == 0 ? 1 : blanks,
        allowRepeats: true,
      );
    case 'speak_repeat':
      final target = input.targetUtterance?.text.trim();
      if (answer is! String ||
          answer.trim().isEmpty ||
          answer.trim() != target) {
        fail('answer.value must match target_utterance.text');
      }
    case 'step_by_step_guided':
      final steps = input.steps;
      ids('steps', steps.map((s) => (s.stepId, s.promptText)), 5);
      if (answer is! List || answer.length != steps.length) {
        fail('answer.value must contain one id per step');
      }
      for (final (index, step) in steps.indexed) {
        final options = choices('steps[$index].options', step.options, 4);
        if (!options.contains(step.correctOptionId) ||
            answer[index] != step.correctOptionId) {
          fail(
            'answer.value[$index] must match a selectable correct_option_id',
          );
        }
      }
    case 'spot_and_tap':
      final hotspots = ids(
        'hotspots',
        input.hotspots.map((h) => (h.hotspotId, h.label)),
        12,
      );
      final positions = <(double, double)>{};
      for (final h in input.hotspots) {
        if (h.xPct < 0 ||
            h.xPct > 100 ||
            h.yPct < 0 ||
            h.yPct > 100 ||
            h.radiusPct < 3 ||
            h.radiusPct > 30 ||
            !positions.add((h.xPct, h.yPct))) {
          fail(
            'hotspots require distinct in-bounds positions and a 3–30% radius',
          );
        }
      }
      checkList(hotspots);
    default:
      fail('unsupported gameplay_type');
  }
}
