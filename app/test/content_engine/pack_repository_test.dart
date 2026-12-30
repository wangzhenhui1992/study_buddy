import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:study_buddy/content_engine/content_engine.dart';
import 'package:study_buddy/domain/pack_models/pack_models.dart';

Map<String, String> loadStarterPackFilesFromDisk() {
  final rootDir = Directory('assets/packs/sh-2026-g1s1-starter');
  expect(
    rootDir.existsSync(),
    isTrue,
    reason:
        'Synced starter pack must exist at app/assets/packs/sh-2026-g1s1-starter',
  );
  final files = <String, String>{};
  for (final entity in rootDir.listSync(recursive: true).whereType<File>()) {
    final relative = entity.path
        .substring(rootDir.path.length + 1)
        .replaceAll(r'\', '/');
    files[relative] = entity.readAsStringSync();
  }
  return files;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('PackRepository & PackSecurityGuard', () {
    test('loads real bundled sh-2026-g1s1-starter via FlutterPackAssetSource',
        () async {
      final repo = PackRepository(
        assetSource: FlutterPackAssetSource(),
      );

      final pack = await repo.loadBuiltinPack();
      expect(pack.packId, 'sh-2026-g1s1-starter');
      expect(pack.manifest.version, '1.0.0');
      expect(pack.manifest.editionYear, 2026);
      expect(pack.checksum, startsWith('fnv64:'));

      // Verify exact entity counts across all 9 starter pack JSON files.
      expect(pack.units, hasLength(4));
      expect(pack.knowledgePoints, hasLength(5));
      expect(pack.materials, hasLength(2));
      expect(pack.questions, hasLength(8));
      expect(pack.dungeons, hasLength(4));
      expect(pack.videos, hasLength(1));
      expect(pack.growthStages, hasLength(4));
      expect(pack.companions, hasLength(3));
      expect(pack.starterCompanions, hasLength(3));
      expect(pack.rewards, hasLength(19));
      expect(pack.questTemplates, hasLength(5));
      expect(pack.islands, hasLength(1));
      expect(pack.stories, hasLength(4));
      expect(pack.storybookPagesById, hasLength(3));
      expect(pack.forge, isNotNull);
      expect(pack.forge!.recipes, hasLength(5));
      expect(pack.shop, isNotNull);
      expect(pack.shop!.items, hasLength(9));
      expect(pack.shop!.dailyRotationPool, hasLength(4));

      // Verify caching returns the same instance.
      final cached = await repo.loadBuiltinPack();
      expect(identical(pack, cached), isTrue);
    });

    test('resolves cross-file dungeon, story, reward, and M2-M4 metadata',
        () async {
      final repo = PackRepository(
        assetSource: MemoryPackAssetSource(loadStarterPackFilesFromDisk()),
      );
      final pack = await repo.loadBuiltinPack();

      const bridgeId = 'dng.g1s1.math.u01_forest_bridge';
      final bridge = pack.dungeonsById[bridgeId];
      expect(bridge, isNotNull);
      expect(bridge!.gameMode?.kind, 'bridge_builder');
      expect(bridge.mapNode?.islandId, 'isl.g1.acorn_forest');
      expect(bridge.mapNode?.xPct, 28);
      expect(bridge.mapNode?.yPct, 55);

      final bridgeQuestions = pack.questionsForDungeon(bridgeId);
      expect(
        bridgeQuestions.map((q) => q.questionId).toList(),
        <String>[
          'q.g1s1.math.u01_kp01_001',
          'q.g1s1.math.u01_kp02_001',
          'q.g1s1.math.u01_kp02_003',
        ],
      );
      expect(
        bridgeQuestions.map((q) => q.gameplayType).toList(),
        <String>[
          'fill_blank_tiles',
          'single_choice_visual',
          'true_false_visual',
        ],
      );
      // Verify M2 hint_ladder & error_diagnosis preserved completely.
      expect(bridgeQuestions.first.hintLadder, hasLength(2));
      expect(bridgeQuestions.first.errorDiagnosis, hasLength(2));
      expect(
        bridgeQuestions.first.errorDiagnosis.first.recommendedMaterialId,
        'mat.g1s1.math.u01_add10_preview',
      );

      final beforeStory = pack.beforeStoryForDungeon(bridgeId);
      expect(beforeStory, isNotNull);
      expect(beforeStory!.storyId, 'sty.g1s1.forest_bridge_pre');
      expect(beforeStory.nodes, hasLength(2));

      final drops = pack.guaranteedDropItemsForDungeon(bridgeId);
      expect(
        drops.map((r) => r.rewardId),
        containsAll(<String>[
          'rew.pet_snack.honey_pinecone',
          'rew.badge.first_clear',
        ]),
      );
      final materialDrops = pack.materialDropItemsForDungeon(bridgeId);
      expect(
        materialDrops.map((r) => r.rewardId),
        containsAll(<String>['rew.mat.acorn_wood', 'rew.mat.star_ore']),
      );

      // Verify M3/M4 fields preserved: evolution stages, pet interactions, equipment, treehouse slots, videos.
      final mili = pack.companionsById['cmp.mili_fox']!;
      expect(mili.evolutionStages, hasLength(3));
      expect(mili.evolutionStages[1].minBondPoints, 100);
      expect(mili.petSkill?.skillCode, 'material_drop_boost');
      expect(mili.petInteractions?.petTap.text, isNotEmpty);

      final wand = pack.rewardsById['rew.equip.star_calc_wand']!;
      expect(wand.equipmentConfig?.slot, 'weapon_tool');
      expect(wand.equipmentConfig?.maxUpgradeLevel, 5);
      expect(wand.equipmentConfig?.statBonuses, hasLength(2));

      final lantern = pack.rewardsById['rew.room_decor.star_lantern']!;
      expect(lantern.treehouseSlot, 'wall_lantern');

      final video = pack.videosById['vid.g1s1.math.u01_add10_story']!;
      expect(video.scenes, hasLength(4));
      expect(video.scenes[2].pauseQuestionId, 'q.g1s1.math.u01_kp02_001');
      expect(video.scenes[0].companionExpression, CompanionExpression.curious);

      expect(pack.dungeonsOnIsland('isl.g1.acorn_forest'), hasLength(4));
      expect(pack.onboardingStory()?.storyId, 'sty.g1s1.acorn_opening');
    });

    test('blocks external URL in story text with PackSecurityException',
        () async {
      final files = loadStarterPackFilesFromDisk();
      final storiesJson =
          jsonDecode(files['stories/g1s1-starter-stories.json']!)
              as Map<String, dynamic>;
      final stories = storiesJson['stories'] as List<dynamic>;
      final firstNode =
          ((stories.first as Map<String, dynamic>)['nodes'] as List<dynamic>)
              .first as Map<String, dynamic>;
      firstNode['text'] = '快去访问 https://bad.example 看视频吧';
      files['stories/g1s1-starter-stories.json'] = jsonEncode(storiesJson);

      final repo = PackRepository(assetSource: MemoryPackAssetSource(files));
      await expectLater(
        repo.loadBuiltinPack(),
        throwsA(isA<PackSecurityException>()),
      );
    });

    test('blocks www. link in question prompt with PackSecurityException',
        () async {
      final files = loadStarterPackFilesFromDisk();
      final qJson = jsonDecode(files['questions/g1s1-starter-questions.json']!)
          as Map<String, dynamic>;
      final questions = qJson['questions'] as List<dynamic>;
      final prompt =
          (questions.first as Map<String, dynamic>)['prompt']
              as Map<String, dynamic>;
      prompt['text'] = '去 www.bad.example 查答案';
      files['questions/g1s1-starter-questions.json'] = jsonEncode(qJson);

      final repo = PackRepository(assetSource: MemoryPackAssetSource(files));
      await expectLater(
        repo.loadBuiltinPack(),
        throwsA(isA<PackSecurityException>()),
      );
    });

    test('blocks path traversal in visual asset path with PackSecurityException',
        () async {
      final files = loadStarterPackFilesFromDisk();
      final storiesJson =
          jsonDecode(files['stories/g1s1-starter-stories.json']!)
              as Map<String, dynamic>;
      final islands = storiesJson['islands'] as List<dynamic>;
      final bg = (islands.first as Map<String, dynamic>)['background_visual']
          as Map<String, dynamic>;
      bg['path'] = 'assets/../leak.webp';
      files['stories/g1s1-starter-stories.json'] = jsonEncode(storiesJson);

      final repo = PackRepository(assetSource: MemoryPackAssetSource(files));
      await expectLater(
        repo.loadBuiltinPack(),
        throwsA(isA<PackSecurityException>()),
      );
    });

    test('blocks forge recipe with guaranteed_success == false', () async {
      final files = loadStarterPackFilesFromDisk();
      final sfJson =
          jsonDecode(files['shop_forge/g1s1-starter-shop-forge.json']!)
              as Map<String, dynamic>;
      final recipes =
          (sfJson['forge'] as Map<String, dynamic>)['recipes'] as List<dynamic>;
      (recipes.first as Map<String, dynamic>)['guaranteed_success'] = false;
      files['shop_forge/g1s1-starter-shop-forge.json'] = jsonEncode(sfJson);

      final repo = PackRepository(assetSource: MemoryPackAssetSource(files));
      await expectLater(
        repo.loadBuiltinPack(),
        throwsA(
          isA<PackSecurityException>().having(
            (e) => e.fieldPath,
            'fieldPath',
            contains('guaranteed_success'),
          ),
        ),
      );
    });

    test('blocks shop item with non-stardust currency (e.g. cny)', () async {
      final files = loadStarterPackFilesFromDisk();
      final sfJson =
          jsonDecode(files['shop_forge/g1s1-starter-shop-forge.json']!)
              as Map<String, dynamic>;
      final items =
          (sfJson['shop'] as Map<String, dynamic>)['items'] as List<dynamic>;
      (items.first as Map<String, dynamic>)['currency'] = 'cny';
      files['shop_forge/g1s1-starter-shop-forge.json'] = jsonEncode(sfJson);

      final repo = PackRepository(assetSource: MemoryPackAssetSource(files));
      await expectLater(
        repo.loadBuiltinPack(),
        throwsA(
          isA<PackSecurityException>().having(
            (e) => e.fieldPath,
            'fieldPath',
            contains('currency'),
          ),
        ),
      );
    });

    test('blocks shop anti_monetization_declaration violation', () async {
      final files = loadStarterPackFilesFromDisk();
      final sfJson =
          jsonDecode(files['shop_forge/g1s1-starter-shop-forge.json']!)
              as Map<String, dynamic>;
      final decl = (sfJson['shop']
              as Map<String, dynamic>)['anti_monetization_declaration']
          as Map<String, dynamic>;
      decl['no_gacha_or_lootbox'] = false;
      files['shop_forge/g1s1-starter-shop-forge.json'] = jsonEncode(sfJson);

      final repo = PackRepository(assetSource: MemoryPackAssetSource(files));
      await expectLater(
        repo.loadBuiltinPack(),
        throwsA(isA<PackSecurityException>()),
      );
    });

    test('blocks L1/L2 hint revealing final answer and L1 star penalty',
        () async {
      final files1 = loadStarterPackFilesFromDisk();
      final qJson =
          jsonDecode(files1['questions/g1s1-starter-questions.json']!)
              as Map<String, dynamic>;
      final hints = ((qJson['questions'] as List<dynamic>).first
          as Map<String, dynamic>)['hint_ladder'] as List<dynamic>;
      (hints.first as Map<String, dynamic>)['reveals_final_answer'] = true;
      files1['questions/g1s1-starter-questions.json'] = jsonEncode(qJson);

      final repo1 = PackRepository(assetSource: MemoryPackAssetSource(files1));
      await expectLater(
        repo1.loadBuiltinPack(),
        throwsA(isA<PackSecurityException>()),
      );

      final files2 = loadStarterPackFilesFromDisk();
      final dJson = jsonDecode(files2['dungeons/g1s1-starter-dungeons.json']!)
          as Map<String, dynamic>;
      final starRules = ((dJson['dungeons'] as List<dynamic>).first
          as Map<String, dynamic>)['star_rules'] as Map<String, dynamic>;
      starRules['hint_l1_penalty'] = true;
      files2['dungeons/g1s1-starter-dungeons.json'] = jsonEncode(dJson);

      final repo2 = PackRepository(assetSource: MemoryPackAssetSource(files2));
      await expectLater(
        repo2.loadBuiltinPack(),
        throwsA(isA<PackSecurityException>()),
      );
    });
  });
}
