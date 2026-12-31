import 'dart:convert';

import 'package:collection/collection.dart';

import '../domain/pack_models/pack_models.dart';
import 'pack_asset_source.dart';
import 'pack_parser.dart';

/// Thrown by [LoadedContentPack.merge] when two different content packs declare
/// the same pack ID or colliding entity ID.
class PackMergeConflictException extends PackFormatException {
  const PackMergeConflictException({
    required this.entityType,
    required this.entityId,
    required this.existingPackId,
    required this.conflictingPackId,
  }) : super(
          'Cross-pack $entityType conflict for "$entityId": already defined in "$existingPackId", duplicated in "$conflictingPackId"',
        );

  final String entityType;
  final String entityId;
  final String existingPackId;
  final String conflictingPackId;
}

/// Immutable, in-memory indexed representation of a single or multi-pack merged
/// content catalog.
class LoadedContentPack implements PackDependencyView {
  LoadedContentPack._({
    required this.packRoot,
    required this.checksum,
    required this.manifest,
    required this.curriculum,
    required this.units,
    required this.unitsById,
    required this.knowledgePoints,
    required this.knowledgePointsById,
    required this.materials,
    required this.materialsById,
    required this.questions,
    required this.questionsById,
    required this.dungeons,
    required this.dungeonsById,
    required this.videos,
    required this.videosById,
    required this.growthStages,
    required this.companions,
    required this.companionsById,
    required this.rewards,
    required this.rewardsById,
    required this.questTemplates,
    required this.questTemplatesById,
    required this.islands,
    required this.islandsById,
    required this.stories,
    required this.storiesById,
    required this.storybookPagesById,
    required this.forge,
    required this.forgeRecipesById,
    required this.shop,
    required this.shopItemsById,
    required this.packIds,
    required this.manifestsByPackId,
    required this.packLocationsByPackId,
    required this.ownerPackIdByEntityId,
  });

  factory LoadedContentPack.fromParsed(ParsedPackBundle bundle) {
    final units = bundle.curriculum.units;
    final kps = List<KnowledgePoint>.unmodifiable(<KnowledgePoint>[
      for (final unit in units) ...unit.knowledgePoints,
    ]);
    final pagesById = <String, StorybookPage>{
      for (final story in bundle.stories)
        if (story.storybookPage != null)
          story.storybookPage!.pageId: story.storybookPage!,
    };
    final sortedIslands = List<IslandDefinition>.from(bundle.islands)
      ..sort((a, b) {
        final byGrade = a.grade.compareTo(b.grade);
        return byGrade != 0 ? byGrade : a.islandId.compareTo(b.islandId);
      });

    final pId = bundle.manifest.packId;
    final location = bundle.location ??
        PackLocation(
          packId: pId,
          kind: PackLocationKind.builtinAsset,
          rootPath: bundle.packRoot,
          source: 'builtin',
          assetSource: FlutterPackAssetSource(rootPath: bundle.packRoot),
        );

    final ownerMap = <String, String>{};
    for (final unit in units) {
      ownerMap[unit.unitId] = pId;
      for (final kp in unit.knowledgePoints) {
        ownerMap[kp.kpId] = pId;
      }
    }
    for (final mat in bundle.materials) {
      ownerMap[mat.materialId] = pId;
    }
    for (final q in bundle.questions) {
      ownerMap[q.questionId] = pId;
    }
    for (final d in bundle.dungeons) {
      ownerMap[d.dungeonId] = pId;
    }
    for (final v in bundle.videos) {
      ownerMap[v.videoId] = pId;
    }
    for (final c in bundle.companions) {
      ownerMap[c.companionId] = pId;
    }
    for (final r in bundle.rewards) {
      ownerMap[r.rewardId] = pId;
    }
    for (final qt in bundle.questTemplates) {
      ownerMap[qt.templateId] = pId;
    }
    for (final island in sortedIslands) {
      ownerMap[island.islandId] = pId;
    }
    for (final story in bundle.stories) {
      ownerMap[story.storyId] = pId;
      if (story.storybookPage != null) {
        ownerMap[story.storybookPage!.pageId] = pId;
      }
    }
    if (bundle.forge != null) {
      for (final recipe in bundle.forge!.recipes) {
        ownerMap[recipe.recipeId] = pId;
      }
    }
    if (bundle.shop != null) {
      for (final item in bundle.shop!.items) {
        ownerMap[item.shopItemId] = pId;
      }
    }

    return LoadedContentPack._(
      packRoot: bundle.packRoot,
      checksum: bundle.checksum,
      manifest: bundle.manifest,
      curriculum: bundle.curriculum,
      units: units,
      unitsById: Map<String, CurriculumUnit>.unmodifiable(<String, CurriculumUnit>{
        for (final unit in units) unit.unitId: unit,
      }),
      knowledgePoints: kps,
      knowledgePointsById:
          Map<String, KnowledgePoint>.unmodifiable(<String, KnowledgePoint>{
        for (final kp in kps) kp.kpId: kp,
      }),
      materials: bundle.materials,
      materialsById:
          Map<String, LearningMaterial>.unmodifiable(<String, LearningMaterial>{
        for (final mat in bundle.materials) mat.materialId: mat,
      }),
      questions: bundle.questions,
      questionsById:
          Map<String, QuestionItem>.unmodifiable(<String, QuestionItem>{
        for (final q in bundle.questions) q.questionId: q,
      }),
      dungeons: bundle.dungeons,
      dungeonsById: Map<String, Dungeon>.unmodifiable(<String, Dungeon>{
        for (final d in bundle.dungeons) d.dungeonId: d,
      }),
      videos: bundle.videos,
      videosById: Map<String, VideoLesson>.unmodifiable(<String, VideoLesson>{
        for (final v in bundle.videos) v.videoId: v,
      }),
      growthStages: bundle.growthStages,
      companions: bundle.companions,
      companionsById: Map<String, CompanionDefinition>.unmodifiable(
        <String, CompanionDefinition>{
          for (final c in bundle.companions) c.companionId: c,
        },
      ),
      rewards: bundle.rewards,
      rewardsById: Map<String, RewardItem>.unmodifiable(<String, RewardItem>{
        for (final r in bundle.rewards) r.rewardId: r,
      }),
      questTemplates: bundle.questTemplates,
      questTemplatesById:
          Map<String, QuestTemplate>.unmodifiable(<String, QuestTemplate>{
        for (final qt in bundle.questTemplates) qt.templateId: qt,
      }),
      islands: List<IslandDefinition>.unmodifiable(sortedIslands),
      islandsById:
          Map<String, IslandDefinition>.unmodifiable(<String, IslandDefinition>{
        for (final island in sortedIslands) island.islandId: island,
      }),
      stories: bundle.stories,
      storiesById: Map<String, StoryChapter>.unmodifiable(<String, StoryChapter>{
        for (final story in bundle.stories) story.storyId: story,
      }),
      storybookPagesById: Map<String, StorybookPage>.unmodifiable(pagesById),
      forge: bundle.forge,
      forgeRecipesById:
          Map<String, ForgeRecipe>.unmodifiable(<String, ForgeRecipe>{
        if (bundle.forge != null)
          for (final r in bundle.forge!.recipes) r.recipeId: r,
      }),
      shop: bundle.shop,
      shopItemsById: Map<String, ShopItem>.unmodifiable(<String, ShopItem>{
        if (bundle.shop != null)
          for (final item in bundle.shop!.items) item.shopItemId: item,
      }),
      packIds: List<String>.unmodifiable(<String>[pId]),
      manifestsByPackId: Map<String, PackManifest>.unmodifiable(
        <String, PackManifest>{pId: bundle.manifest},
      ),
      packLocationsByPackId: Map<String, PackLocation>.unmodifiable(
        <String, PackLocation>{pId: location},
      ),
      ownerPackIdByEntityId: Map<String, String>.unmodifiable(ownerMap),
    );
  }

  /// Deterministically merges [base] (typically the built-in starter pack) with
  /// zero or more validated external packs into a single read-only runtime index.
  ///
  /// Rejects duplicate `packId`s, unsatisfied `manifest.dependencies`, and any
  /// entity ID collision across distinct packs by throwing
  /// [PackMergeConflictException] (a subclass of [PackFormatException]).
  static LoadedContentPack merge(
    LoadedContentPack base,
    List<LoadedContentPack> externals,
  ) {
    if (externals.isEmpty) {
      return base;
    }

    final allPacks = <LoadedContentPack>[base, ...externals];
    final packIds = <String>[];
    final manifestsByPackId = <String, PackManifest>{};
    final packLocationsByPackId = <String, PackLocation>{};
    final ownerPackIdByEntityId = <String, String>{};

    for (final pack in allPacks) {
      for (final pId in pack.packIds) {
        if (manifestsByPackId.containsKey(pId)) {
          throw PackMergeConflictException(
            entityType: 'pack_id',
            entityId: pId,
            existingPackId: pId,
            conflictingPackId: pack.packId,
          );
        }
        packIds.add(pId);
        manifestsByPackId[pId] = pack.manifestsByPackId[pId]!;
        final loc = pack.packLocationsByPackId[pId];
        if (loc != null) {
          packLocationsByPackId[pId] = loc;
        }
      }
    }

    // Verify every pack's declared dependencies exist in the merged set.
    final visiting = <String>{};
    final resolved = <String>{};
    void checkDependencies(PackManifest manifest) {
      if (resolved.contains(manifest.packId)) return;
      if (!visiting.add(manifest.packId)) {
        throw PackFormatException(
          '内容包「${manifest.packId}」存在循环依赖。',
          sourceFile: 'pack.manifest.json',
        );
      }
      for (final dep in manifest.dependencies) {
        if (!manifestsByPackId.containsKey(dep)) {
          throw PackFormatException(
            'Pack "${manifest.packId}" requires missing dependency pack "$dep"',
            sourceFile: 'pack.manifest.json',
          );
        }
        checkDependencies(manifestsByPackId[dep]!);
      }
      visiting.remove(manifest.packId);
      resolved.add(manifest.packId);
    }
    manifestsByPackId.values.forEach(checkDependencies);

    void mergeMap<T>({
      required Map<String, T> target,
      required List<T> targetList,
      required Iterable<T> items,
      required String Function(T) idOf,
      required String entityType,
      required LoadedContentPack sourcePack,
    }) {
      for (final item in items) {
        final id = idOf(item);
        final owner = sourcePack.ownerPackIdByEntityId[id] ?? sourcePack.packId;
        if (target.containsKey(id)) {
          throw PackMergeConflictException(
            entityType: entityType,
            entityId: id,
            existingPackId: ownerPackIdByEntityId[id] ?? base.packId,
            conflictingPackId: owner,
          );
        }
        target[id] = item;
        targetList.add(item);
        ownerPackIdByEntityId[id] = owner;
      }
    }

    final units = <CurriculumUnit>[];
    final unitsById = <String, CurriculumUnit>{};
    final knowledgePoints = <KnowledgePoint>[];
    final knowledgePointsById = <String, KnowledgePoint>{};
    final materials = <LearningMaterial>[];
    final materialsById = <String, LearningMaterial>{};
    final questions = <QuestionItem>[];
    final questionsById = <String, QuestionItem>{};
    final dungeons = <Dungeon>[];
    final dungeonsById = <String, Dungeon>{};
    final videos = <VideoLesson>[];
    final videosById = <String, VideoLesson>{};
    final growthStagesById = <String, GrowthStage>{};
    final companions = <CompanionDefinition>[];
    final companionsById = <String, CompanionDefinition>{};
    final rewards = <RewardItem>[];
    final rewardsById = <String, RewardItem>{};
    final questTemplates = <QuestTemplate>[];
    final questTemplatesById = <String, QuestTemplate>{};
    final islands = <IslandDefinition>[];
    final islandsById = <String, IslandDefinition>{};
    final stories = <StoryChapter>[];
    final storiesById = <String, StoryChapter>{};
    final storybookPagesById = <String, StorybookPage>{};
    final forgeRecipes = <ForgeRecipe>[];
    final forgeRecipesById = <String, ForgeRecipe>{};
    final shopItems = <ShopItem>[];
    final shopItemsById = <String, ShopItem>{};
    final rotationPool = <DailyRotationEntry>[];

    ForgeConfig? baseForgeMeta;
    ShopConfig? baseShopMeta;

    for (final pack in allPacks) {
      mergeMap(
        target: unitsById,
        targetList: units,
        items: pack.units,
        idOf: (u) => u.unitId,
        entityType: 'unit_id',
        sourcePack: pack,
      );
      mergeMap(
        target: knowledgePointsById,
        targetList: knowledgePoints,
        items: pack.knowledgePoints,
        idOf: (k) => k.kpId,
        entityType: 'kp_id',
        sourcePack: pack,
      );
      mergeMap(
        target: materialsById,
        targetList: materials,
        items: pack.materials,
        idOf: (m) => m.materialId,
        entityType: 'material_id',
        sourcePack: pack,
      );
      mergeMap(
        target: questionsById,
        targetList: questions,
        items: pack.questions,
        idOf: (q) => q.questionId,
        entityType: 'question_id',
        sourcePack: pack,
      );
      mergeMap(
        target: dungeonsById,
        targetList: dungeons,
        items: pack.dungeons,
        idOf: (d) => d.dungeonId,
        entityType: 'dungeon_id',
        sourcePack: pack,
      );
      mergeMap(
        target: videosById,
        targetList: videos,
        items: pack.videos,
        idOf: (v) => v.videoId,
        entityType: 'video_id',
        sourcePack: pack,
      );
      // Growth stages are shared global milestones; base stage definitions take
      // precedence while external packs may append higher-level stages.
      for (final stage in pack.growthStages) {
        growthStagesById.putIfAbsent(stage.stageId, () => stage);
      }
      mergeMap(
        target: companionsById,
        targetList: companions,
        items: pack.companions,
        idOf: (c) => c.companionId,
        entityType: 'companion_id',
        sourcePack: pack,
      );
      mergeMap(
        target: rewardsById,
        targetList: rewards,
        items: pack.rewards,
        idOf: (r) => r.rewardId,
        entityType: 'reward_id',
        sourcePack: pack,
      );
      mergeMap(
        target: questTemplatesById,
        targetList: questTemplates,
        items: pack.questTemplates,
        idOf: (qt) => qt.templateId,
        entityType: 'template_id',
        sourcePack: pack,
      );
      mergeMap(
        target: islandsById,
        targetList: islands,
        items: pack.islands,
        idOf: (i) => i.islandId,
        entityType: 'island_id',
        sourcePack: pack,
      );
      mergeMap(
        target: storiesById,
        targetList: stories,
        items: pack.stories,
        idOf: (s) => s.storyId,
        entityType: 'story_id',
        sourcePack: pack,
      );
      for (final entry in pack.storybookPagesById.entries) {
        final pageId = entry.key;
        final owner = pack.ownerPackIdByEntityId[pageId] ?? pack.packId;
        if (storybookPagesById.containsKey(pageId)) {
          throw PackMergeConflictException(
            entityType: 'storybook_page.page_id',
            entityId: pageId,
            existingPackId: ownerPackIdByEntityId[pageId] ?? base.packId,
            conflictingPackId: owner,
          );
        }
        storybookPagesById[pageId] = entry.value;
        ownerPackIdByEntityId[pageId] = owner;
      }

      final packForge = pack.forge;
      if (packForge != null) {
        baseForgeMeta ??= packForge;
        mergeMap(
          target: forgeRecipesById,
          targetList: forgeRecipes,
          items: packForge.recipes,
          idOf: (r) => r.recipeId,
          entityType: 'recipe_id',
          sourcePack: pack,
        );
      }

      final packShop = pack.shop;
      if (packShop != null) {
        baseShopMeta ??= packShop;
        mergeMap(
          target: shopItemsById,
          targetList: shopItems,
          items: packShop.items,
          idOf: (i) => i.shopItemId,
          entityType: 'shop_item_id',
          sourcePack: pack,
        );
        rotationPool.addAll(packShop.dailyRotationPool);
      }
    }

    islands.sort((a, b) {
      final byGrade = a.grade.compareTo(b.grade);
      return byGrade != 0 ? byGrade : a.islandId.compareTo(b.islandId);
    });
    final sortedGrowthStages = growthStagesById.values.toList()
      ..sort((a, b) {
        final byMin = a.minLevel.compareTo(b.minLevel);
        return byMin != 0 ? byMin : a.stageId.compareTo(b.stageId);
      });

    final mergedForge = baseForgeMeta == null
        ? null
        : ForgeConfig(
            npcName: baseForgeMeta.npcName,
            npcVisual: baseForgeMeta.npcVisual,
            greetingVoice: baseForgeMeta.greetingVoice,
            hammerTaps: baseForgeMeta.hammerTaps,
            recipes: List<ForgeRecipe>.unmodifiable(forgeRecipes),
          );

    final mergedShop = baseShopMeta == null
        ? null
        : ShopConfig(
            npcName: baseShopMeta.npcName,
            npcVisual: baseShopMeta.npcVisual,
            greetingVoice: baseShopMeta.greetingVoice,
            antiMonetizationDeclaration:
                baseShopMeta.antiMonetizationDeclaration,
            items: List<ShopItem>.unmodifiable(shopItems),
            dailyRotationPool:
                List<DailyRotationEntry>.unmodifiable(rotationPool),
          );

    final mergedCurriculum = CurriculumDocument(
      schemaVersion: base.curriculum.schemaVersion,
      packId: base.curriculum.packId,
      curriculumSystem: base.curriculum.curriculumSystem,
      editionYear: base.curriculum.editionYear,
      units: List<CurriculumUnit>.unmodifiable(units),
    );

    final mergedChecksum = _computeMergedChecksum(
      allPacks.map((p) => '${p.packId}@${p.manifest.version}:${p.checksum}'),
    );

    return LoadedContentPack._(
      packRoot: base.packRoot,
      checksum: mergedChecksum,
      manifest: base.manifest,
      curriculum: mergedCurriculum,
      units: List<CurriculumUnit>.unmodifiable(units),
      unitsById: Map<String, CurriculumUnit>.unmodifiable(unitsById),
      knowledgePoints: List<KnowledgePoint>.unmodifiable(knowledgePoints),
      knowledgePointsById:
          Map<String, KnowledgePoint>.unmodifiable(knowledgePointsById),
      materials: List<LearningMaterial>.unmodifiable(materials),
      materialsById: Map<String, LearningMaterial>.unmodifiable(materialsById),
      questions: List<QuestionItem>.unmodifiable(questions),
      questionsById: Map<String, QuestionItem>.unmodifiable(questionsById),
      dungeons: List<Dungeon>.unmodifiable(dungeons),
      dungeonsById: Map<String, Dungeon>.unmodifiable(dungeonsById),
      videos: List<VideoLesson>.unmodifiable(videos),
      videosById: Map<String, VideoLesson>.unmodifiable(videosById),
      growthStages: List<GrowthStage>.unmodifiable(sortedGrowthStages),
      companions: List<CompanionDefinition>.unmodifiable(companions),
      companionsById:
          Map<String, CompanionDefinition>.unmodifiable(companionsById),
      rewards: List<RewardItem>.unmodifiable(rewards),
      rewardsById: Map<String, RewardItem>.unmodifiable(rewardsById),
      questTemplates: List<QuestTemplate>.unmodifiable(questTemplates),
      questTemplatesById:
          Map<String, QuestTemplate>.unmodifiable(questTemplatesById),
      islands: List<IslandDefinition>.unmodifiable(islands),
      islandsById: Map<String, IslandDefinition>.unmodifiable(islandsById),
      stories: List<StoryChapter>.unmodifiable(stories),
      storiesById: Map<String, StoryChapter>.unmodifiable(storiesById),
      storybookPagesById:
          Map<String, StorybookPage>.unmodifiable(storybookPagesById),
      forge: mergedForge,
      forgeRecipesById:
          Map<String, ForgeRecipe>.unmodifiable(forgeRecipesById),
      shop: mergedShop,
      shopItemsById: Map<String, ShopItem>.unmodifiable(shopItemsById),
      packIds: List<String>.unmodifiable(packIds),
      manifestsByPackId: Map<String, PackManifest>.unmodifiable(manifestsByPackId),
      packLocationsByPackId:
          Map<String, PackLocation>.unmodifiable(packLocationsByPackId),
      ownerPackIdByEntityId:
          Map<String, String>.unmodifiable(ownerPackIdByEntityId),
    );
  }

  final String packRoot;
  final String checksum;
  final PackManifest manifest;
  final CurriculumDocument curriculum;

  @override
  final List<CurriculumUnit> units;
  final Map<String, CurriculumUnit> unitsById;
  @override
  final List<KnowledgePoint> knowledgePoints;
  final Map<String, KnowledgePoint> knowledgePointsById;
  @override
  final List<LearningMaterial> materials;
  final Map<String, LearningMaterial> materialsById;
  @override
  final List<QuestionItem> questions;
  final Map<String, QuestionItem> questionsById;
  @override
  final List<Dungeon> dungeons;
  final Map<String, Dungeon> dungeonsById;
  @override
  final List<VideoLesson> videos;
  final Map<String, VideoLesson> videosById;
  final List<GrowthStage> growthStages;
  @override
  final List<CompanionDefinition> companions;
  final Map<String, CompanionDefinition> companionsById;
  @override
  final List<RewardItem> rewards;
  final Map<String, RewardItem> rewardsById;
  @override
  final List<QuestTemplate> questTemplates;
  final Map<String, QuestTemplate> questTemplatesById;
  @override
  final List<IslandDefinition> islands;
  final Map<String, IslandDefinition> islandsById;
  @override
  final List<StoryChapter> stories;
  final Map<String, StoryChapter> storiesById;
  final Map<String, StorybookPage> storybookPagesById;
  @override
  final ForgeConfig? forge;
  final Map<String, ForgeRecipe> forgeRecipesById;
  @override
  final ShopConfig? shop;
  final Map<String, ShopItem> shopItemsById;

  /// Ordered list of all pack IDs present in this index (builtin base first).
  final List<String> packIds;

  /// Manifest map keyed by `packId` for all merged packs.
  final Map<String, PackManifest> manifestsByPackId;

  /// Asset storage location map keyed by `packId` for transparent multi-source
  /// artwork, audio, subtitle, and offline MP4 video loading.
  final Map<String, PackLocation> packLocationsByPackId;

  /// Provenance map from any entity ID (unit, kp, material, question, dungeon,
  /// video, companion, reward, quest template, island, story, storybook page,
  /// forge recipe, shop item) to its owning `packId`.
  final Map<String, String> ownerPackIdByEntityId;

  @override
  String get packId => manifest.packId;

  @override
  List<String> get providedPackIds => packIds;

  /// All islands sorted deterministically by `grade` ascending then `islandId`.
  List<IslandDefinition> get allIslands => islands;

  /// Primary (built-in base) pack location.
  PackLocation get primaryLocation => packLocationsByPackId[packId]!;

  /// Returns the [PackLocation] for [targetPackId], or `null` if not loaded.
  PackLocation? locationForPack(String targetPackId) =>
      packLocationsByPackId[targetPackId];

  /// Returns the owning `packId` for [entityId], or `null` if unknown.
  String? ownerPackIdForEntity(String entityId) =>
      ownerPackIdByEntityId[entityId];

  /// Resolves the [PackLocation] of the pack that defines [entityId], or `null`
  /// if [entityId] does not exist in this index.
  PackLocation? locationForEntity(String entityId) {
    final ownerId = ownerPackIdByEntityId[entityId];
    if (ownerId == null) {
      return null;
    }
    return packLocationsByPackId[ownerId];
  }

  PackLocation? locationForVideo(String videoId) => locationForEntity(videoId);
  PackLocation? locationForDungeon(String dungeonId) =>
      locationForEntity(dungeonId);
  PackLocation? locationForStory(String storyId) => locationForEntity(storyId);
  PackLocation? locationForMaterial(String materialId) =>
      locationForEntity(materialId);
  PackLocation? locationForQuestion(String questionId) =>
      locationForEntity(questionId);
  PackLocation? locationForReward(String rewardId) =>
      locationForEntity(rewardId);
  PackLocation? locationForCompanion(String companionId) =>
      locationForEntity(companionId);
  PackLocation? locationForIsland(String islandId) =>
      locationForEntity(islandId);

  List<CompanionDefinition> get starterCompanions =>
      List<CompanionDefinition>.unmodifiable(
        companions.where((c) => c.starterAvailable),
      );

  /// Resolves the ordered fixed [QuestionItem] list for a dungeon.
  List<QuestionItem> questionsForDungeon(String dungeonId) {
    final dungeon = dungeonsById[dungeonId];
    if (dungeon == null) {
      return const <QuestionItem>[];
    }
    return List<QuestionItem>.unmodifiable(<QuestionItem>[
      for (final qId in dungeon.challengeSource.questionIds)
        if (questionsById[qId] != null) questionsById[qId]!,
    ]);
  }

  StoryChapter? beforeStoryForDungeon(String dungeonId) {
    final storyId = dungeonsById[dungeonId]?.storyTriggers?.beforeStoryId;
    return storyId == null ? null : storiesById[storyId];
  }

  StoryChapter? victoryStoryForDungeon(String dungeonId) {
    final storyId = dungeonsById[dungeonId]?.storyTriggers?.victoryStoryId;
    return storyId == null ? null : storiesById[storyId];
  }

  List<RewardItem> guaranteedDropItemsForDungeon(String dungeonId) {
    final dungeon = dungeonsById[dungeonId];
    if (dungeon == null) {
      return const <RewardItem>[];
    }
    return List<RewardItem>.unmodifiable(<RewardItem>[
      for (final id in dungeon.rewards.guaranteedDrops)
        if (rewardsById[id] != null) rewardsById[id]!,
    ]);
  }

  List<RewardItem> threeStarBonusItemsForDungeon(String dungeonId) {
    final dungeon = dungeonsById[dungeonId];
    if (dungeon == null) {
      return const <RewardItem>[];
    }
    return List<RewardItem>.unmodifiable(<RewardItem>[
      for (final id in dungeon.rewards.threeStarBonusDrops)
        if (rewardsById[id] != null) rewardsById[id]!,
    ]);
  }

  List<RewardItem> materialDropItemsForDungeon(String dungeonId) {
    final dungeon = dungeonsById[dungeonId];
    if (dungeon == null) {
      return const <RewardItem>[];
    }
    return List<RewardItem>.unmodifiable(<RewardItem>[
      for (final rule in dungeon.rewards.materialDrops)
        if (rewardsById[rule.rewardId] != null) rewardsById[rule.rewardId]!,
    ]);
  }

  List<Dungeon> dungeonsOnIsland(String islandId) {
    return List<Dungeon>.unmodifiable(
      dungeons.where((d) => d.mapNode?.islandId == islandId),
    );
  }

  IslandDefinition? islandForGrade(int grade) {
    return islands.firstWhereOrNull((i) => i.grade == grade) ??
        islands.firstOrNull;
  }

  StoryChapter? onboardingStory() {
    return stories.firstWhereOrNull((s) => s.triggerType == 'onboarding_intro');
  }

  List<StoryChapter> storiesByTrigger(String triggerType, {String? targetId}) {
    return List<StoryChapter>.unmodifiable(
      stories.where(
        (s) =>
            s.triggerType == triggerType &&
            (targetId == null || s.triggerTargetId == targetId),
      ),
    );
  }

  List<LearningMaterial> materialsForKp(String kpId) {
    return List<LearningMaterial>.unmodifiable(
      materials.where((m) => m.kpIds.contains(kpId)),
    );
  }

  List<VideoLesson> videosForKp(String kpId) {
    return List<VideoLesson>.unmodifiable(
      videos.where((v) => v.kpIds.contains(kpId)),
    );
  }

  String resolvePackAssetPath(
    String relativeAssetPath, {
    String? forEntityId,
    String? forPackId,
  }) {
    final loc = forPackId != null
        ? locationForPack(forPackId)
        : (forEntityId != null ? locationForEntity(forEntityId) : null);
    if (loc != null) {
      return loc.resolvePath(relativeAssetPath);
    }
    final clean = relativeAssetPath.startsWith('/')
        ? relativeAssetPath.substring(1)
        : relativeAssetPath;
    return '$packRoot/$clean';
  }
}

class PackRepository {
  PackRepository({
    PackAssetSource? assetSource,
    PackParser? parser,
  })  : _assetSource = assetSource ?? FlutterPackAssetSource(),
        _parser = parser ?? const PackParser();

  final PackAssetSource _assetSource;
  final PackParser _parser;

  LoadedContentPack? _cachedPack;

  LoadedContentPack? get cachedPack => _cachedPack;

  Future<LoadedContentPack> loadBuiltinPack({bool forceReload = false}) async {
    if (!forceReload && _cachedPack != null) {
      return _cachedPack!;
    }
    final loaded = await loadFromSource(
      _assetSource,
      packSource: 'builtin',
    );
    _cachedPack = loaded;
    return loaded;
  }

  Future<LoadedContentPack> loadFromSource(
    PackAssetSource source, {
    List<PackDependencyView> dependencyPacks = const <PackDependencyView>[],
    String packSource = 'builtin',
    bool verifyReadyAssets = true,
  }) async {
    final parsed = await _parser.parseFromSource(
      source,
      dependencyPacks: dependencyPacks,
      packSource: packSource,
      verifyReadyAssets: verifyReadyAssets,
    );
    return LoadedContentPack.fromParsed(parsed);
  }
}

String _computeMergedChecksum(Iterable<String> parts) {
  final bytes = utf8.encode(parts.join('|'));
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
