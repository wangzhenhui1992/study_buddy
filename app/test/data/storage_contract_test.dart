import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:study_buddy/data/db/app_database.dart';
import 'package:study_buddy/data/db/drift_repositories.dart';
import 'package:study_buddy/data/storage/web_local_game_store.dart';
import 'package:study_buddy/domain/models/models.dart';
import 'package:study_buddy/domain/repositories/repositories.dart';
import 'package:study_buddy/domain/srs/srs.dart';

typedef StorageHarnessFactory = Future<GameStorageBundle> Function();

void runSharedStorageContractSuite(
  String label,
  StorageHarnessFactory createBundle,
) {
  group('GameStorageBundle contract [$label]', () {
    test('profile, onboarding story, dungeon clear, replay & rollback parity',
        () async {
      final bundle = await createBundle();
      addTearDown(bundle.close);

      // Initially empty.
      expect(await bundle.profiles.getPrimaryProfile(), isNull);

      // Install pack metadata.
      await bundle.profiles.upsertInstalledPack(
        const InstalledPackRecord(
          packId: 'sh-2026-g1s1-starter',
          version: '1.0.0',
          editionYear: 2026,
          source: 'builtin',
          checksum: 'fnv64:0123',
          installedAt: 1000,
        ),
      );
      expect(await bundle.profiles.listInstalledPacks(), hasLength(1));

      // Create profile + companion + settings + initial unlocked node.
      const baseProfile = ChildProfile(
        id: 'child_01',
        nickname: '橡果小果',
        avatarId: 'av_1',
        grade: 1,
        semester: 's1',
        activeCompanionId: 'cmp.mili_fox',
        createdAt: 1000,
        updatedAt: 1000,
      );
      await bundle.createProfileTransaction(
        const CreateProfileRequest(
          profile: baseProfile,
          starterCompanion: CompanionStateRecord(
            profileId: 'child_01',
            companionId: 'cmp.mili_fox',
            bondPoints: 0,
            evolutionStage: 1,
            unlockedAt: 1000,
            updatedAt: 1000,
          ),
          initialSettings: ParentSettingsRecord(
            profileId: 'child_01',
            updatedAt: 1000,
          ),
          initialDungeons: <DungeonProgressRecord>[
            DungeonProgressRecord(
              profileId: 'child_01',
              dungeonId: 'dng.g1s1.math.u01_forest_bridge',
              unlocked: true,
            ),
          ],
        ),
      );

      final loaded = await bundle.profiles.getPrimaryProfile();
      expect(loaded, baseProfile);
      expect(
        (await bundle.profiles.getParentSettings('child_01'))!.dailyLimitMinutes,
        40,
      );

      // Story completion transaction + rollback check.
      const storyReq = StoryCompletionWriteRequest(
        profileId: 'child_01',
        storyProgress: StoryProgressRecord(
          profileId: 'child_01',
          storyId: 'sty.g1s1.acorn_opening',
          storybookPageId: 'pg.g1s1.acorn_arrival',
          completed: true,
          lastChoiceIds: <String>['ch_wave'],
          completedAt: 2000,
        ),
        markOnboardingCompleted: true,
        updatedCompanion: CompanionStateRecord(
          profileId: 'child_01',
          companionId: 'cmp.mili_fox',
          bondPoints: 10,
          evolutionStage: 1,
          unlockedAt: 1000,
          updatedAt: 2000,
        ),
        rewardIds: <String>['rew.pet_snack.honey_pinecone'],
        rewardCategoryById: <String, String>{
          'rew.pet_snack.honey_pinecone': 'pet_snack',
        },
        nowMs: 2000,
      );

      await expectLater(
        bundle.completeStoryTransaction(
          storyReq,
          beforeCommitHook: () async => throw StateError('abort story'),
        ),
        throwsStateError,
      );
      expect(
        (await bundle.profiles.getPrimaryProfile())!.onboardingCompleted,
        isFalse,
      );
      expect(
        await bundle.stories.listCollectedStorybookPages('child_01'),
        isEmpty,
      );

      await bundle.completeStoryTransaction(storyReq);
      expect(
        (await bundle.profiles.getPrimaryProfile())!.onboardingCompleted,
        isTrue,
      );
      final pages =
          await bundle.stories.listCollectedStorybookPages('child_01');
      expect(pages, hasLength(1));
      expect(pages.first.storybookPageId, 'pg.g1s1.acorn_arrival');

      // First clear (3 stars) settlement.
      await bundle.runSettlementTransaction(
        DungeonSettlementWriteRequest(
          updatedProfile: baseProfile.copyWith(
            onboardingCompleted: true,
            xp: 60,
            stardust: 20,
            updatedAt: 3000,
          ),
          updatedCompanion: const CompanionStateRecord(
            profileId: 'child_01',
            companionId: 'cmp.mili_fox',
            bondPoints: 20,
            evolutionStage: 1,
            unlockedAt: 1000,
            updatedAt: 3000,
          ),
          dungeonProgress: const DungeonProgressRecord(
            profileId: 'child_01',
            dungeonId: 'dng.g1s1.math.u01_forest_bridge',
            bestStars: 3,
            clearCount: 1,
            unlocked: true,
            lastClearedAt: 3000,
          ),
          newlyUnlockedDungeonIds: const <String>[
            'dng.g1s1.math.u01_pinecone_boss',
          ],
          kpMasteryUpdates: const <KpMasteryRecord>[
            KpMasteryRecord(
              profileId: 'child_01',
              kpId: 'sh54.g1.s1.math.u01.kp01',
              masteryScore: 15.0,
              attempts: 1,
              correctCount: 1,
              lastPracticedAt: 3000,
            ),
          ],
          itemDrops: const <String, int>{
            'rew.pet_snack.honey_pinecone': 1,
            'rew.mat.acorn_wood': 3,
          },
          rewardCategoryById: const <String, String>{
            'rew.pet_snack.honey_pinecone': 'pet_snack',
            'rew.mat.acorn_wood': 'craft_material',
          },
          sessionLog: const SessionLogRecord(
            profileId: 'child_01',
            dungeonId: 'dng.g1s1.math.u01_forest_bridge',
            scenarioType: 'consolidation',
            subject: 'math',
            durationSec: 50,
            correctCount: 3,
            totalCount: 3,
            correctRate: 1.0,
            hintsUsed: 0,
            starsEarned: 3,
            xpEarned: 60,
            stardustEarned: 20,
            createdAt: 3000,
          ),
          nowMs: 3000,
        ),
      );

      // Replay with 2 stars: bestStars MUST stay 3 while clearCount increments to 2.
      await bundle.runSettlementTransaction(
        DungeonSettlementWriteRequest(
          updatedProfile: baseProfile.copyWith(
            onboardingCompleted: true,
            xp: 85,
            stardust: 40,
            updatedAt: 4000,
          ),
          dungeonProgress: const DungeonProgressRecord(
            profileId: 'child_01',
            dungeonId: 'dng.g1s1.math.u01_forest_bridge',
            bestStars: 2,
            clearCount: 2,
            unlocked: true,
            lastClearedAt: 4000,
          ),
          kpMasteryUpdates: const <KpMasteryRecord>[
            KpMasteryRecord(
              profileId: 'child_01',
              kpId: 'sh54.g1.s1.math.u01.kp01',
              masteryScore: 30.0,
              attempts: 2,
              correctCount: 2,
              lastPracticedAt: 4000,
            ),
          ],
          itemDrops: const <String, int>{
            'rew.mat.acorn_wood': 2,
          },
          rewardCategoryById: const <String, String>{
            'rew.mat.acorn_wood': 'craft_material',
          },
          sessionLog: const SessionLogRecord(
            profileId: 'child_01',
            dungeonId: 'dng.g1s1.math.u01_forest_bridge',
            scenarioType: 'consolidation',
            subject: 'math',
            durationSec: 40,
            correctCount: 2,
            totalCount: 3,
            correctRate: 0.67,
            hintsUsed: 1,
            starsEarned: 2,
            xpEarned: 25,
            stardustEarned: 20,
            createdAt: 4000,
          ),
          mistakes: const <MistakeRecord>[
            MistakeRecord(
              profileId: 'child_01',
              questionId: 'q.g1s1.math.u01_kp02_001',
              kpId: 'sh54.g1.s1.math.u01.kp02',
              wrongAnswerJson: '"A"',
              errorTags: <String>['counting_off_by_one'],
              srsStage: 0,
              nextReviewAt: 90400000,
              createdAt: 4000,
            ),
          ],
          nowMs: 4000,
        ),
      );

      final bridgeDp = await bundle.dungeons.getDungeonProgress(
        'child_01',
        'dng.g1s1.math.u01_forest_bridge',
      );
      expect(bridgeDp!.bestStars, 3);
      expect(bridgeDp.clearCount, 2);

      final bossDp = await bundle.dungeons.getDungeonProgress(
        'child_01',
        'dng.g1s1.math.u01_pinecone_boss',
      );
      expect(bossDp!.unlocked, isTrue);

      // Inventory quantities accumulated across story + 2 dungeon runs.
      expect(
        (await bundle.companionInventory.getInventoryItem(
          'child_01',
          'rew.pet_snack.honey_pinecone',
        ))!
            .quantity,
        2,
      );
      expect(
        (await bundle.companionInventory.getInventoryItem(
          'child_01',
          'rew.mat.acorn_wood',
        ))!
            .quantity,
        5,
      );

      final masteryMap = await bundle.dungeons.getKpMasteryMap('child_01');
      expect(masteryMap['sh54.g1.s1.math.u01.kp01']!.masteryScore, 30.0);

      final logs = await bundle.sessions.listSessionLogs('child_01');
      expect(logs, hasLength(2));
      expect(logs.first.createdAt, 4000); // Descending order

      final mistakes = await bundle.dungeons.listMistakes('child_01');
      expect(mistakes, hasLength(1));
      expect(mistakes.first.errorTags, <String>['counting_off_by_one']);

      // Daily quest roundtrip.
      await bundle.sessions.upsertDailyQuest(
        const DailyQuestRecord(
          id: 'dq_1',
          profileId: 'child_01',
          dateKey: '2026-12-29',
          templateId: 'qt.daily.clear_one_stage',
          cadence: 'daily',
          targetCount: 1,
          progressCount: 1,
          claimed: false,
          updatedAt: 4000,
        ),
      );
      expect(
        await bundle.sessions.listDailyQuests('child_01', dateKey: '2026-12-29'),
        hasLength(1),
      );
    });

    test(
        'M2 SRS mistake dedup, stage promotion/reset, due queries, and completePreviewTransaction atomic rollback parity',
        () async {
      const dayMs = SrsScheduler.kMsPerDay;
      const scheduler = SrsScheduler();
      const t0 = 100 * dayMs;

      final bundle = await createBundle();
      addTearDown(bundle.close);

      const baseProfile = ChildProfile(
        id: 'child_m2',
        nickname: '星光清雾家',
        avatarId: 'av_1',
        grade: 1,
        semester: 's1',
        activeCompanionId: 'cmp.mili_fox',
        onboardingCompleted: true,
        createdAt: t0,
        updatedAt: t0,
      );
      await bundle.createProfileTransaction(
        const CreateProfileRequest(
          profile: baseProfile,
          starterCompanion: CompanionStateRecord(
            profileId: 'child_m2',
            companionId: 'cmp.mili_fox',
            bondPoints: 10,
            evolutionStage: 1,
            unlockedAt: t0,
            updatedAt: t0,
          ),
          initialSettings: ParentSettingsRecord(
            profileId: 'child_m2',
            updatedAt: t0,
          ),
        ),
      );

      // 1) Initial wrong insert via upsertMistakeOnWrong -> stage 0, +1 day.
      final firstWrong = await bundle.dungeons.upsertMistakeOnWrong(
        scheduler.createOnWrong(
          profileId: 'child_m2',
          questionId: 'q.g1s1.math.u01_kp01_001',
          kpId: 'sh54.g1.s1.math.u01.kp01',
          wrongAnswerJson: '["T3"]',
          errorTags: const <String>['counting_off_by_one'],
          nowMs: t0,
        ),
      );
      expect(firstWrong.id, isNotNull);
      expect(firstWrong.srsStage, 0);
      expect(firstWrong.nextReviewAt, t0 + 1 * dayMs);

      // Add a second question due later (+5 days) to verify due vs active filtering.
      final laterWrong = await bundle.dungeons.upsertMistakeOnWrong(
        const MistakeRecord(
          profileId: 'child_m2',
          questionId: 'q.g1s1.math.u01_kp02_001',
          kpId: 'sh54.g1.s1.math.u01.kp02',
          wrongAnswerJson: '"A"',
          errorTags: <String>['counting_off_by_one'],
          srsStage: 0,
          nextReviewAt: t0 + 5 * dayMs,
          createdAt: t0 + 1000,
        ),
      );
      expect(laterWrong.id, isNotNull);

      expect(await bundle.dungeons.listActiveMistakes('child_m2'), hasLength(2));
      expect(
        await bundle.dungeons.listDueMistakes('child_m2', nowMs: t0 + 1 * dayMs),
        hasLength(1),
      );

      // 2) Promote firstWrong to stage 2 (+7 days) via updateMistake.
      final stage1 =
          scheduler.onReviewCorrect(existing: firstWrong, nowMs: t0 + 1 * dayMs);
      final stage2 =
          scheduler.onReviewCorrect(existing: stage1, nowMs: t0 + 4 * dayMs);
      await bundle.dungeons.updateMistake(stage2);

      final afterPromote = (await bundle.dungeons.listActiveMistakes('child_m2'))
          .firstWhere((m) => m.questionId == 'q.g1s1.math.u01_kp01_001');
      expect(afterPromote.srsStage, 2);
      expect(afterPromote.nextReviewAt, t0 + 11 * dayMs);

      // 3) Review wrong on stage 2 via upsertMistakeOnWrong -> resets in-place to stage 0,
      //    merges & deduplicates error_tags, and creates ZERO duplicate rows!
      const tWrongAgain = t0 + 12 * dayMs;
      final reset = await bundle.dungeons.upsertMistakeOnWrong(
        scheduler.createOnWrong(
          profileId: 'child_m2',
          questionId: 'q.g1s1.math.u01_kp01_001',
          kpId: 'sh54.g1.s1.math.u01.kp01',
          wrongAnswerJson: '["T5"]',
          errorTags: const <String>[
            'make_ten_split_error',
            'counting_off_by_one',
          ],
          nowMs: tWrongAgain,
        ),
      );
      expect(reset.id, firstWrong.id);
      expect(reset.srsStage, 0);
      expect(reset.nextReviewAt, tWrongAgain + 1 * dayMs);
      expect(reset.resolvedAt, isNull);
      expect(
        reset.errorTags,
        <String>['counting_off_by_one', 'make_ten_split_error'],
      );
      // Total mistakes for profile MUST still be 2 (zero duplicates!).
      expect(await bundle.dungeons.listMistakes('child_m2'), hasLength(2));

      // 4) Resolve firstWrong in a settlement transaction (`mistakeUpdates`) + verify rollback first.
      final resolvedRecord = reset.copyWith(
        srsStage: 5,
        nextReviewAt: tWrongAgain + 30 * dayMs,
        resolvedAt: tWrongAgain + 2 * dayMs,
      );
      final settleReq = DungeonSettlementWriteRequest(
        updatedProfile: baseProfile.copyWith(xp: 70, stardust: 25),
        dungeonProgress: const DungeonProgressRecord(
          profileId: 'child_m2',
          dungeonId: 'dng.g1s1.math.u01_mistake_mist',
          bestStars: 3,
          clearCount: 1,
          unlocked: true,
          lastClearedAt: tWrongAgain + 2 * dayMs,
        ),
        kpMasteryUpdates: const <KpMasteryRecord>[
          KpMasteryRecord(
            profileId: 'child_m2',
            kpId: 'sh54.g1.s1.math.u01.kp01',
            masteryScore: 40.0,
            attempts: 2,
            correctCount: 2,
            lastPracticedAt: tWrongAgain + 2 * dayMs,
          ),
        ],
        itemDrops: const <String, int>{'rew.mat.star_ore': 2},
        rewardCategoryById: const <String, String>{
          'rew.mat.star_ore': 'craft_material',
        },
        sessionLog: const SessionLogRecord(
          profileId: 'child_m2',
          dungeonId: 'dng.g1s1.math.u01_mistake_mist',
          scenarioType: 'mistake_review',
          subject: 'math',
          durationSec: 40,
          correctCount: 1,
          totalCount: 1,
          correctRate: 1.0,
          hintsUsed: 0,
          starsEarned: 3,
          xpEarned: 70,
          stardustEarned: 25,
          createdAt: tWrongAgain + 2 * dayMs,
        ),
        mistakeUpdates: <MistakeRecord>[resolvedRecord],
        nowMs: tWrongAgain + 2 * dayMs,
      );

      await expectLater(
        bundle.runSettlementTransaction(
          settleReq,
          beforeCommitHook: () async => throw StateError('abort mistake settle'),
        ),
        throwsStateError,
      );
      expect(await bundle.dungeons.listActiveMistakes('child_m2'), hasLength(2));

      await bundle.runSettlementTransaction(settleReq);
      // firstWrong is now resolved; only laterWrong remains active!
      final activeAfter = await bundle.dungeons.listActiveMistakes('child_m2');
      expect(activeAfter, hasLength(1));
      expect(activeAfter.first.questionId, 'q.g1s1.math.u01_kp02_001');

      // 5) completePreviewTransaction rollback + commit parity!
      const tPreview = tWrongAgain + 3 * dayMs;
      final previewReq = PreviewCompletionWriteRequest(
        updatedProfile: baseProfile.copyWith(
          xp: 90,
          stardust: 35,
          updatedAt: tPreview,
        ),
        updatedCompanion: const CompanionStateRecord(
          profileId: 'child_m2',
          companionId: 'cmp.mili_fox',
          bondPoints: 15,
          evolutionStage: 1,
          unlockedAt: t0,
          updatedAt: tPreview,
        ),
        kpMasteryUpdates: const <KpMasteryRecord>[
          KpMasteryRecord(
            profileId: 'child_m2',
            kpId: 'sh54.g1.s1.math.u01.kp01',
            masteryScore: 45.0,
            attempts: 3,
            correctCount: 3,
            lastPracticedAt: tPreview,
          ),
        ],
        sessionLog: const SessionLogRecord(
          profileId: 'child_m2',
          dungeonId: 'mat.g1s1.math.u01_add10_preview',
          scenarioType: 'preview',
          subject: 'math',
          durationSec: 65,
          correctCount: 2,
          totalCount: 2,
          correctRate: 1.0,
          hintsUsed: 0,
          starsEarned: 3,
          xpEarned: 20,
          stardustEarned: 10,
          createdAt: tPreview,
        ),
        mistakeUpdates: <MistakeRecord>[
          scheduler.createOnWrong(
            profileId: 'child_m2',
            questionId: 'q.g1s1.literacy.u01_kp01_001',
            kpId: 'sh54.g1.s1.literacy.u01.kp01',
            wrongAnswerJson: '{}',
            errorTags: const <String>['category_boundary_error'],
            nowMs: tPreview,
          ),
        ],
        nowMs: tPreview,
      );

      await expectLater(
        bundle.completePreviewTransaction(
          previewReq,
          beforeCommitHook: () async => throw StateError('abort preview'),
        ),
        throwsStateError,
      );
      expect((await bundle.profiles.getProfileById('child_m2'))!.xp, 70);
      expect(await bundle.dungeons.listActiveMistakes('child_m2'), hasLength(1));

      await bundle.completePreviewTransaction(previewReq);
      expect((await bundle.profiles.getProfileById('child_m2'))!.xp, 90);
      expect((await bundle.profiles.getProfileById('child_m2'))!.stardust, 35);
      expect(
        (await bundle.companionInventory
                .getCompanion('child_m2', 'cmp.mili_fox'))!
            .bondPoints,
        15,
      );
      final logsAfterPreview = await bundle.sessions.listSessionLogs('child_m2');
      expect(logsAfterPreview.first.scenarioType, 'preview');
      expect(logsAfterPreview.first.dungeonId, 'mat.g1s1.math.u01_add10_preview');
      expect(await bundle.dungeons.listActiveMistakes('child_m2'), hasLength(2));
    });
  });
}

void main() {
  runSharedStorageContractSuite(
    'Drift SQLite (memory)',
    () async => DriftGameStorageBundle(AppDatabase(NativeDatabase.memory())),
  );

  runSharedStorageContractSuite(
    'WebLocalGameStore (in-memory JSON snapshot)',
    () async => WebLocalGameStore(backend: InMemoryKeyValueBackend()),
  );

  test('WebLocalGameStore reloads full state from JSON snapshot backend',
      () async {
    final sharedBackend = InMemoryKeyValueBackend();
    final store1 = WebLocalGameStore(backend: sharedBackend);

    await store1.createProfileTransaction(
      const CreateProfileRequest(
        profile: ChildProfile(
          id: 'web_p1',
          nickname: '网页小探险家',
          avatarId: 'av_2',
          grade: 2,
          semester: 's1',
          stardust: 50,
          activeCompanionId: 'cmp.momo_owl',
          onboardingCompleted: true,
          createdAt: 1000,
          updatedAt: 1000,
        ),
        starterCompanion: CompanionStateRecord(
          profileId: 'web_p1',
          companionId: 'cmp.momo_owl',
          bondPoints: 45,
          evolutionStage: 1,
          unlockedAt: 1000,
          updatedAt: 1000,
        ),
        initialSettings: ParentSettingsRecord(
          profileId: 'web_p1',
          updatedAt: 1000,
        ),
      ),
    );
    await store1.stories.upsertStoryProgress(
      const StoryProgressRecord(
        profileId: 'web_p1',
        storyId: 'sty.g1s1.acorn_opening',
        storybookPageId: 'pg.g1s1.acorn_arrival',
        completed: true,
        lastChoiceIds: <String>['ch_pat'],
        completedAt: 2000,
      ),
    );

    // Simulate browser page reload by instantiating a brand new store over same backend.
    final store2 = WebLocalGameStore(backend: sharedBackend);
    final restored = await store2.profiles.getPrimaryProfile();
    expect(restored?.nickname, '网页小探险家');
    expect(restored?.stardust, 50);
    expect(
      (await store2.companionInventory.getCompanion('web_p1', 'cmp.momo_owl'))
          ?.bondPoints,
      45,
    );
    expect(
      (await store2.stories.listCollectedStorybookPages('web_p1')).first
          .storybookPageId,
      'pg.g1s1.acorn_arrival',
    );
  });
}
