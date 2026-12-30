import 'common_models.dart';

class InteractiveAction {
  const InteractiveAction({
    required this.kind,
    required this.label,
    required this.feedbackText,
  });

  final String kind;
  final String label;
  final String feedbackText;

  factory InteractiveAction.fromJson(Map<String, dynamic> json) {
    return InteractiveAction(
      kind: readRequiredString(json, 'kind'),
      label: readRequiredString(json, 'label'),
      feedbackText: readRequiredString(json, 'feedback_text'),
    );
  }
}

class MaterialSlide {
  const MaterialSlide({
    required this.slideId,
    required this.heading,
    required this.bodyText,
    this.pinyinText,
    required this.voiceScript,
    this.visual,
    this.interactiveAction,
    this.keyTakeaway,
  });

  final String slideId;
  final String heading;
  final String bodyText;
  final String? pinyinText;
  final VoiceScript voiceScript;
  final MediaRef? visual;
  final InteractiveAction? interactiveAction;
  final String? keyTakeaway;

  factory MaterialSlide.fromJson(Map<String, dynamic> json) {
    final visualMap = readOptionalMap(json, 'visual');
    final actionMap = readOptionalMap(json, 'interactive_action');
    return MaterialSlide(
      slideId: readRequiredString(json, 'slide_id'),
      heading: readRequiredString(json, 'heading'),
      bodyText: readRequiredString(json, 'body_text'),
      pinyinText: readOptionalString(json, 'pinyin_text'),
      voiceScript: VoiceScript.fromJson(readRequiredMap(json, 'voice_script')),
      visual: visualMap == null ? null : MediaRef.fromJson(visualMap),
      interactiveAction:
          actionMap == null ? null : InteractiveAction.fromJson(actionMap),
      keyTakeaway: readOptionalString(json, 'key_takeaway'),
    );
  }
}

class LearningMaterial {
  const LearningMaterial({
    required this.materialId,
    required this.kpIds,
    required this.grade,
    required this.semester,
    required this.subject,
    this.literacyDomain,
    required this.materialType,
    required this.scenarios,
    required this.title,
    required this.estimatedMinutes,
    required this.companionIntro,
    required this.slides,
    this.quickCheckQuestionIds = const <String>[],
    this.relatedVideoId,
    required this.tags,
  });

  final String materialId;
  final List<String> kpIds;
  final int grade;
  final String semester;
  final String subject;
  final String? literacyDomain;
  final String materialType;
  final List<String> scenarios;
  final String title;
  final int estimatedMinutes;
  final VoiceScript companionIntro;
  final List<MaterialSlide> slides;
  final List<String> quickCheckQuestionIds;
  final String? relatedVideoId;
  final List<String> tags;

  factory LearningMaterial.fromJson(Map<String, dynamic> json) {
    return LearningMaterial(
      materialId: readRequiredString(json, 'material_id'),
      kpIds: readRequiredStringList(json, 'kp_ids'),
      grade: readRequiredInt(json, 'grade'),
      semester: readRequiredString(json, 'semester'),
      subject: readRequiredString(json, 'subject'),
      literacyDomain: readOptionalString(json, 'literacy_domain'),
      materialType: readRequiredString(json, 'material_type'),
      scenarios: readRequiredStringList(json, 'scenarios'),
      title: readRequiredString(json, 'title'),
      estimatedMinutes: readRequiredInt(json, 'estimated_minutes'),
      companionIntro:
          VoiceScript.fromJson(readRequiredMap(json, 'companion_intro')),
      slides: List<MaterialSlide>.unmodifiable(
        readRequiredMapList(json, 'slides').map(MaterialSlide.fromJson),
      ),
      quickCheckQuestionIds:
          readOptionalStringList(json, 'quick_check_question_ids'),
      relatedVideoId: readOptionalString(json, 'related_video_id'),
      tags: readRequiredStringList(json, 'tags'),
    );
  }
}

class MaterialsDocument {
  const MaterialsDocument({
    required this.schemaVersion,
    required this.packId,
    required this.materials,
  });

  final String schemaVersion;
  final String packId;
  final List<LearningMaterial> materials;

  factory MaterialsDocument.fromJson(Map<String, dynamic> json) {
    return MaterialsDocument(
      schemaVersion: readRequiredString(json, 'schema_version'),
      packId: readRequiredString(json, 'pack_id'),
      materials: List<LearningMaterial>.unmodifiable(
        readRequiredMapList(json, 'materials').map(LearningMaterial.fromJson),
      ),
    );
  }
}
