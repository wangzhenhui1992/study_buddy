import 'common_models.dart';

class TextbookEdition {
  const TextbookEdition({
    required this.subject,
    required this.publisher,
    required this.textbookVariant,
    this.editionNote,
  });

  final String subject;
  final String publisher;
  final String textbookVariant;
  final String? editionNote;

  factory TextbookEdition.fromJson(Map<String, dynamic> json) {
    return TextbookEdition(
      subject: readRequiredString(json, 'subject'),
      publisher: readRequiredString(json, 'publisher'),
      textbookVariant: readRequiredString(json, 'textbook_variant'),
      editionNote: readOptionalString(json, 'edition_note'),
    );
  }
}

class PackFilesConfig {
  const PackFilesConfig({
    required this.curriculum,
    required this.materials,
    required this.questions,
    required this.dungeons,
    required this.videos,
    required this.gamification,
    this.stories = const <String>[],
    this.shopForge = const <String>[],
  });

  final String curriculum;
  final List<String> materials;
  final List<String> questions;
  final List<String> dungeons;
  final List<String> videos;
  final List<String> gamification;
  final List<String> stories;
  final List<String> shopForge;

  List<String> get allDeclaredPaths => List<String>.unmodifiable(<String>[
        curriculum,
        ...materials,
        ...questions,
        ...dungeons,
        ...videos,
        ...gamification,
        ...stories,
        ...shopForge,
      ]);

  factory PackFilesConfig.fromJson(Map<String, dynamic> json) {
    return PackFilesConfig(
      curriculum: readRequiredString(json, 'curriculum'),
      materials: readRequiredStringList(json, 'materials'),
      questions: readRequiredStringList(json, 'questions'),
      dungeons: readRequiredStringList(json, 'dungeons'),
      videos: readRequiredStringList(json, 'videos'),
      gamification: readRequiredStringList(json, 'gamification'),
      stories: readOptionalStringList(json, 'stories'),
      shopForge: readOptionalStringList(json, 'shop_forge'),
    );
  }
}

class SafetyDeclaration {
  const SafetyDeclaration({
    required this.offlineOnly,
    required this.noExternalUrls,
    required this.noAdsOrIap,
    required this.ageBand,
  });

  final bool offlineOnly;
  final bool noExternalUrls;
  final bool noAdsOrIap;
  final String ageBand;

  bool get isFullyCompliant => offlineOnly && noExternalUrls && noAdsOrIap;

  factory SafetyDeclaration.fromJson(Map<String, dynamic> json) {
    return SafetyDeclaration(
      offlineOnly: readRequiredBool(json, 'offline_only'),
      noExternalUrls: readRequiredBool(json, 'no_external_urls'),
      noAdsOrIap: readRequiredBool(json, 'no_ads_or_iap'),
      ageBand: readRequiredString(json, 'age_band'),
    );
  }
}

class PackManifest {
  const PackManifest({
    required this.schemaVersion,
    required this.packId,
    required this.title,
    required this.description,
    required this.version,
    required this.curriculumSystem,
    required this.editionYear,
    required this.grades,
    required this.semesters,
    required this.subjects,
    required this.textbookEditions,
    required this.files,
    this.dependencies = const <String>[],
    required this.safetyDeclaration,
    this.assetChecksums = const <String, String>{},
    required this.authors,
    required this.updatedAt,
  });

  final String schemaVersion;
  final String packId;
  final String title;
  final String description;
  final String version;
  final String curriculumSystem;
  final int editionYear;
  final List<int> grades;
  final List<String> semesters;
  final List<String> subjects;
  final List<TextbookEdition> textbookEditions;
  final PackFilesConfig files;
  final List<String> dependencies;
  final SafetyDeclaration safetyDeclaration;
  final Map<String, String> assetChecksums;
  final List<String> authors;
  final String updatedAt;

  factory PackManifest.fromJson(Map<String, dynamic> json) {
    final rawChecksums = readOptionalMap(json, 'asset_checksums');
    final checksums = rawChecksums == null
        ? const <String, String>{}
        : Map<String, String>.unmodifiable(
            rawChecksums.map(
              (key, value) => MapEntry(key, value.toString()),
            ),
          );

    return PackManifest(
      schemaVersion: readRequiredString(json, 'schema_version'),
      packId: readRequiredString(json, 'pack_id'),
      title: readRequiredString(json, 'title'),
      description: readRequiredString(json, 'description'),
      version: readRequiredString(json, 'version'),
      curriculumSystem: readRequiredString(json, 'curriculum_system'),
      editionYear: readRequiredInt(json, 'edition_year'),
      grades: readRequiredIntList(json, 'grades'),
      semesters: readRequiredStringList(json, 'semesters'),
      subjects: readRequiredStringList(json, 'subjects'),
      textbookEditions: List<TextbookEdition>.unmodifiable(
        readRequiredMapList(json, 'textbook_editions')
            .map(TextbookEdition.fromJson),
      ),
      files: PackFilesConfig.fromJson(readRequiredMap(json, 'files')),
      dependencies: readOptionalStringList(json, 'dependencies'),
      safetyDeclaration: SafetyDeclaration.fromJson(
        readRequiredMap(json, 'safety_declaration'),
      ),
      assetChecksums: checksums,
      authors: readRequiredStringList(json, 'authors'),
      updatedAt: readRequiredString(json, 'updated_at'),
    );
  }
}
