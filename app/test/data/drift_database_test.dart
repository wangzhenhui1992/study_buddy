import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:study_buddy/data/db/app_database.dart';
import 'package:study_buddy/data/db/drift_repositories.dart';
import 'package:study_buddy/domain/models/models.dart';
import 'package:study_buddy/domain/repositories/repositories.dart';

void main() {
  group('Drift AppDatabase (schemaVersion = 1, 11 tables, transactions)', () {
    test('creates all 11 schemaVersion=1 tables with exact names', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);

      expect(db.schemaVersion, 1);

      final rows = await db
          .customSelect(
            "SELECT name FROM sqlite_master WHERE type = 'table' AND name NOT LIKE 'sqlite_%'",
          )
          .get();
      final tableNames = rows.map((r) => r.read<String>('name')).toSet();

      expect(
        tableNames,
        containsAll(<String>[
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
        ]),
      );
      expect(tableNames, hasLength(11));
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
        'persists M2 SRS mistake progression, dedup, and preview logs across SQLite reopen with schemaVersion=1',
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

      final db1 = AppDatabase(NativeDatabase(dbFile));
      final bundle1 = DriftGameStorageBundle(db1);
      expect(db1.schemaVersion, 1);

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
      final db2 = AppDatabase(NativeDatabase(dbFile));
      final bundle2 = DriftGameStorageBundle(db2);
      addTearDown(bundle2.close);

      expect(db2.schemaVersion, 1);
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
  });
}
