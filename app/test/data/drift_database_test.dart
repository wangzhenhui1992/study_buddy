import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart' as raw_sqlite;
import 'package:study_buddy/data/db/app_database.dart';
import 'package:study_buddy/data/db/drift_repositories.dart';
import 'package:study_buddy/domain/models/models.dart';
import 'package:study_buddy/domain/repositories/repositories.dart';

const List<String> _kAllV2Tables = <String>[
  'child_profiles',
  'installed_packs',
  'kp_mastery',
  'dungeon_progress',
  'companion_states',
  'inventory_items',
  'story_progress',
  'session_logs',
  'mistake_records',
  'daily_quests',
  'parent_settings',
  'streak_states',
  'shop_weekly_purchases',
  'daily_pacing_states',
];

/// Creates a genuine schemaVersion=1 SQLite database on disk (11 tables,
/// `PRAGMA user_version = 1`) and populates sample rows across all 11 tables.
void _seedAuthenticV1DatabaseOnDisk(
  File dbFile, {
  bool preCreateStreakTable = false,
}) {
  final rawDb = raw_sqlite.sqlite3.open(dbFile.path);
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
      CREATE INDEX idx_session_logs_profile_time ON session_logs (profile_id, created_at);
      CREATE INDEX idx_mistake_records_profile_review ON mistake_records (profile_id, next_review_at);
      CREATE INDEX idx_daily_quests_profile_date ON daily_quests (profile_id, date_key);
    ''');

    if (preCreateStreakTable) {
      rawDb.execute('''
        CREATE TABLE streak_states (
          profile_id TEXT NOT NULL PRIMARY KEY,
          current_streak INTEGER NOT NULL DEFAULT 0,
          longest_streak INTEGER NOT NULL DEFAULT 0,
          last_checkin_date_key TEXT NULL,
          rest_card_month_key TEXT NOT NULL,
          rest_cards_remaining INTEGER NOT NULL DEFAULT 2,
          checked_in_dates_json TEXT NOT NULL DEFAULT '[]',
          rest_card_used_dates_json TEXT NOT NULL DEFAULT '[]',
          claimed_milestones_json TEXT NOT NULL DEFAULT '[]',
          updated_at INTEGER NOT NULL
        );
      ''');
    }

    // Insert real v1 data across all 11 tables.
    rawDb.execute('''
      INSERT INTO child_profiles
        (id, nickname, avatar_id, grade, semester, level, xp, stardust, active_companion_id, onboarding_completed, created_at, updated_at)
      VALUES
        ('p_v1', '旧版小冒险家', 'av_sprout', 1, 's1', 3, 280, 145, 'cmp.mili_fox', 1, 1000, 9000);
      INSERT INTO installed_packs
        (pack_id, version, edition_year, source, checksum, installed_at)
      VALUES
        ('sh-2026-g1s1-starter', '1.0.0', 2026, 'builtin', 'fnv64:v1check', 1000);
      INSERT INTO kp_mastery
        (profile_id, kp_id, mastery_score, attempts, correct_count, last_practiced_at)
      VALUES
        ('p_v1', 'sh54.g1.s1.math.u01.kp01', 62.5, 4, 3, 8000);
      INSERT INTO dungeon_progress
        (profile_id, dungeon_id, best_stars, clear_count, unlocked, last_cleared_at)
      VALUES
        ('p_v1', 'dng.g1s1.math.u01_forest_bridge', 3, 2, 1, 8000);
      INSERT INTO companion_states
        (profile_id, companion_id, bond_points, evolution_stage, equipped_pet_gear_id, unlocked_at, updated_at)
      VALUES
        ('p_v1', 'cmp.mili_fox', 95, 1, NULL, 1000, 8500);
      INSERT INTO inventory_items
        (profile_id, reward_id, category, quantity, upgrade_level, equipped_slot, unlocked_at, updated_at)
      VALUES
        ('p_v1', 'rew.pet_snack.honey_pinecone', 'pet_snack', 3, 1, NULL, 1500, 8000),
        ('p_v1', 'rew.mat.acorn_wood', 'craft_material', 7, 1, NULL, 2000, 8000);
      INSERT INTO story_progress
        (profile_id, story_id, storybook_page_id, completed, last_choice_ids_json, completed_at)
      VALUES
        ('p_v1', 'sty.g1s1.acorn_opening', 'pg.g1s1.acorn_arrival', 1, '["ch_pat"]', 1200);
      INSERT INTO session_logs
        (profile_id, dungeon_id, scenario_type, subject, duration_sec, correct_count, total_count, correct_rate, hints_used, stars_earned, xp_earned, stardust_earned, created_at)
      VALUES
        ('p_v1', 'dng.g1s1.math.u01_forest_bridge', 'consolidation', 'math', 60, 3, 3, 1.0, 0, 3, 60, 20, 8000);
      INSERT INTO mistake_records
        (profile_id, question_id, kp_id, wrong_answer_json, error_tags_json, srs_stage, next_review_at, resolved_at, created_at)
      VALUES
        ('p_v1', 'q.g1s1.math.u01_kp02_001', 'sh54.g1.s1.math.u01.kp02', '"A"', '["counting_off_by_one"]', 2, 1700000000000, NULL, 5000);
      INSERT INTO daily_quests
        (id, profile_id, date_key, template_id, cadence, target_count, progress_count, claimed, updated_at)
      VALUES
        ('dq_v1_1', 'p_v1', '2026-12-29', 'qt.daily.clear_one_stage', 'daily', 1, 1, 1, 8000);
      INSERT INTO parent_settings
        (profile_id, pin_hash, enabled_grades_json, enabled_subjects_json, daily_limit_minutes, eye_rest_interval_minutes, daily_quest_target, bgm_enabled, sfx_enabled, voice_auto_play, updated_at)
      VALUES
        ('p_v1', NULL, '[1]', '["chinese","math","english","literacy"]', 35, 15, 4, 1, 1, 1, 8000);
    ''');

    rawDb.execute('PRAGMA user_version = 1;');
  } finally {
    rawDb.dispose();
  }
}

void main() {
  late bool previousDontWarnAboutMultipleDatabases;

  setUpAll(() {
    previousDontWarnAboutMultipleDatabases =
        driftRuntimeOptions.dontWarnAboutMultipleDatabases;
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  tearDownAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases =
        previousDontWarnAboutMultipleDatabases;
  });

  group('Drift AppDatabase (schemaVersion = 2, 14 tables, migration & transactions)',
      () {
    test('creates all 14 schemaVersion=2 tables with exact names', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);

      expect(db.schemaVersion, 2);

      final rows = await db
          .customSelect(
            "SELECT name FROM sqlite_master WHERE type = 'table' AND name NOT LIKE 'sqlite_%'",
          )
          .get();
      final tableNames = rows.map((r) => r.read<String>('name')).toSet();

      expect(tableNames, containsAll(_kAllV2Tables));
      expect(tableNames, hasLength(14));
      expect(await db.readUserVersion(), 2);
      expect(await db.checkIntegrity(), isTrue);
    });

    test(
        'runSettlementTransaction commits atomically and rolls back completely on failure',
        () async {
      final db = AppDatabase(NativeDatabase.memory());
      final bundle = DriftGameStorageBundle(db);
      addTearDown(bundle.close);

      const profile = ChildProfile(
        id: 'p_atomic',
        nickname: '小果',
        avatarId: 'av_1',
        grade: 1,
        semester: 's1',
        level: 1,
        xp: 0,
        stardust: 0,
        activeCompanionId: 'cmp.mili_fox',
        onboardingCompleted: true,
        createdAt: 1000,
        updatedAt: 1000,
      );
      await bundle.createProfileTransaction(
        const CreateProfileRequest(
          profile: profile,
          starterCompanion: CompanionStateRecord(
            profileId: 'p_atomic',
            companionId: 'cmp.mili_fox',
            bondPoints: 10,
            evolutionStage: 1,
            unlockedAt: 1000,
            updatedAt: 1000,
          ),
          initialSettings: ParentSettingsRecord(
            profileId: 'p_atomic',
            updatedAt: 1000,
          ),
        ),
      );

      final settlementRequest = DungeonSettlementWriteRequest(
        updatedProfile: profile.copyWith(
          level: 1,
          xp: 60,
          stardust: 20,
          updatedAt: 5000,
        ),
        updatedCompanion: const CompanionStateRecord(
          profileId: 'p_atomic',
          companionId: 'cmp.mili_fox',
          bondPoints: 20,
          evolutionStage: 1,
          unlockedAt: 1000,
          updatedAt: 5000,
        ),
        dungeonProgress: const DungeonProgressRecord(
          profileId: 'p_atomic',
          dungeonId: 'dng.g1s1.math.u01_forest_bridge',
          bestStars: 3,
          clearCount: 1,
          unlocked: true,
          lastClearedAt: 5000,
        ),
        newlyUnlockedDungeonIds: const <String>[
          'dng.g1s1.math.u01_pinecone_boss',
        ],
        kpMasteryUpdates: const <KpMasteryRecord>[
          KpMasteryRecord(
            profileId: 'p_atomic',
            kpId: 'sh54.g1.s1.math.u01.kp01',
            masteryScore: 15.0,
            attempts: 1,
            correctCount: 1,
            lastPracticedAt: 5000,
          ),
        ],
        itemDrops: const <String, int>{
          'rew.mat.acorn_wood': 3,
          'rew.badge.first_clear': 1,
        },
        rewardCategoryById: const <String, String>{
          'rew.mat.acorn_wood': 'craft_material',
          'rew.badge.first_clear': 'badge',
        },
        sessionLog: const SessionLogRecord(
          profileId: 'p_atomic',
          dungeonId: 'dng.g1s1.math.u01_forest_bridge',
          scenarioType: 'consolidation',
          subject: 'math',
          durationSec: 45,
          correctCount: 3,
          totalCount: 3,
          correctRate: 1.0,
          hintsUsed: 0,
          starsEarned: 3,
          xpEarned: 60,
          stardustEarned: 20,
          createdAt: 5000,
        ),
        nowMs: 5000,
      );

      // 1) Failure mid-transaction MUST roll back every table cleanly.
      await expectLater(
        bundle.runSettlementTransaction(
          settlementRequest,
          beforeCommitHook: () async {
            throw StateError('Simulated crash before commit');
          },
        ),
        throwsStateError,
      );

      final afterRollbackProfile =
          await bundle.profiles.getProfileById('p_atomic');
      expect(afterRollbackProfile!.xp, 0);
      expect(afterRollbackProfile.stardust, 0);
      expect(
        (await bundle.companionInventory.getCompanion('p_atomic', 'cmp.mili_fox'))!
            .bondPoints,
        10,
      );
      expect(await bundle.dungeons.listDungeonProgress('p_atomic'), isEmpty);
      expect(await bundle.dungeons.listKpMastery('p_atomic'), isEmpty);
      expect(await bundle.companionInventory.listInventory('p_atomic'), isEmpty);
      expect(await bundle.sessions.listSessionLogs('p_atomic'), isEmpty);

      // 2) Clean execution commits all tables together.
      await bundle.runSettlementTransaction(settlementRequest);

      final committedProfile = await bundle.profiles.getProfileById('p_atomic');
      expect(committedProfile!.xp, 60);
      expect(committedProfile.stardust, 20);
      expect(
        (await bundle.dungeons.getDungeonProgress(
          'p_atomic',
          'dng.g1s1.math.u01_forest_bridge',
        ))!
            .bestStars,
        3,
      );
      expect(
        (await bundle.dungeons.getDungeonProgress(
          'p_atomic',
          'dng.g1s1.math.u01_pinecone_boss',
        ))!
            .unlocked,
        isTrue,
      );
      expect(
        (await bundle.companionInventory.getInventoryItem(
          'p_atomic',
          'rew.mat.acorn_wood',
        ))!
            .quantity,
        3,
      );
      expect(await bundle.sessions.listSessionLogs('p_atomic'), hasLength(1));
    });

    test('persists full progress on disk across SQLite close & reopen',
        () async {
      final tempDir = Directory.systemTemp.createTempSync('study_buddy_db_');
      addTearDown(() {
        if (tempDir.existsSync()) {
          tempDir.deleteSync(recursive: true);
        }
      });
      final dbFile = File('${tempDir.path}/study_buddy.sqlite');

      // Session 1: write profile, installed pack, opening story, and dungeon clear.
      final db1 = AppDatabase(NativeDatabase(dbFile));
      final bundle1 = DriftGameStorageBundle(db1);

      await bundle1.profiles.upsertInstalledPack(
        const InstalledPackRecord(
          packId: 'sh-2026-g1s1-starter',
          version: '1.0.0',
          editionYear: 2026,
          source: 'builtin',
          checksum: 'fnv64:abc',
          installedAt: 1000,
        ),
      );
      await bundle1.createProfileTransaction(
        const CreateProfileRequest(
          profile: ChildProfile(
            id: 'p_reopen',
            nickname: '星光冒险家',
            avatarId: 'av_sprout',
            grade: 1,
            semester: 's1',
            activeCompanionId: 'cmp.mili_fox',
            createdAt: 1000,
            updatedAt: 1000,
          ),
          starterCompanion: CompanionStateRecord(
            profileId: 'p_reopen',
            companionId: 'cmp.mili_fox',
            bondPoints: 0,
            evolutionStage: 1,
            unlockedAt: 1000,
            updatedAt: 1000,
          ),
          initialSettings: ParentSettingsRecord(
            profileId: 'p_reopen',
            updatedAt: 1000,
          ),
        ),
      );
      await bundle1.completeStoryTransaction(
        const StoryCompletionWriteRequest(
          profileId: 'p_reopen',
          storyProgress: StoryProgressRecord(
            profileId: 'p_reopen',
            storyId: 'sty.g1s1.acorn_opening',
            storybookPageId: 'pg.g1s1.acorn_arrival',
            completed: true,
            lastChoiceIds: <String>['ch_pat'],
            completedAt: 2000,
          ),
          markOnboardingCompleted: true,
          updatedCompanion: CompanionStateRecord(
            profileId: 'p_reopen',
            companionId: 'cmp.mili_fox',
            bondPoints: 15,
            evolutionStage: 1,
            unlockedAt: 1000,
            updatedAt: 2000,
          ),
          rewardIds: <String>['rew.pet_snack.honey_pinecone'],
          rewardCategoryById: <String, String>{
            'rew.pet_snack.honey_pinecone': 'pet_snack',
          },
          nowMs: 2000,
        ),
      );
      await bundle1.close();

      // Session 2: reopen same SQLite file and verify everything survived intact.
      final db2 = AppDatabase(NativeDatabase(dbFile));
      final bundle2 = DriftGameStorageBundle(db2);
      addTearDown(bundle2.close);

      final restoredProfile = await bundle2.profiles.getPrimaryProfile();
      expect(restoredProfile, isNotNull);
      expect(restoredProfile!.nickname, '星光冒险家');
      expect(restoredProfile.onboardingCompleted, isTrue);

      final restoredPacks = await bundle2.profiles.listInstalledPacks();
      expect(restoredPacks.map((p) => p.packId), <String>['sh-2026-g1s1-starter']);

      final restoredComp = await bundle2.companionInventory
          .getCompanion('p_reopen', 'cmp.mili_fox');
      expect(restoredComp!.bondPoints, 15);

      final pages =
          await bundle2.stories.listCollectedStorybookPages('p_reopen');
      expect(pages, hasLength(1));
      expect(pages.first.storybookPageId, 'pg.g1s1.acorn_arrival');
      expect(pages.first.lastChoiceIds, <String>['ch_pat']);

      final snack = await bundle2.companionInventory
          .getInventoryItem('p_reopen', 'rew.pet_snack.honey_pinecone');
      expect(snack!.quantity, 1);
    });

    test(
        'persists M2 SRS mistake progression, dedup, and preview logs across SQLite reopen with schemaVersion=2',
        () async {
      final tempDir = Directory.systemTemp.createTempSync('study_buddy_m2_db_');
      addTearDown(() {
        if (tempDir.existsSync()) {
          tempDir.deleteSync(recursive: true);
        }
      });
      final dbFile = File('${tempDir.path}/study_buddy_m2.sqlite');

      const dayMs = 86400000;
      const t0 = 1000 * dayMs;

      final db1 = AppDatabase(NativeDatabase(dbFile), databaseFilePath: dbFile.path);
      final bundle1 = DriftGameStorageBundle(db1);
      expect(db1.schemaVersion, 2);
      expect(bundle1.databaseFilePath, dbFile.path);

      const profile = ChildProfile(
        id: 'p_m2_disk',
        nickname: '小侦探',
        avatarId: 'av_1',
        grade: 1,
        semester: 's1',
        activeCompanionId: 'cmp.mili_fox',
        onboardingCompleted: true,
        createdAt: t0,
        updatedAt: t0,
      );
      await bundle1.createProfileTransaction(
        const CreateProfileRequest(
          profile: profile,
          starterCompanion: CompanionStateRecord(
            profileId: 'p_m2_disk',
            companionId: 'cmp.mili_fox',
            bondPoints: 10,
            evolutionStage: 1,
            unlockedAt: t0,
            updatedAt: t0,
          ),
          initialSettings: ParentSettingsRecord(
            profileId: 'p_m2_disk',
            updatedAt: t0,
          ),
        ),
      );

      // Insert mistake then promote to stage 1 (+3 days)
      final inserted = await bundle1.dungeons.upsertMistakeOnWrong(
        const MistakeRecord(
          profileId: 'p_m2_disk',
          questionId: 'q.g1s1.math.u01_kp01_001',
          kpId: 'sh54.g1.s1.math.u01.kp01',
          wrongAnswerJson: '["T3"]',
          errorTags: <String>['counting_off_by_one'],
          srsStage: 0,
          nextReviewAt: t0 + dayMs,
          createdAt: t0,
        ),
      );
      await bundle1.dungeons.updateMistake(
        inserted.copyWith(
          srsStage: 1,
          nextReviewAt: t0 + 4 * dayMs,
        ),
      );

      await bundle1.completePreviewTransaction(
        PreviewCompletionWriteRequest(
          updatedProfile: profile.copyWith(
            xp: 20,
            stardust: 10,
            updatedAt: t0 + 1000,
          ),
          sessionLog: const SessionLogRecord(
            profileId: 'p_m2_disk',
            dungeonId: 'mat.g1s1.math.u01_add10_preview',
            scenarioType: 'preview',
            subject: 'math',
            durationSec: 50,
            correctCount: 2,
            totalCount: 2,
            correctRate: 1.0,
            hintsUsed: 0,
            starsEarned: 3,
            xpEarned: 20,
            stardustEarned: 10,
            createdAt: t0 + 1000,
          ),
          nowMs: t0 + 1000,
        ),
      );
      await bundle1.close();

      // Cold reopen from disk
      final db2 = AppDatabase(NativeDatabase(dbFile), databaseFilePath: dbFile.path);
      final bundle2 = DriftGameStorageBundle(db2);
      addTearDown(bundle2.close);

      expect(db2.schemaVersion, 2);
      final active = await bundle2.dungeons.listActiveMistakes('p_m2_disk');
      expect(active, hasLength(1));
      expect(active.first.srsStage, 1);
      expect(active.first.nextReviewAt, t0 + 4 * dayMs);
      expect(active.first.errorTags, <String>['counting_off_by_one']);

      final logs = await bundle2.sessions.listSessionLogs('p_m2_disk');
      expect(logs, hasLength(1));
      expect(logs.first.scenarioType, 'preview');
      expect(logs.first.dungeonId, 'mat.g1s1.math.u01_add10_preview');
    });

    test(
        'upgrades an authentic schemaVersion=1 SQLite file on disk to schemaVersion=2 with zero data loss across all 11 legacy tables and full v2 usability',
        () async {
      final tempDir = Directory.systemTemp.createTempSync('study_buddy_v1_v2_');
      addTearDown(() {
        if (tempDir.existsSync()) {
          tempDir.deleteSync(recursive: true);
        }
      });
      final dbFile = File('${tempDir.path}/legacy_v1.sqlite');
      _seedAuthenticV1DatabaseOnDisk(dbFile);

      // Open legacy v1 database with v2 AppDatabase -> triggers onUpgrade(1 -> 2).
      final db = AppDatabase(NativeDatabase(dbFile), databaseFilePath: dbFile.path);
      final bundle = DriftGameStorageBundle(db);

      expect(await db.readUserVersion(), 2);
      expect(await db.checkIntegrity(), isTrue);

      final rows = await db
          .customSelect(
            "SELECT name FROM sqlite_master WHERE type = 'table' AND name NOT LIKE 'sqlite_%'",
          )
          .get();
      final tableNames = rows.map((r) => r.read<String>('name')).toSet();
      expect(tableNames, containsAll(_kAllV2Tables));
      expect(tableNames, hasLength(14));

      // Verify 100% lossless preservation of all 11 v1 tables.
      final profile = await bundle.profiles.getPrimaryProfile();
      expect(profile, isNotNull);
      expect(profile!.id, 'p_v1');
      expect(profile.nickname, '旧版小冒险家');
      expect(profile.level, 3);
      expect(profile.xp, 280);
      expect(profile.stardust, 145);
      expect(profile.onboardingCompleted, isTrue);

      final packs = await bundle.profiles.listInstalledPacks();
      expect(packs, hasLength(1));
      expect(packs.first.checksum, 'fnv64:v1check');

      final mastery = await bundle.dungeons.getKpMasteryMap('p_v1');
      expect(mastery['sh54.g1.s1.math.u01.kp01']?.masteryScore, 62.5);

      final dp = await bundle.dungeons
          .getDungeonProgress('p_v1', 'dng.g1s1.math.u01_forest_bridge');
      expect(dp?.bestStars, 3);
      expect(dp?.clearCount, 2);

      final companion =
          await bundle.companionInventory.getCompanion('p_v1', 'cmp.mili_fox');
      expect(companion?.bondPoints, 95);
      expect(companion?.evolutionStage, 1);

      final snack = await bundle.companionInventory
          .getInventoryItem('p_v1', 'rew.pet_snack.honey_pinecone');
      expect(snack?.quantity, 3);

      final wood = await bundle.companionInventory
          .getInventoryItem('p_v1', 'rew.mat.acorn_wood');
      expect(wood?.quantity, 7);

      final pages = await bundle.stories.listCollectedStorybookPages('p_v1');
      expect(pages, hasLength(1));
      expect(pages.first.storybookPageId, 'pg.g1s1.acorn_arrival');

      final logs = await bundle.sessions.listSessionLogs('p_v1');
      expect(logs, hasLength(1));
      expect(logs.first.xpEarned, 60);

      final mistakes = await bundle.dungeons.listActiveMistakes('p_v1');
      expect(mistakes, hasLength(1));
      expect(mistakes.first.srsStage, 2);
      expect(mistakes.first.errorTags, <String>['counting_off_by_one']);

      final quests = await bundle.sessions.listDailyQuests('p_v1');
      expect(quests, hasLength(1));
      expect(quests.first.claimed, isTrue);

      final settings = await bundle.profiles.getParentSettings('p_v1');
      expect(settings?.dailyLimitMinutes, 35);
      expect(settings?.eyeRestIntervalMinutes, 15);
      expect(settings?.dailyQuestTarget, 4);

      // Verify all 3 new v2 tables accept writes and survive reopen.
      await bundle.streakPacing.saveStreakState(
        const StreakStateRecord(
          profileId: 'p_v1',
          currentStreak: 4,
          longestStreak: 6,
          lastCheckinDateKey: '2026-12-30',
          restCardMonthKey: '2026-12',
          restCardsRemaining: 1,
          checkedInDates: <String>['2026-12-27', '2026-12-28', '2026-12-30'],
          restCardUsedDates: <String>['2026-12-29'],
          claimedMilestones: <int>[3],
          updatedAt: 10000,
        ),
      );
      await bundle.shopPurchases.upsertWeeklyPurchase(
        const ShopWeeklyPurchaseRecord(
          profileId: 'p_v1',
          weekKey: '2026-W53',
          shopItemId: 'shp.g1s1.acorn_wood_bundle',
          purchasedCount: 2,
          updatedAt: 10000,
        ),
      );
      await bundle.streakPacing.saveDailyPacingState(
        const DailyPacingStateRecord(
          profileId: 'p_v1',
          dateKey: '2026-12-30',
          accumulatedSec: 900,
          continuousSec: 300,
          extraGrantedMinutes: 15,
          eyeRestBreaksTaken: 1,
          updatedAt: 10000,
        ),
      );
      await bundle.close();

      // Reopen upgraded file cleanly.
      final db2 = AppDatabase(NativeDatabase(dbFile), databaseFilePath: dbFile.path);
      final bundle2 = DriftGameStorageBundle(db2);
      addTearDown(bundle2.close);

      final streak = await bundle2.streakPacing.getStreakState('p_v1');
      expect(streak?.currentStreak, 4);
      expect(streak?.restCardsRemaining, 1);
      expect(streak?.restCardUsedDates, <String>['2026-12-29']);
      expect(streak?.claimedMilestones, <int>[3]);

      final weekly = await bundle2.shopPurchases
          .getWeeklyPurchase('p_v1', '2026-W53', 'shp.g1s1.acorn_wood_bundle');
      expect(weekly?.purchasedCount, 2);

      final pacing =
          await bundle2.streakPacing.getDailyPacingState('p_v1', '2026-12-30');
      expect(pacing?.accumulatedSec, 900);
      expect(pacing?.extraGrantedMinutes, 15);
      expect(pacing?.eyeRestBreaksTaken, 1);
    });

    test('onUpgrade(1 -> 2) is idempotent even when a v2 table already exists',
        () async {
      final tempDir =
          Directory.systemTemp.createTempSync('study_buddy_v1_idem_');
      addTearDown(() {
        if (tempDir.existsSync()) {
          tempDir.deleteSync(recursive: true);
        }
      });
      final dbFile = File('${tempDir.path}/partial_v1.sqlite');
      _seedAuthenticV1DatabaseOnDisk(dbFile, preCreateStreakTable: true);

      final db = AppDatabase(NativeDatabase(dbFile));
      addTearDown(db.close);

      expect(await db.readUserVersion(), 2);
      expect(await db.checkIntegrity(), isTrue);

      final rows = await db
          .customSelect(
            "SELECT name FROM sqlite_master WHERE type = 'table' AND name NOT LIKE 'sqlite_%'",
          )
          .get();
      expect(rows.map((r) => r.read<String>('name')).toSet(), hasLength(14));
    });

    test(
        'exportSnapshotToPath (VACUUM INTO) creates a consistent standalone SQLite snapshot with all 14 tables',
        () async {
      final tempDir =
          Directory.systemTemp.createTempSync('study_buddy_vacuum_');
      addTearDown(() {
        if (tempDir.existsSync()) {
          tempDir.deleteSync(recursive: true);
        }
      });
      final liveFile = File('${tempDir.path}/live.sqlite');
      final snapshotFile = File('${tempDir.path}/snapshot.sqlite');

      final liveDb =
          AppDatabase(NativeDatabase(liveFile), databaseFilePath: liveFile.path);
      final liveBundle = DriftGameStorageBundle(liveDb);
      addTearDown(liveBundle.close);

      await liveBundle.createProfileTransaction(
        const CreateProfileRequest(
          profile: ChildProfile(
            id: 'p_snap',
            nickname: '快照小探险家',
            avatarId: 'av_1',
            grade: 1,
            semester: 's1',
            level: 2,
            xp: 120,
            stardust: 200,
            activeCompanionId: 'cmp.mili_fox',
            onboardingCompleted: true,
            createdAt: 1000,
            updatedAt: 1000,
          ),
          starterCompanion: CompanionStateRecord(
            profileId: 'p_snap',
            companionId: 'cmp.mili_fox',
            bondPoints: 110,
            evolutionStage: 2,
            unlockedAt: 1000,
            updatedAt: 1000,
          ),
          initialSettings: ParentSettingsRecord(
            profileId: 'p_snap',
            pinHash: 'sha256\$deadbeef\$cafebabe',
            dailyLimitMinutes: 30,
            updatedAt: 1000,
          ),
        ),
      );
      await liveBundle.streakPacing.saveStreakState(
        const StreakStateRecord(
          profileId: 'p_snap',
          currentStreak: 7,
          longestStreak: 7,
          lastCheckinDateKey: '2026-12-30',
          restCardMonthKey: '2026-12',
          restCardsRemaining: 2,
          checkedInDates: <String>['2026-12-30'],
          claimedMilestones: <int>[3, 7],
          updatedAt: 2000,
        ),
      );
      await liveBundle.executeShopPurchaseTransaction(
        const ShopPurchaseTransactionRequest(
          profileId: 'p_snap',
          weekKey: '2026-W53',
          shopItemId: 'shp.g1s1.honey_pinecone',
          rewardId: 'rew.pet_snack.honey_pinecone',
          rewardCategory: 'pet_snack',
          quantity: 1,
          stardustPrice: 15,
          stockLimitPerWeek: 5,
          nowMs: 2500,
        ),
      );

      await liveBundle.exportSqliteSnapshotToPath(snapshotFile.path);
      expect(snapshotFile.existsSync(), isTrue);
      expect(snapshotFile.lengthSync(), greaterThan(0));

      final snapDb = AppDatabase(NativeDatabase(snapshotFile));
      final snapBundle = DriftGameStorageBundle(snapDb);
      addTearDown(snapBundle.close);

      expect(await snapBundle.verifyDatabaseIntegrity(), isTrue);
      expect(await snapDb.readUserVersion(), 2);

      final snapProfile = await snapBundle.profiles.getPrimaryProfile();
      expect(snapProfile?.nickname, '快照小探险家');
      expect(snapProfile?.stardust, 185);

      final snapStreak = await snapBundle.streakPacing.getStreakState('p_snap');
      expect(snapStreak?.currentStreak, 7);
      expect(snapStreak?.claimedMilestones, <int>[3, 7]);

      final snapPurchase = await snapBundle.shopPurchases
          .getWeeklyPurchase('p_snap', '2026-W53', 'shp.g1s1.honey_pinecone');
      expect(snapPurchase?.purchasedCount, 1);

      final snapSettings =
          await snapBundle.profiles.getParentSettings('p_snap');
      expect(snapSettings?.pinHash, 'sha256\$deadbeef\$cafebabe');
      expect(snapSettings?.dailyLimitMinutes, 30);
    });
  });
}
