import 'dart:convert';

import '../domain/pack_models/pack_models.dart';
import 'pack_asset_source.dart';
import 'pack_security_guard.dart';

/// Thrown when a content pack fails JSON decoding, schema structure, or
/// cross-file reference integrity checks.
class PackFormatException implements Exception {
  const PackFormatException(this.message, {this.sourceFile});

  final String message;
  final String? sourceFile;

  @override
  String toString() => sourceFile == null
      ? 'PackFormatException: $message'
      : 'PackFormatException ($sourceFile): $message';
}

/// Immutable parsed bundle returned by [PackParser] before indexing.
class ParsedPackBundle {
  const ParsedPackBundle({
    required this.packRoot,
    required this.checksum,
    required this.manifest,
    required this.curriculum,
    required this.materials,
    required this.questions,
    required this.dungeons,
    required this.videos,
    required this.growthStages,
    required this.companions,
    required this.rewards,
    required this.questTemplates,
    required this.islands,
    required this.stories,
    this.forge,
    this.shop,
  });

  final String packRoot;
  final String checksum;
  final PackManifest manifest;
  final CurriculumDocument curriculum;
  final List<LearningMaterial> materials;
  final List<QuestionItem> questions;
  final List<Dungeon> dungeons;
  final List<VideoLesson> videos;
  final List<GrowthStage> growthStages;
  final List<CompanionDefinition> companions;
  final List<RewardItem> rewards;
  final List<QuestTemplate> questTemplates;
  final List<IslandDefinition> islands;
  final List<StoryChapter> stories;
  final ForgeConfig? forge;
  final ShopConfig? shop;
}

class PackParser {
  const PackParser({
    this.securityGuard = const PackSecurityGuard(),
  });

  final PackSecurityGuard securityGuard;

  Future<ParsedPackBundle> parseFromSource(PackAssetSource source) async {
    final digestParts = <String>[];

    final manifestJson = await _loadAndValidateJson(
      source,
      'pack.manifest.json',
      digestParts,
    );
    final manifest = PackManifest.fromJson(manifestJson);
    securityGuard.validateManifest(manifest);

    final curriculumJson = await _loadAndValidateJson(
      source,
      manifest.files.curriculum,
      digestParts,
    );
    final curriculum = CurriculumDocument.fromJson(curriculumJson);
    _assertMatchingPackId(
      expected: manifest.packId,
      actual: curriculum.packId,
      sourceFile: manifest.files.curriculum,
    );

    final materials = <LearningMaterial>[];
    for (final file in manifest.files.materials) {
      final doc = MaterialsDocument.fromJson(
        await _loadAndValidateJson(source, file, digestParts),
      );
      _assertMatchingPackId(
        expected: manifest.packId,
        actual: doc.packId,
        sourceFile: file,
      );
      materials.addAll(doc.materials);
    }

    final questions = <QuestionItem>[];
    for (final file in manifest.files.questions) {
      final doc = QuestionsDocument.fromJson(
        await _loadAndValidateJson(source, file, digestParts),
      );
      _assertMatchingPackId(
        expected: manifest.packId,
        actual: doc.packId,
        sourceFile: file,
      );
      securityGuard.validateQuestions(doc.questions, sourceFile: file);
      questions.addAll(doc.questions);
    }

    final dungeons = <Dungeon>[];
    for (final file in manifest.files.dungeons) {
      final doc = DungeonsDocument.fromJson(
        await _loadAndValidateJson(source, file, digestParts),
      );
      _assertMatchingPackId(
        expected: manifest.packId,
        actual: doc.packId,
        sourceFile: file,
      );
      securityGuard.validateDungeons(doc.dungeons, sourceFile: file);
      dungeons.addAll(doc.dungeons);
    }

    final videos = <VideoLesson>[];
    for (final file in manifest.files.videos) {
      final doc = VideosDocument.fromJson(
        await _loadAndValidateJson(source, file, digestParts),
      );
      _assertMatchingPackId(
        expected: manifest.packId,
        actual: doc.packId,
        sourceFile: file,
      );
      videos.addAll(doc.videos);
    }

    final growthStages = <GrowthStage>[];
    final companions = <CompanionDefinition>[];
    final rewards = <RewardItem>[];
    final questTemplates = <QuestTemplate>[];
    for (final file in manifest.files.gamification) {
      final doc = GamificationCatalogDocument.fromJson(
        await _loadAndValidateJson(source, file, digestParts),
      );
      _assertMatchingPackId(
        expected: manifest.packId,
        actual: doc.packId,
        sourceFile: file,
      );
      growthStages.addAll(doc.growthStages);
      companions.addAll(doc.companions);
      rewards.addAll(doc.rewards);
      questTemplates.addAll(doc.questTemplates);
    }

    final islands = <IslandDefinition>[];
    final stories = <StoryChapter>[];
    for (final file in manifest.files.stories) {
      final doc = StoriesDocument.fromJson(
        await _loadAndValidateJson(source, file, digestParts),
      );
      _assertMatchingPackId(
        expected: manifest.packId,
        actual: doc.packId,
        sourceFile: file,
      );
      islands.addAll(doc.islands);
      stories.addAll(doc.stories);
    }

    ForgeConfig? forge;
    ShopConfig? shop;
    for (final file in manifest.files.shopForge) {
      final doc = ShopForgeDocument.fromJson(
        await _loadAndValidateJson(source, file, digestParts),
      );
      _assertMatchingPackId(
        expected: manifest.packId,
        actual: doc.packId,
        sourceFile: file,
      );
      securityGuard.validateShopForge(doc, sourceFile: file);
      forge = forge == null
          ? doc.forge
          : ForgeConfig(
              npcName: doc.forge.npcName,
              npcVisual: doc.forge.npcVisual,
              greetingVoice: doc.forge.greetingVoice,
              hammerTaps: doc.forge.hammerTaps,
              recipes: List<ForgeRecipe>.unmodifiable(
                <ForgeRecipe>[...forge.recipes, ...doc.forge.recipes],
              ),
            );
      shop = shop == null
          ? doc.shop
          : ShopConfig(
              npcName: doc.shop.npcName,
              npcVisual: doc.shop.npcVisual,
              greetingVoice: doc.shop.greetingVoice,
              antiMonetizationDeclaration: doc.shop.antiMonetizationDeclaration,
              items: List<ShopItem>.unmodifiable(
                <ShopItem>[...shop.items, ...doc.shop.items],
              ),
              dailyRotationPool: List<DailyRotationEntry>.unmodifiable(
                <DailyRotationEntry>[
                  ...shop.dailyRotationPool,
                  ...doc.shop.dailyRotationPool,
                ],
              ),
            );
    }

    final bundle = ParsedPackBundle(
      packRoot: source.rootPath,
      checksum: _computeDeterministicChecksum(digestParts.join('\n')),
      manifest: manifest,
      curriculum: curriculum,
      materials: List<LearningMaterial>.unmodifiable(materials),
      questions: List<QuestionItem>.unmodifiable(questions),
      dungeons: List<Dungeon>.unmodifiable(dungeons),
      videos: List<VideoLesson>.unmodifiable(videos),
      growthStages: List<GrowthStage>.unmodifiable(growthStages),
      companions: List<CompanionDefinition>.unmodifiable(companions),
      rewards: List<RewardItem>.unmodifiable(rewards),
      questTemplates: List<QuestTemplate>.unmodifiable(questTemplates),
      islands: List<IslandDefinition>.unmodifiable(islands),
      stories: List<StoryChapter>.unmodifiable(stories),
      forge: forge,
      shop: shop,
    );

    _validateCrossReferences(bundle);
    return bundle;
  }

  Future<Map<String, dynamic>> _loadAndValidateJson(
    PackAssetSource source,
    String relativePath,
    List<String> digestParts,
  ) async {
    final rawText = await source.readString(relativePath);
    digestParts.add('$relativePath:$rawText');

    final Object? decoded;
    try {
      decoded = jsonDecode(rawText);
    } on FormatException catch (err) {
      throw PackFormatException(
        'Invalid JSON syntax: ${err.message}',
        sourceFile: relativePath,
      );
    }

    if (decoded is! Map<String, dynamic>) {
      throw PackFormatException(
        'Root JSON value must be an object',
        sourceFile: relativePath,
      );
    }

    securityGuard.validateRawJson(decoded, sourceFile: relativePath);
    return decoded;
  }

  void _assertMatchingPackId({
    required String expected,
    required String actual,
    required String sourceFile,
  }) {
    if (actual != expected) {
      throw PackFormatException(
        'pack_id mismatch: expected "$expected", got "$actual"',
        sourceFile: sourceFile,
      );
    }
  }

  void _validateCrossReferences(ParsedPackBundle bundle) {
    final kpIds = <String>{
      for (final unit in bundle.curriculum.units)
        for (final kp in unit.knowledgePoints) kp.kpId,
    };
    final questionIds = <String>{
      for (final q in bundle.questions) q.questionId,
    };
    final rewardIds = <String>{
      for (final r in bundle.rewards) r.rewardId,
    };
    final islandIds = <String>{
      for (final i in bundle.islands) i.islandId,
    };
    final storyIds = <String>{
      for (final s in bundle.stories) s.storyId,
    };
    final materialIds = <String>{
      for (final m in bundle.materials) m.materialId,
    };
    final videoIds = <String>{
      for (final v in bundle.videos) v.videoId,
    };

    for (final dungeon in bundle.dungeons) {
      for (final kpId in dungeon.kpIds) {
        if (!kpIds.contains(kpId)) {
          throw PackFormatException(
            'Dungeon "${dungeon.dungeonId}" references unknown kp_id "$kpId"',
          );
        }
      }
      for (final qId in dungeon.challengeSource.questionIds) {
        if (!questionIds.contains(qId)) {
          throw PackFormatException(
            'Dungeon "${dungeon.dungeonId}" references unknown question_id "$qId"',
          );
        }
      }
      for (final matId in dungeon.previewMaterialIds) {
        if (!materialIds.contains(matId)) {
          throw PackFormatException(
            'Dungeon "${dungeon.dungeonId}" references unknown material_id "$matId"',
          );
        }
      }
      for (final vidId in dungeon.videoIds) {
        if (!videoIds.contains(vidId)) {
          throw PackFormatException(
            'Dungeon "${dungeon.dungeonId}" references unknown video_id "$vidId"',
          );
        }
      }
      for (final rewId in <String>[
        ...dungeon.rewards.guaranteedDrops,
        ...dungeon.rewards.threeStarBonusDrops,
        ...dungeon.rewards.materialDrops.map((m) => m.rewardId),
      ]) {
        if (!rewardIds.contains(rewId)) {
          throw PackFormatException(
            'Dungeon "${dungeon.dungeonId}" references unknown reward_id "$rewId"',
          );
        }
      }
      final mapNode = dungeon.mapNode;
      if (mapNode != null && !islandIds.contains(mapNode.islandId)) {
        throw PackFormatException(
          'Dungeon "${dungeon.dungeonId}" references unknown island_id "${mapNode.islandId}"',
        );
      }
      final beforeId = dungeon.storyTriggers?.beforeStoryId;
      if (beforeId != null && !storyIds.contains(beforeId)) {
        throw PackFormatException(
          'Dungeon "${dungeon.dungeonId}" references unknown before_story_id "$beforeId"',
        );
      }
      final victoryId = dungeon.storyTriggers?.victoryStoryId;
      if (victoryId != null && !storyIds.contains(victoryId)) {
        throw PackFormatException(
          'Dungeon "${dungeon.dungeonId}" references unknown victory_story_id "$victoryId"',
        );
      }
    }

    for (final story in bundle.stories) {
      if (!islandIds.contains(story.islandId)) {
        throw PackFormatException(
          'Story "${story.storyId}" references unknown island_id "${story.islandId}"',
        );
      }
      for (final node in story.nodes) {
        for (final rewId in node.rewardIds) {
          if (!rewardIds.contains(rewId)) {
            throw PackFormatException(
              'Story "${story.storyId}" node "${node.nodeId}" references unknown reward_id "$rewId"',
            );
          }
        }
      }
    }
  }
}

/// Platform-identical (VM & Web JS safe) 64-bit split FNV-1a checksum.
String _computeDeterministicChecksum(String input) {
  final bytes = utf8.encode(input);
  var h1 = 0x811c9dc5;
  var h2 = 0x9e3779b9;
  for (final byte in bytes) {
    h1 ^= byte;
    h1 = (h1 * 0x01000193) & 0xFFFFFFFF;
    h2 ^= (byte + 0x5A) & 0xFF;
    h2 = (h2 * 0x85EBCA6B) & 0xFFFFFFFF;
  }
  final p1 = h1.toRadixString(16).padLeft(8, '0');
  final p2 = h2.toRadixString(16).padLeft(8, '0');
  return 'fnv64:$p1$p2';
}
