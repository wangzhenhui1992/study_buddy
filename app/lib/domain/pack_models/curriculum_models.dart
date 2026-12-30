import 'common_models.dart';

class ExternalRef {
  const ExternalRef({
    required this.source,
    required this.refId,
    this.note,
  });

  final String source;
  final String refId;
  final String? note;

  factory ExternalRef.fromJson(Map<String, dynamic> json) {
    return ExternalRef(
      source: readRequiredString(json, 'source'),
      refId: readRequiredString(json, 'ref_id'),
      note: readOptionalString(json, 'note'),
    );
  }
}

class MasteryCriteria {
  const MasteryCriteria({
    required this.minAccuracy,
    required this.minAttempts,
    required this.recommendedReviewDays,
  });

  final double minAccuracy;
  final int minAttempts;
  final List<int> recommendedReviewDays;

  factory MasteryCriteria.fromJson(Map<String, dynamic> json) {
    return MasteryCriteria(
      minAccuracy: readRequiredDouble(json, 'min_accuracy'),
      minAttempts: readRequiredInt(json, 'min_attempts'),
      recommendedReviewDays:
          readRequiredIntList(json, 'recommended_review_days'),
    );
  }
}

class KnowledgePoint {
  const KnowledgePoint({
    required this.kpId,
    required this.order,
    required this.title,
    required this.kidFriendlyTitle,
    required this.summary,
    required this.learningObjectives,
    required this.prerequisites,
    this.softPrerequisites = const <String>[],
    this.externalRefs = const <ExternalRef>[],
    required this.targetScenarios,
    required this.masteryCriteria,
    required this.tags,
  });

  final String kpId;
  final int order;
  final String title;
  final String kidFriendlyTitle;
  final String summary;
  final List<String> learningObjectives;
  final List<String> prerequisites;
  final List<String> softPrerequisites;
  final List<ExternalRef> externalRefs;
  final List<String> targetScenarios;
  final MasteryCriteria masteryCriteria;
  final List<String> tags;

  factory KnowledgePoint.fromJson(Map<String, dynamic> json) {
    return KnowledgePoint(
      kpId: readRequiredString(json, 'kp_id'),
      order: readRequiredInt(json, 'order'),
      title: readRequiredString(json, 'title'),
      kidFriendlyTitle: readRequiredString(json, 'kid_friendly_title'),
      summary: readRequiredString(json, 'summary'),
      learningObjectives: readRequiredStringList(json, 'learning_objectives'),
      prerequisites: readRequiredStringList(json, 'prerequisites'),
      softPrerequisites: readOptionalStringList(json, 'soft_prerequisites'),
      externalRefs: List<ExternalRef>.unmodifiable(
        readOptionalMapList(json, 'external_refs').map(ExternalRef.fromJson),
      ),
      targetScenarios: readRequiredStringList(json, 'target_scenarios'),
      masteryCriteria: MasteryCriteria.fromJson(
        readRequiredMap(json, 'mastery_criteria'),
      ),
      tags: readRequiredStringList(json, 'tags'),
    );
  }
}

class CurriculumUnit {
  const CurriculumUnit({
    required this.unitId,
    required this.grade,
    required this.semester,
    required this.subject,
    this.literacyDomain,
    required this.order,
    required this.title,
    this.subtitle,
    required this.textbookVariant,
    this.textbookChapterRef,
    required this.themeStory,
    required this.estimatedMinutes,
    required this.knowledgePoints,
  });

  final String unitId;
  final int grade;
  final String semester;
  final String subject;
  final String? literacyDomain;
  final int order;
  final String title;
  final String? subtitle;
  final String textbookVariant;
  final String? textbookChapterRef;
  final String themeStory;
  final int estimatedMinutes;
  final List<KnowledgePoint> knowledgePoints;

  factory CurriculumUnit.fromJson(Map<String, dynamic> json) {
    return CurriculumUnit(
      unitId: readRequiredString(json, 'unit_id'),
      grade: readRequiredInt(json, 'grade'),
      semester: readRequiredString(json, 'semester'),
      subject: readRequiredString(json, 'subject'),
      literacyDomain: readOptionalString(json, 'literacy_domain'),
      order: readRequiredInt(json, 'order'),
      title: readRequiredString(json, 'title'),
      subtitle: readOptionalString(json, 'subtitle'),
      textbookVariant: readRequiredString(json, 'textbook_variant'),
      textbookChapterRef: readOptionalString(json, 'textbook_chapter_ref'),
      themeStory: readRequiredString(json, 'theme_story'),
      estimatedMinutes: readRequiredInt(json, 'estimated_minutes'),
      knowledgePoints: List<KnowledgePoint>.unmodifiable(
        readRequiredMapList(json, 'knowledge_points')
            .map(KnowledgePoint.fromJson),
      ),
    );
  }
}

class CurriculumDocument {
  const CurriculumDocument({
    required this.schemaVersion,
    required this.packId,
    required this.curriculumSystem,
    required this.editionYear,
    required this.units,
  });

  final String schemaVersion;
  final String packId;
  final String curriculumSystem;
  final int editionYear;
  final List<CurriculumUnit> units;

  factory CurriculumDocument.fromJson(Map<String, dynamic> json) {
    return CurriculumDocument(
      schemaVersion: readRequiredString(json, 'schema_version'),
      packId: readRequiredString(json, 'pack_id'),
      curriculumSystem: readRequiredString(json, 'curriculum_system'),
      editionYear: readRequiredInt(json, 'edition_year'),
      units: List<CurriculumUnit>.unmodifiable(
        readRequiredMapList(json, 'units').map(CurriculumUnit.fromJson),
      ),
    );
  }
}
