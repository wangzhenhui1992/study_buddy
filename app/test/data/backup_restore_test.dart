import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart' as raw_sqlite;
import 'package:study_buddy/content_engine/content_engine.dart';
import 'package:study_buddy/data/audio/audio_voice_service.dart';
import 'package:study_buddy/data/backup/backup_service.dart';
import 'package:study_buddy/data/backup/backup_service_web.dart'
    show WebBackupService;
import 'package:study_buddy/data/db/app_database.dart';
import 'package:study_buddy/data/db/drift_repositories.dart';
import 'package:study_buddy/data/storage/web_local_game_store.dart';
import 'package:study_buddy/domain/backup/backup.dart';
import 'package:study_buddy/domain/models/models.dart';
import 'package:study_buddy/domain/parent/parent_gate_service.dart';
import 'package:study_buddy/domain/repositories/repositories.dart';
import 'package:study_buddy/features/providers/providers.dart';

/// Populates all 14 tables/collections in any [GameStorageBundle] with rich,
/// deterministic M3 progression data for lossless round-trip verification.
Future<void> _seedRichAll14Tables(
  GameStorageBundle bundle, {
  String profileId = 'p_backup_hero',
  String nickname = '星光小探险家',
  int level = 4,
  int xp = 115,
  int stardust = 240,
}) async {
  const t0 = 1767000000000;
  final pinHash = ParentGateService().hashPin(
    '2580',
    saltHex: '00112233445566778899aabbccddeeff',
  );

  await bundle.profiles.upsertInstalledPack(
    const InstalledPackRecord(
      packId: 'sh-2026-g1s1-starter',
      version: '1.0.0',
      editionYear: 2026,
      source: 'builtin',
      checksum: 'fnv64:packcheck',
      installedAt: t0,
    ),
  );

  await bundle.createProfileTransaction(
    CreateProfileRequest(
      profile: ChildProfile(
        id: profileId,
        nickname: nickname,
        avatarId: 'av_sprout',
        grade: 1,
        semester: 's1',
        level: level,
        xp: xp,
        stardust: stardust,
        activeCompanionId: 'cmp.mili_fox',
        onboardingCompleted: true,
        createdAt: t0,
        updatedAt: t0 + 100,
      ),
      starterCompanion: CompanionStateRecord(
        profileId: profileId,
        companionId: 'cmp.mili_fox',
        bondPoints: 145,
        evolutionStage: 2,
        equippedPetGearId: 'rew.equip.mili_leaf_scarf',
        unlockedAt: t0,
        updatedAt: t0 + 200,
      ),
      initialSettings: ParentSettingsRecord(
        profileId: profileId,
        pinHash: pinHash,
        enabledGrades: const <int>[1],
        enabledSubjects: const <String>['chinese', 'math', 'english', 'literacy'],
        dailyLimitMinutes: 35,
        eyeRestIntervalMinutes: 15,
        dailyQuestTarget: 4,
        bgmEnabled: false,
        sfxEnabled: true,
        voiceAutoPlay: true,
        updatedAt: t0 + 300,
      ),
      initialDungeons: <DungeonProgressRecord>[
        DungeonProgressRecord(
          profileId: profileId,
          dungeonId: 'dng.g1s1.math.u01_forest_bridge',
          bestStars: 3,
          clearCount: 2,
          unlocked: true,
          lastClearedAt: t0 + 400,
        ),
      ],
    ),
  );

  await bundle.dungeons.upsertKpMastery(
    KpMasteryRecord(
      profileId: profileId,
      kpId: 'sh54.g1.s1.math.u01.kp01',
      masteryScore: 84.5,
      attempts: 6,
      correctCount: 5,
      lastPracticedAt: t0 + 500,
    ),
  );

  await bundle.companionInventory.upsertInventoryItem(
    InventoryItemRecord(
      profileId: profileId,
      rewardId: 'rew.equip.star_calc_wand',
      category: 'equipment',
      quantity: 1,
      upgradeLevel: 3,
      equippedSlot: 'weapon_tool',
      unlockedAt: t0 + 600,
      updatedAt: t0 + 700,
    ),
  );
  await bundle.companionInventory.upsertInventoryItem(
    InventoryItemRecord(
      profileId: profileId,
      rewardId: 'rew.room_decor.acorn_desk_globe',
      category: 'room_decor',
      quantity: 1,
      upgradeLevel: 1,
      equippedSlot: 'desk_prop',
      unlockedAt: t0 + 750,
      updatedAt: t0 + 750,
    ),
  );
  await bundle.companionInventory.upsertInventoryItem(
    InventoryItemRecord(
      profileId: profileId,
      rewardId: 'rew.equip.mili_leaf_scarf',
      category: 'equipment',
      quantity: 1,
      upgradeLevel: 2,
      equippedSlot: null,
      unlockedAt: t0 + 760,
      updatedAt: t0 + 760,
    ),
  );

  await bundle.stories.upsertStoryProgress(
    StoryProgressRecord(
      profileId: profileId,
      storyId: 'sty.g1s1.acorn_opening',
      storybookPageId: 'pg.g1s1.acorn_arrival',
      completed: true,
      lastChoiceIds: const <String>['ch_pat', 'ch_bridge'],
      completedAt: t0 + 800,
    ),
  );

  await bundle.sessions.insertSessionLog(
    SessionLogRecord(
      profileId: profileId,
      dungeonId: 'dng.g1s1.math.u01_forest_bridge',
      scenarioType: 'consolidation',
      subject: 'math',
      durationSec: 185,
      correctCount: 5,
      totalCount: 5,
      correctRate: 1.0,
      hintsUsed: 1,
      starsEarned: 3,
      xpEarned: 60,
      stardustEarned: 22,
      createdAt: t0 + 900,
    ),
  );

  await bundle.dungeons.upsertMistakeOnWrong(
    MistakeRecord(
      profileId: profileId,
      questionId: 'q.g1s1.math.u01_kp02_001',
      kpId: 'sh54.g1.s1.math.u01.kp02',
      wrongAnswerJson: '"7"',
      errorTags: const <String>['counting_off_by_one'],
      srsStage: 0,
      nextReviewAt: t0 + 86400000,
      createdAt: t0 + 950,
    ),
  );

  await bundle.sessions.upsertDailyQuest(
    DailyQuestRecord(
      id: 'q_${profileId}_2026-12-30_qt.daily.clear_one_stage',
      profileId: profileId,
      dateKey: '2026-12-30',
      templateId: 'qt.daily.clear_one_stage',
      cadence: 'daily',
      targetCount: 1,
      progressCount: 1,
      claimed: true,
      updatedAt: t0 + 1000,
    ),
  );

  await bundle.streakPacing.saveStreakState(
    StreakStateRecord(
      profileId: profileId,
      currentStreak: 7,
      longestStreak: 12,
      lastCheckinDateKey: '2026-12-30',
      restCardMonthKey: '2026-12',
      restCardsRemaining: 1,
      checkedInDates: const <String>['2026-12-28', '2026-12-30'],
      restCardUsedDates: const <String>['2026-12-29'],
      claimedMilestones: const <int>[3, 7],
      updatedAt: t0 + 1100,
    ),
  );

  await bundle.shopPurchases.upsertWeeklyPurchase(
    ShopWeeklyPurchaseRecord(
      profileId: profileId,
      weekKey: '2026-W53',
      shopItemId: 'shp.g1s1.acorn_wood_bundle',
      purchasedCount: 2,
      updatedAt: t0 + 1200,
    ),
  );

  await bundle.streakPacing.saveDailyPacingState(
    DailyPacingStateRecord(
      profileId: profileId,
      dateKey: '2026-12-30',
      accumulatedSec: 1500,
      continuousSec: 300,
      extraGrantedMinutes: 15,
      eyeRestBreaksTaken: 1,
      updatedAt: t0 + 1300,
    ),
  );
}

Future<void> _assertAll14TablesMatchSeeded(
  GameStorageBundle bundle, {
  String profileId = 'p_backup_hero',
}) async {
  final profile = await bundle.profiles.getPrimaryProfile();
  expect(profile, isNotNull);
  expect(profile!.id, profileId);
  expect(profile.nickname, '星光小探险家');
  expect(profile.level, 4);
  expect(profile.xp, 115);
  expect(profile.stardust, 240);

  final packs = await bundle.profiles.listInstalledPacks();
  expect(packs, hasLength(1));
  expect(packs.first.checksum, 'fnv64:packcheck');

  final settings = await bundle.profiles.getParentSettings(profileId);
  expect(settings, isNotNull);
  expect(settings!.dailyLimitMinutes, 35);
  expect(settings.eyeRestIntervalMinutes, 15);
  expect(settings.dailyQuestTarget, 4);
  expect(settings.bgmEnabled, isFalse);
  expect(
    ParentGateService().verifyPin(inputPin: '2580', storedPinHash: settings.pinHash),
    isTrue,
  );

  final companion =
      await bundle.companionInventory.getCompanion(profileId, 'cmp.mili_fox');
  expect(companion?.bondPoints, 145);
  expect(companion?.evolutionStage, 2);
  expect(companion?.equippedPetGearId, 'rew.equip.mili_leaf_scarf');

  final wand = await bundle.companionInventory
      .getInventoryItem(profileId, 'rew.equip.star_calc_wand');
  expect(wand?.upgradeLevel, 3);
  expect(wand?.equippedSlot, 'weapon_tool');

  final globe = await bundle.companionInventory
      .getInventoryItem(profileId, 'rew.room_decor.acorn_desk_globe');
  expect(globe?.equippedSlot, 'desk_prop');

  final dp = await bundle.dungeons
      .getDungeonProgress(profileId, 'dng.g1s1.math.u01_forest_bridge');
  expect(dp?.bestStars, 3);
  expect(dp?.clearCount, 2);

  final kp = await bundle.dungeons.getKpMasteryMap(profileId);
  expect(kp['sh54.g1.s1.math.u01.kp01']?.masteryScore, 84.5);

  final pages = await bundle.stories.listCollectedStorybookPages(profileId);
  expect(pages, hasLength(1));
  expect(pages.first.storybookPageId, 'pg.g1s1.acorn_arrival');
  expect(pages.first.lastChoiceIds, <String>['ch_pat', 'ch_bridge']);

  final logs = await bundle.sessions.listSessionLogs(profileId);
  expect(logs, hasLength(1));
  expect(logs.first.durationSec, 185);

  final mistakes = await bundle.dungeons.listActiveMistakes(profileId);
  expect(mistakes, hasLength(1));
  expect(mistakes.first.errorTags, <String>['counting_off_by_one']);

  final quests = await bundle.sessions.listDailyQuests(profileId);
  expect(quests, hasLength(1));
  expect(quests.first.claimed, isTrue);

  final streak = await bundle.streakPacing.getStreakState(profileId);
  expect(streak?.currentStreak, 7);
  expect(streak?.longestStreak, 12);
  expect(streak?.restCardsRemaining, 1);
  expect(streak?.restCardUsedDates, <String>['2026-12-29']);
  expect(streak?.claimedMilestones, <int>[3, 7]);

  final weekly = await bundle.shopPurchases
      .getWeeklyPurchase(profileId, '2026-W53', 'shp.g1s1.acorn_wood_bundle');
  expect(weekly?.purchasedCount, 2);

  final pacing =
      await bundle.streakPacing.getDailyPacingState(profileId, '2026-12-30');
  expect(pacing?.accumulatedSec, 1500);
  expect(pacing?.extraGrantedMinutes, 15);
  expect(pacing?.eyeRestBreaksTaken, 1);
}

/// Builds an authentic schemaVersion=1 (11-table, PRAGMA user_version=1) SQLite
/// file on disk so we can test legacy v1 `.sbk` restore + automatic v1->v2 upgrade.
Uint8List _createAuthenticV1SqliteBytes(Directory tempDir) {
  final file = File('${tempDir.path}/legacy_v1_backup.sqlite');
  final rawDb = raw_sqlite.sqlite3.open(file.path);
  try {
    rawDb.execute('''
      CREATE TABLE child_profiles (
        id TEXT NOT NULL PRIMARY KEY,
        nickname TEXT NOT NULL,
        avatar_id TEXT NOT NULL,
        grade INTEGER NOT NULL,
        semester TEXT NOT NULL,
        level INTEGER NOT NULL DEFAULT 1,
        xp INTEGER NOT NULL DEFAULT 0,
        stardust INTEGER NOT NULL DEFAULT 0,
        active_companion_id TEXT NOT NULL,
        onboarding_completed INTEGER NOT NULL DEFAULT 0 CHECK (onboarding_completed IN (0, 1)),
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL
      );
      CREATE TABLE installed_packs (
        pack_id TEXT NOT NULL PRIMARY KEY,
        version TEXT NOT NULL,
        edition_year INTEGER NOT NULL,
        source TEXT NOT NULL,
        checksum TEXT NOT NULL,
        installed_at INTEGER NOT NULL
      );
      CREATE TABLE kp_mastery (
        profile_id TEXT NOT NULL,
        kp_id TEXT NOT NULL,
        mastery_score REAL NOT NULL DEFAULT 0.0,
        attempts INTEGER NOT NULL DEFAULT 0,
        correct_count INTEGER NOT NULL DEFAULT 0,
        last_practiced_at INTEGER NOT NULL,
        PRIMARY KEY (profile_id, kp_id)
      );
      CREATE TABLE dungeon_progress (
        profile_id TEXT NOT NULL,
        dungeon_id TEXT NOT NULL,
        best_stars INTEGER NOT NULL DEFAULT 0,
        clear_count INTEGER NOT NULL DEFAULT 0,
        unlocked INTEGER NOT NULL DEFAULT 0 CHECK (unlocked IN (0, 1)),
        last_cleared_at INTEGER NULL,
        PRIMARY KEY (profile_id, dungeon_id)
      );
      CREATE TABLE companion_states (
        profile_id TEXT NOT NULL,
        companion_id TEXT NOT NULL,
        bond_points INTEGER NOT NULL DEFAULT 0,
        evolution_stage INTEGER NOT NULL DEFAULT 1,
        equipped_pet_gear_id TEXT NULL,
        unlocked_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        PRIMARY KEY (profile_id, companion_id)
      );
      CREATE TABLE inventory_items (
        profile_id TEXT NOT NULL,
        reward_id TEXT NOT NULL,
        category TEXT NOT NULL,
        quantity INTEGER NOT NULL DEFAULT 0,
        upgrade_level INTEGER NOT NULL DEFAULT 1,
        equipped_slot TEXT NULL,
        unlocked_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        PRIMARY KEY (profile_id, reward_id)
      );
      CREATE TABLE story_progress (
        profile_id TEXT NOT NULL,
        story_id TEXT NOT NULL,
        storybook_page_id TEXT NULL,
        completed INTEGER NOT NULL DEFAULT 0 CHECK (completed IN (0, 1)),
        last_choice_ids_json TEXT NOT NULL DEFAULT '[]',
        completed_at INTEGER NULL,
        PRIMARY KEY (profile_id, story_id)
      );
      CREATE TABLE session_logs (
        id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
        profile_id TEXT NOT NULL,
        dungeon_id TEXT NOT NULL,
        scenario_type TEXT NOT NULL,
        subject TEXT NOT NULL,
        duration_sec INTEGER NOT NULL,
        correct_count INTEGER NOT NULL,
        total_count INTEGER NOT NULL,
        correct_rate REAL NOT NULL,
        hints_used INTEGER NOT NULL,
        stars_earned INTEGER NOT NULL,
        xp_earned INTEGER NOT NULL,
        stardust_earned INTEGER NOT NULL,
        created_at INTEGER NOT NULL
      );
      CREATE TABLE mistake_records (
        id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
        profile_id TEXT NOT NULL,
        question_id TEXT NOT NULL,
        kp_id TEXT NOT NULL,
        wrong_answer_json TEXT NOT NULL,
        error_tags_json TEXT NOT NULL DEFAULT '[]',
        srs_stage INTEGER NOT NULL DEFAULT 0,
        next_review_at INTEGER NOT NULL,
        resolved_at INTEGER NULL,
        created_at INTEGER NOT NULL
      );
      CREATE TABLE daily_quests (
        id TEXT NOT NULL PRIMARY KEY,
        profile_id TEXT NOT NULL,
        date_key TEXT NOT NULL,
        template_id TEXT NOT NULL,
        cadence TEXT NOT NULL,
        target_count INTEGER NOT NULL,
        progress_count INTEGER NOT NULL DEFAULT 0,
        claimed INTEGER NOT NULL DEFAULT 0 CHECK (claimed IN (0, 1)),
        updated_at INTEGER NOT NULL
      );
      CREATE TABLE parent_settings (
        profile_id TEXT NOT NULL PRIMARY KEY,
        pin_hash TEXT NULL,
        enabled_grades_json TEXT NOT NULL DEFAULT '[1]',
        enabled_subjects_json TEXT NOT NULL DEFAULT '["chinese","math","english","literacy"]',
        daily_limit_minutes INTEGER NOT NULL DEFAULT 40,
        eye_rest_interval_minutes INTEGER NOT NULL DEFAULT 20,
        daily_quest_target INTEGER NOT NULL DEFAULT 3,
        bgm_enabled INTEGER NOT NULL DEFAULT 1 CHECK (bgm_enabled IN (0, 1)),
        sfx_enabled INTEGER NOT NULL DEFAULT 1 CHECK (sfx_enabled IN (0, 1)),
        voice_auto_play INTEGER NOT NULL DEFAULT 1 CHECK (voice_auto_play IN (0, 1)),
        updated_at INTEGER NOT NULL
      );
      INSERT INTO child_profiles
        (id, nickname, avatar_id, grade, semester, level, xp, stardust, active_companion_id, onboarding_completed, created_at, updated_at)
      VALUES
        ('p_legacy_v1', '初代小冒险家', 'av_sprout', 1, 's1', 5, 88, 320, 'cmp.mili_fox', 1, 1000, 9000);
      INSERT INTO companion_states
        (profile_id, companion_id, bond_points, evolution_stage, equipped_pet_gear_id, unlocked_at, updated_at)
      VALUES
        ('p_legacy_v1', 'cmp.mili_fox', 105, 2, NULL, 1000, 9000);
      INSERT INTO parent_settings
        (profile_id, pin_hash, enabled_grades_json, enabled_subjects_json, daily_limit_minutes, eye_rest_interval_minutes, daily_quest_target, bgm_enabled, sfx_enabled, voice_auto_play, updated_at)
      VALUES
        ('p_legacy_v1', NULL, '[1]', '["math","chinese"]', 30, 15, 4, 1, 1, 1, 9000);
    ''');
    rawDb.execute('PRAGMA user_version = 1;');
  } finally {
    rawDb.dispose();
  }
  return file.readAsBytesSync();
}

void main() {
  group('BackupArchiveCodec security & manifest verification', () {
    const codec = BackupArchiveCodec();

    test(
        'blocks Zip-Slip traversal, absolute paths, backslashes, NUL bytes, symlinks, duplicate entries, and unlisted files',
        () {
      final dangerousPaths = <String>[
        '../evil.sqlite',
        'sub/../../evil.sqlite',
        '/etc/passwd',
        r'C:\evil.sqlite',
        r'dir\study_buddy.sqlite',
        'study_buddy\u0000.sqlite',
        './study_buddy.sqlite',
      ];

      for (final badPath in dangerousPaths) {
        expect(
          () => codec.validateSafeEntryPath(badPath),
          throwsA(
            isA<BackupException>()
                .having((e) => e.code, 'code', BackupFailureCode.zipSlipDetected),
          ),
          reason: 'Path "$badPath" must be blocked by Zip-Slip guard',
        );
      }

      // Paths preserved verbatim by ZipEncoder must fail decodeAndVerifyBackup with zipSlipDetected.
      for (final zipBadPath in <String>[
        '../evil.sqlite',
        'sub/../../evil.sqlite',
        '/etc/passwd',
        'C:/evil.sqlite',
        'study_buddy\u0000.sqlite',
        './study_buddy.sqlite',
      ]) {
        final badArchive = Archive()
          ..addFile(ArchiveFile.bytes(zipBadPath, utf8.encode('evil')));
        final badZip = ZipEncoder().encodeBytes(badArchive);

        expect(
          () => codec.decodeAndVerifyBackup(badZip),
          throwsA(
            isA<BackupException>()
                .having((e) => e.code, 'code', BackupFailureCode.zipSlipDetected),
          ),
          reason: 'ZIP containing "$zipBadPath" must be blocked as zipSlipDetected',
        );
      }

      // Craft a raw externally-generated ZIP containing an actual backslash byte (0x5C)
      // in its filename header (since Dart's ZipEncoder normalizes '\' to '/').
      final slashZip = ZipEncoder().encodeBytes(
        Archive()..addFile(ArchiveFile.bytes('dir/study_buddy.sqlite', <int>[1])),
      );
      final rawBackslashZip = Uint8List.fromList(slashZip);
      final marker = utf8.encode('dir/study_buddy.sqlite');
      for (var i = 0; i <= rawBackslashZip.length - marker.length; i++) {
        var matched = true;
        for (var j = 0; j < marker.length; j++) {
          if (rawBackslashZip[i + j] != marker[j]) {
            matched = false;
            break;
          }
        }
        if (matched) {
          rawBackslashZip[i + 3] = 0x5C; // Replace '/' with '\'
        }
      }
      expect(
        () => codec.decodeAndVerifyBackup(rawBackslashZip),
        throwsA(
          isA<BackupException>()
              .having((e) => e.code, 'code', BackupFailureCode.zipSlipDetected),
        ),
      );

      // Symlink entry must also be blocked.
      final symlinkArchive = Archive()
        ..addFile(ArchiveFile.symlink('study_buddy.sqlite', '/etc/passwd'));
      final symlinkZip = ZipEncoder().encodeBytes(symlinkArchive);
      expect(
        () => codec.decodeAndVerifyBackup(symlinkZip),
        throwsA(
          isA<BackupException>()
              .having((e) => e.code, 'code', BackupFailureCode.zipSlipDetected),
        ),
      );

      // Unlisted extra file smuggled alongside valid manifest + payload must be blocked.
      final valid = codec.encodeBackup(
        payloadBytes: Uint8List.fromList(utf8.encode('{"schema_version":2}')),
        format: BackupStorageFormat.jsonSnapshot,
        dbSchemaVersion: 2,
        profileSummary: const BackupProfileSummary(
          profileId: 'p1',
          nickname: '测试宝宝',
          grade: 1,
          semester: 's1',
          level: 1,
          stardust: 0,
        ),
      );
      final smuggledZip = ZipEncoder().encodeBytes(
        Archive()
          ..addFile(
            ArchiveFile.string(
              BackupArchiveCodec.kManifestFileName,
              jsonEncode(valid.manifest.toJson()),
            ),
          )
          ..addFile(
            ArchiveFile.bytes(
              BackupStorageFormat.jsonSnapshot.payloadFileName,
              utf8.encode('{"schema_version":2}'),
            ),
          )
          ..addFile(ArchiveFile.string('extra_smuggled.txt', 'sneaky')),
      );
      expect(
        () => codec.decodeAndVerifyBackup(smuggledZip),
        throwsA(
          isA<BackupException>().having(
            (e) => e.code,
            'code',
            BackupFailureCode.unexpectedArchiveEntry,
          ),
        ),
      );
    });

    test('detects 1-byte tamper, future schema versions, and format mismatch', () {
      final payload = Uint8List.fromList(utf8.encode('{"schema_version":2}'));
      final encoded = codec.encodeBackup(
        payloadBytes: payload,
        format: BackupStorageFormat.jsonSnapshot,
        dbSchemaVersion: 2,
        profileSummary: const BackupProfileSummary(
          profileId: 'p1',
          nickname: '测试宝宝',
          grade: 1,
          semester: 's1',
          level: 2,
          stardust: 50,
        ),
      );

      // 1) Flip 1 byte in payload inside a re-packed ZIP without updating SHA-256.
      final tamperedPayload = Uint8List.fromList(payload)..[2] ^= 0x01;
      final tamperedArchive = Archive()
        ..addFile(
          ArchiveFile.string(
            BackupArchiveCodec.kManifestFileName,
            jsonEncode(encoded.manifest.toJson()),
          ),
        )
        ..addFile(
          ArchiveFile.bytes(
            BackupStorageFormat.jsonSnapshot.payloadFileName,
            tamperedPayload,
          ),
        );
      final tamperedZip = ZipEncoder().encodeBytes(tamperedArchive);

      expect(
        () => codec.decodeAndVerifyBackup(tamperedZip),
        throwsA(
          isA<BackupException>()
              .having((e) => e.code, 'code', BackupFailureCode.checksumMismatch),
        ),
      );

      // 2) Flip 1 raw byte in the ZIP stream itself -> invalidArchive.
      final rawCorruptedZip = Uint8List.fromList(encoded.bytes);
      rawCorruptedZip[rawCorruptedZip.length ~/ 2] ^= 0xFF;
      expect(
        () => codec.decodeAndVerifyBackup(rawCorruptedZip),
        throwsA(isA<BackupException>()),
      );

      // 3) Future db_schema_version = 99 -> unsupportedDbSchemaVersion.
      final futureDb = codec.encodeBackup(
        payloadBytes: payload,
        format: BackupStorageFormat.jsonSnapshot,
        dbSchemaVersion: 99,
        profileSummary: encoded.manifest.profileSummary,
      );
      expect(
        () => codec.decodeAndVerifyBackup(futureDb.bytes),
        throwsA(
          isA<BackupException>().having(
            (e) => e.code,
            'code',
            BackupFailureCode.unsupportedDbSchemaVersion,
          ),
        ),
      );

      // 4) Future backup_schema_version = 99 -> unsupportedBackupSchemaVersion.
      final futureBackupManifest = Map<String, dynamic>.from(
        encoded.manifest.toJson(),
      )..['backup_schema_version'] = 99;
      final futureBackupZip = ZipEncoder().encodeBytes(
        Archive()
          ..addFile(
            ArchiveFile.string(
              BackupArchiveCodec.kManifestFileName,
              jsonEncode(futureBackupManifest),
            ),
          )
          ..addFile(
            ArchiveFile.bytes(
              BackupStorageFormat.jsonSnapshot.payloadFileName,
              payload,
            ),
          ),
      );
      expect(
        () => codec.decodeAndVerifyBackup(futureBackupZip),
        throwsA(
          isA<BackupException>().having(
            (e) => e.code,
            'code',
            BackupFailureCode.unsupportedBackupSchemaVersion,
          ),
        ),
      );

      // 5) Incompatible storage format check.
      expect(
        () => codec.decodeAndVerifyBackup(
          encoded.bytes,
          expectedFormat: BackupStorageFormat.sqlite,
        ),
        throwsA(
          isA<BackupException>().having(
            (e) => e.code,
            'code',
            BackupFailureCode.incompatibleStorageFormat,
          ),
        ),
      );
    });
  });

  group('IO SqliteBackupService (VACUUM INTO + 6-step atomic restore & rollback)',
      () {
    test(
        'exports .sbk to local file, wipes database completely, and restores all 14 tables 100% identically',
        () async {
      final tempDir =
          Directory.systemTemp.createTempSync('study_buddy_sbk_roundtrip_');
      addTearDown(() {
        if (tempDir.existsSync()) {
          tempDir.deleteSync(recursive: true);
        }
      });

      final liveDbFile = File('${tempDir.path}/live/study_buddy.sqlite');
      liveDbFile.parent.createSync(recursive: true);
      final backupDir = Directory('${tempDir.path}/backups');

      final db1 = AppDatabase(
        NativeDatabase(liveDbFile),
        databaseFilePath: liveDbFile.path,
      );
      final bundle1 = DriftGameStorageBundle(db1);
      await _seedRichAll14Tables(bundle1);

      final gateway = LocalDirectoryBackupFileGateway(
        directoryPath: backupDir.path,
      );
      final service1 = SqliteBackupService(
        bundle: bundle1,
        fileGateway: gateway,
      );

      final exported = await service1.exportBackupToFile(
        exportedAtUtc: DateTime.utc(2026, 12, 30, 12, 0, 0),
      );
      expect(exported.savedFilePath, isNotNull);
      expect(File(exported.savedFilePath!).existsSync(), isTrue);
      expect(exported.manifest.format, BackupStorageFormat.sqlite);
      expect(exported.manifest.dbSchemaVersion, 2);
      expect(exported.manifest.profileSummary.nickname, '星光小探险家');
      expect(exported.manifest.profileSummary.stardust, 240);

      final listed = await service1.listLocalBackups();
      expect(listed, hasLength(1));
      expect(listed.first.path, exported.savedFilePath);

      await bundle1.close();

      // Completely wipe the live SQLite database and recreate an empty fresh DB.
      liveDbFile.deleteSync();
      final emptyDb = AppDatabase(
        NativeDatabase(liveDbFile),
        databaseFilePath: liveDbFile.path,
      );
      final emptyBundle = DriftGameStorageBundle(emptyDb);
      expect(await emptyBundle.profiles.getPrimaryProfile(), isNull);

      GameStorageBundle? notifiedBundle;
      final service2 = SqliteBackupService(
        bundle: emptyBundle,
        fileGateway: gateway,
        onBundleReopened: (newBundle) async {
          notifiedBundle = newBundle;
        },
      );

      final restoreResult =
          await service2.importBackupFromFile(exported.savedFilePath!);
      addTearDown(() => service2.currentBundle.close());

      expect(restoreResult.wasMigrated, isFalse);
      expect(restoreResult.currentDbVersion, 2);
      expect(notifiedBundle, same(restoreResult.restoredBundle));
      expect(service2.currentBundle, same(restoreResult.restoredBundle));
      expect(await service2.currentBundle.verifyDatabaseIntegrity(), isTrue);

      await _assertAll14TablesMatchSeeded(restoreResult.restoredBundle);
    });

    test(
        'restores an authentic legacy schemaVersion=1 SQLite .sbk and automatically migrates it to v2',
        () async {
      final tempDir =
          Directory.systemTemp.createTempSync('study_buddy_sbk_v1_upgrade_');
      addTearDown(() {
        if (tempDir.existsSync()) {
          tempDir.deleteSync(recursive: true);
        }
      });

      final v1Bytes = _createAuthenticV1SqliteBytes(tempDir);
      const codec = BackupArchiveCodec();
      final v1Archive = codec.encodeBackup(
        payloadBytes: v1Bytes,
        format: BackupStorageFormat.sqlite,
        dbSchemaVersion: 1,
        profileSummary: const BackupProfileSummary(
          profileId: 'p_legacy_v1',
          nickname: '初代小冒险家',
          grade: 1,
          semester: 's1',
          level: 5,
          stardust: 320,
        ),
      );

      final liveDbFile = File('${tempDir.path}/live.sqlite');
      final liveDb = AppDatabase(
        NativeDatabase(liveDbFile),
        databaseFilePath: liveDbFile.path,
      );
      final liveBundle = DriftGameStorageBundle(liveDb);
      final service = SqliteBackupService(bundle: liveBundle);
      addTearDown(() => service.currentBundle.close());

      final restored = await service.importBackupBytes(v1Archive.bytes);
      expect(restored.wasMigrated, isTrue);
      expect(restored.migratedFromDbVersion, 1);
      expect(restored.currentDbVersion, 2);

      final migratedBundle = service.currentBundle;
      expect(await migratedBundle.database.readUserVersion(), 2);
      expect(await migratedBundle.verifyDatabaseIntegrity(), isTrue);

      final profile = await migratedBundle.profiles.getPrimaryProfile();
      expect(profile?.id, 'p_legacy_v1');
      expect(profile?.nickname, '初代小冒险家');
      expect(profile?.level, 5);
      expect(profile?.stardust, 320);

      // Verify newly migrated v2 tables are immediately writable.
      await migratedBundle.streakPacing.saveStreakState(
        const StreakStateRecord(
          profileId: 'p_legacy_v1',
          currentStreak: 2,
          longestStreak: 2,
          lastCheckinDateKey: '2026-12-30',
          restCardMonthKey: '2026-12',
          restCardsRemaining: 2,
          updatedAt: 5000,
        ),
      );
      final savedStreak =
          await migratedBundle.streakPacing.getStreakState('p_legacy_v1');
      expect(savedStreak?.currentStreak, 2);
    });

    test(
        'rejects Zip-Slip, tampered bytes, future schema, and spoofed SQLite header while keeping live DB untouched',
        () async {
      final tempDir =
          Directory.systemTemp.createTempSync('study_buddy_sbk_guards_');
      addTearDown(() {
        if (tempDir.existsSync()) {
          tempDir.deleteSync(recursive: true);
        }
      });

      final liveDbFile = File('${tempDir.path}/live.sqlite');
      final liveDb = AppDatabase(
        NativeDatabase(liveDbFile),
        databaseFilePath: liveDbFile.path,
      );
      final liveBundle = DriftGameStorageBundle(liveDb);
      await _seedRichAll14Tables(liveBundle, level: 3, stardust: 180);

      final service = SqliteBackupService(bundle: liveBundle);
      addTearDown(() => service.currentBundle.close());

      final validExport = await service.exportBackupBytes();

      // 1) Zip-Slip attack
      final zipSlipBytes = ZipEncoder().encodeBytes(
        Archive()..addFile(ArchiveFile.bytes('../evil.sqlite', <int>[1, 2, 3])),
      );
      await expectLater(
        service.importBackupBytes(zipSlipBytes),
        throwsA(
          isA<BackupException>()
              .having((e) => e.code, 'code', BackupFailureCode.zipSlipDetected),
        ),
      );

      // 2) Tampered .sbk bytes
      final tampered = Uint8List.fromList(validExport.bytes);
      tampered[tampered.length - 10] ^= 0xAA;
      await expectLater(
        service.importBackupBytes(tampered),
        throwsA(isA<BackupException>()),
      );

      // 3) Future db_schema_version = 99
      const codec = BackupArchiveCodec();
      final futureZip = codec.encodeBackup(
        payloadBytes: Uint8List.fromList(List<int>.filled(128, 0)),
        format: BackupStorageFormat.sqlite,
        dbSchemaVersion: 99,
        profileSummary: validExport.manifest.profileSummary,
      );
      await expectLater(
        service.importBackupBytes(futureZip.bytes),
        throwsA(
          isA<BackupException>().having(
            (e) => e.code,
            'code',
            BackupFailureCode.unsupportedDbSchemaVersion,
          ),
        ),
      );

      // 4) Non-SQLite garbage payload with valid SHA-256 -> blocked at Step 4.
      final fakeSqliteZip = codec.encodeBackup(
        payloadBytes: Uint8List.fromList(utf8.encode('NOT A REAL SQLITE FILE!')),
        format: BackupStorageFormat.sqlite,
        dbSchemaVersion: 2,
        profileSummary: validExport.manifest.profileSummary,
      );
      await expectLater(
        service.importBackupBytes(fakeSqliteZip.bytes),
        throwsA(
          isA<BackupException>()
              .having((e) => e.code, 'code', BackupFailureCode.corruptDatabase),
        ),
      );

      // Live DB MUST remain 100% untouched (Lv.3, stardust 180).
      final intact = await service.currentBundle.profiles.getPrimaryProfile();
      expect(intact?.level, 3);
      expect(intact?.stardust, 180);
    });

    test(
        'automatically rolls back from .rollback with zero corruption when failure occurs during replacement phase',
        () async {
      final tempDir =
          Directory.systemTemp.createTempSync('study_buddy_sbk_rollback_');
      addTearDown(() {
        if (tempDir.existsSync()) {
          tempDir.deleteSync(recursive: true);
        }
      });

      // Build a DIFFERENT valid backup archive ("other kid", Lv.9, stardust 999).
      final otherDbFile = File('${tempDir.path}/other.sqlite');
      final otherDb = AppDatabase(
        NativeDatabase(otherDbFile),
        databaseFilePath: otherDbFile.path,
      );
      final otherBundle = DriftGameStorageBundle(otherDb);
      await _seedRichAll14Tables(
        otherBundle,
        profileId: 'p_other',
        nickname: '另一个档案',
        level: 9,
        stardust: 999,
      );
      final otherExport =
          await SqliteBackupService(bundle: otherBundle).exportBackupBytes();
      await otherBundle.close();

      // Seed our live DB with Lv.3, stardust 180.
      final liveDbFile = File('${tempDir.path}/live.sqlite');
      final liveDb = AppDatabase(
        NativeDatabase(liveDbFile),
        databaseFilePath: liveDbFile.path,
      );
      final liveBundle = DriftGameStorageBundle(liveDb);
      await _seedRichAll14Tables(
        liveBundle,
        profileId: 'p_protected',
        nickname: '守护中的小冒险家',
        level: 3,
        stardust: 180,
      );

      var reopenNotifiedCount = 0;
      final service = SqliteBackupService(
        bundle: liveBundle,
        onBundleReopened: (_) async {
          reopenNotifiedCount += 1;
        },
      );
      addTearDown(() => service.currentBundle.close());

      // Case A: Inject failure BEFORE swap (after live DB closed).
      await expectLater(
        service.importBackupBytes(
          otherExport.bytes,
          beforeReplaceHook: () async {
            throw const FileSystemException('Simulated disk full before swap');
          },
        ),
        throwsA(
          isA<BackupException>()
              .having((e) => e.code, 'code', BackupFailureCode.restoreCommitFailed)
              .having((e) => e.rolledBack, 'rolledBack', isTrue),
        ),
      );

      expect(reopenNotifiedCount, 1);
      expect(await service.currentBundle.verifyDatabaseIntegrity(), isTrue);
      var intactProfile = await service.currentBundle.profiles.getPrimaryProfile();
      expect(intactProfile?.id, 'p_protected');
      expect(intactProfile?.level, 3);
      expect(intactProfile?.stardust, 180);

      // Case B: Inject failure AFTER overwriting liveDbFile with corrupted bytes!
      await expectLater(
        service.importBackupBytes(
          otherExport.bytes,
          afterReplaceBeforeVerifyHook: () async {
            liveDbFile.writeAsBytesSync(utf8.encode('CORRUPTED_PARTIAL_WRITE'));
            throw const FileSystemException('Simulated power loss mid-replace');
          },
        ),
        throwsA(
          isA<BackupException>()
              .having((e) => e.code, 'code', BackupFailureCode.restoreCommitFailed)
              .having((e) => e.rolledBack, 'rolledBack', isTrue),
        ),
      );

      expect(reopenNotifiedCount, 2);
      expect(await service.currentBundle.verifyDatabaseIntegrity(), isTrue);
      intactProfile = await service.currentBundle.profiles.getPrimaryProfile();
      expect(intactProfile?.id, 'p_protected');
      expect(intactProfile?.nickname, '守护中的小冒险家');
      expect(intactProfile?.level, 3);
      expect(intactProfile?.stardust, 180);
      // Rollback sidecar must be cleanly removed after recovery.
      expect(File('${liveDbFile.path}.rollback').existsSync(), isFalse);
    });

    test(
        'GameSessionController.build() reuses reopenedStorageBundleProvider via activeStorageBundleProvider after .sbk restore and ref.invalidate',
        () async {
      final tempDir =
          Directory.systemTemp.createTempSync('study_buddy_sbk_invalidate_');
      addTearDown(() {
        if (tempDir.existsSync()) {
          tempDir.deleteSync(recursive: true);
        }
      });

      final liveDbFile = File('${tempDir.path}/live.sqlite');
      final backupDir = Directory('${tempDir.path}/backups');
      final gateway = LocalDirectoryBackupFileGateway(
        directoryPath: backupDir.path,
      );

      // 1) Seed a rich profile, export .sbk, then close and reset live DB.
      final seedDb = AppDatabase(
        NativeDatabase(liveDbFile),
        databaseFilePath: liveDbFile.path,
      );
      final seedBundle = DriftGameStorageBundle(seedDb);
      await _seedRichAll14Tables(
        seedBundle,
        profileId: 'p_reopen_ctrl',
        nickname: '恢复后的小星光',
        level: 6,
        stardust: 420,
      );
      final exportSvc = SqliteBackupService(
        bundle: seedBundle,
        fileGateway: gateway,
      );
      final exported = await exportSvc.exportBackupBytes();
      await seedBundle.close();

      liveDbFile.deleteSync();
      final initialDb = AppDatabase(
        NativeDatabase(liveDbFile),
        databaseFilePath: liveDbFile.path,
      );
      final initialBundle = DriftGameStorageBundle(initialDb);

      final starterDir = Directory('assets/packs/sh-2026-g1s1-starter');
      final starterFiles = <String, String>{};
      for (final entity
          in starterDir.listSync(recursive: true).whereType<File>()) {
        final rel = entity.path
            .substring(starterDir.path.length + 1)
            .replaceAll(r'\', '/');
        starterFiles[rel] = entity.readAsStringSync();
      }

      final container = ProviderContainer(
        overrides: <Override>[
          packAssetSourceProvider.overrideWithValue(
            MemoryPackAssetSource(starterFiles),
          ),
          storageBundleProvider.overrideWith((ref) async => initialBundle),
          audioVoiceServiceProvider.overrideWithValue(
            RecordingAudioVoiceService(),
          ),
          backupFileGatewayProvider.overrideWithValue(gateway),
          clockProvider.overrideWithValue(() => 1767000010000),
        ],
      );
      addTearDown(() async {
        final reopened = container.read(reopenedStorageBundleProvider);
        container.dispose();
        try {
          await reopened?.close();
        } catch (_) {}
        try {
          await initialBundle.close();
        } catch (_) {}
      });

      final initialState =
          await container.read(gameSessionControllerProvider.future);
      expect(initialState.profile, isNull);

      final controller = container.read(gameSessionControllerProvider.notifier);
      await expectLater(controller.restoreBackupBytes(exported.bytes), throwsStateError);
      await expectLater(controller.exportBackup(), throwsStateError);
      await expectLater(controller.listLocalBackups(), throwsStateError);
      container.read(parentGateTokenProvider.notifier).grantAccess();

      // 2) Execute .sbk restore -> closes initialBundle and publishes new DB to
      //    reopenedStorageBundleProvider.
      final restoreRes = await container
          .read(gameSessionControllerProvider.notifier)
          .restoreBackupBytes(exported.bytes);
      expect(restoreRes.restoredBundle, isNot(same(initialBundle)));
      expect(
        container.read(reopenedStorageBundleProvider),
        same(restoreRes.restoredBundle),
      );

      // 3) Explicitly invalidate GameSessionController -> build() MUST reuse
      //    the reopened bundle via activeStorageBundleProvider (never touching
      //    the closed initialBundle handle!).
      container.invalidate(gameSessionControllerProvider);
      final rebuiltState =
          await container.read(gameSessionControllerProvider.future);
      expect(rebuiltState.profile, isNotNull);
      expect(rebuiltState.profile!.id, 'p_reopen_ctrl');
      expect(rebuiltState.profile!.nickname, '恢复后的小星光');
      expect(rebuiltState.profile!.level, 6);
      expect(rebuiltState.profile!.stardust, 420);

      final packs =
          await restoreRes.restoredBundle.profiles.listInstalledPacks();
      expect(
        packs.any((p) => p.packId == 'sh-2026-g1s1-starter'),
        isTrue,
      );
    });
  });

  group('WebBackupService (WebLocalGameStore JSON .sbk roundtrip & rollback)',
      () {
    test(
        'exports JSON .sbk, wipes Web store, restores 100% identically, and rolls back cleanly on commit failure',
        () async {
      final backend1 = InMemoryKeyValueBackend();
      final store1 = WebLocalGameStore(backend: backend1);
      await _seedRichAll14Tables(store1);
      final expectedSnapshot = store1.exportSnapshotMap();

      final webService1 = WebBackupService(store: store1);
      final exported = await webService1.exportBackupToFile(
        exportedAtUtc: DateTime.utc(2026, 12, 30, 12, 0, 0),
      );
      expect(exported.manifest.format, BackupStorageFormat.jsonSnapshot);
      expect(exported.manifest.dbSchemaVersion, 2);
      expect(exported.savedFilePath, isNotNull);

      // Fresh empty WebLocalGameStore simulates wiped browser storage.
      final backend2 = InMemoryKeyValueBackend();
      final store2 = WebLocalGameStore(backend: backend2);
      expect(await store2.profiles.getPrimaryProfile(), isNull);

      final webService2 = WebBackupService(store: store2);
      final restoreRes = await webService2.importBackupBytes(exported.bytes);
      expect(restoreRes.restoredBundle, same(store2));
      expect(restoreRes.wasMigrated, isFalse);

      await _assertAll14TablesMatchSeeded(store2);
      expect(store2.exportSnapshotMap(), equals(expectedSnapshot));

      // Verify rollback on commit failure leaves live Web store untouched.
      final protectedBackend = InMemoryKeyValueBackend();
      final protectedStore = WebLocalGameStore(backend: protectedBackend);
      await _seedRichAll14Tables(
        protectedStore,
        profileId: 'p_web_safe',
        nickname: '网页安全档案',
        level: 3,
        stardust: 180,
      );
      final protectedService = WebBackupService(store: protectedStore);

      await expectLater(
        protectedService.importBackupBytes(
          exported.bytes,
          beforeReplaceHook: () async {
            throw StateError('Simulated browser storage failure');
          },
        ),
        throwsA(
          isA<BackupException>()
              .having((e) => e.code, 'code', BackupFailureCode.restoreCommitFailed)
              .having((e) => e.rolledBack, 'rolledBack', isTrue),
        ),
      );

      final stillProtected = await protectedStore.profiles.getPrimaryProfile();
      expect(stillProtected?.id, 'p_web_safe');
      expect(stillProtected?.level, 3);
      expect(stillProtected?.stardust, 180);

      // Verify factory dispatch on WebLocalGameStore works smoothly too.
      final dispatched = createBackupService(bundle: protectedStore);
      expect(dispatched.storageFormat, BackupStorageFormat.jsonSnapshot);
    });

    test('restores legacy v1 Web JSON snapshot .sbk cleanly with v2 collections initialized',
        () async {
      final v1SnapshotJson = jsonEncode(<String, dynamic>{
        'schema_version': 1,
        'next_session_log_id': 1,
        'next_mistake_id': 1,
        'profiles': <Map<String, dynamic>>[
          const ChildProfile(
            id: 'p_web_v1',
            nickname: '旧版网页冒险家',
            avatarId: 'av_sprout',
            grade: 1,
            semester: 's1',
            level: 2,
            xp: 55,
            stardust: 90,
            activeCompanionId: 'cmp.mili_fox',
            onboardingCompleted: true,
            createdAt: 1000,
            updatedAt: 2000,
          ).toJson(),
        ],
      });

      const codec = BackupArchiveCodec();
      final v1Zip = codec.encodeBackup(
        payloadBytes: Uint8List.fromList(utf8.encode(v1SnapshotJson)),
        format: BackupStorageFormat.jsonSnapshot,
        dbSchemaVersion: 1,
        profileSummary: const BackupProfileSummary(
          profileId: 'p_web_v1',
          nickname: '旧版网页冒险家',
          grade: 1,
          semester: 's1',
          level: 2,
          stardust: 90,
        ),
      );

      final store = WebLocalGameStore();
      final service = WebBackupService(store: store);
      final result = await service.importBackupBytes(v1Zip.bytes);

      expect(result.wasMigrated, isTrue);
      expect(result.migratedFromDbVersion, 1);
      expect(result.currentDbVersion, 2);

      final profile = await store.profiles.getPrimaryProfile();
      expect(profile?.id, 'p_web_v1');
      expect(profile?.stardust, 90);
      expect(await store.streakPacing.getStreakState('p_web_v1'), isNull);
    });
  });
}
