import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:study_buddy/content_engine/content_engine.dart';
import 'package:study_buddy/data/audio/audio_voice_service.dart';
import 'package:study_buddy/data/backup/backup_service_web.dart';
import 'package:study_buddy/data/db/app_database.dart';
import 'package:study_buddy/data/db/drift_repositories.dart';
import 'package:study_buddy/data/media/media.dart';
import 'package:study_buddy/data/packs/external_pack_store.dart';
import 'package:study_buddy/data/storage/web_local_game_store.dart';
import 'package:study_buddy/domain/models/models.dart';
import 'package:study_buddy/domain/quests/quests.dart';
import 'package:study_buddy/domain/repositories/repositories.dart';
import 'package:study_buddy/domain/sbp/sbp.dart';
import 'package:study_buddy/domain/video/video.dart';
import 'package:study_buddy/features/providers/providers.dart';

import '../features/test_harness.dart' show seedCompletedOnboardingProfile;

Map<String, String> _buildExtPackFiles({
  required String packId,
  required String version,
  required List<String> dependencies,
  required int grade,
  required String unitId,
  required String kpId,
  required String prerequisiteKpId,
  required String questionId,
  required String dungeonId,
  required String videoId,
  required String islandId,
  required String islandTitle,
  String? extraUnsafeText,
}) {
  return <String, String>{
    'pack.manifest.json': jsonEncode(<String, dynamic>{
      'schema_version': '1.0',
      'pack_id': packId,
      'title': '$islandTitle（v$version）',
      'description': extraUnsafeText ?? '上海小学 $grade 年级扩展内容包。',
      'version': version,
      'curriculum_system': 'shanghai_54',
      'edition_year': 2026,
      'grades': <int>[grade],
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
        'questions': <String>['questions/ext-questions.json'],
        'dungeons': <String>['dungeons/ext-dungeons.json'],
        'videos': <String>['videos/ext-videos.json'],
        'gamification': <String>[],
        'stories': <String>['stories/ext-stories.json'],
        'shop_forge': <String>[],
      },
      'dependencies': dependencies,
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
          'unit_id': unitId,
          'grade': grade,
          'semester': 's1',
          'subject': 'math',
          'order': 1,
          'title': '$islandTitle 数学单元 v$version',
          'textbook_variant': 'hujiao_2024rev',
          'theme_story': islandTitle,
          'estimated_minutes': 12,
          'knowledge_points': <Map<String, dynamic>>[
            <String, dynamic>{
              'kp_id': kpId,
              'order': 1,
              'title': '$islandTitle 知识点 v$version',
              'kid_friendly_title': '一起探索 $islandTitle',
              'summary': '扩展知识点概要',
              'learning_objectives': <String>['掌握扩展数学概念'],
              'prerequisites': <String>[prerequisiteKpId],
              'target_scenarios': <String>['preview', 'consolidation'],
              'mastery_criteria': <String, dynamic>{
                'min_accuracy': 0.8,
                'min_attempts': 3,
                'recommended_review_days': <int>[1, 3, 7],
              },
              'tags': <String>['math'],
            },
          ],
        },
      ],
    }),
    'questions/ext-questions.json': jsonEncode(<String, dynamic>{
      'schema_version': '1.0',
      'pack_id': packId,
      'questions': <Map<String, dynamic>>[
        <String, dynamic>{
          'question_id': questionId,
          'kp_ids': <String>[kpId],
          'grade': grade,
          'semester': 's1',
          'subject': 'math',
          'scenarios': <String>['preview', 'consolidation'],
          'gameplay_type': 'single_choice_visual',
          'difficulty': 1,
          'cognitive_level': 'understand',
          'estimated_seconds': 25,
          'prompt': <String, dynamic>{
            'text': '2 个 3 合起来一共是多少？',
            'voice_script': <String, dynamic>{
              'text': '二个三合起来一共是多少呢？',
              'locale': 'zh-CN',
              'audio_status': 'tts_only',
            },
          },
          'interaction': <String, dynamic>{
            'options': <Map<String, dynamic>>[
              <String, dynamic>{'id': 'A', 'label': '5'},
              <String, dynamic>{'id': 'B', 'label': '6'},
            ],
          },
          'answer': <String, dynamic>{
            'value': 'B',
            'explanation_for_kid': '3 + 3 = 6。',
            'explanation_voice': <String, dynamic>{
              'text': '三加三等于六。',
              'locale': 'zh-CN',
              'audio_status': 'tts_only',
            },
          },
          'hint_ladder': <Map<String, dynamic>>[
            <String, dynamic>{
              'level': 1,
              'kind': 'direction',
              'text': '试着把两组 3 个点子数在一起哦。',
              'voice_script': <String, dynamic>{
                'text': '试着把两组三个点子数在一起。',
                'locale': 'zh-CN',
                'audio_status': 'tts_only',
              },
              'reveals_final_answer': false,
            },
          ],
          'error_diagnosis': <Map<String, dynamic>>[
            <String, dynamic>{
              'error_tag': 'count_group_mixup',
              'misconception': '把 2 和 3 相加了',
              'kid_feedback': '注意是 2 个 3 连加哦！',
              'remediation_tip': '用画圆点的方式分组核对。',
            },
          ],
          'rewards': <String, dynamic>{'base_xp': 20, 'mastery_weight': 1.0},
          'tags': <String>['math'],
        },
      ],
    }),
    'dungeons/ext-dungeons.json': jsonEncode(<String, dynamic>{
      'schema_version': '1.0',
      'pack_id': packId,
      'dungeons': <Map<String, dynamic>>[
        <String, dynamic>{
          'dungeon_id': dungeonId,
          'dungeon_type': 'subject_stage',
          'title': '$islandTitle 挑战关 v$version',
          'story_theme': islandTitle,
          'grade': grade,
          'semester': 's1',
          'subject': 'math',
          'unit_id': unitId,
          'kp_ids': <String>[kpId],
          'unlock_rule': <String, dynamic>{'mode': 'always_open'},
          'recommended_minutes': 5,
          'video_ids': <String>[videoId],
          'challenge_source': <String, dynamic>{
            'mode': 'fixed_list',
            'question_ids': <String>[questionId],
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
          },
          'game_mode': <String, dynamic>{
            'kind': 'bridge_builder',
            'arena_theme': 'windmill_valley',
          },
          'map_node': <String, dynamic>{
            'island_id': islandId,
            'x_pct': 45,
            'y_pct': 50,
          },
          'companion_dialogue': <String, dynamic>{
            'intro': <String, dynamic>{
              'text': '欢迎来到扩展岛屿！',
              'locale': 'zh-CN',
              'audio_status': 'tts_only',
            },
            'mid_cheer': <String, dynamic>{
              'text': '真棒，继续加油！',
              'locale': 'zh-CN',
              'audio_status': 'tts_only',
            },
            'victory': <String, dynamic>{
              'text': '太厉害啦！',
              'locale': 'zh-CN',
              'audio_status': 'tts_only',
            },
            'gentle_retry': <String, dynamic>{
              'text': '再来试一次吧！',
              'locale': 'zh-CN',
              'audio_status': 'tts_only',
            },
          },
        },
      ],
    }),
    'videos/ext-videos.json': jsonEncode(<String, dynamic>{
      'schema_version': '1.0',
      'pack_id': packId,
      'videos': <Map<String, dynamic>>[
        <String, dynamic>{
          'video_id': videoId,
          'title': '$islandTitle 微课 v$version',
          'grade': grade,
          'semester': 's1',
          'subject': 'math',
          'kp_ids': <String>[kpId],
          'scenarios': <String>['preview'],
          'production_status': 'storyboard_ready',
          'target_duration_sec': 30,
          'aspect_ratio': '16:9',
          'style_guide': <String, dynamic>{
            'art_style': '温暖绘本风',
            'host_companion_id': 'cmp.mili_fox',
            'voice_persona': '温柔姐姐音',
            'max_on_screen_chars_per_scene': 20,
          },
          'media_output': <String, dynamic>{
            'video_path': 'assets/video/ext_vid.mp4',
            'poster_path': 'assets/images/ext_poster.webp',
            'subtitle_vtt_path': 'assets/subtitles/ext_vid.vtt',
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
              'duration_sec': 15,
              'on_screen_text': '欢迎来到新岛屿',
              'narration': <String, dynamic>{
                'text': '一起来看看今天的数学小故事吧！',
                'locale': 'zh-CN',
                'audio_status': 'tts_only',
              },
              'visual_direction': '阳光照耀岛屿',
              'image_generation_prompt': 'Warm island picture book',
              'companion_expression': 'curious',
            },
            <String, dynamic>{
              'scene_id': 'sc02',
              'beat_type': 'pause_check',
              'start_sec': 15,
              'duration_sec': 15,
              'on_screen_text': '暂停答一答！',
              'narration': <String, dynamic>{
                'text': '轮到你来算一算啦！',
                'locale': 'zh-CN',
                'audio_status': 'tts_only',
              },
              'visual_direction': '小狐狸微笑等待',
              'image_generation_prompt': 'Cute fox waiting',
              'companion_expression': 'encourage',
              'pause_question_id': questionId,
            },
          ],
        },
      ],
    }),
    'stories/ext-stories.json': jsonEncode(<String, dynamic>{
      'schema_version': '1.0',
      'pack_id': packId,
      'islands': <Map<String, dynamic>>[
        <String, dynamic>{
          'island_id': islandId,
          'grade': grade,
          'title': islandTitle,
          'subtitle': '$grade 年级冒险岛',
          'theme_color': '#5AA9E6',
          'background_visual': <String, dynamic>{
            'path': 'assets/images/ext_poster.webp',
            'alt_text': '$islandTitle 封面',
            'status': 'ready',
          },
          'districts': <Map<String, dynamic>>[
            <String, dynamic>{
              'district_id': 'dist_math',
              'name': '数学探索区',
              'subject': 'math',
              'description': '一起探索数学奥秘！',
            },
          ],
        },
      ],
      'stories': <Map<String, dynamic>>[],
    }),
  };
}

Uint8List _encodeExtSbp({
  required SbpArchiveCodec codec,
  required String packId,
  required String version,
  required List<String> dependencies,
  required int grade,
  required String unitId,
  required String kpId,
  required String prerequisiteKpId,
  required String questionId,
  required String dungeonId,
  required String videoId,
  required String islandId,
  required String islandTitle,
  List<int> posterBytes = const <int>[0x52, 0x49, 0x46, 0x46, 1, 2, 3],
  String? extraUnsafeText,
}) {
  final files = _buildExtPackFiles(
    packId: packId,
    version: version,
    dependencies: dependencies,
    grade: grade,
    unitId: unitId,
    kpId: kpId,
    prerequisiteKpId: prerequisiteKpId,
    questionId: questionId,
    dungeonId: dungeonId,
    videoId: videoId,
    islandId: islandId,
    islandTitle: islandTitle,
    extraUnsafeText: extraUnsafeText,
  );
  return codec
      .encodeSbpFromUtf8Files(
        packId: packId,
        packVersion: version,
        textFiles: files,
        binaryFiles: <String, Uint8List>{
          'assets/images/ext_poster.webp': Uint8List.fromList(posterBytes),
        },
      )
      .bytes;
}

Uint8List _extension(int grade, {
  List<String> dependencies = const ['sh-2026-g1s1-starter'],
  String prerequisite = 'sh54.g1.s1.math.u01.kp02',
  String kp = 'kp01',
}) => _encodeExtSbp(
  codec: const SbpArchiveCodec(),
  packId: 'sh-2026-grade$grade',
  version: '1.0.0',
  dependencies: dependencies,
  grade: grade,
  unitId: 'sh54.g$grade.s1.math.u01',
  kpId: 'sh54.g$grade.s1.math.u01.$kp',
  prerequisiteKpId: prerequisite,
  questionId: 'q.g${grade}s1.math.u01_001',
  dungeonId: 'dng.g${grade}s1.math.u01_ext',
  videoId: 'vid.g${grade}s1.math.u01_ext',
  islandId: 'isl.g$grade.ext',
  islandTitle: '探险岛$grade',
);

class _QuotaBackend extends InMemoryKeyValueBackend {
  String? blockedKey;

  @override
  void write(String key, String value) {
    if (key == blockedKey) throw StateError('Quota exceeded');
    super.write(key, value);
  }
}

typedef _StoreHarness = ({
  ExternalPackStore store,
  GameStorageBundle storage,
  Future<void> Function() tearDown,
  Future<ExternalPackStore> Function() reopenStore,
});

void _runDualPlatformExternalPackSuite(
  String label,
  Future<_StoreHarness> Function() createHarness,
) {
  group('ExternalPackStore contract [$label]', () {
    const codec = SbpArchiveCodec();
    late LoadedContentPack builtin;

    setUpAll(() async {
      builtin = await PackRepository(
        assetSource: FlutterPackAssetSource(),
      ).loadBuiltinPack();
    });

    test('only declared packs can supply cross-references', () async {
      final h = await createHarness();
      addTearDown(h.tearDown);
      await expectLater(h.store.importSbpBytes(
        bytes: _extension(2, dependencies: []),
        builtinPack: builtin,
        storage: h.storage,
      ), throwsA(isA<SbpPackException>()));
      expect(await h.storage.profiles.listInstalledPacks(), isEmpty);
    });

    test('upgrades cannot cause cycles or orphan dependent content', () async {
      final h = await createHarness();
      addTearDown(h.tearDown);
      Future<ExternalPackImportResult> install(Uint8List bytes) =>
        h.store.importSbpBytes(bytes: bytes, builtinPack: builtin, storage: h.storage);
      final original = await install(_extension(2));
      await install(_extension(3,
        dependencies: [builtin.packId, 'sh-2026-grade2'],
        prerequisite: 'sh54.g2.s1.math.u01.kp01',
      ));
      for (final invalid in [
        _extension(2, dependencies: [builtin.packId, 'sh-2026-grade3']),
        _extension(2, kp: 'kp02'),
      ]) {
        await expectLater(install(invalid), throwsA(isA<SbpPackException>()));
        final reload = await (await h.reopenStore()).loadInstalledExternalPacks(
          builtinPack: builtin, storage: h.storage,
        );
        expect(reload.loadedPacks, hasLength(2));
        expect(reload.summaries.firstWhere((s) => s.packId == original.packId).checksum,
          original.record.checksum);
      }
    });

    test(
        'installs, upgrades with lossless rollback on failure, persists across restart, guards builtin/dependencies, and uninstalls without losing progress',
        () async {
      final harness = await createHarness();
      addTearDown(harness.tearDown);

      final store = harness.store;
      final storage = harness.storage;

      // Seed builtin pack row.
      await storage.profiles.upsertInstalledPack(
        InstalledPackRecord(
          packId: builtin.packId,
          version: builtin.manifest.version,
          editionYear: builtin.manifest.editionYear,
          source: kBuiltinPackSource,
          checksum: builtin.checksum,
          installedAt: 1000,
        ),
      );

      // 1. Install ext-a v1.0.0 via fileGateway.
      final extAV1Bytes = _encodeExtSbp(
        codec: codec,
        packId: 'sh-2026-g2s1-ext',
        version: '1.0.0',
        dependencies: <String>['sh-2026-g1s1-starter'],
        grade: 2,
        unitId: 'sh54.g2.s1.math.u01',
        kpId: 'sh54.g2.s1.math.u01.kp01',
        prerequisiteKpId: 'sh54.g1.s1.math.u01.kp02',
        questionId: 'q.g2s1.math.u01_kp01_001',
        dungeonId: 'dng.g2s1.math.u01_windmill',
        videoId: 'vid.g2s1.math.u01_mul',
        islandId: 'isl.g2.windmill_valley',
        islandTitle: '风车谷岛',
        posterBytes: <int>[10, 20, 30, 40],
      );
      final savedFilePath = await store.fileGateway.writeSbpFile(
        fileName: 'sh-2026-g2s1-ext_v1.0.0.sbp',
        bytes: extAV1Bytes,
      );
      final inboxFiles = await store.listLocalSbpFiles();
      expect(inboxFiles, hasLength(1));
      expect(inboxFiles.first.fileName, 'sh-2026-g2s1-ext_v1.0.0.sbp');

      final installReceipt = await store.importSbpFile(
        filePath: savedFilePath,
        builtinPack: builtin,
        storage: storage,
        nowMs: 2000,
      );
      expect(installReceipt.packId, 'sh-2026-g2s1-ext');
      expect(installReceipt.version, '1.0.0');
      expect(installReceipt.wasUpgrade, isFalse);
      expect(installReceipt.islandCount, 1);
      expect(installReceipt.videoCount, 1);
      expect(
        await installReceipt.installedPack.primaryLocation
            .readBytes('assets/images/ext_poster.webp'),
        equals(<int>[10, 20, 30, 40]),
      );

      // Simulate cold restart with fresh store instance against same storage.
      final restartedStore = await harness.reopenStore();
      final mergedAfterRestart = await restartedStore.loadMergedContentPack(
        builtinPack: builtin,
        storage: storage,
      );
      expect(
        mergedAfterRestart.packIds,
        <String>['sh-2026-g1s1-starter', 'sh-2026-g2s1-ext'],
      );
      expect(
        mergedAfterRestart.dungeonsById['dng.g2s1.math.u01_windmill']?.title,
        contains('v1.0.0'),
      );
      expect(
        mergedAfterRestart.allIslands.map((i) => i.islandId).toList(),
        <String>['isl.g1.acorn_forest', 'isl.g2.windmill_valley'],
      );

      // 2. Simulate failed upgrade v1.0.0 -> v1.1.0 mid-swap -> MUST rollback cleanly to v1.0.0!
      final extAV2Bytes = _encodeExtSbp(
        codec: codec,
        packId: 'sh-2026-g2s1-ext',
        version: '1.1.0',
        dependencies: <String>['sh-2026-g1s1-starter'],
        grade: 2,
        unitId: 'sh54.g2.s1.math.u01',
        kpId: 'sh54.g2.s1.math.u01.kp01',
        prerequisiteKpId: 'sh54.g1.s1.math.u01.kp02',
        questionId: 'q.g2s1.math.u01_kp01_001',
        dungeonId: 'dng.g2s1.math.u01_windmill',
        videoId: 'vid.g2s1.math.u01_mul',
        islandId: 'isl.g2.windmill_valley',
        islandTitle: '风车谷岛',
        posterBytes: <int>[99, 88, 77, 66],
      );
      await expectLater(
        restartedStore.importSbpBytes(
          bytes: extAV2Bytes,
          builtinPack: builtin,
          storage: storage,
          nowMs: 3000,
          afterDiskSwapBeforeDbHook: () async {
            throw StateError('Simulated disk/DB failure during upgrade swap');
          },
        ),
        throwsA(
          isA<SbpPackException>()
              .having((e) => e.code, 'code', SbpFailureCode.installFailed)
              .having((e) => e.rolledBack, 'rolledBack', isTrue),
        ),
      );

      // Verify v1.0.0 files & DB row survived 100% untouched!
      final mergedAfterRollback = await restartedStore.loadMergedContentPack(
        builtinPack: builtin,
        storage: storage,
      );
      expect(
        mergedAfterRollback.manifestsByPackId['sh-2026-g2s1-ext']?.version,
        '1.0.0',
      );
      expect(
        await mergedAfterRollback
            .locationForPack('sh-2026-g2s1-ext')!
            .readBytes('assets/images/ext_poster.webp'),
        equals(<int>[10, 20, 30, 40]),
      );

      // 3. Real upgrade to v1.1.0 succeeds and persists.
      final upgradeReceipt = await restartedStore.importSbpBytes(
        bytes: extAV2Bytes,
        builtinPack: builtin,
        storage: storage,
        nowMs: 4000,
      );
      expect(upgradeReceipt.wasUpgrade, isTrue);
      expect(upgradeReceipt.previousVersion, '1.0.0');
      expect(upgradeReceipt.version, '1.1.0');

      final mergedV2 = await restartedStore.loadMergedContentPack(
        builtinPack: builtin,
        storage: storage,
      );
      expect(
        mergedV2.manifestsByPackId['sh-2026-g2s1-ext']?.version,
        '1.1.0',
      );
      expect(
        mergedV2.dungeonsById['dng.g2s1.math.u01_windmill']?.title,
        contains('v1.1.0'),
      );
      expect(
        await mergedV2
            .locationForPack('sh-2026-g2s1-ext')!
            .readBytes('assets/images/ext_poster.webp'),
        equals(<int>[99, 88, 77, 66]),
      );

      // 4. Builtin overwrite & uninstall protection.
      final fakeBuiltinOverwrite = _encodeExtSbp(
        codec: codec,
        packId: 'sh-2026-g1s1-starter',
        version: '9.9.9',
        dependencies: const <String>[],
        grade: 1,
        unitId: 'sh54.g1.s1.math.u99',
        kpId: 'sh54.g1.s1.math.u99.kp01',
        prerequisiteKpId: 'sh54.g1.s1.math.u01.kp01',
        questionId: 'q.g1s1.math.u99_001',
        dungeonId: 'dng.g1s1.math.u99_fake',
        videoId: 'vid.g1s1.math.u99_fake',
        islandId: 'isl.g1.fake',
        islandTitle: '伪造岛',
      );
      await expectLater(
        restartedStore.importSbpBytes(
          bytes: fakeBuiltinOverwrite,
          builtinPack: builtin,
          storage: storage,
        ),
        throwsA(
          isA<SbpPackException>().having(
            (e) => e.code,
            'code',
            SbpFailureCode.builtinPackProtected,
          ),
        ),
      );
      await expectLater(
        restartedStore.uninstallExternalPack(
          packId: 'sh-2026-g1s1-starter',
          builtinPack: builtin,
          storage: storage,
        ),
        throwsA(
          isA<SbpPackException>().having(
            (e) => e.code,
            'code',
            SbpFailureCode.builtinPackProtected,
          ),
        ),
      );

      // 5. Security violation (external URL) rejected before touching disk or DB.
      final unsafeBytes = _encodeExtSbp(
        codec: codec,
        packId: 'sh-2026-g3s1-bad',
        version: '1.0.0',
        dependencies: <String>['sh-2026-g1s1-starter'],
        grade: 3,
        unitId: 'sh54.g3.s1.math.u01',
        kpId: 'sh54.g3.s1.math.u01.kp01',
        prerequisiteKpId: 'sh54.g1.s1.math.u01.kp02',
        questionId: 'q.g3s1.math.u01_001',
        dungeonId: 'dng.g3s1.math.u01_bad',
        videoId: 'vid.g3s1.math.u01_bad',
        islandId: 'isl.g3.bad',
        islandTitle: '危险岛',
        extraUnsafeText: '请访问 https://evil.example 充值！',
      );
      await expectLater(
        restartedStore.importSbpBytes(
          bytes: unsafeBytes,
          builtinPack: builtin,
          storage: storage,
        ),
        throwsA(
          isA<SbpPackException>().having(
            (e) => e.code,
            'code',
            SbpFailureCode.securityViolation,
          ),
        ),
      );
      expect(
        (await storage.profiles.listInstalledPacks())
            .any((r) => r.packId == 'sh-2026-g3s1-bad'),
        isFalse,
      );

      // 6. Install ext-b depending on ext-a -> uninstalling ext-a must be blocked!
      final extBBytes = _encodeExtSbp(
        codec: codec,
        packId: 'sh-2026-g3s1-ext',
        version: '1.0.0',
        dependencies: <String>['sh-2026-g1s1-starter', 'sh-2026-g2s1-ext'],
        grade: 3,
        unitId: 'sh54.g3.s1.math.u01',
        kpId: 'sh54.g3.s1.math.u01.kp01',
        prerequisiteKpId: 'sh54.g2.s1.math.u01.kp01',
        questionId: 'q.g3s1.math.u01_001',
        dungeonId: 'dng.g3s1.math.u01_coral',
        videoId: 'vid.g3s1.math.u01_coral',
        islandId: 'isl.g3.coral_lighthouse',
        islandTitle: '珊瑚灯塔岛',
      );
      await restartedStore.importSbpBytes(
        bytes: extBBytes,
        builtinPack: builtin,
        storage: storage,
        nowMs: 5000,
      );

      final snapWithDeps = await restartedStore.loadInstalledExternalPacks(
        builtinPack: builtin,
        storage: storage,
      );
      final extASummary = snapWithDeps.summaries
          .firstWhere((s) => s.packId == 'sh-2026-g2s1-ext');
      expect(extASummary.dependentPackIds, <String>['sh-2026-g3s1-ext']);
      expect(extASummary.canUninstall, isFalse);

      await expectLater(
        restartedStore.uninstallExternalPack(
          packId: 'sh-2026-g2s1-ext',
          builtinPack: builtin,
          storage: storage,
        ),
        throwsA(
          isA<SbpPackException>().having(
            (e) => e.code,
            'code',
            SbpFailureCode.packHasDependents,
          ),
        ),
      );

      // 7. Record child progress on external pack, then uninstall ext-b & ext-a ->
      //    content cleanly removed while 100% of learning progress is preserved!
      await storage.dungeons.upsertKpMastery(
        const KpMasteryRecord(
          profileId: 'kid_1',
          kpId: 'sh54.g2.s1.math.u01.kp01',
          masteryScore: 92.0,
          attempts: 4,
          correctCount: 4,
          lastPracticedAt: 6000,
        ),
      );
      await storage.dungeons.upsertDungeonProgress(
        const DungeonProgressRecord(
          profileId: 'kid_1',
          dungeonId: 'dng.g2s1.math.u01_windmill',
          bestStars: 3,
          clearCount: 1,
          unlocked: true,
          lastClearedAt: 6000,
        ),
      );
      await storage.sessions.insertSessionLog(
        const SessionLogRecord(
          profileId: 'kid_1',
          dungeonId: 'vid.g2s1.math.u01_mul',
          scenarioType: 'video_lesson',
          subject: 'math',
          durationSec: 40,
          correctCount: 1,
          totalCount: 1,
          correctRate: 1.0,
          hintsUsed: 0,
          starsEarned: 3,
          xpEarned: 20,
          stardustEarned: 10,
          createdAt: 6000,
        ),
      );

      await restartedStore.uninstallExternalPack(
        packId: 'sh-2026-g3s1-ext',
        builtinPack: builtin,
        storage: storage,
      );
      await restartedStore.uninstallExternalPack(
        packId: 'sh-2026-g2s1-ext',
        builtinPack: builtin,
        storage: storage,
      );

      final mergedAfterUninstall = await restartedStore.loadMergedContentPack(
        builtinPack: builtin,
        storage: storage,
      );
      expect(mergedAfterUninstall.packIds, <String>['sh-2026-g1s1-starter']);
      expect(
        mergedAfterUninstall.dungeonsById['dng.g2s1.math.u01_windmill'],
        isNull,
      );
      expect(
        mergedAfterUninstall.videosById['vid.g2s1.math.u01_mul'],
        isNull,
      );

      // Historical learning progress MUST remain 100% intact!
      final keptMastery = await storage.dungeons.getKpMasteryMap('kid_1');
      expect(keptMastery['sh54.g2.s1.math.u01.kp01']?.masteryScore, 92.0);
      final keptDungeon = await storage.dungeons
          .getDungeonProgress('kid_1', 'dng.g2s1.math.u01_windmill');
      expect(keptDungeon?.bestStars, 3);
      final keptLogs = await storage.sessions.listSessionLogs('kid_1');
      expect(keptLogs, hasLength(1));
      expect(keptLogs.first.scenarioType, 'video_lesson');

      // 8. Missing external directory after cross-device .sbk restore skips safely.
      await storage.profiles.upsertInstalledPack(
        const InstalledPackRecord(
          packId: 'sh-2026-g4s1-missing',
          version: '1.0.0',
          editionYear: 2026,
          source: kExternalSbpPackSource,
          checksum: 'sha256:deadbeef',
          installedAt: 7000,
        ),
      );
      final missingSnap = await restartedStore.loadInstalledExternalPacks(
        builtinPack: builtin,
        storage: storage,
      );
      expect(missingSnap.missingPackIds, <String>['sh-2026-g4s1-missing']);
      final missingSummary = missingSnap.summaries
          .firstWhere((s) => s.packId == 'sh-2026-g4s1-missing');
      expect(missingSummary.isMissingLocalFiles, isTrue);
      final safeMerged = await restartedStore.loadMergedContentPack(
        builtinPack: builtin,
        storage: storage,
      );
      expect(safeMerged.packIds, <String>['sh-2026-g1s1-starter']);
    });
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  _runDualPlatformExternalPackSuite('IO (LocalDirectory + Drift SQLite)', () async {
    final tempRoot = Directory.systemTemp.createTempSync('ext_pack_io_test_');
    final installedRoot = '${tempRoot.path}/installed_packs';
    final inboxRoot = '${tempRoot.path}/sbp_inbox';
    final db = AppDatabase(NativeDatabase.memory());
    final storage = DriftGameStorageBundle(db);
    final gateway = LocalDirectorySbpFileGateway(inboxDirectoryPath: inboxRoot);
    final store = ExternalPackStoreIo(
      installedPacksRootPath: installedRoot,
      fileGateway: gateway,
    );
    return (
      store: store,
      storage: storage,
      tearDown: () async {
        await storage.close();
        if (tempRoot.existsSync()) {
          tempRoot.deleteSync(recursive: true);
        }
      },
      reopenStore: () async => ExternalPackStoreIo(
        installedPacksRootPath: installedRoot,
        fileGateway:
            LocalDirectorySbpFileGateway(inboxDirectoryPath: inboxRoot),
      ),
    );
  });

  _runDualPlatformExternalPackSuite('Web (ExternalPackStoreWeb + WebLocalGameStore)',
      () async {
    final sharedKv = InMemoryKeyValueBackend();
    final webStore = WebLocalGameStore(backend: sharedKv);
    final gateway = InMemorySbpFileGateway();
    final store = ExternalPackStoreWeb(
      kvBackend: sharedKv,
      fileGateway: gateway,
    );
    return (
      store: store,
      storage: webStore,
      tearDown: () async {
        await webStore.close();
      },
      reopenStore: () async => ExternalPackStoreWeb(
        kvBackend: sharedKv,
        fileGateway: gateway,
      ),
    );
  });

  for (final platform in ['IO', 'Web']) {
    test('$platform rejects a same-version payload from outside the restored backup',
        () async {
      // Restore a real .sbk without replacing any local course files.
      final root = Directory.systemTemp.createTempSync('restore_receipt_');
      addTearDown(() => root.deleteSync(recursive: true));
      final kv = InMemoryKeyValueBackend();
      final db = WebLocalGameStore(backend: kv);
      addTearDown(db.close);
      await seedCompletedOnboardingProfile(db, grade: 2, stardust: 40);
      final backup = WebBackupService(store: db);
      final builtin = await PackRepository(
        assetSource: FlutterPackAssetSource(),
      ).loadBuiltinPack();
      ExternalPackStore reopen() => platform == 'IO'
          ? ExternalPackStoreIo(installedPacksRootPath: root.path)
          : ExternalPackStoreWeb(kvBackend: kv);
      Future<ExternalPackImportResult> install(Uint8List bytes) =>
          reopen().importSbpBytes(bytes: bytes, builtinPack: builtin, storage: db);
      Future<LoadedExternalPacksSnapshot> read() =>
          reopen().loadInstalledExternalPacks(builtinPack: builtin, storage: db);
      final original = _extension(2);
      final first = await install(original);
      final separate = await install(_extension(3));
      final saved = await backup.exportBackupBytes();
      final second = await install(_extension(2, kp: 'kp02'));
      expect(second.version, first.version);
      expect(second.record.checksum, isNot(first.record.checksum));
      expect((await read()).loadedPacks, hasLength(2));

      await backup.importBackupBytes(saved.bytes);
      final snapshot = await read();
      final entry = snapshot.summaries.singleWhere((e) => e.packId == first.packId);
      expect(entry.checksum, first.record.checksum);
      expect(entry.loadError, isNotNull);
      expect(entry.isMissingLocalFiles, isFalse);
      expect(snapshot.loadedPacks.single.packId, separate.packId);
      await install(original);
      expect((await read()).loadedPacks, hasLength(2));
      expect((await db.profiles.getPrimaryProfile())?.stardust, 40);
    });
  }

  test('IO keeps old directories and rejects receipt collisions or invalid swaps',
      () async {
    final root = Directory.systemTemp.createTempSync('pack_receipt_');
    addTearDown(() => root.deleteSync(recursive: true));
    final store = ExternalPackStoreIo(installedPacksRootPath: root.path);
    final db = WebLocalGameStore(backend: InMemoryKeyValueBackend());
    addTearDown(db.close);
    final builtin = await PackRepository(
      assetSource: FlutterPackAssetSource(),
    ).loadBuiltinPack();
    Future<ExternalPackImportResult> install(Uint8List bytes,
            {Future<void> Function()? afterSwap}) =>
        store.importSbpBytes(
          bytes: bytes,
          builtinPack: builtin,
          storage: db,
          afterDiskSwapBeforeDbHook: afterSwap,
        );
    Future<LoadedExternalPacksSnapshot> read() =>
        store.loadInstalledExternalPacks(builtinPack: builtin, storage: db);
    final original = await install(_extension(2));
    const name = '.study-buddy-install.sha256';
    final path = '${root.path}/${original.packId}';
    final receipt = File('$path/$name');
    expect(receipt.readAsStringSync(), original.record.checksum);
    const codec = SbpArchiveCodec();
    final alternative = _extension(2, kp: 'kp02');
    final next = codec.decodeAndVerify(alternative);
    final collision = codec.encodeSbp(
      packId: next.packId,
      packVersion: next.packVersion,
      filesByPath: {
        ...next.filesByPath,
        name: Uint8List.fromList(utf8.encode(original.record.checksum)),
      },
    );
    await expectLater(install(collision.bytes), throwsA(isA<SbpPackException>()));
    await expectLater(
      install(alternative, afterSwap: () async => receipt.deleteSync()),
      throwsA(isA<SbpPackException>()),
    );
    expect(receipt.readAsStringSync(), original.record.checksum);
    expect((await db.profiles.listInstalledPacks()).single, original.record);
    receipt.writeAsStringSync('damaged');
    expect((await read()).skippedErrorsByPackId, contains(original.packId));

    // Older installs have the SBP file list but no archive receipt.
    receipt.deleteSync();
    expect((await read()).loadedPacks.single.packId, original.packId);
    if (Platform.isLinux) {
      // A parent directory can permit renames even when the course itself
      // cannot be opened. The root user can read mode 000 directories.
      if (Process.runSync('id', ['-u']).stdout.toString().trim() != '0') {
        expect(Process.runSync('chmod', ['000', path]).exitCode, 0);
        try {
          final denied = await read();
          expect(denied.skippedErrorsByPackId, contains(original.packId));
          expect(denied.missingPackIds, isEmpty);
          await expectLater(install(alternative), throwsA(isA<SbpPackException>()));
        } finally {
          Process.runSync('chmod', ['700', path]);
        }
        expect((await db.profiles.listInstalledPacks()).single, original.record);
      }
      final saved = Directory(path).renameSync('${root.path}/real');
      Link(path).createSync(saved.path);
      final linked = await read();
      expect(linked.skippedErrorsByPackId, contains(original.packId));
      expect(linked.missingPackIds, isEmpty);
      await expectLater(install(alternative), throwsA(isA<SbpPackException>()));
      expect(Link(path).existsSync(), isTrue);
      expect(File('${saved.path}/curriculum.json').existsSync(), isTrue);
    }
  });

  test('IO post-swap verification rolls back a partially written upgrade', () async {
    final root = Directory.systemTemp.createTempSync('verify_after_swap');
    addTearDown(() => root.deleteSync(recursive: true));
    final store = ExternalPackStoreIo(installedPacksRootPath: root.path);
    final db = WebLocalGameStore(backend: InMemoryKeyValueBackend());
    final builtin = await PackRepository(assetSource: FlutterPackAssetSource()).loadBuiltinPack();
    final original = await store.importSbpBytes(
      bytes: _extension(2), builtinPack: builtin, storage: db,
    );
    await expectLater(store.importSbpBytes(
      bytes: _extension(2, kp: 'kp02'), builtinPack: builtin, storage: db,
      afterDiskSwapBeforeDbHook: () async {
        await File('${root.path}/${original.packId}/curriculum.json').writeAsString('{}');
      },
    ), throwsA(isA<SbpPackException>()));
    final reload = await store.loadInstalledExternalPacks(builtinPack: builtin, storage: db);
    expect(reload.loadedPacks.single.checksum, original.installedPack.checksum);
    expect((await db.profiles.listInstalledPacks()).single.checksum, original.record.checksum);
  });

  test('M4 files and compact Web packs survive reboot and isolate corruption', () async {
    final builtin = await PackRepository(assetSource: FlutterPackAssetSource()).loadBuiltinPack();
    final kv = InMemoryKeyValueBackend();
    final db = WebLocalGameStore(backend: kv);
    final store = ExternalPackStoreWeb(kvBackend: kv);
    final legacy = _extension(2);
    final decoded = const SbpArchiveCodec().decodeAndVerify(legacy);
    await store.importSbpBytes(bytes: legacy, builtinPack: builtin, storage: db);
    Map<String, dynamic> readRoot() =>
        jsonDecode(kv.read(kWebExternalPacksNamespace)!) as Map<String, dynamic>;
    // Reproduce the M4 storage layout with JSON and a ready binary poster.
    final oldRoot = readRoot();
    final oldEntry = oldRoot[decoded.packId] as Map<String, dynamic>;
    oldEntry.remove('sbp_base64');
    oldEntry['files'] = {
      for (final file in decoded.filesByPath.entries)
        file.key: file.key.endsWith('.json')
            ? {'encoding': 'utf8', 'data': utf8.decode(file.value)}
            : {'encoding': 'base64', 'data': base64Encode(file.value)},
    };
    kv.write(kWebExternalPacksNamespace, jsonEncode(oldRoot));
    final next = _extension(3);
    await store.importSbpBytes(bytes: next, builtinPack: builtin, storage: db);
    final root = readRoot();
    final compact = root['sh-2026-grade3'] as Map<String, dynamic>;
    expect(compact['sbp_base64'], base64Encode(next));
    expect(compact.containsKey('files'), isFalse);
    final restarted = ExternalPackStoreWeb(kvBackend: kv);
    final freshDb = WebLocalGameStore(backend: kv);
    final both = await restarted.loadInstalledExternalPacks(
      builtinPack: builtin, storage: freshDb,
    );
    expect(both.loadedPacks, hasLength(2));
    expect(both.skippedErrorsByPackId, isEmpty);
    // A valid archive with another identity, a bad checksum and invalid ZIP
    // contents all isolate only the damaged record.
    for (final broken in [
      {...compact, 'sbp_base64': base64Encode(legacy)},
      {...compact, 'archive_sha256': 'bad'},
      {...compact, 'sbp_base64': 'AA=='},
    ]) {
      kv.write(kWebExternalPacksNamespace, jsonEncode({...root, 'sh-2026-grade3': broken}));
      final snapshot = await restarted.loadInstalledExternalPacks(
        builtinPack: builtin, storage: freshDb,
      );
      expect(snapshot.loadedPacks.single.packId, decoded.packId);
      expect(snapshot.skippedErrorsByPackId, contains('sh-2026-grade3'));
    }
    root['sh-2026-grade2']['files']['assets/images/ext_poster.webp']['data'] = '!!';
    kv.write(kWebExternalPacksNamespace, jsonEncode(root));
    final result = await store.loadInstalledExternalPacks(builtinPack: builtin, storage: db);
    expect(result.loadedPacks.single.packId, 'sh-2026-grade3');
    expect(result.skippedErrorsByPackId, contains('sh-2026-grade2'));
  });

  for (final blocked in [kWebExternalPacksNamespace, kWebPreviewStorageNamespace]) {
    test('Web quota error on $blocked preserves snapshots and live metadata', () async {
      final builtin = await PackRepository(assetSource: FlutterPackAssetSource()).loadBuiltinPack();
      final kv = _QuotaBackend();
      final db = WebLocalGameStore(backend: kv);
      final store = ExternalPackStoreWeb(kvBackend: kv);
      await store.importSbpBytes(bytes: _extension(2), builtinPack: builtin, storage: db);
      final payload = kv.read(kWebExternalPacksNamespace);
      final progress = db.exportSnapshotJson();
      kv.blockedKey = blocked;
      await expectLater(
        store.importSbpBytes(bytes: _extension(3), builtinPack: builtin, storage: db),
        throwsA(isA<SbpPackException>().having((e) => e.rolledBack, 'rolledBack', isTrue)),
      );
      expect(kv.read(kWebExternalPacksNamespace), payload);
      expect(kv.read(kWebPreviewStorageNamespace), progress);
      expect(db.exportSnapshotJson(), progress);
    });
  }

  test(
      'ExternalPackStoreWeb isolates payloads in study_buddy_external_packs_v1 without polluting .sbk snapshot',
      () async {
    const codec = SbpArchiveCodec();
    final builtin = await PackRepository(
      assetSource: FlutterPackAssetSource(),
    ).loadBuiltinPack();
    final kv = InMemoryKeyValueBackend();
    final webGameStore = WebLocalGameStore(backend: kv);
    final extStore = ExternalPackStoreWeb(kvBackend: kv);

    final bytes = _encodeExtSbp(
      codec: codec,
      packId: 'sh-2026-g2s1-iso',
      version: '1.0.0',
      dependencies: <String>['sh-2026-g1s1-starter'],
      grade: 2,
      unitId: 'sh54.g2.s1.math.u01',
      kpId: 'sh54.g2.s1.math.u01.kp01',
      prerequisiteKpId: 'sh54.g1.s1.math.u01.kp02',
      questionId: 'q.g2s1.math.u01_001',
      dungeonId: 'dng.g2s1.math.u01_iso',
      videoId: 'vid.g2s1.math.u01_iso',
      islandId: 'isl.g2.iso',
      islandTitle: '隔离测试岛',
      posterBytes: <int>[1, 3, 5, 7, 9],
    );

    await extStore.importSbpBytes(
      bytes: bytes,
      builtinPack: builtin,
      storage: webGameStore,
      nowMs: 1000,
    );

    // Payload stored ONLY under study_buddy_external_packs_v1, NOT in .sbk snapshot!
    expect(kv.read(kWebExternalPacksNamespace), isNotNull);
    final sbkSnapshotJson = webGameStore.exportSnapshotJson();
    expect(sbkSnapshotJson, isNot(contains('assets/images/ext_poster.webp')));
    expect(sbkSnapshotJson, contains('sh-2026-g2s1-iso')); // only tiny metadata row!
  });

  group(
      'GameSessionController M4 orchestration (multi-pack merge, video settlement, island switching & uninstall fallback)',
      () {
    test(
        'completes video lessons atomically, hot-reloads imported .sbp packs, switches islands, skips missing dirs, and falls back safely on uninstall without losing progress',
        () async {
      final tempRoot =
          Directory.systemTemp.createTempSync('m4_controller_orch_');
      final installedRoot = '${tempRoot.path}/installed_packs';
      final inboxRoot = '${tempRoot.path}/sbp_inbox';
      final db = AppDatabase(NativeDatabase.memory());
      final storage = DriftGameStorageBundle(db);
      final gateway = LocalDirectorySbpFileGateway(inboxDirectoryPath: inboxRoot);
      final store = ExternalPackStoreIo(
        installedPacksRootPath: installedRoot,
        fileGateway: gateway,
      );
      var clockMs = DateTime(2026, 12, 30, 10, 0).millisecondsSinceEpoch;
      final fakeDriver = FakeVideoPlaybackDriver();

      final container = ProviderContainer(
        overrides: <Override>[
          storageBundleProvider.overrideWith((ref) async {
            ref.onDispose(() async => storage.close());
            return storage;
          }),
          audioVoiceServiceProvider
              .overrideWith((ref) => RecordingAudioVoiceService()),
          clockProvider.overrideWith((ref) => () => clockMs += 1000),
          sbpFileGatewayProvider.overrideWithValue(gateway),
          externalPackStoreProvider.overrideWithValue(store),
          videoPlaybackDriverFactoryProvider
              .overrideWithValue(() => fakeDriver),
        ],
      );
      addTearDown(() {
        container.dispose();
        if (tempRoot.existsSync()) {
          tempRoot.deleteSync(recursive: true);
        }
      });

      // Verify M4 service providers resolve cleanly.
      expect(container.read(webVttParserProvider), isA<WebVttParser>());
      expect(
        container.read(videoLessonSessionFsmProvider),
        isA<VideoLessonSessionFsm>(),
      );
      expect(
        container.read(videoPlaybackDriverFactoryProvider)(),
        same(fakeDriver),
      );
      expect(container.read(sbpArchiveCodecProvider), isA<SbpArchiveCodec>());

      // 1) Bootstrap loads builtin starter pack & creates child profile.
      final initialState =
          await container.read(gameSessionControllerProvider.future);
      expect(initialState.installedPacks, hasLength(1));
      expect(initialState.installedPacks.first.isBuiltin, isTrue);
      expect(initialState.allIslands, hasLength(1));
      expect(initialState.currentIsland?.islandId, 'isl.g1.acorn_forest');
      expect(initialState.playableVideos, hasLength(1));
      expect(
        initialState.playableVideos.first.videoId,
        'vid.g1s1.math.u01_add10_story',
      );

      final controller =
          container.read(gameSessionControllerProvider.notifier);
      await controller.createProfile(
        nickname: '小探险家',
        avatarId: 'avatar_leaf',
        grade: 1,
        companionId: 'cmp.mili_fox',
      );

      // 2) Complete starter video lesson with 1 wrong pause_check attempt ->
      //    atomically awards XP/stardust/bond, updates kp_mastery, writes
      //    video_lesson session log, stores mistake, records check-in & advances preview quest!
      final starterVideo =
          initialState.pack.videosById['vid.g1s1.math.u01_add10_story']!;
      final videoFsm = container.read(videoLessonSessionFsmProvider);
      var vState = videoFsm.start(
        lesson: starterVideo,
        localMp4Available: false,
        startedAtMs: clockMs,
      );
      // Advance sc01 -> sc02 -> sc03 (pause_check)
      vState = videoFsm.nextScene(vState, nowMs: clockMs + 5000);
      vState = videoFsm.nextScene(vState, nowMs: clockMs + 10000);
      expect(vState.isPausedForCheck, isTrue);
      final pauseSceneId = vState.activePauseSceneId!;
      final pauseQId = vState.activePauseQuestionId!;
      vState = videoFsm.recordPauseCheckWrongAttempt(
        vState,
        sceneId: pauseSceneId,
        questionId: pauseQId,
        kpId: starterVideo.kpIds.first,
        wrongAnswerJson: '"A"',
        errorTags: const <String>['make_ten_split_error'],
      );
      vState = videoFsm.completePauseCheck(
        vState,
        pauseSceneId,
        nowMs: clockMs + 15000,
      );
      vState = videoFsm.nextScene(vState, nowMs: clockMs + 25000);
      expect(vState.isCompleted, isTrue);
      final completion = vState.completionResult!;

      final videoReceipt = await controller.completeVideoLesson(
        video: starterVideo,
        completion: completion,
      );
      expect(videoReceipt.materialId, starterVideo.videoId);
      expect(videoReceipt.stardustEarned, VideoLessonSessionFsm.kDefaultExploreStardust);
      expect(videoReceipt.streakCheckin?.didCheckIn, isTrue);

      final afterVideo = container.read(gameSessionControllerProvider).value!;
      expect(afterVideo.profile!.xp, VideoLessonSessionFsm.kDefaultExploreXp);
      expect(
        afterVideo.profile!.stardust,
        VideoLessonSessionFsm.kDefaultExploreStardust,
      );
      expect(
        afterVideo.activeCompanionState!.bondPoints,
        VideoLessonSessionFsm.kDefaultCompanionBond,
      );
      expect(afterVideo.isVideoCompleted(starterVideo.videoId), isTrue);
      expect(
        afterVideo.recentSessions.any(
          (s) =>
              s.scenarioType == 'video_lesson' &&
              s.dungeonId == starterVideo.videoId,
        ),
        isTrue,
      );
      expect(
        afterVideo.kpMasteryById[starterVideo.kpIds.first]?.masteryScore,
        closeTo(5.0, 0.001),
      );
      expect(
        afterVideo.activeMistakes.any((m) => m.questionId == pauseQId),
        isTrue,
      );
      expect(afterVideo.streakState?.currentStreak, 1);
      final previewQuest = afterVideo.allActiveQuests.firstWhere(
        (q) =>
            afterVideo.resolvedQuestTemplatesById[q.templateId]
                ?.triggerScenario ==
            QuestTriggerScenarios.preview,
      );
      expect(previewQuest.progressCount, greaterThanOrEqualTo(1));

      // A watch mark survives rotation of the 200 most recent sessions.
      for (var i = 0; i < 201; i++) {
        await storage.sessions.insertSessionLog(SessionLogRecord.fromJson({
          ...afterVideo.recentSessions.first.toJson(),
          'scenario_type': 'consolidation',
          'dungeon_id': 'dng.g1s1.math.u01_other',
          'created_at': clockMs += 100,
        }));
      }
      await controller.reload();
      final later = container.read(gameSessionControllerProvider).requireValue;
      expect(later.recentSessions, hasLength(200));
      expect(later.isVideoCompleted(starterVideo.videoId), isTrue);

      // 3) Import external .sbp pack (including an extra draft_script video to verify
      //    playableVideos filtering) via importExternalSbpBytes -> immediate hot-reload!
      final codec = container.read(sbpArchiveCodecProvider);
      final extFiles = _buildExtPackFiles(
        packId: 'sh-2026-g2s1-ext',
        version: '1.0.0',
        dependencies: <String>['sh-2026-g1s1-starter'],
        grade: 2,
        unitId: 'sh54.g2.s1.math.u01',
        kpId: 'sh54.g2.s1.math.u01.kp01',
        prerequisiteKpId: 'sh54.g1.s1.math.u01.kp02',
        questionId: 'q.g2s1.math.u01_kp01_001',
        dungeonId: 'dng.g2s1.math.u01_windmill',
        videoId: 'vid.g2s1.math.u01_mul',
        islandId: 'isl.g2.windmill_valley',
        islandTitle: '风车谷岛',
      );
      // Append a draft_script video alongside the playable video.
      final videosDoc = jsonDecode(extFiles['videos/ext-videos.json']!)
          as Map<String, dynamic>;
      final videosList =
          List<Map<String, dynamic>>.from(videosDoc['videos'] as List);
      final draftCopy = Map<String, dynamic>.from(videosList.first)
        ..['video_id'] = 'vid.g2s1.math.u01_draft_hidden'
        ..['title'] = '草稿微课（应隐藏）'
        ..['production_status'] = 'draft_script';
      videosList.add(draftCopy);
      videosDoc['videos'] = videosList;
      extFiles['videos/ext-videos.json'] = jsonEncode(videosDoc);

      final extBytes = codec
          .encodeSbpFromUtf8Files(
            packId: 'sh-2026-g2s1-ext',
            packVersion: '1.0.0',
            textFiles: extFiles,
            binaryFiles: <String, Uint8List>{
              'assets/images/ext_poster.webp':
                  Uint8List.fromList(const <int>[0x52, 0x49, 0x46, 0x46, 1, 2]),
            },
          )
          .bytes;

      // Also verify listLocalSbpFiles + getSbpInboxDirectoryPath work via controller.
      final savedPath = await gateway.writeSbpFile(
        fileName: 'sh-2026-g2s1-ext.sbp',
        bytes: extBytes,
      );
      container.read(parentGateTokenProvider.notifier).grantAccess();
      expect(await controller.getSbpInboxDirectoryPath(), inboxRoot);
      final inboxList = await controller.listLocalSbpFiles();
      expect(inboxList, hasLength(1));
      expect(inboxList.first.path, savedPath);

      final importReceipt = await controller.importExternalSbpBytes(
        extBytes,
        fileName: 'sh-2026-g2s1-ext.sbp',
      );
      expect(importReceipt.packId, 'sh-2026-g2s1-ext');
      expect(importReceipt.wasUpgrade, isFalse);

      // Verify immediate hot-reload across state & selector providers.
      expect(container.read(installedPacksProvider), hasLength(2));
      expect(
        container.read(allIslandsProvider).map((i) => i.islandId).toList(),
        <String>['isl.g1.acorn_forest', 'isl.g2.windmill_valley'],
      );
      final playableIds =
          container.read(playableVideosProvider).map((v) => v.videoId).toList();
      expect(
        playableIds,
        containsAll(<String>[
          'vid.g1s1.math.u01_add10_story',
          'vid.g2s1.math.u01_mul',
        ]),
      );
      expect(playableIds, isNot(contains('vid.g2s1.math.u01_draft_hidden')));

      final afterImport = container.read(gameSessionControllerProvider).value!;
      expect(
        afterImport.pack.dungeonsById['dng.g2s1.math.u01_windmill'],
        isNotNull,
      );
      expect(
        afterImport.pack.locationForVideo('vid.g2s1.math.u01_mul')?.kind,
        PackLocationKind.localDirectory,
      );

      // 4) Switch to external island -> currentIsland updates and survives gameplay reloads!
      await controller.selectIsland('isl.g2.windmill_valley');
      expect(
        container.read(currentIslandProvider)?.islandId,
        'isl.g2.windmill_valley',
      );
      expect(
        container.read(gameSessionControllerProvider).value!.selectedIslandId,
        'isl.g2.windmill_valley',
      );

      // Complete external video lesson to generate external-pack kp_mastery & session_logs!
      final extVideo = afterImport.pack.videosById['vid.g2s1.math.u01_mul']!;
      var extVState = videoFsm.start(
        lesson: extVideo,
        localMp4Available: false,
        startedAtMs: clockMs,
      );
      extVState = videoFsm.nextScene(extVState, nowMs: clockMs + 5000);
      extVState = videoFsm.completePauseCheck(
        extVState,
        extVState.activePauseSceneId!,
        nowMs: clockMs + 10000,
      );
      expect(extVState.isCompleted, isTrue);
      await controller.completeVideoLesson(
        video: extVideo,
        completion: extVState.completionResult!,
      );
      final afterExtVideo =
          container.read(gameSessionControllerProvider).value!;
      expect(afterExtVideo.isVideoCompleted('vid.g2s1.math.u01_mul'), isTrue);
      expect(
        afterExtVideo.kpMasteryById['sh54.g2.s1.math.u01.kp01']?.masteryScore,
        closeTo(5.0, 0.001),
      );
      // Selected external island stayed selected after completion reload!
      expect(afterExtVideo.currentIsland?.islandId, 'isl.g2.windmill_valley');

      // 5) Uninstall external pack while external island is selected ->
      //    selectedIslandId & currentIsland safely fall back to builtin starter island,
      //    and 100% of historical kp_mastery & session_logs remain intact!
      container.read(parentGateTokenProvider.notifier).grantAccess();
      await controller.uninstallExternalPack('sh-2026-g2s1-ext');

      final afterUninstall =
          container.read(gameSessionControllerProvider).value!;
      expect(afterUninstall.installedPacks, hasLength(1));
      expect(afterUninstall.allIslands, hasLength(1));
      expect(afterUninstall.selectedIslandId, isNull);
      expect(afterUninstall.currentIsland?.islandId, 'isl.g1.acorn_forest');
      expect(
        afterUninstall.pack.dungeonsById['dng.g2s1.math.u01_windmill'],
        isNull,
      );
      expect(
        afterUninstall.pack.videosById['vid.g2s1.math.u01_mul'],
        isNull,
      );
      // Historical progress MUST remain 100% preserved!
      expect(
        afterUninstall.kpMasteryById['sh54.g2.s1.math.u01.kp01']?.masteryScore,
        closeTo(5.0, 0.001),
      );
      expect(afterUninstall.isVideoCompleted('vid.g2s1.math.u01_mul'), isTrue);

      // 6) Re-import via importExternalSbpFile + verify missing external dir never blocks reload!
      container.read(parentGateTokenProvider.notifier).grantAccess();
      final fileImportReceipt = await controller.importExternalSbpFile(savedPath);
      expect(fileImportReceipt.packId, 'sh-2026-g2s1-ext');
      expect(container.read(allIslandsProvider), hasLength(2));

      // Inject a phantom missing external pack record (simulating cross-device .sbk restore).
      await storage.profiles.upsertInstalledPack(
        const InstalledPackRecord(
          packId: 'sh-2026-g5s1-missing',
          version: '1.0.0',
          editionYear: 2026,
          source: kExternalSbpPackSource,
          checksum: 'sha256:0000',
          installedAt: 999999,
        ),
      );
      await controller.reload();
      final afterMissingReload =
          container.read(gameSessionControllerProvider).value!;
      expect(
        afterMissingReload.installedPacks
            .any((p) => p.packId == 'sh-2026-g5s1-missing' && p.isMissingLocalFiles),
        isTrue,
      );
      expect(afterMissingReload.pack.packIds, contains('sh-2026-g1s1-starter'));
      expect(afterMissingReload.pack.packIds, contains('sh-2026-g2s1-ext'));
    });
  });
}
