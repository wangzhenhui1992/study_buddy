import 'package:collection/collection.dart';

import '../domain/pack_models/pack_models.dart';
import 'pack_asset_source.dart';
import 'pack_parser.dart';

/// Immutable, in-memory indexed representation of a fully validated content pack.
class LoadedContentPack {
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
      islands: bundle.islands,
      islandsById:
          Map<String, IslandDefinition>.unmodifiable(<String, IslandDefinition>{
        for (final island in bundle.islands) island.islandId: island,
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
    );
  }

  final String packRoot;
  final String checksum;
  final PackManifest manifest;
  final CurriculumDocument curriculum;

  final List<CurriculumUnit> units;
  final Map<String, CurriculumUnit> unitsById;
  final List<KnowledgePoint> knowledgePoints;
  final Map<String, KnowledgePoint> knowledgePointsById;
  final List<LearningMaterial> materials;
  final Map<String, LearningMaterial> materialsById;
  final List<QuestionItem> questions;
  final Map<String, QuestionItem> questionsById;
  final List<Dungeon> dungeons;
  final Map<String, Dungeon> dungeonsById;
  final List<VideoLesson> videos;
  final Map<String, VideoLesson> videosById;
  final List<GrowthStage> growthStages;
  final List<CompanionDefinition> companions;
  final Map<String, CompanionDefinition> companionsById;
  final List<RewardItem> rewards;
  final Map<String, RewardItem> rewardsById;
  final List<QuestTemplate> questTemplates;
  final Map<String, QuestTemplate> questTemplatesById;
  final List<IslandDefinition> islands;
  final Map<String, IslandDefinition> islandsById;
  final List<StoryChapter> stories;
  final Map<String, StoryChapter> storiesById;
  final Map<String, StorybookPage> storybookPagesById;
  final ForgeConfig? forge;
  final Map<String, ForgeRecipe> forgeRecipesById;
  final ShopConfig? shop;
  final Map<String, ShopItem> shopItemsById;

  String get packId => manifest.packId;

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

  String resolvePackAssetPath(String relativeAssetPath) {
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
    final loaded = await loadFromSource(_assetSource);
    _cachedPack = loaded;
    return loaded;
  }

  Future<LoadedContentPack> loadFromSource(PackAssetSource source) async {
    final parsed = await _parser.parseFromSource(source);
    return LoadedContentPack.fromParsed(parsed);
  }
}
