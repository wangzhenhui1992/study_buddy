import 'common_models.dart';

class ChoiceOption {
  const ChoiceOption({
    required this.id,
    required this.label,
    this.pinyin,
    this.media,
    this.voiceScript,
  });

  final String id;
  final String label;
  final String? pinyin;
  final MediaRef? media;
  final VoiceScript? voiceScript;

  factory ChoiceOption.fromJson(Map<String, dynamic> json) {
    final mediaMap = readOptionalMap(json, 'media');
    final voiceMap = readOptionalMap(json, 'voice_script');
    return ChoiceOption(
      id: readRequiredString(json, 'id'),
      label: readRequiredString(json, 'label'),
      pinyin: readOptionalString(json, 'pinyin'),
      media: mediaMap == null ? null : MediaRef.fromJson(mediaMap),
      voiceScript: voiceMap == null ? null : VoiceScript.fromJson(voiceMap),
    );
  }
}

class MatchingPair {
  const MatchingPair({
    required this.leftId,
    required this.leftLabel,
    this.leftMedia,
    required this.rightId,
    required this.rightLabel,
    this.rightMedia,
  });

  final String leftId;
  final String leftLabel;
  final MediaRef? leftMedia;
  final String rightId;
  final String rightLabel;
  final MediaRef? rightMedia;

  factory MatchingPair.fromJson(Map<String, dynamic> json) {
    final leftMediaMap = readOptionalMap(json, 'left_media');
    final rightMediaMap = readOptionalMap(json, 'right_media');
    return MatchingPair(
      leftId: readRequiredString(json, 'left_id'),
      leftLabel: readRequiredString(json, 'left_label'),
      leftMedia:
          leftMediaMap == null ? null : MediaRef.fromJson(leftMediaMap),
      rightId: readRequiredString(json, 'right_id'),
      rightLabel: readRequiredString(json, 'right_label'),
      rightMedia:
          rightMediaMap == null ? null : MediaRef.fromJson(rightMediaMap),
    );
  }
}

class SortingBucket {
  const SortingBucket({
    required this.bucketId,
    required this.label,
    this.media,
  });

  final String bucketId;
  final String label;
  final MediaRef? media;

  factory SortingBucket.fromJson(Map<String, dynamic> json) {
    final mediaMap = readOptionalMap(json, 'media');
    return SortingBucket(
      bucketId: readRequiredString(json, 'bucket_id'),
      label: readRequiredString(json, 'label'),
      media: mediaMap == null ? null : MediaRef.fromJson(mediaMap),
    );
  }
}

class BucketItem {
  const BucketItem({
    required this.itemId,
    required this.label,
    required this.targetBucketId,
    this.media,
  });

  final String itemId;
  final String label;
  final String targetBucketId;
  final MediaRef? media;

  factory BucketItem.fromJson(Map<String, dynamic> json) {
    final mediaMap = readOptionalMap(json, 'media');
    return BucketItem(
      itemId: readRequiredString(json, 'item_id'),
      label: readRequiredString(json, 'label'),
      targetBucketId: readRequiredString(json, 'target_bucket_id'),
      media: mediaMap == null ? null : MediaRef.fromJson(mediaMap),
    );
  }
}

class SequenceItem {
  const SequenceItem({
    required this.itemId,
    required this.label,
    this.media,
  });

  final String itemId;
  final String label;
  final MediaRef? media;

  factory SequenceItem.fromJson(Map<String, dynamic> json) {
    final mediaMap = readOptionalMap(json, 'media');
    return SequenceItem(
      itemId: readRequiredString(json, 'item_id'),
      label: readRequiredString(json, 'label'),
      media: mediaMap == null ? null : MediaRef.fromJson(mediaMap),
    );
  }
}

class GuidedStep {
  const GuidedStep({
    required this.stepId,
    required this.promptText,
    this.voiceScript,
    required this.options,
    required this.correctOptionId,
    required this.stepHint,
  });

  final String stepId;
  final String promptText;
  final VoiceScript? voiceScript;
  final List<ChoiceOption> options;
  final String correctOptionId;
  final String stepHint;

  factory GuidedStep.fromJson(Map<String, dynamic> json) {
    final voiceMap = readOptionalMap(json, 'voice_script');
    return GuidedStep(
      stepId: readRequiredString(json, 'step_id'),
      promptText: readRequiredString(json, 'prompt_text'),
      voiceScript: voiceMap == null ? null : VoiceScript.fromJson(voiceMap),
      options: List<ChoiceOption>.unmodifiable(
        readRequiredMapList(json, 'options').map(ChoiceOption.fromJson),
      ),
      correctOptionId: readRequiredString(json, 'correct_option_id'),
      stepHint: readRequiredString(json, 'step_hint'),
    );
  }
}

class TapHotspot {
  const TapHotspot({
    required this.hotspotId,
    required this.label,
    required this.xPct,
    required this.yPct,
    required this.radiusPct,
  });

  final String hotspotId;
  final String label;
  final double xPct;
  final double yPct;
  final double radiusPct;

  factory TapHotspot.fromJson(Map<String, dynamic> json) {
    return TapHotspot(
      hotspotId: readRequiredString(json, 'hotspot_id'),
      label: readRequiredString(json, 'label'),
      xPct: readRequiredDouble(json, 'x_pct'),
      yPct: readRequiredDouble(json, 'y_pct'),
      radiusPct: readRequiredDouble(json, 'radius_pct'),
    );
  }
}

class QuestionPrompt {
  const QuestionPrompt({
    required this.text,
    this.pinyinText,
    required this.voiceScript,
    this.media,
    this.listenAudio,
  });

  final String text;
  final String? pinyinText;
  final VoiceScript voiceScript;
  final MediaRef? media;
  final VoiceScript? listenAudio;

  factory QuestionPrompt.fromJson(Map<String, dynamic> json) {
    final mediaMap = readOptionalMap(json, 'media');
    final listenAudioMap = readOptionalMap(json, 'listen_audio');
    return QuestionPrompt(
      text: readRequiredString(json, 'text'),
      pinyinText: readOptionalString(json, 'pinyin_text'),
      voiceScript: VoiceScript.fromJson(readRequiredMap(json, 'voice_script')),
      media: mediaMap == null ? null : MediaRef.fromJson(mediaMap),
      listenAudio:
          listenAudioMap == null ? null : VoiceScript.fromJson(listenAudioMap),
    );
  }
}

class QuestionInteraction {
  const QuestionInteraction({
    this.options = const <ChoiceOption>[],
    this.pairs = const <MatchingPair>[],
    this.buckets = const <SortingBucket>[],
    this.bucketItems = const <BucketItem>[],
    this.sequenceItems = const <SequenceItem>[],
    this.templateText,
    this.tileBank = const <ChoiceOption>[],
    this.targetUtterance,
    this.steps = const <GuidedStep>[],
    this.hotspots = const <TapHotspot>[],
  });

  final List<ChoiceOption> options;
  final List<MatchingPair> pairs;
  final List<SortingBucket> buckets;
  final List<BucketItem> bucketItems;
  final List<SequenceItem> sequenceItems;
  final String? templateText;
  final List<ChoiceOption> tileBank;
  final VoiceScript? targetUtterance;
  final List<GuidedStep> steps;
  final List<TapHotspot> hotspots;

  factory QuestionInteraction.fromJson(Map<String, dynamic> json) {
    final utteranceMap = readOptionalMap(json, 'target_utterance');
    return QuestionInteraction(
      options: List<ChoiceOption>.unmodifiable(
        readOptionalMapList(json, 'options').map(ChoiceOption.fromJson),
      ),
      pairs: List<MatchingPair>.unmodifiable(
        readOptionalMapList(json, 'pairs').map(MatchingPair.fromJson),
      ),
      buckets: List<SortingBucket>.unmodifiable(
        readOptionalMapList(json, 'buckets').map(SortingBucket.fromJson),
      ),
      bucketItems: List<BucketItem>.unmodifiable(
        readOptionalMapList(json, 'bucket_items').map(BucketItem.fromJson),
      ),
      sequenceItems: List<SequenceItem>.unmodifiable(
        readOptionalMapList(json, 'sequence_items').map(SequenceItem.fromJson),
      ),
      templateText: readOptionalString(json, 'template_text'),
      tileBank: List<ChoiceOption>.unmodifiable(
        readOptionalMapList(json, 'tile_bank').map(ChoiceOption.fromJson),
      ),
      targetUtterance:
          utteranceMap == null ? null : VoiceScript.fromJson(utteranceMap),
      steps: List<GuidedStep>.unmodifiable(
        readOptionalMapList(json, 'steps').map(GuidedStep.fromJson),
      ),
      hotspots: List<TapHotspot>.unmodifiable(
        readOptionalMapList(json, 'hotspots').map(TapHotspot.fromJson),
      ),
    );
  }
}

Object? _freezeJsonValue(Object? value) {
  if (value is List) {
    return List<Object?>.unmodifiable(value.map(_freezeJsonValue));
  }
  if (value is Map) {
    return Map<String, Object?>.unmodifiable(
      value.map((k, v) => MapEntry(k.toString(), _freezeJsonValue(v))),
    );
  }
  return value;
}

class QuestionAnswer {
  const QuestionAnswer({
    required this.value,
    required this.explanationForKid,
    required this.explanationVoice,
  });

  final Object? value;
  final String explanationForKid;
  final VoiceScript explanationVoice;

  factory QuestionAnswer.fromJson(Map<String, dynamic> json) {
    if (!json.containsKey('value')) {
      throw const FormatException('Missing required "value" in QuestionAnswer');
    }
    return QuestionAnswer(
      value: _freezeJsonValue(json['value']),
      explanationForKid: readRequiredString(json, 'explanation_for_kid'),
      explanationVoice:
          VoiceScript.fromJson(readRequiredMap(json, 'explanation_voice')),
    );
  }
}

class HintStep {
  const HintStep({
    required this.level,
    required this.kind,
    required this.text,
    required this.voiceScript,
    required this.revealsFinalAnswer,
  });

  final int level;
  final String kind;
  final String text;
  final VoiceScript voiceScript;
  final bool revealsFinalAnswer;

  factory HintStep.fromJson(Map<String, dynamic> json) {
    return HintStep(
      level: readRequiredInt(json, 'level'),
      kind: readRequiredString(json, 'kind'),
      text: readRequiredString(json, 'text'),
      voiceScript: VoiceScript.fromJson(readRequiredMap(json, 'voice_script')),
      revealsFinalAnswer: readRequiredBool(json, 'reveals_final_answer'),
    );
  }
}

class ErrorDiagnosis {
  const ErrorDiagnosis({
    required this.errorTag,
    this.triggerValue,
    required this.misconception,
    required this.kidFeedback,
    required this.remediationTip,
    this.recommendedMaterialId,
  });

  final String errorTag;
  final Object? triggerValue;
  final String misconception;
  final String kidFeedback;
  final String remediationTip;
  final String? recommendedMaterialId;

  factory ErrorDiagnosis.fromJson(Map<String, dynamic> json) {
    return ErrorDiagnosis(
      errorTag: readRequiredString(json, 'error_tag'),
      triggerValue: _freezeJsonValue(json['trigger_value']),
      misconception: readRequiredString(json, 'misconception'),
      kidFeedback: readRequiredString(json, 'kid_feedback'),
      remediationTip: readRequiredString(json, 'remediation_tip'),
      recommendedMaterialId:
          readOptionalString(json, 'recommended_material_id'),
    );
  }
}

class QuestionRewards {
  const QuestionRewards({
    required this.baseXp,
    required this.masteryWeight,
  });

  final int baseXp;
  final double masteryWeight;

  factory QuestionRewards.fromJson(Map<String, dynamic> json) {
    return QuestionRewards(
      baseXp: readRequiredInt(json, 'base_xp'),
      masteryWeight: readRequiredDouble(json, 'mastery_weight'),
    );
  }
}

class QuestionItem {
  const QuestionItem({
    required this.questionId,
    required this.kpIds,
    required this.grade,
    required this.semester,
    required this.subject,
    this.literacyDomain,
    required this.scenarios,
    required this.gameplayType,
    required this.difficulty,
    required this.cognitiveLevel,
    required this.estimatedSeconds,
    required this.prompt,
    required this.interaction,
    required this.answer,
    required this.hintLadder,
    required this.errorDiagnosis,
    required this.rewards,
    required this.tags,
  });

  final String questionId;
  final List<String> kpIds;
  final int grade;
  final String semester;
  final String subject;
  final String? literacyDomain;
  final List<String> scenarios;
  final String gameplayType;
  final int difficulty;
  final String cognitiveLevel;
  final int estimatedSeconds;
  final QuestionPrompt prompt;
  final QuestionInteraction interaction;
  final QuestionAnswer answer;
  final List<HintStep> hintLadder;
  final List<ErrorDiagnosis> errorDiagnosis;
  final QuestionRewards rewards;
  final List<String> tags;

  factory QuestionItem.fromJson(Map<String, dynamic> json) {
    return QuestionItem(
      questionId: readRequiredString(json, 'question_id'),
      kpIds: readRequiredStringList(json, 'kp_ids'),
      grade: readRequiredInt(json, 'grade'),
      semester: readRequiredString(json, 'semester'),
      subject: readRequiredString(json, 'subject'),
      literacyDomain: readOptionalString(json, 'literacy_domain'),
      scenarios: readRequiredStringList(json, 'scenarios'),
      gameplayType: readRequiredString(json, 'gameplay_type'),
      difficulty: readRequiredInt(json, 'difficulty'),
      cognitiveLevel: readRequiredString(json, 'cognitive_level'),
      estimatedSeconds: readRequiredInt(json, 'estimated_seconds'),
      prompt: QuestionPrompt.fromJson(readRequiredMap(json, 'prompt')),
      interaction:
          QuestionInteraction.fromJson(readRequiredMap(json, 'interaction')),
      answer: QuestionAnswer.fromJson(readRequiredMap(json, 'answer')),
      hintLadder: List<HintStep>.unmodifiable(
        readRequiredMapList(json, 'hint_ladder').map(HintStep.fromJson),
      ),
      errorDiagnosis: List<ErrorDiagnosis>.unmodifiable(
        readRequiredMapList(json, 'error_diagnosis')
            .map(ErrorDiagnosis.fromJson),
      ),
      rewards: QuestionRewards.fromJson(readRequiredMap(json, 'rewards')),
      tags: readRequiredStringList(json, 'tags'),
    );
  }
}

class QuestionsDocument {
  const QuestionsDocument({
    required this.schemaVersion,
    required this.packId,
    required this.questions,
  });

  final String schemaVersion;
  final String packId;
  final List<QuestionItem> questions;

  factory QuestionsDocument.fromJson(Map<String, dynamic> json) {
    return QuestionsDocument(
      schemaVersion: readRequiredString(json, 'schema_version'),
      packId: readRequiredString(json, 'pack_id'),
      questions: List<QuestionItem>.unmodifiable(
        readRequiredMapList(json, 'questions').map(QuestionItem.fromJson),
      ),
    );
  }
}
