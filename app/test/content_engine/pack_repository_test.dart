import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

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

    test('blocks commercial/ad inducement wording and L1/L2 spoiler text',
        () async {
      for (final badPhrase in <String>[
        '点击这里立即充值解锁全部题目',
        '开通VIP会员即可跳过关卡',
        '看广告解锁宝箱奖励',
        '参与抽奖盲盒赢装备',
      ]) {
        final files = loadStarterPackFilesFromDisk();
        final storiesJson =
            jsonDecode(files['stories/g1s1-starter-stories.json']!)
                as Map<String, dynamic>;
        final stories = storiesJson['stories'] as List<dynamic>;
        final firstNode =
            ((stories.first as Map<String, dynamic>)['nodes'] as List<dynamic>)
                .first as Map<String, dynamic>;
        firstNode['text'] = badPhrase;
        files['stories/g1s1-starter-stories.json'] = jsonEncode(storiesJson);

        final repo = PackRepository(assetSource: MemoryPackAssetSource(files));
        await expectLater(
          repo.loadBuiltinPack(),
          throwsA(isA<PackSecurityException>()),
          reason: 'Commercial wording "$badPhrase" must be blocked',
        );
      }

      // L1 hint text directly spoiling answer even when reveals_final_answer is false.
      final spoilerFiles = loadStarterPackFilesFromDisk();
      final qJson =
          jsonDecode(spoilerFiles['questions/g1s1-starter-questions.json']!)
              as Map<String, dynamic>;
      final hints = ((qJson['questions'] as List<dynamic>).first
          as Map<String, dynamic>)['hint_ladder'] as List<dynamic>;
      (hints.first as Map<String, dynamic>)['reveals_final_answer'] = false;
      (hints.first as Map<String, dynamic>)['text'] = '别想啦，正确答案就是 B！';
      spoilerFiles['questions/g1s1-starter-questions.json'] = jsonEncode(qJson);

      final spoilerRepo =
          PackRepository(assetSource: MemoryPackAssetSource(spoilerFiles));
      await expectLater(
        spoilerRepo.loadBuiltinPack(),
        throwsA(isA<PackSecurityException>()),
      );
    });

    test(
        'blocks story cycle, unreachable ending, broken video timeline, and missing ready asset',
        () async {
      // 1. Story cycle
      final cycleFiles = loadStarterPackFilesFromDisk();
      final storiesJson =
          jsonDecode(cycleFiles['stories/g1s1-starter-stories.json']!)
              as Map<String, dynamic>;
      final openStory = (storiesJson['stories'] as List<dynamic>).first
          as Map<String, dynamic>;
      final nodes = openStory['nodes'] as List<dynamic>;
      // Make open_03a loop back to open_02
      (nodes[2] as Map<String, dynamic>)['next_node_id'] = 'open_02';
      cycleFiles['stories/g1s1-starter-stories.json'] = jsonEncode(storiesJson);
      await expectLater(
        PackRepository(assetSource: MemoryPackAssetSource(cycleFiles))
            .loadBuiltinPack(),
        throwsA(
          isA<PackFormatException>().having(
            (e) => e.message,
            'message',
            contains('cycle'),
          ),
        ),
      );

      // 2. Story node that cannot reach any is_ending=true node
      final deadEndFiles = loadStarterPackFilesFromDisk();
      final deadEndStoriesJson =
          jsonDecode(deadEndFiles['stories/g1s1-starter-stories.json']!)
              as Map<String, dynamic>;
      final openStory2 = (deadEndStoriesJson['stories'] as List<dynamic>).first
          as Map<String, dynamic>;
      final nodes2 = openStory2['nodes'] as List<dynamic>;
      (nodes2.last as Map<String, dynamic>)['is_ending'] = false;
      deadEndFiles['stories/g1s1-starter-stories.json'] =
          jsonEncode(deadEndStoriesJson);
      await expectLater(
        PackRepository(assetSource: MemoryPackAssetSource(deadEndFiles))
            .loadBuiltinPack(),
        throwsA(
          isA<PackFormatException>().having(
            (e) => e.message,
            'message',
            contains('is_ending'),
          ),
        ),
      );

      // 3. Video timeline discontinuity (gap in start_sec)
      final badTimelineFiles = loadStarterPackFilesFromDisk();
      final vidJson =
          jsonDecode(badTimelineFiles['videos/g1s1-math-u1-add10-video.json']!)
              as Map<String, dynamic>;
      final scenes = ((vidJson['videos'] as List<dynamic>).first
          as Map<String, dynamic>)['scenes'] as List<dynamic>;
      (scenes[1] as Map<String, dynamic>)['start_sec'] = 25;
      badTimelineFiles['videos/g1s1-math-u1-add10-video.json'] =
          jsonEncode(vidJson);
      await expectLater(
        PackRepository(assetSource: MemoryPackAssetSource(badTimelineFiles))
            .loadBuiltinPack(),
        throwsA(
          isA<PackFormatException>().having(
            (e) => e.message,
            'message',
            contains('timeline'),
          ),
        ),
      );

      // 4. Asset marked status="ready" missing from source
      final missingAssetFiles = loadStarterPackFilesFromDisk();
      final readyStoriesJson =
          jsonDecode(missingAssetFiles['stories/g1s1-starter-stories.json']!)
              as Map<String, dynamic>;
      final bg = ((readyStoriesJson['islands'] as List<dynamic>).first
          as Map<String, dynamic>)['background_visual'] as Map<String, dynamic>;
      bg['status'] = 'ready';
      missingAssetFiles['stories/g1s1-starter-stories.json'] =
          jsonEncode(readyStoriesJson);
      await expectLater(
        PackRepository(assetSource: MemoryPackAssetSource(missingAssetFiles))
            .loadBuiltinPack(),
        throwsA(
          isA<PackFormatException>().having(
            (e) => e.message,
            'message',
            contains('status="ready"'),
          ),
        ),
      );

      // 5. Same pack passes once the ready asset bytes actually exist!
      final withReadyBytes = MemoryPackAssetSource(
        missingAssetFiles,
        binaryFiles: <String, Uint8List>{
          'assets/images/island_g1_acorn_forest.webp':
              Uint8List.fromList(<int>[0x52, 0x49, 0x46, 0x46]),
        },
      );
      final loadedWithReady =
          await PackRepository(assetSource: withReadyBytes).loadBuiltinPack();
      expect(loadedWithReady.islands, hasLength(1));
    });

    test(
        'parses cross-pack dependencies, supports DirectoryPackAssetSource, merges packs, and blocks ID conflicts',
        () async {
      final builtin = await PackRepository(
        assetSource: FlutterPackAssetSource(),
      ).loadBuiltinPack();

      final extFiles = _buildGrade2ExternalPackFiles();

      // Without declaring builtin in dependencyPacks -> fails with missing dependency.
      await expectLater(
        PackRepository().loadFromSource(
          MemoryPackAssetSource(extFiles),
          packSource: 'external_sbp',
        ),
        throwsA(
          isA<PackFormatException>().having(
            (e) => e.message,
            'message',
            contains('sh-2026-g1s1-starter'),
          ),
        ),
      );

      // Write external pack to a real temporary directory and load via DirectoryPackAssetSource.
      final tempDir = Directory.systemTemp.createTempSync('ext_pack_dir_');
      addTearDown(() {
        if (tempDir.existsSync()) {
          tempDir.deleteSync(recursive: true);
        }
      });
      for (final entry in extFiles.entries) {
        final file = File('${tempDir.path}/${entry.key}');
        file.parent.createSync(recursive: true);
        file.writeAsStringSync(entry.value);
      }
      final readyImg = File('${tempDir.path}/assets/images/island_g2.webp');
      readyImg.parent.createSync(recursive: true);
      readyImg.writeAsBytesSync(<int>[1, 2, 3, 4]);

      final dirSource = DirectoryPackAssetSource(directoryPath: tempDir.path);
      expect(await dirSource.exists('assets/images/island_g2.webp'), isTrue);
      expect(
        await dirSource.readBytes('assets/images/island_g2.webp'),
        equals(<int>[1, 2, 3, 4]),
      );
      expect(
        () => dirSource.resolveAssetKey('../escape.txt'),
        throwsArgumentError,
      );

      final extPack = await PackRepository().loadFromSource(
        dirSource,
        dependencyPacks: <PackDependencyView>[builtin],
        packSource: 'external_sbp',
      );
      expect(extPack.packId, 'sh-2026-g2s1-ext');
      expect(extPack.primaryLocation.kind, PackLocationKind.localDirectory);

      // Merge builtin + external into unified multi-pack index.
      final merged = LoadedContentPack.merge(
        builtin,
        <LoadedContentPack>[extPack],
      );
      expect(
        merged.packIds,
        <String>['sh-2026-g1s1-starter', 'sh-2026-g2s1-ext'],
      );
      expect(merged.units, hasLength(builtin.units.length + 1));
      expect(merged.dungeons, hasLength(builtin.dungeons.length + 1));
      expect(merged.videos, hasLength(builtin.videos.length + 1));
      expect(merged.questions, hasLength(builtin.questions.length + 1));
      expect(
        merged.allIslands.map((i) => i.islandId).toList(),
        <String>['isl.g1.acorn_forest', 'isl.g2.windmill_valley'],
      );

      // Verify entity-level PackLocation provenance resolution.
      final builtinLoc =
          merged.locationForVideo('vid.g1s1.math.u01_add10_story');
      final extLoc = merged.locationForVideo('vid.g2s1.math.u01_mul_story');
      expect(builtinLoc?.kind, PackLocationKind.builtinAsset);
      expect(builtinLoc?.packId, 'sh-2026-g1s1-starter');
      expect(extLoc?.kind, PackLocationKind.localDirectory);
      expect(extLoc?.packId, 'sh-2026-g2s1-ext');
      expect(
        merged.ownerPackIdForEntity('dng.g2s1.math.u01_windmill_run'),
        'sh-2026-g2s1-ext',
      );

      // Conflicting dungeon_id across packs must be rejected by merge.
      final conflictFiles = _buildGrade2ExternalPackFiles(
        packId: 'sh-2026-g2s1-conflict',
        dungeonId: 'dng.g1s1.math.u01_forest_bridge',
      );
      final conflictPack = await PackRepository().loadFromSource(
        MemoryPackAssetSource(
          conflictFiles,
          binaryFiles: <String, Uint8List>{
            'assets/images/island_g2.webp': Uint8List.fromList(<int>[1, 2, 3]),
          },
          rootPath: 'memory://conflict',
        ),
        dependencyPacks: <PackDependencyView>[builtin],
        packSource: 'external_sbp',
      );
      expect(
        () => LoadedContentPack.merge(
          builtin,
          <LoadedContentPack>[conflictPack],
        ),
        throwsA(
          isA<PackMergeConflictException>()
              .having((e) => e.entityType, 'entityType', 'dungeon_id')
              .having(
                (e) => e.entityId,
                'entityId',
                'dng.g1s1.math.u01_forest_bridge',
              ),
        ),
      );
    });
  });
}

Map<String, String> _buildGrade2ExternalPackFiles({
  String packId = 'sh-2026-g2s1-ext',
  String dungeonId = 'dng.g2s1.math.u01_windmill_run',
}) {
  return <String, String>{
    'pack.manifest.json': jsonEncode(<String, dynamic>{
      'schema_version': '1.0',
      'pack_id': packId,
      'title': '沪教版 2026 二年级上册风车谷扩展包',
      'description': '覆盖二年级上册表内乘法入门与风车谷岛冒险。',
      'version': '1.0.0',
      'curriculum_system': 'shanghai_54',
      'edition_year': 2026,
      'grades': <int>[2],
      'semesters': <String>['s1'],
      'subjects': <String>['math'],
      'textbook_editions': <Map<String, dynamic>>[
        <String, dynamic>{
          'subject': 'math',
          'publisher': '上海教育出版社',
          'textbook_variant': 'hujiao_2024rev',
        },
      ],
      'files': <String, dynamic>{
        'curriculum': 'curriculum.json',
        'materials': <String>[],
        'questions': <String>['questions/g2s1-questions.json'],
        'dungeons': <String>['dungeons/g2s1-dungeons.json'],
        'videos': <String>['videos/g2s1-videos.json'],
        'gamification': <String>[],
        'stories': <String>['stories/g2s1-stories.json'],
        'shop_forge': <String>[],
      },
      'dependencies': <String>['sh-2026-g1s1-starter'],
      'safety_declaration': <String, dynamic>{
        'offline_only': true,
        'no_external_urls': true,
        'no_ads_or_iap': true,
        'age_band': '6-8',
      },
      'authors': <String>['study-buddy-test'],
      'updated_at': '2026-12-30',
    }),
    'curriculum.json': jsonEncode(<String, dynamic>{
      'schema_version': '1.0',
      'pack_id': packId,
      'curriculum_system': 'shanghai_54',
      'edition_year': 2026,
      'units': <Map<String, dynamic>>[
        <String, dynamic>{
          'unit_id': 'sh54.g2.s1.math.u01',
          'grade': 2,
          'semester': 's1',
          'subject': 'math',
          'order': 1,
          'title': '乘法的初步认识',
          'textbook_variant': 'hujiao_2024rev',
          'theme_story': '风车谷转转乐',
          'estimated_minutes': 12,
          'knowledge_points': <Map<String, dynamic>>[
            <String, dynamic>{
              'kp_id': 'sh54.g2.s1.math.u01.kp01',
              'order': 1,
              'title': '几个几相加与乘法',
              'kid_friendly_title': '风车叶子数一数',
              'summary': '把相同的数连加写成乘法算式。',
              'learning_objectives': <String>['认识乘法意义'],
              'prerequisites': <String>['sh54.g1.s1.math.u01.kp02'],
              'target_scenarios': <String>['preview', 'consolidation'],
              'mastery_criteria': <String, dynamic>{
                'min_accuracy': 0.8,
                'min_attempts': 3,
                'recommended_review_days': <int>[1, 3, 7],
              },
              'tags': <String>['math', '乘法'],
            },
          ],
        },
      ],
    }),
    'questions/g2s1-questions.json': jsonEncode(<String, dynamic>{
      'schema_version': '1.0',
      'pack_id': packId,
      'questions': <Map<String, dynamic>>[
        <String, dynamic>{
          'question_id': 'q.g2s1.math.u01_kp01_001',
          'kp_ids': <String>['sh54.g2.s1.math.u01.kp01'],
          'grade': 2,
          'semester': 's1',
          'subject': 'math',
          'scenarios': <String>['consolidation', 'preview'],
          'gameplay_type': 'single_choice_visual',
          'difficulty': 1,
          'cognitive_level': 'understand',
          'estimated_seconds': 25,
          'prompt': <String, dynamic>{
            'text': '3 个 2 相加，一共有多少？',
            'voice_script': <String, dynamic>{
              'text': '3 个 2 相加，一共有多少呢？',
              'locale': 'zh-CN',
              'speed': 'slow',
              'audio_status': 'tts_only',
            },
          },
          'interaction': <String, dynamic>{
            'options': <Map<String, dynamic>>[
              <String, dynamic>{'id': 'A', 'label': '5'},
              <String, dynamic>{'id': 'B', 'label': '6'},
              <String, dynamic>{'id': 'C', 'label': '8'},
            ],
          },
          'answer': <String, dynamic>{
            'value': 'B',
            'explanation_for_kid': '2 + 2 + 2 = 6，也就是 3 × 2 = 6。',
            'explanation_voice': <String, dynamic>{
              'text': '二加二再加二等于六，三乘二等于六。',
              'locale': 'zh-CN',
              'speed': 'slow',
              'audio_status': 'tts_only',
            },
          },
          'hint_ladder': <Map<String, dynamic>>[
            <String, dynamic>{
              'level': 1,
              'kind': 'direction',
              'text': '试着把 3 个 2 两个两个地数一遍吧！',
              'voice_script': <String, dynamic>{
                'text': '试着两个两个地数三组哦。',
                'locale': 'zh-CN',
                'speed': 'slow',
                'audio_status': 'tts_only',
              },
              'reveals_final_answer': false,
            },
          ],
          'error_diagnosis': <Map<String, dynamic>>[
            <String, dynamic>{
              'error_tag': 'add_instead_of_multiply',
              'misconception': '把 3 和 2 直接相加得到 5',
              'kid_feedback': '是 3 个 2 连加，不是 3 加 2 哦！',
              'remediation_tip': '用画圈分组的方法区分 3+2 与 3×2。',
            },
          ],
          'rewards': <String, dynamic>{'base_xp': 20, 'mastery_weight': 1.0},
          'tags': <String>['乘法'],
        },
      ],
    }),
    'dungeons/g2s1-dungeons.json': jsonEncode(<String, dynamic>{
      'schema_version': '1.0',
      'pack_id': packId,
      'dungeons': <Map<String, dynamic>>[
        <String, dynamic>{
          'dungeon_id': dungeonId,
          'dungeon_type': 'subject_stage',
          'title': '风车谷转转桥',
          'story_theme': '点亮风车叶片的乘法魔法',
          'grade': 2,
          'semester': 's1',
          'subject': 'math',
          'unit_id': 'sh54.g2.s1.math.u01',
          'kp_ids': <String>['sh54.g2.s1.math.u01.kp01'],
          'unlock_rule': <String, dynamic>{'mode': 'always_open'},
          'recommended_minutes': 5,
          'video_ids': <String>['vid.g2s1.math.u01_mul_story'],
          'challenge_source': <String, dynamic>{
            'mode': 'fixed_list',
            'question_ids': <String>['q.g2s1.math.u01_kp01_001'],
          },
          'star_rules': <String, dynamic>{
            'one_star_min_accuracy': 0.5,
            'two_star_min_accuracy': 0.75,
            'three_star_min_accuracy': 0.9,
            'hint_l1_penalty': false,
          },
          'rewards': <String, dynamic>{
            'first_clear_xp': 50,
            'repeat_clear_xp': 20,
            'stardust': 25,
            'guaranteed_drops': <String>['rew.pet_snack.honey_pinecone'],
            'material_drops': <Map<String, dynamic>>[
              <String, dynamic>{
                'reward_id': 'rew.mat.acorn_wood',
                'min_qty': 1,
                'max_qty': 2,
              },
            ],
          },
          'game_mode': <String, dynamic>{
            'kind': 'bridge_builder',
            'arena_theme': 'windmill_valley',
          },
          'map_node': <String, dynamic>{
            'island_id': 'isl.g2.windmill_valley',
            'x_pct': 36,
            'y_pct': 52,
          },
          'companion_dialogue': <String, dynamic>{
            'intro': <String, dynamic>{
              'text': '欢迎来到风车谷，一起转动乘法风车吧！',
              'locale': 'zh-CN',
              'audio_status': 'tts_only',
            },
            'mid_cheer': <String, dynamic>{
              'text': '风车转得真欢快！',
              'locale': 'zh-CN',
              'audio_status': 'tts_only',
            },
            'victory': <String, dynamic>{
              'text': '太棒啦，风车谷被点亮了！',
              'locale': 'zh-CN',
              'audio_status': 'tts_only',
            },
            'gentle_retry': <String, dynamic>{
              'text': '别着急，再分组数一次！',
              'locale': 'zh-CN',
              'audio_status': 'tts_only',
            },
          },
        },
      ],
    }),
    'videos/g2s1-videos.json': jsonEncode(<String, dynamic>{
      'schema_version': '1.0',
      'pack_id': packId,
      'videos': <Map<String, dynamic>>[
        <String, dynamic>{
          'video_id': 'vid.g2s1.math.u01_mul_story',
          'title': '米粒的风车乘法微课',
          'grade': 2,
          'semester': 's1',
          'subject': 'math',
          'kp_ids': <String>['sh54.g2.s1.math.u01.kp01'],
          'scenarios': <String>['preview'],
          'production_status': 'storyboard_ready',
          'target_duration_sec': 40,
          'aspect_ratio': '16:9',
          'style_guide': <String, dynamic>{
            'art_style': '温暖绘本风',
            'host_companion_id': 'cmp.mili_fox',
            'voice_persona': '温柔姐姐音',
            'max_on_screen_chars_per_scene': 18,
          },
          'media_output': <String, dynamic>{
            'video_path': 'assets/video/vid_g2s1_mul.mp4',
            'poster_path': 'assets/images/island_g2.webp',
            'subtitle_vtt_path': 'assets/subtitles/vid_g2s1_mul.vtt',
            'encoding_profile': <String, dynamic>{
              'codec': 'h264',
              'audio_codec': 'aac',
              'resolution': '1280x720',
              'fps': 30,
              'max_size_mb': 10,
            },
          },
          'fallback_slideshow_ready': true,
          'scenes': <Map<String, dynamic>>[
            <String, dynamic>{
              'scene_id': 'sc01',
              'beat_type': 'hook',
              'start_sec': 0,
              'duration_sec': 20,
              'on_screen_text': '相同加数用乘法',
              'narration': <String, dynamic>{
                'text': '三个二连加，可以写成三乘二哦！',
                'locale': 'zh-CN',
                'audio_status': 'tts_only',
              },
              'visual_direction': '三组风车叶片闪闪发光',
              'image_generation_prompt': 'Warm storybook windmill valley',
              'companion_expression': 'curious',
            },
            <String, dynamic>{
              'scene_id': 'sc02',
              'beat_type': 'pause_check',
              'start_sec': 20,
              'duration_sec': 20,
              'on_screen_text': '暂停试一试！',
              'narration': <String, dynamic>{
                'text': '现在暂停一下，算算 3 个 2 一共是多少吧！',
                'locale': 'zh-CN',
                'audio_status': 'tts_only',
              },
              'visual_direction': '米粒举着问号木牌',
              'image_generation_prompt': 'Cute fox holding question sign',
              'companion_expression': 'encourage',
              'pause_question_id': 'q.g2s1.math.u01_kp01_001',
            },
          ],
        },
      ],
    }),
    'stories/g2s1-stories.json': jsonEncode(<String, dynamic>{
      'schema_version': '1.0',
      'pack_id': packId,
      'islands': <Map<String, dynamic>>[
        <String, dynamic>{
          'island_id': 'isl.g2.windmill_valley',
          'grade': 2,
          'title': '风车谷岛',
          'subtitle': '二年级乘法与童话风车山谷',
          'theme_color': '#5AA9E6',
          'background_visual': <String, dynamic>{
            'path': 'assets/images/island_g2.webp',
            'alt_text': '晴朗的风车谷岛地图',
            'status': 'ready',
          },
          'districts': <Map<String, dynamic>>[
            <String, dynamic>{
              'district_id': 'windmill_math',
              'name': '乘法风车坡',
              'subject': 'math',
              'description': '一起探索乘法的奥秘！',
            },
          ],
        },
      ],
      'stories': <Map<String, dynamic>>[],
    }),
  };
}
