import 'dart:convert';

import '../domain/pack_models/pack_models.dart';
import 'pack_asset_source.dart';
import 'pack_security_guard.dart';

part 'question_validation.dart';

/// Thrown when a content pack fails JSON decoding, schema structure, timeline,
/// story DAG, ready-asset, dependency, or cross-file reference integrity checks.
class PackFormatException implements Exception {
  const PackFormatException(this.message, {this.sourceFile});

  final String message;
  final String? sourceFile;

  @override
  String toString() => sourceFile == null
      ? 'PackFormatException: $message'
      : 'PackFormatException ($sourceFile): $message';
}

/// Read-only view of entities provided by already-loaded packs so [PackParser]
/// can resolve cross-pack `dependencies` references without circular imports.
abstract interface class PackDependencyView {
  String get packId;

  /// All pack IDs satisfied by this view (a single pack returns `[packId]`;
  /// a merged [LoadedContentPack] returns all merged `packIds`).
  List<String> get providedPackIds;

  List<CurriculumUnit> get units;
  List<KnowledgePoint> get knowledgePoints;
  List<LearningMaterial> get materials;
  List<QuestionItem> get questions;
  List<Dungeon> get dungeons;
  List<VideoLesson> get videos;
  List<CompanionDefinition> get companions;
  List<RewardItem> get rewards;
  List<QuestTemplate> get questTemplates;
  List<IslandDefinition> get islands;
  List<StoryChapter> get stories;
  ForgeConfig? get forge;
  ShopConfig? get shop;
}

/// Immutable parsed bundle returned by [PackParser] before indexing.
class ParsedPackBundle implements PackDependencyView {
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
    this.location,
  });

  final String packRoot;
  final String checksum;
  final PackManifest manifest;
  final CurriculumDocument curriculum;
  @override
  final List<LearningMaterial> materials;
  @override
  final List<QuestionItem> questions;
  @override
  final List<Dungeon> dungeons;
  @override
  final List<VideoLesson> videos;
  final List<GrowthStage> growthStages;
  @override
  final List<CompanionDefinition> companions;
  @override
  final List<RewardItem> rewards;
  @override
  final List<QuestTemplate> questTemplates;
  @override
  final List<IslandDefinition> islands;
  @override
  final List<StoryChapter> stories;
  @override
  final ForgeConfig? forge;
  @override
  final ShopConfig? shop;

  /// Asset provenance descriptor for this pack (populated by [PackParser]).
  final PackLocation? location;

  @override
  String get packId => manifest.packId;

  @override
  List<String> get providedPackIds => List<String>.unmodifiable(<String>[packId]);

  @override
  List<CurriculumUnit> get units => curriculum.units;

  @override
  List<KnowledgePoint> get knowledgePoints =>
      List<KnowledgePoint>.unmodifiable(<KnowledgePoint>[
        for (final unit in curriculum.units) ...unit.knowledgePoints,
      ]);
}

class PackParser {
  const PackParser({
    this.securityGuard = const PackSecurityGuard(),
  });

  final PackSecurityGuard securityGuard;

  Future<ParsedPackBundle> parseFromSource(
    PackAssetSource source, {
    List<PackDependencyView> dependencyPacks = const <PackDependencyView>[],
    String packSource = 'builtin',
    bool verifyReadyAssets = true,
  }) async {
    final digestParts = <String>[];

    final manifestJson = await _loadAndValidateJson(
      source,
      'pack.manifest.json',
      digestParts,
      verifyReadyAssets: verifyReadyAssets,
    );
    final manifest = _parseModel(
      () => PackManifest.fromJson(manifestJson),
      sourceFile: 'pack.manifest.json',
    );
    securityGuard.validateManifest(manifest);

    // Validate that all declared dependencies are present in dependencyPacks.
    final availableDepPackIds = <String>{
      for (final dep in dependencyPacks) ...dep.providedPackIds,
    };
    for (final requiredDep in manifest.dependencies) {
      if (!availableDepPackIds.contains(requiredDep)) {
        throw PackFormatException(
          'Missing required dependency pack "$requiredDep" declared by "${manifest.packId}"',
          sourceFile: 'pack.manifest.json',
        );
      }
    }

    final curriculumJson = await _loadAndValidateJson(
      source,
      manifest.files.curriculum,
      digestParts,
      verifyReadyAssets: verifyReadyAssets,
    );
    final curriculum = _parseModel(
      () => CurriculumDocument.fromJson(curriculumJson),
      sourceFile: manifest.files.curriculum,
    );
    _assertMatchingPackId(
      expected: manifest.packId,
      actual: curriculum.packId,
      sourceFile: manifest.files.curriculum,
    );

    final materials = <LearningMaterial>[];
    for (final file in manifest.files.materials) {
      final raw = await _loadAndValidateJson(
        source,
        file,
        digestParts,
        verifyReadyAssets: verifyReadyAssets,
      );
      final doc = _parseModel(
        () => MaterialsDocument.fromJson(raw),
        sourceFile: file,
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
      final raw = await _loadAndValidateJson(
        source,
        file,
        digestParts,
        verifyReadyAssets: verifyReadyAssets,
      );
      final doc = _parseModel(
        () => QuestionsDocument.fromJson(raw),
        sourceFile: file,
      );
      _assertMatchingPackId(
        expected: manifest.packId,
        actual: doc.packId,
        sourceFile: file,
      );
      securityGuard.validateQuestions(doc.questions, sourceFile: file);
      if (doc.questions.isEmpty) {
        throw PackFormatException('Empty question bank', sourceFile: file);
      }
      for (final question in doc.questions) {
        _validateQuestionInteraction(question, sourceFile: file);
      }
      questions.addAll(doc.questions);
    }

    final dungeons = <Dungeon>[];
    for (final file in manifest.files.dungeons) {
      final raw = await _loadAndValidateJson(
        source,
        file,
        digestParts,
        verifyReadyAssets: verifyReadyAssets,
      );
      final doc = _parseModel(
        () => DungeonsDocument.fromJson(raw),
        sourceFile: file,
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
      final raw = await _loadAndValidateJson(
        source,
        file,
        digestParts,
        verifyReadyAssets: verifyReadyAssets,
      );
      final doc = _parseModel(
        () => VideosDocument.fromJson(raw),
        sourceFile: file,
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
      final raw = await _loadAndValidateJson(
        source,
        file,
        digestParts,
        verifyReadyAssets: verifyReadyAssets,
      );
      final doc = _parseModel(
        () => GamificationCatalogDocument.fromJson(raw),
        sourceFile: file,
      );
      _assertMatchingPackId(
        expected: manifest.packId,
        actual: doc.packId,
        sourceFile: file,
      );
      securityGuard.validateGamification(doc, sourceFile: file);
      growthStages.addAll(doc.growthStages);
      companions.addAll(doc.companions);
      rewards.addAll(doc.rewards);
      questTemplates.addAll(doc.questTemplates);
    }

    final islands = <IslandDefinition>[];
    final stories = <StoryChapter>[];
    for (final file in manifest.files.stories) {
      final raw = await _loadAndValidateJson(
        source,
        file,
        digestParts,
        verifyReadyAssets: verifyReadyAssets,
      );
      final doc = _parseModel(
        () => StoriesDocument.fromJson(raw),
        sourceFile: file,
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
      final raw = await _loadAndValidateJson(
        source,
        file,
        digestParts,
        verifyReadyAssets: verifyReadyAssets,
      );
      securityGuard.validateRawShopForgeJson(raw, sourceFile: file);
      final doc = _parseModel(
        () => ShopForgeDocument.fromJson(raw),
        sourceFile: file,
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

    final location = PackLocation(
      packId: manifest.packId,
      kind: source.locationKind,
      rootPath: source.rootPath,
      source: packSource,
      assetSource: source,
    );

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
      location: location,
    );

    _validateUniqueLocalIds(bundle);
    // Match content-kit's declared dependency semantics. A pack which merely
    // happens to be installed must never silently supply undeclared assets.
    _validateCrossReferences(bundle, dependencyPacks: [
      for (final view in dependencyPacks)
        if (view.providedPackIds.every(manifest.dependencies.contains)) view,
    ]);
    _validateVideoTimelines(bundle);
    _validateStoryGraphs(bundle);

    return bundle;
  }

  T _parseModel<T>(T Function() builder, {required String sourceFile}) {
    try {
      return builder();
    } on FormatException catch (err) {
      throw PackFormatException(
        'Schema structure error: ${err.message}',
        sourceFile: sourceFile,
      );
    }
  }

  Future<Map<String, dynamic>> _loadAndValidateJson(
    PackAssetSource source,
    String relativePath,
    List<String> digestParts, {
    required bool verifyReadyAssets,
  }) async {
    final String rawText;
    try {
      rawText = await source.readString(relativePath);
    } catch (error) {
      throw PackFormatException(
        'Missing or unreadable content file "$relativePath": $error',
        sourceFile: relativePath,
      );
    }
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

    if (verifyReadyAssets) {
      await _verifyReadyAssetsExist(
        decoded,
        source: source,
        sourceFile: relativePath,
      );
    }

    return decoded;
  }

  /// Verifies that every `MediaRef` with `status == "ready"` and every
  /// `VoiceScript` with `audio_status == "ready"` actually exists in [source].
  /// Assets with `status == "planned"` or `audio_status == "tts_only"` pass.
  Future<void> _verifyReadyAssetsExist(
    Object? node, {
    required PackAssetSource source,
    required String sourceFile,
  }) async {
    if (node is List) {
      for (final item in node) {
        await _verifyReadyAssetsExist(
          item,
          source: source,
          sourceFile: sourceFile,
        );
      }
      return;
    }
    if (node is! Map) {
      return;
    }

    final status = node['status'];
    final path = node['path'];
    if (status == 'ready' && path is String && path.isNotEmpty) {
      if (!await source.exists(path)) {
        throw PackFormatException(
          'Asset marked status="ready" does not exist in pack: "$path"',
          sourceFile: sourceFile,
        );
      }
    }

    final audioStatus = node['audio_status'];
    final audioPath = node['audio_path'];
    if (audioStatus == 'ready' && audioPath is String && audioPath.isNotEmpty) {
      if (!await source.exists(audioPath)) {
        throw PackFormatException(
          'Audio asset marked audio_status="ready" does not exist in pack: "$audioPath"',
          sourceFile: sourceFile,
        );
      }
    }

    for (final value in node.values) {
      if (value is Map || value is List) {
        await _verifyReadyAssetsExist(
          value,
          source: source,
          sourceFile: sourceFile,
        );
      }
    }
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

  void _validateUniqueLocalIds(ParsedPackBundle bundle) {
    void checkUnique(Iterable<String> ids, String entityType) {
      final seen = <String>{};
      for (final id in ids) {
        if (!seen.add(id)) {
          throw PackFormatException(
            'Duplicate $entityType "$id" inside pack "${bundle.packId}"',
          );
        }
      }
    }

    checkUnique(bundle.curriculum.units.map((u) => u.unitId), 'unit_id');
    checkUnique(
      bundle.curriculum.units
          .expand((u) => u.knowledgePoints)
          .map((k) => k.kpId),
      'kp_id',
    );
    checkUnique(bundle.materials.map((m) => m.materialId), 'material_id');
    checkUnique(bundle.questions.map((q) => q.questionId), 'question_id');
    checkUnique(bundle.dungeons.map((d) => d.dungeonId), 'dungeon_id');
    checkUnique(bundle.videos.map((v) => v.videoId), 'video_id');
    checkUnique(bundle.companions.map((c) => c.companionId), 'companion_id');
    checkUnique(bundle.rewards.map((r) => r.rewardId), 'reward_id');
    checkUnique(bundle.questTemplates.map((q) => q.templateId), 'template_id');
    checkUnique(bundle.islands.map((i) => i.islandId), 'island_id');
    checkUnique(bundle.stories.map((s) => s.storyId), 'story_id');
    checkUnique(
      bundle.stories
          .where((s) => s.storybookPage != null)
          .map((s) => s.storybookPage!.pageId),
      'storybook_page.page_id',
    );
    if (bundle.forge != null) {
      checkUnique(bundle.forge!.recipes.map((r) => r.recipeId), 'recipe_id');
    }
    if (bundle.shop != null) {
      checkUnique(bundle.shop!.items.map((i) => i.shopItemId), 'shop_item_id');
    }
  }

  void _validateCrossReferences(
    ParsedPackBundle bundle, {
    required List<PackDependencyView> dependencyPacks,
  }) {
    final unitIds = <String>{
      for (final unit in bundle.curriculum.units) unit.unitId,
      for (final dep in dependencyPacks)
        for (final unit in dep.units) unit.unitId,
    };
    final kpIds = <String>{
      for (final unit in bundle.curriculum.units)
        for (final kp in unit.knowledgePoints) kp.kpId,
      for (final dep in dependencyPacks)
        for (final kp in dep.knowledgePoints) kp.kpId,
    };
    final materialIds = <String>{
      for (final m in bundle.materials) m.materialId,
      for (final dep in dependencyPacks)
        for (final m in dep.materials) m.materialId,
    };
    final questionIds = <String>{
      for (final q in bundle.questions) q.questionId,
      for (final dep in dependencyPacks)
        for (final q in dep.questions) q.questionId,
    };
    final dungeonIds = <String>{
      for (final d in bundle.dungeons) d.dungeonId,
      for (final dep in dependencyPacks)
        for (final d in dep.dungeons) d.dungeonId,
    };
    final videoIds = <String>{
      for (final v in bundle.videos) v.videoId,
      for (final dep in dependencyPacks)
        for (final v in dep.videos) v.videoId,
    };
    final companionIds = <String>{
      for (final c in bundle.companions) c.companionId,
      for (final dep in dependencyPacks)
        for (final c in dep.companions) c.companionId,
    };
    final rewardsById = <String, RewardItem>{
      for (final dep in dependencyPacks)
        for (final r in dep.rewards) r.rewardId: r,
      for (final r in bundle.rewards) r.rewardId: r,
    };
    final islandIds = <String>{
      for (final i in bundle.islands) i.islandId,
      for (final dep in dependencyPacks)
        for (final i in dep.islands) i.islandId,
    };
    final storyIds = <String>{
      for (final s in bundle.stories) s.storyId,
      for (final dep in dependencyPacks)
        for (final s in dep.stories) s.storyId,
    };

    // 1. Curriculum prerequisites & soft_prerequisites
    for (final unit in bundle.curriculum.units) {
      for (final kp in unit.knowledgePoints) {
        for (final pre in kp.prerequisites) {
          if (!kpIds.contains(pre)) {
            throw PackFormatException(
              'KnowledgePoint "${kp.kpId}" references unknown prerequisite kp_id "$pre"',
            );
          }
        }
        for (final soft in kp.softPrerequisites) {
          if (!kpIds.contains(soft)) {
            throw PackFormatException(
              'KnowledgePoint "${kp.kpId}" references unknown soft_prerequisite kp_id "$soft"',
            );
          }
        }
      }
    }

    // 2. Materials
    for (final mat in bundle.materials) {
      for (final kpId in mat.kpIds) {
        if (!kpIds.contains(kpId)) {
          throw PackFormatException(
            'Material "${mat.materialId}" references unknown kp_id "$kpId"',
          );
        }
      }
      for (final qId in mat.quickCheckQuestionIds) {
        if (!questionIds.contains(qId)) {
          throw PackFormatException(
            'Material "${mat.materialId}" references unknown quick_check_question_id "$qId"',
          );
        }
      }
      final relatedVideoId = mat.relatedVideoId;
      if (relatedVideoId != null && !videoIds.contains(relatedVideoId)) {
        throw PackFormatException(
          'Material "${mat.materialId}" references unknown related_video_id "$relatedVideoId"',
        );
      }
    }

    // 3. Questions
    for (final q in bundle.questions) {
      for (final kpId in q.kpIds) {
        if (!kpIds.contains(kpId)) {
          throw PackFormatException(
            'Question "${q.questionId}" references unknown kp_id "$kpId"',
          );
        }
      }
      for (final diag in q.errorDiagnosis) {
        final recMatId = diag.recommendedMaterialId;
        if (recMatId != null && !materialIds.contains(recMatId)) {
          throw PackFormatException(
            'Question "${q.questionId}" error_diagnosis references unknown recommended_material_id "$recMatId"',
          );
        }
      }
    }

    // 4. Dungeons
    for (final dungeon in bundle.dungeons) {
      final unitId = dungeon.unitId;
      if (unitId != null && !unitIds.contains(unitId)) {
        throw PackFormatException(
          'Dungeon "${dungeon.dungeonId}" references unknown unit_id "$unitId"',
        );
      }
      for (final kpId in dungeon.kpIds) {
        if (!kpIds.contains(kpId)) {
          throw PackFormatException(
            'Dungeon "${dungeon.dungeonId}" references unknown kp_id "$kpId"',
          );
        }
      }
      for (final reqId in dungeon.unlockRule.requiredDungeonIds) {
        if (!dungeonIds.contains(reqId)) {
          throw PackFormatException(
            'Dungeon "${dungeon.dungeonId}" references unknown required_dungeon_id "$reqId"',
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
      ]) {
        if (!rewardsById.containsKey(rewId)) {
          throw PackFormatException(
            'Dungeon "${dungeon.dungeonId}" references unknown reward_id "$rewId"',
          );
        }
      }
      for (final drop in dungeon.rewards.materialDrops) {
        final reward = rewardsById[drop.rewardId];
        if (reward == null) {
          throw PackFormatException(
            'Dungeon "${dungeon.dungeonId}" references unknown material drop reward_id "${drop.rewardId}"',
          );
        }
        if (reward.category != 'craft_material') {
          throw PackFormatException(
            'Dungeon "${dungeon.dungeonId}" material_drops "${drop.rewardId}" has category "${reward.category}", expected "craft_material"',
          );
        }
        if (drop.minQty > drop.maxQty) {
          throw PackFormatException(
            'Dungeon "${dungeon.dungeonId}" material_drops "${drop.rewardId}" has min_qty (${drop.minQty}) > max_qty (${drop.maxQty})',
          );
        }
      }
      final mapNode = dungeon.mapNode;
      if (mapNode != null) {
        if (!islandIds.contains(mapNode.islandId)) {
          throw PackFormatException(
            'Dungeon "${dungeon.dungeonId}" references unknown island_id "${mapNode.islandId}"',
          );
        }
        for (final connectedId in mapNode.connectedDungeonIds) {
          if (!dungeonIds.contains(connectedId)) {
            throw PackFormatException(
              'Dungeon "${dungeon.dungeonId}" references unknown connected_dungeon_id "$connectedId"',
            );
          }
        }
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

    // 5. Videos
    for (final video in bundle.videos) {
      for (final kpId in video.kpIds) {
        if (!kpIds.contains(kpId)) {
          throw PackFormatException(
            'Video "${video.videoId}" references unknown kp_id "$kpId"',
          );
        }
      }
      final hostId = video.styleGuide.hostCompanionId;
      if (!companionIds.contains(hostId)) {
        throw PackFormatException(
          'Video "${video.videoId}" references unknown host_companion_id "$hostId"',
        );
      }
      for (final scene in video.scenes) {
        final pauseQId = scene.pauseQuestionId;
        if (scene.beatType == 'pause_check' &&
            (pauseQId == null || pauseQId.trim().isEmpty)) {
          throw PackFormatException(
            'Video "${video.videoId}" scene "${scene.sceneId}" of type pause_check requires a pause_question_id',
          );
        }
        if (pauseQId != null && !questionIds.contains(pauseQId)) {
          throw PackFormatException(
            'Video "${video.videoId}" scene "${scene.sceneId}" references unknown pause_question_id "$pauseQId"',
          );
        }
      }
    }

    // 6. Gamification
    for (final companion in bundle.companions) {
      for (final snackId in companion.favoriteSnacks) {
        if (!rewardsById.containsKey(snackId)) {
          throw PackFormatException(
            'Companion "${companion.companionId}" references unknown favorite_snack reward_id "$snackId"',
          );
        }
      }
    }
    for (final qt in bundle.questTemplates) {
      final bonusId = qt.bonusRewardId;
      if (bonusId != null && !rewardsById.containsKey(bonusId)) {
        throw PackFormatException(
          'QuestTemplate "${qt.templateId}" references unknown bonus_reward_id "$bonusId"',
        );
      }
    }

    // 7. Stories
    for (final story in bundle.stories) {
      if (!islandIds.contains(story.islandId)) {
        throw PackFormatException(
          'Story "${story.storyId}" references unknown island_id "${story.islandId}"',
        );
      }
      final targetId = story.triggerTargetId;
      if (targetId != null && targetId.isNotEmpty) {
        final tt = story.triggerType;
        if (tt == 'unit_intro' && !unitIds.contains(targetId)) {
          throw PackFormatException(
            'Story "${story.storyId}" references unknown trigger_target_id unit "$targetId"',
          );
        } else if ((tt == 'onboarding_intro' ||
                tt == 'dungeon_pre' ||
                tt == 'dungeon_victory' ||
                tt == 'boss_victory') &&
            !dungeonIds.contains(targetId)) {
          throw PackFormatException(
            'Story "${story.storyId}" references unknown trigger_target_id dungeon "$targetId"',
          );
        } else if (tt == 'companion_bond' && !companionIds.contains(targetId)) {
          throw PackFormatException(
            'Story "${story.storyId}" references unknown trigger_target_id companion "$targetId"',
          );
        } else if (tt == 'mistake_cleared' &&
            !dungeonIds.contains(targetId) &&
            !unitIds.contains(targetId)) {
          throw PackFormatException(
            'Story "${story.storyId}" references unknown trigger_target_id "$targetId"',
          );
        }
      }
      for (final node in story.nodes) {
        if (node.speakerType == 'companion' &&
            node.speakerId != null &&
            !companionIds.contains(node.speakerId)) {
          throw PackFormatException(
            'Story "${story.storyId}" node "${node.nodeId}" references unknown companion speaker_id "${node.speakerId}"',
          );
        }
        for (final rewId in node.rewardIds) {
          if (!rewardsById.containsKey(rewId)) {
            throw PackFormatException(
              'Story "${story.storyId}" node "${node.nodeId}" references unknown reward_id "$rewId"',
            );
          }
        }
      }
    }

    // 8. Shop & Forge
    final forge = bundle.forge;
    if (forge != null) {
      for (final recipe in forge.recipes) {
        for (final ing in recipe.ingredients) {
          if (!rewardsById.containsKey(ing.rewardId)) {
            throw PackFormatException(
              'Forge recipe "${recipe.recipeId}" references unknown ingredient reward_id "${ing.rewardId}"',
            );
          }
        }
        final outReward = rewardsById[recipe.output.rewardId];
        if (outReward == null) {
          throw PackFormatException(
            'Forge recipe "${recipe.recipeId}" references unknown output reward_id "${recipe.output.rewardId}"',
          );
        }
        if (recipe.recipeType == 'upgrade') {
          if (outReward.category != 'equipment') {
            throw PackFormatException(
              'Upgrade recipe "${recipe.recipeId}" targets "${outReward.rewardId}" with category "${outReward.category}", expected "equipment"',
            );
          }
          final targetLevel = recipe.output.targetLevel;
          if (targetLevel == null || targetLevel < 2) {
            throw PackFormatException(
              'Upgrade recipe "${recipe.recipeId}" requires output.target_level >= 2',
            );
          }
          final maxLevel = outReward.equipmentConfig?.maxUpgradeLevel;
          if (maxLevel != null && targetLevel > maxLevel) {
            throw PackFormatException(
              'Upgrade recipe "${recipe.recipeId}" target_level=$targetLevel exceeds max_upgrade_level=$maxLevel',
            );
          }
        }
      }
    }

    final shop = bundle.shop;
    if (shop != null) {
      final localShopIds = <String>{};
      for (final item in shop.items) {
        localShopIds.add(item.shopItemId);
        if (!rewardsById.containsKey(item.rewardId)) {
          throw PackFormatException(
            'Shop item "${item.shopItemId}" references unknown reward_id "${item.rewardId}"',
          );
        }
      }
      for (final rot in shop.dailyRotationPool) {
        if (!localShopIds.contains(rot.shopItemId)) {
          throw PackFormatException(
            'Shop daily_rotation_pool references unknown shop_item_id "${rot.shopItemId}"',
          );
        }
      }
    }
  }

  /// Enforces contiguous video storyboard timelines starting at 0s, matching
  /// `target_duration_sec`, and respecting `max_on_screen_chars_per_scene`.
  void _validateVideoTimelines(ParsedPackBundle bundle) {
    for (final video in bundle.videos) {
      if (video.scenes.isEmpty) {
        throw PackFormatException(
          'Video "${video.videoId}" must define at least one scene',
        );
      }
      final seenSceneIds = <String>{};
      final maxChars = video.styleGuide.maxOnScreenCharsPerScene;
      var cursor = 0;

      for (final scene in video.scenes) {
        if (!seenSceneIds.add(scene.sceneId)) {
          throw PackFormatException(
            'Video "${video.videoId}" has duplicate scene_id "${scene.sceneId}"',
          );
        }
        if (scene.durationSec <= 0) {
          throw PackFormatException(
            'Video "${video.videoId}" scene "${scene.sceneId}" duration_sec must be > 0',
          );
        }
        if (scene.startSec != cursor) {
          throw PackFormatException(
            'Video "${video.videoId}" scene "${scene.sceneId}" timeline gap/mismatch: expected start_sec=$cursor, got ${scene.startSec}',
          );
        }
        if (scene.onScreenText.length > maxChars) {
          throw PackFormatException(
            'Video "${video.videoId}" scene "${scene.sceneId}" on_screen_text length ${scene.onScreenText.length} exceeds limit $maxChars',
          );
        }
        cursor = scene.startSec + scene.durationSec;
      }

      if (cursor != video.targetDurationSec) {
        throw PackFormatException(
          'Video "${video.videoId}" scene timeline ends at ${cursor}s, expected target_duration_sec=${video.targetDurationSec}s',
        );
      }
    }
  }

  /// Verifies every story chapter is a strict DAG with zero cycles reachable
  /// from `entry_node_id`, and that every reachable node can reach at least
  /// one `is_ending == true` terminal node (aligned with `story-checker.mjs`).
  void _validateStoryGraphs(ParsedPackBundle bundle) {
    for (final story in bundle.stories) {
      final nodeMap = <String, StoryNode>{};

      for (final node in story.nodes) {
        if (nodeMap.containsKey(node.nodeId)) {
          throw PackFormatException(
            'Story "${story.storyId}" defines duplicate node_id "${node.nodeId}"',
          );
        }
        nodeMap[node.nodeId] = node;

        final seenChoices = <String>{};
        for (final choice in node.choices) {
          if (!seenChoices.add(choice.choiceId)) {
            throw PackFormatException(
              'Story "${story.storyId}" node "${node.nodeId}" has duplicate choice_id "${choice.choiceId}"',
            );
          }
        }
      }

      List<String> outgoingTargets(StoryNode node) {
        final targets = <String>[];
        if (node.nextNodeId != null && node.nextNodeId!.isNotEmpty) {
          targets.add(node.nextNodeId!);
        }
        for (final choice in node.choices) {
          if (choice.nextNodeId.isNotEmpty) {
            targets.add(choice.nextNodeId);
          }
        }
        return targets;
      }

      for (final node in story.nodes) {
        final targets = outgoingTargets(node);
        if (node.isEnding && targets.isNotEmpty) {
          throw PackFormatException(
            'Story "${story.storyId}" ending node "${node.nodeId}" must not define next_node_id or choices',
          );
        }
        for (final targetId in targets) {
          if (!nodeMap.containsKey(targetId)) {
            throw PackFormatException(
              'Story "${story.storyId}" node "${node.nodeId}" references missing target node "$targetId"',
            );
          }
        }
      }

      if (!nodeMap.containsKey(story.entryNodeId)) {
        throw PackFormatException(
          'Story "${story.storyId}" entry_node_id "${story.entryNodeId}" does not exist',
        );
      }

      // 3-color DFS from entryNodeId: 0=unvisited, 1=visiting, 2=visited.
      final color = <String, int>{};
      final reachable = <String>{};

      void dfs(String currentId) {
        color[currentId] = 1;
        reachable.add(currentId);
        final node = nodeMap[currentId]!;
        for (final targetId in outgoingTargets(node)) {
          final targetColor = color[targetId] ?? 0;
          if (targetColor == 1) {
            throw PackFormatException(
              'Story "${story.storyId}" contains a cycle from "$currentId" back to "$targetId"',
            );
          }
          if (targetColor == 0) {
            dfs(targetId);
          }
        }
        color[currentId] = 2;
      }

      dfs(story.entryNodeId);

      // Reverse BFS: every reachable node must have a path to an is_ending node.
      final reverseAdj = <String, List<String>>{
        for (final nid in reachable) nid: <String>[],
      };
      final queue = <String>[];
      final canReachEnding = <String>{};

      for (final nid in reachable) {
        final node = nodeMap[nid]!;
        if (node.isEnding) {
          canReachEnding.add(nid);
          queue.add(nid);
        }
        for (final targetId in outgoingTargets(node)) {
          if (reachable.contains(targetId)) {
            reverseAdj[targetId]!.add(nid);
          }
        }
      }

      var head = 0;
      while (head < queue.length) {
        final curr = queue[head++];
        for (final prev in reverseAdj[curr]!) {
          if (canReachEnding.add(prev)) {
            queue.add(prev);
          }
        }
      }

      for (final nid in reachable) {
        if (!canReachEnding.contains(nid)) {
          throw PackFormatException(
            'Story "${story.storyId}" reachable node "$nid" cannot reach any is_ending=true node',
          );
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
