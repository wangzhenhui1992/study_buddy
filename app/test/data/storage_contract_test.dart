import 'dart:convert';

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
        checkin: const StreakCheckinWriteRequest(
          profileId: 'child_m2',
          streakState: StreakStateRecord(
            profileId: 'child_m2', currentStreak: 1, longestStreak: 1,
            restCardMonthKey: '2026-12', updatedAt: tPreview,
          ),
          questUpdates: [
            DailyQuestRecord(
              id: 'daily_preview', profileId: 'child_m2',
              dateKey: '2026-12-31', templateId: 'qt.preview',
              cadence: 'daily', targetCount: 1, progressCount: 1,
              claimed: false, updatedAt: tPreview,
            ),
          ],
          nowMs: tPreview,
        ),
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

      expect(await bundle.streakPacing.getStreakState('child_m2'), isNull);
      expect(await bundle.sessions.getDailyQuest('child_m2', 'daily_preview'), isNull);
      expect(await bundle.sessions.completedLessonKeys('child_m2'), isEmpty);
      await bundle.completePreviewTransaction(previewReq);
      expect((await bundle.streakPacing.getStreakState('child_m2'))?.currentStreak, 1);
      expect((await bundle.sessions.getDailyQuest('child_m2', 'daily_preview'))?.progressCount, 1);
      expect(await bundle.sessions.completedLessonKeys('child_m2'),
          {('preview', 'mat.g1s1.math.u01_add10_preview')});
      expect(await bundle.sessions.completedLessonKeys('another_child'), isEmpty);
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

    test(
        'M2 QA #3: id-less promoted/resolved MistakeRecord in mistakeUpdates updates in-place without resetting to stage 0',
        () async {
      const dayMs = SrsScheduler.kMsPerDay;
      const t0 = 200 * dayMs;
      final bundle = await createBundle();
      addTearDown(bundle.close);

      const profile = ChildProfile(
        id: 'child_qa3',
        nickname: '防重置测试',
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
          profile: profile,
          starterCompanion: CompanionStateRecord(
            profileId: 'child_qa3',
            companionId: 'cmp.mili_fox',
            bondPoints: 0,
            evolutionStage: 1,
            unlockedAt: t0,
            updatedAt: t0,
          ),
          initialSettings: ParentSettingsRecord(
            profileId: 'child_qa3',
            updatedAt: t0,
          ),
        ),
      );

      final seed1 = await bundle.dungeons.upsertMistakeOnWrong(
        const MistakeRecord(
          profileId: 'child_qa3',
          questionId: 'q.g1s1.math.u01_kp01_001',
          kpId: 'sh54.g1.s1.math.u01.kp01',
          wrongAnswerJson: '"B"',
          errorTags: <String>['counting_off_by_one'],
          srsStage: 0,
          nextReviewAt: t0 + dayMs,
          createdAt: t0,
        ),
      );
      final seed2 = await bundle.dungeons.upsertMistakeOnWrong(
        const MistakeRecord(
          profileId: 'child_qa3',
          questionId: 'q.g1s1.math.u01_kp02_001',
          kpId: 'sh54.g1.s1.math.u01.kp02',
          wrongAnswerJson: '"C"',
          errorTags: <String>['make_ten_split_error'],
          srsStage: 0,
          nextReviewAt: t0 + dayMs,
          createdAt: t0 + 100,
        ),
      );

      // 1) Settlement receives id == null promoted record (srsStage = 2) -> MUST promote in-place!
      await bundle.runSettlementTransaction(
        DungeonSettlementWriteRequest(
          updatedProfile: profile.copyWith(xp: 50, updatedAt: t0 + 2 * dayMs),
          dungeonProgress: const DungeonProgressRecord(
            profileId: 'child_qa3',
            dungeonId: 'dng.g1s1.math.u01_mistake_mist',
            bestStars: 3,
            clearCount: 1,
            unlocked: true,
            lastClearedAt: t0 + 2 * dayMs,
          ),
          kpMasteryUpdates: const <KpMasteryRecord>[],
          itemDrops: const <String, int>{},
          rewardCategoryById: const <String, String>{},
          sessionLog: const SessionLogRecord(
            profileId: 'child_qa3',
            dungeonId: 'dng.g1s1.math.u01_mistake_mist',
            scenarioType: 'mistake_review',
            subject: 'math',
            durationSec: 30,
            correctCount: 1,
            totalCount: 1,
            correctRate: 1.0,
            hintsUsed: 0,
            starsEarned: 3,
            xpEarned: 50,
            stardustEarned: 15,
            createdAt: t0 + 2 * dayMs,
          ),
          mistakeUpdates: const <MistakeRecord>[
            MistakeRecord(
              // Intentionally id == null!
              profileId: 'child_qa3',
              questionId: 'q.g1s1.math.u01_kp01_001',
              kpId: 'sh54.g1.s1.math.u01.kp01',
              wrongAnswerJson: '"B"',
              errorTags: <String>[],
              srsStage: 2,
              nextReviewAt: t0 + 9 * dayMs,
              createdAt: t0,
            ),
          ],
          nowMs: t0 + 2 * dayMs,
        ),
      );

      final allAfterSettle = await bundle.dungeons.listMistakes('child_qa3');
      expect(allAfterSettle, hasLength(2));
      final promoted = allAfterSettle
          .firstWhere((m) => m.questionId == 'q.g1s1.math.u01_kp01_001');
      expect(promoted.id, seed1.id);
      expect(promoted.srsStage, 2);
      expect(promoted.nextReviewAt, t0 + 9 * dayMs);
      expect(promoted.errorTags, <String>['counting_off_by_one']);

      // 2) Preview transaction receives id == null resolved record (resolvedAt != null) -> MUST resolve in-place!
      await bundle.completePreviewTransaction(
        PreviewCompletionWriteRequest(
          updatedProfile: profile.copyWith(xp: 70, updatedAt: t0 + 3 * dayMs),
          sessionLog: const SessionLogRecord(
            profileId: 'child_qa3',
            dungeonId: 'mat.g1s1.math.u01_add10_preview',
            scenarioType: 'preview',
            subject: 'math',
            durationSec: 40,
            correctCount: 2,
            totalCount: 2,
            correctRate: 1.0,
            hintsUsed: 0,
            starsEarned: 3,
            xpEarned: 20,
            stardustEarned: 10,
            createdAt: t0 + 3 * dayMs,
          ),
          mistakeUpdates: const <MistakeRecord>[
            MistakeRecord(
              // Intentionally id == null and srsStage == 0 but resolvedAt != null!
              profileId: 'child_qa3',
              questionId: 'q.g1s1.math.u01_kp02_001',
              kpId: 'sh54.g1.s1.math.u01.kp02',
              wrongAnswerJson: '"C"',
              errorTags: <String>['make_ten_split_error'],
              srsStage: 0,
              nextReviewAt: t0 + 33 * dayMs,
              resolvedAt: t0 + 3 * dayMs,
              createdAt: t0 + 100,
            ),
          ],
          nowMs: t0 + 3 * dayMs,
        ),
      );

      final allAfterPreview = await bundle.dungeons.listMistakes('child_qa3');
      expect(allAfterPreview, hasLength(2));
      final resolved = allAfterPreview
          .firstWhere((m) => m.questionId == 'q.g1s1.math.u01_kp02_001');
      expect(resolved.id, seed2.id);
      expect(resolved.resolvedAt, t0 + 3 * dayMs);
      expect(await bundle.dungeons.listActiveMistakes('child_qa3'), hasLength(1));
    });

    test(
        'M3 RPG treehouse: feedCompanion, switchCompanion, equipInventorySlot & equipPetGear single-source-of-truth + rollback parity',
        () async {
      final bundle = await createBundle();
      addTearDown(bundle.close);

      const profile = ChildProfile(
        id: 'child_m3_rpg',
        nickname: '树屋养成家',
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
      );
      await bundle.createProfileTransaction(
        const CreateProfileRequest(
          profile: profile,
          starterCompanion: CompanionStateRecord(
            profileId: 'child_m3_rpg',
            companionId: 'cmp.mili_fox',
            bondPoints: 80,
            evolutionStage: 1,
            unlockedAt: 1000,
            updatedAt: 1000,
          ),
          initialSettings: ParentSettingsRecord(
            profileId: 'child_m3_rpg',
            updatedAt: 1000,
          ),
        ),
      );

      // Seed snacks, hero equipment (2 head items + 1 wand), decor, and pet_gear.
      await bundle.companionInventory.addInventoryQuantity(
        profileId: 'child_m3_rpg',
        rewardId: 'rew.pet_snack.honey_pinecone',
        category: 'pet_snack',
        delta: 1,
        nowMs: 1100,
      );
      for (final entry in <String, String>{
        'rew.equip.star_headband': 'equipment',
        'rew.equip.acorn_cap': 'equipment',
        'rew.equip.star_calc_wand': 'equipment',
        'rew.room_decor.star_lantern': 'room_decor',
        'rew.equip.mili_leaf_scarf': 'equipment',
      }.entries) {
        await bundle.companionInventory.addInventoryQuantity(
          profileId: 'child_m3_rpg',
          rewardId: entry.key,
          category: entry.value,
          delta: 1,
          nowMs: 1100,
        );
      }

      // 1) Feed companion rollback then commit -> stage 1 -> stage 2, snack 1 -> 0.
      const feedReq = FeedCompanionRequest(
        profileId: 'child_m3_rpg',
        snackRewardId: 'rew.pet_snack.honey_pinecone',
        snackQuantity: 1,
        updatedCompanion: CompanionStateRecord(
          profileId: 'child_m3_rpg',
          companionId: 'cmp.mili_fox',
          bondPoints: 105,
          evolutionStage: 2,
          unlockedAt: 1000,
          updatedAt: 2000,
        ),
        nowMs: 2000,
      );

      await expectLater(
        bundle.feedCompanionTransaction(
          feedReq,
          beforeCommitHook: () async => throw StateError('abort feed'),
        ),
        throwsStateError,
      );
      expect(
        (await bundle.companionInventory
                .getInventoryItem('child_m3_rpg', 'rew.pet_snack.honey_pinecone'))!
            .quantity,
        1,
      );
      expect(
        (await bundle.companionInventory
                .getCompanion('child_m3_rpg', 'cmp.mili_fox'))!
            .evolutionStage,
        1,
      );

      await bundle.feedCompanionTransaction(feedReq);
      expect(
        (await bundle.companionInventory
                .getInventoryItem('child_m3_rpg', 'rew.pet_snack.honey_pinecone'))!
            .quantity,
        0,
      );
      final evolved = await bundle.companionInventory
          .getCompanion('child_m3_rpg', 'cmp.mili_fox');
      expect(evolved!.bondPoints, 105);
      expect(evolved.evolutionStage, 2);

      // Feeding again with 0 snacks MUST throw and preserve state.
      await expectLater(
        bundle.feedCompanionTransaction(feedReq),
        throwsStateError,
      );

      // 2) Equip hero slots + atomic slot replacement + decor slot + reject pet_gear here.
      await bundle.equipInventorySlotTransaction(
        const EquipInventorySlotRequest(
          profileId: 'child_m3_rpg',
          slot: 'head',
          rewardId: 'rew.equip.star_headband',
          nowMs: 2100,
        ),
      );
      await bundle.equipInventorySlotTransaction(
        const EquipInventorySlotRequest(
          profileId: 'child_m3_rpg',
          slot: 'wall_lantern',
          rewardId: 'rew.room_decor.star_lantern',
          nowMs: 2150,
        ),
      );

      // Replace head slot atomically: star_headband cleared, acorn_cap equipped.
      await expectLater(
        bundle.equipInventorySlotTransaction(
          const EquipInventorySlotRequest(
            profileId: 'child_m3_rpg',
            slot: 'head',
            rewardId: 'rew.equip.acorn_cap',
            nowMs: 2200,
          ),
          beforeCommitHook: () async => throw StateError('abort swap'),
        ),
        throwsStateError,
      );
      expect(
        (await bundle.companionInventory
                .getInventoryItem('child_m3_rpg', 'rew.equip.star_headband'))!
            .equippedSlot,
        'head',
      );

      await bundle.equipInventorySlotTransaction(
        const EquipInventorySlotRequest(
          profileId: 'child_m3_rpg',
          slot: 'head',
          rewardId: 'rew.equip.acorn_cap',
          nowMs: 2200,
        ),
      );
      expect(
        (await bundle.companionInventory
                .getInventoryItem('child_m3_rpg', 'rew.equip.star_headband'))!
            .equippedSlot,
        isNull,
      );
      expect(
        (await bundle.companionInventory
                .getInventoryItem('child_m3_rpg', 'rew.equip.acorn_cap'))!
            .equippedSlot,
        'head',
      );
      expect(
        (await bundle.companionInventory
                .getInventoryItem('child_m3_rpg', 'rew.room_decor.star_lantern'))!
            .equippedSlot,
        'wall_lantern',
      );

      // Unequip head slot (rewardId == null).
      await bundle.equipInventorySlotTransaction(
        const EquipInventorySlotRequest(
          profileId: 'child_m3_rpg',
          slot: 'head',
          rewardId: null,
          nowMs: 2250,
        ),
      );
      expect(
        (await bundle.companionInventory
                .getInventoryItem('child_m3_rpg', 'rew.equip.acorn_cap'))!
            .equippedSlot,
        isNull,
      );

      // Single-source-of-truth guard: pet_gear MUST be rejected in equipInventorySlotTransaction.
      await expectLater(
        bundle.equipInventorySlotTransaction(
          const EquipInventorySlotRequest(
            profileId: 'child_m3_rpg',
            slot: 'pet_gear',
            rewardId: 'rew.equip.mili_leaf_scarf',
            nowMs: 2300,
          ),
        ),
        throwsArgumentError,
      );

      // Unowned item MUST be rejected.
      await expectLater(
        bundle.equipInventorySlotTransaction(
          const EquipInventorySlotRequest(
            profileId: 'child_m3_rpg',
            slot: 'cloak',
            rewardId: 'rew.equip.not_owned',
            nowMs: 2300,
          ),
        ),
        throwsStateError,
      );

      // 3) Equip pet_gear on companion_states.equipped_pet_gear_id only (never inventory.equippedSlot).
      await bundle.equipPetGearTransaction(
        const EquipPetGearRequest(
          profileId: 'child_m3_rpg',
          companionId: 'cmp.mili_fox',
          petGearRewardId: 'rew.equip.mili_leaf_scarf',
          nowMs: 2400,
        ),
      );
      expect(
        (await bundle.companionInventory
                .getCompanion('child_m3_rpg', 'cmp.mili_fox'))!
            .equippedPetGearId,
        'rew.equip.mili_leaf_scarf',
      );
      expect(
        (await bundle.companionInventory
                .getInventoryItem('child_m3_rpg', 'rew.equip.mili_leaf_scarf'))!
            .equippedSlot,
        isNull,
      );

      // 4) Adopt & switch to cmp.momo_owl, then switch back -> mili_fox retains bond=105, stage=2, scarf!
      await expectLater(
        bundle.switchCompanionTransaction(
          const SwitchCompanionRequest(
            profileId: 'child_m3_rpg',
            companionId: 'cmp.momo_owl',
            nowMs: 2500,
          ),
          beforeCommitHook: () async => throw StateError('abort switch'),
        ),
        throwsStateError,
      );
      expect(
        (await bundle.profiles.getProfileById('child_m3_rpg'))!
            .activeCompanionId,
        'cmp.mili_fox',
      );

      await bundle.switchCompanionTransaction(
        const SwitchCompanionRequest(
          profileId: 'child_m3_rpg',
          companionId: 'cmp.momo_owl',
          nowMs: 2500,
        ),
      );
      expect(
        (await bundle.profiles.getProfileById('child_m3_rpg'))!
            .activeCompanionId,
        'cmp.momo_owl',
      );
      final momo = await bundle.companionInventory
          .getCompanion('child_m3_rpg', 'cmp.momo_owl');
      expect(momo, isNotNull);
      expect(momo!.evolutionStage, 1);
      expect(momo.equippedPetGearId, isNull);

      await bundle.switchCompanionTransaction(
        const SwitchCompanionRequest(
          profileId: 'child_m3_rpg',
          companionId: 'cmp.mili_fox',
          nowMs: 2600,
        ),
      );
      final miliBack = await bundle.companionInventory
          .getCompanion('child_m3_rpg', 'cmp.mili_fox');
      expect(miliBack!.bondPoints, 105);
      expect(miliBack.evolutionStage, 2);
      expect(miliBack.equippedPetGearId, 'rew.equip.mili_leaf_scarf');
    });

    test(
        'M3 economy, quests, streak, pacing & parent config atomic transactions + rollback parity',
        () async {
      final bundle = await createBundle();
      addTearDown(bundle.close);

      const profile = ChildProfile(
        id: 'child_m3_econ',
        nickname: '小工匠',
        avatarId: 'av_1',
        grade: 1,
        semester: 's1',
        level: 2,
        xp: 120,
        stardust: 100,
        activeCompanionId: 'cmp.mili_fox',
        onboardingCompleted: true,
        createdAt: 1000,
        updatedAt: 1000,
      );
      await bundle.createProfileTransaction(
        const CreateProfileRequest(
          profile: profile,
          starterCompanion: CompanionStateRecord(
            profileId: 'child_m3_econ',
            companionId: 'cmp.mili_fox',
            bondPoints: 20,
            evolutionStage: 1,
            unlockedAt: 1000,
            updatedAt: 1000,
          ),
          initialSettings: ParentSettingsRecord(
            profileId: 'child_m3_econ',
            updatedAt: 1000,
          ),
        ),
      );

      // Seed forge materials: 6 acorn_wood, 5 star_ore.
      await bundle.companionInventory.addInventoryQuantity(
        profileId: 'child_m3_econ',
        rewardId: 'rew.mat.acorn_wood',
        category: 'craft_material',
        delta: 6,
        nowMs: 1100,
      );
      await bundle.companionInventory.addInventoryQuantity(
        profileId: 'child_m3_econ',
        rewardId: 'rew.mat.star_ore',
        category: 'craft_material',
        delta: 5,
        nowMs: 1100,
      );

      // 1) Forge craft (rollback then commit), synthesize, upgrade Lv.1 -> Lv.2.
      const craftWandReq = ForgeTransactionRequest(
        profileId: 'child_m3_econ',
        recipeId: 'rec.g1s1.craft_star_calc_wand',
        recipeType: 'craft',
        stardustCost: 30,
        consumedIngredients: <String, int>{
          'rew.mat.acorn_wood': 3,
          'rew.mat.star_ore': 2,
        },
        outputRewardId: 'rew.equip.star_calc_wand',
        outputCategory: 'equipment',
        outputQuantity: 1,
        nowMs: 2000,
      );
      await expectLater(
        bundle.executeForgeTransaction(
          craftWandReq,
          beforeCommitHook: () async => throw StateError('abort forge'),
        ),
        throwsStateError,
      );
      expect(
        (await bundle.profiles.getProfileById('child_m3_econ'))!.stardust,
        100,
      );
      expect(
        (await bundle.companionInventory
                .getInventoryItem('child_m3_econ', 'rew.equip.star_calc_wand')),
        isNull,
      );

      await bundle.executeForgeTransaction(craftWandReq);
      await bundle.executeForgeTransaction(
        const ForgeTransactionRequest(
          profileId: 'child_m3_econ',
          recipeId: 'rec.g1s1.synth_starlight_oak',
          recipeType: 'synthesize',
          stardustCost: 10,
          consumedIngredients: <String, int>{
            'rew.mat.acorn_wood': 3,
            'rew.mat.star_ore': 1,
          },
          outputRewardId: 'rew.mat.starlight_oak',
          outputCategory: 'craft_material',
          outputQuantity: 1,
          nowMs: 2100,
        ),
      );
      await bundle.executeForgeTransaction(
        const ForgeTransactionRequest(
          profileId: 'child_m3_econ',
          recipeId: 'rec.g1s1.upgrade_star_calc_wand_lv2',
          recipeType: 'upgrade',
          stardustCost: 40,
          consumedIngredients: <String, int>{
            'rew.mat.starlight_oak': 1,
            'rew.mat.star_ore': 2,
          },
          outputRewardId: 'rew.equip.star_calc_wand',
          outputCategory: 'equipment',
          targetUpgradeLevel: 2,
          nowMs: 2200,
        ),
      );

      // Verify exact post-forge balances from spec scenario!
      expect(
        (await bundle.profiles.getProfileById('child_m3_econ'))!.stardust,
        20,
      );
      expect(
        (await bundle.companionInventory
                .getInventoryItem('child_m3_econ', 'rew.mat.acorn_wood'))!
            .quantity,
        0,
      );
      expect(
        (await bundle.companionInventory
                .getInventoryItem('child_m3_econ', 'rew.mat.star_ore'))!
            .quantity,
        0,
      );
      expect(
        (await bundle.companionInventory
                .getInventoryItem('child_m3_econ', 'rew.mat.starlight_oak'))!
            .quantity,
        0,
      );
      final upgradedWand = await bundle.companionInventory
          .getInventoryItem('child_m3_econ', 'rew.equip.star_calc_wand');
      expect(upgradedWand!.quantity, 1);
      expect(upgradedWand.upgradeLevel, 2);

      // Re-upgrading to level 2 MUST fail.
      await expectLater(
        bundle.executeForgeTransaction(
          const ForgeTransactionRequest(
            profileId: 'child_m3_econ',
            recipeId: 'rec.g1s1.upgrade_star_calc_wand_lv2',
            recipeType: 'upgrade',
            stardustCost: 0,
            consumedIngredients: <String, int>{},
            outputRewardId: 'rew.equip.star_calc_wand',
            outputCategory: 'equipment',
            targetUpgradeLevel: 2,
            nowMs: 2300,
          ),
        ),
        throwsStateError,
      );

      // 2) Shop purchase + weekly stock limit + rollback + next week refresh.
      // Top up stardust for shop tests.
      final topped = (await bundle.profiles.getProfileById('child_m3_econ'))!
          .copyWith(stardust: 100, updatedAt: 2400);
      await bundle.profiles.saveProfile(topped);

      const shopReq = ShopPurchaseTransactionRequest(
        profileId: 'child_m3_econ',
        weekKey: '2026-W53',
        shopItemId: 'shp.g1s1.acorn_wood_bundle',
        rewardId: 'rew.mat.acorn_wood',
        rewardCategory: 'craft_material',
        quantity: 3,
        stardustPrice: 25,
        stockLimitPerWeek: 2,
        nowMs: 2500,
      );
      await expectLater(
        bundle.executeShopPurchaseTransaction(
          shopReq,
          beforeCommitHook: () async => throw StateError('abort shop'),
        ),
        throwsStateError,
      );
      expect(
        (await bundle.profiles.getProfileById('child_m3_econ'))!.stardust,
        100,
      );
      expect(
        await bundle.shopPurchases.listWeeklyPurchases('child_m3_econ'),
        isEmpty,
      );

      await bundle.executeShopPurchaseTransaction(shopReq);
      await bundle.executeShopPurchaseTransaction(shopReq);
      // 3rd purchase in same week exceeds stockLimitPerWeek=2 -> rejected!
      await expectLater(
        bundle.executeShopPurchaseTransaction(shopReq),
        throwsStateError,
      );
      expect(
        (await bundle.profiles.getProfileById('child_m3_econ'))!.stardust,
        50,
      );
      expect(
        (await bundle.companionInventory
                .getInventoryItem('child_m3_econ', 'rew.mat.acorn_wood'))!
            .quantity,
        6,
      );
      final weekRec = await bundle.shopPurchases.getWeeklyPurchase(
        'child_m3_econ',
        '2026-W53',
        'shp.g1s1.acorn_wood_bundle',
      );
      expect(weekRec!.purchasedCount, 2);

      // Next ISO week allows buying again!
      await bundle.executeShopPurchaseTransaction(
        const ShopPurchaseTransactionRequest(
          profileId: 'child_m3_econ',
          weekKey: '2027-W01',
          shopItemId: 'shp.g1s1.acorn_wood_bundle',
          rewardId: 'rew.mat.acorn_wood',
          rewardCategory: 'craft_material',
          quantity: 3,
          stardustPrice: 25,
          stockLimitPerWeek: 2,
          nowMs: 3000,
        ),
      );
      expect(
        await bundle.shopPurchases
            .listWeeklyPurchases('child_m3_econ', weekKey: '2027-W01'),
        hasLength(1),
      );

      // 3) Quests batch upsert, cadence filtering, and atomic claim with double-claim guard.
      await bundle.sessions.upsertDailyQuests(
        const <DailyQuestRecord>[
          DailyQuestRecord(
            id: 'q_daily_1',
            profileId: 'child_m3_econ',
            dateKey: '2026-12-30',
            templateId: 'qt.daily.preview_one',
            cadence: 'daily',
            targetCount: 1,
            progressCount: 1,
            claimed: false,
            updatedAt: 3100,
          ),
          DailyQuestRecord(
            id: 'q_weekly_1',
            profileId: 'child_m3_econ',
            dateKey: '2026-W53',
            templateId: 'qt.weekly.five_adventures',
            cadence: 'weekly',
            targetCount: 5,
            progressCount: 2,
            claimed: false,
            updatedAt: 3100,
          ),
        ],
      );
      expect(
        await bundle.sessions
            .listDailyQuests('child_m3_econ', cadence: 'daily'),
        hasLength(1),
      );
      expect(
        await bundle.sessions
            .listDailyQuests('child_m3_econ', cadence: 'weekly'),
        hasLength(1),
      );

      final beforeClaimProfile =
          (await bundle.profiles.getProfileById('child_m3_econ'))!;
      // Incomplete weekly quest cannot be claimed.
      await expectLater(
        bundle.claimQuestRewardTransaction(
          QuestClaimWriteRequest(
            profileId: 'child_m3_econ',
            questId: 'q_weekly_1',
            updatedProfile: beforeClaimProfile.copyWith(xp: 999),
            nowMs: 3200,
          ),
        ),
        throwsStateError,
      );

      final claimReq = QuestClaimWriteRequest(
        profileId: 'child_m3_econ',
        questId: 'q_daily_1',
        updatedProfile: beforeClaimProfile.copyWith(
          xp: beforeClaimProfile.xp + 30,
          stardust: beforeClaimProfile.stardust + 15,
          updatedAt: 3200,
        ),
        bonusRewardId: 'rew.pet_snack.honey_pinecone',
        bonusRewardCategory: 'pet_snack',
        bonusRewardQuantity: 1,
        nowMs: 3200,
      );
      await expectLater(
        bundle.claimQuestRewardTransaction(
          claimReq,
          beforeCommitHook: () async => throw StateError('abort claim'),
        ),
        throwsStateError,
      );
      expect(
        (await bundle.sessions.getDailyQuest('child_m3_econ', 'q_daily_1'))!
            .claimed,
        isFalse,
      );

      await bundle.claimQuestRewardTransaction(claimReq);
      expect(
        (await bundle.sessions.getDailyQuest('child_m3_econ', 'q_daily_1'))!
            .claimed,
        isTrue,
      );
      expect(
        (await bundle.profiles.getProfileById('child_m3_econ'))!.stardust,
        beforeClaimProfile.stardust + 15,
      );
      // Double claim MUST throw!
      await expectLater(
        bundle.claimQuestRewardTransaction(claimReq),
        throwsStateError,
      );

      // 4) Streak check-in atomic transaction (milestone badge + profile + quest update + rollback).
      final currentProfile =
          (await bundle.profiles.getProfileById('child_m3_econ'))!;
      final streakReq = StreakCheckinWriteRequest(
        profileId: 'child_m3_econ',
        streakState: const StreakStateRecord(
          profileId: 'child_m3_econ',
          currentStreak: 7,
          longestStreak: 7,
          lastCheckinDateKey: '2026-12-30',
          restCardMonthKey: '2026-12',
          restCardsRemaining: 1,
          checkedInDates: <String>['2026-12-30'],
          restCardUsedDates: <String>['2026-12-29'],
          claimedMilestones: <int>[3, 7],
          updatedAt: 3500,
        ),
        updatedProfile: currentProfile.copyWith(
          stardust: currentProfile.stardust + 50,
          updatedAt: 3500,
        ),
        milestoneRewardIds: const <String>['rew.badge.streak_7days'],
        rewardCategoryById: const <String, String>{
          'rew.badge.streak_7days': 'badge',
        },
        questUpdates: const <DailyQuestRecord>[
          DailyQuestRecord(
            id: 'q_weekly_1',
            profileId: 'child_m3_econ',
            dateKey: '2026-W53',
            templateId: 'qt.weekly.five_adventures',
            cadence: 'weekly',
            targetCount: 5,
            progressCount: 3,
            claimed: false,
            updatedAt: 3500,
          ),
        ],
        nowMs: 3500,
      );
      await expectLater(
        bundle.recordStreakCheckinTransaction(
          streakReq,
          beforeCommitHook: () async => throw StateError('abort streak'),
        ),
        throwsStateError,
      );
      expect(await bundle.streakPacing.getStreakState('child_m3_econ'), isNull);

      await bundle.recordStreakCheckinTransaction(streakReq);
      final savedStreak =
          await bundle.streakPacing.getStreakState('child_m3_econ');
      expect(savedStreak!.currentStreak, 7);
      expect(savedStreak.claimedMilestones, <int>[3, 7]);
      expect(
        (await bundle.companionInventory
                .getInventoryItem('child_m3_econ', 'rew.badge.streak_7days'))!
            .quantity,
        1,
      );
      expect(
        (await bundle.sessions.getDailyQuest('child_m3_econ', 'q_weekly_1'))!
            .progressCount,
        3,
      );

      // 5) Daily pacing state roundtrip.
      await bundle.streakPacing.saveDailyPacingState(
        const DailyPacingStateRecord(
          profileId: 'child_m3_econ',
          dateKey: '2026-12-30',
          accumulatedSec: 1200,
          continuousSec: 0,
          extraGrantedMinutes: 15,
          eyeRestBreaksTaken: 1,
          updatedAt: 3600,
        ),
      );
      final savedPacing = await bundle.streakPacing
          .getDailyPacingState('child_m3_econ', '2026-12-30');
      expect(savedPacing!.accumulatedSec, 1200);
      expect(savedPacing.extraGrantedMinutes, 15);
      expect(
        await bundle.streakPacing.listDailyPacingStates('child_m3_econ'),
        hasLength(1),
      );

      // 6) Parent config atomic transaction (settings + grade/semester + rollback).
      final profBeforeParent =
          (await bundle.profiles.getProfileById('child_m3_econ'))!;
      final parentReq = SaveParentConfigRequest(
        settings: const ParentSettingsRecord(
          profileId: 'child_m3_econ',
          pinHash: 'sha256\$00112233\$44556677',
          enabledGrades: <int>[2],
          enabledSubjects: <String>['math', 'chinese'],
          dailyLimitMinutes: 30,
          eyeRestIntervalMinutes: 15,
          dailyQuestTarget: 4,
          bgmEnabled: false,
          sfxEnabled: true,
          voiceAutoPlay: false,
          updatedAt: 3800,
        ),
        updatedProfile: profBeforeParent.copyWith(
          grade: 2,
          semester: 's2',
          updatedAt: 3800,
        ),
      );
      await expectLater(
        bundle.saveParentConfigTransaction(
          parentReq,
          beforeCommitHook: () async => throw StateError('abort parent'),
        ),
        throwsStateError,
      );
      expect(
        (await bundle.profiles.getProfileById('child_m3_econ'))!.grade,
        1,
      );

      await bundle.saveParentConfigTransaction(parentReq);
      final savedParent =
          await bundle.profiles.getParentSettings('child_m3_econ');
      expect(savedParent!.pinHash, 'sha256\$00112233\$44556677');
      expect(savedParent.dailyLimitMinutes, 30);
      expect(savedParent.bgmEnabled, isFalse);
      final updatedProf =
          await bundle.profiles.getProfileById('child_m3_econ');
      expect(updatedProf!.grade, 2);
      expect(updatedProf.semester, 's2');
    });

    test(
        'deleteInstalledPack removes external_sbp row, forbids deleting builtin, and preserves child progress',
        () async {
      final bundle = await createBundle();
      addTearDown(bundle.close);

      await bundle.profiles.upsertInstalledPack(
        const InstalledPackRecord(
          packId: 'sh-2026-g1s1-starter',
          version: '1.0.0',
          editionYear: 2026,
          source: 'builtin',
          checksum: 'sha256:aaa',
          installedAt: 1000,
        ),
      );
      await bundle.profiles.upsertInstalledPack(
        const InstalledPackRecord(
          packId: 'sh-2026-g2s1-ext',
          version: '1.0.0',
          editionYear: 2026,
          source: 'external_sbp',
          checksum: 'sha256:bbb',
          installedAt: 2000,
        ),
      );
      await bundle.dungeons.upsertKpMastery(
        const KpMasteryRecord(
          profileId: 'child_pack_del',
          kpId: 'sh54.g2.s1.math.u01.kp01',
          masteryScore: 85.0,
          attempts: 4,
          correctCount: 4,
          lastPracticedAt: 2500,
        ),
      );

      expect(await bundle.profiles.listInstalledPacks(), hasLength(2));

      // Builtin pack deletion must be rejected.
      await expectLater(
        bundle.profiles.deleteInstalledPack('sh-2026-g1s1-starter'),
        throwsStateError,
      );
      expect(await bundle.profiles.listInstalledPacks(), hasLength(2));

      // Deleting non-existent pack ID is a safe no-op.
      await bundle.profiles.deleteInstalledPack('non-existent-pack');
      expect(await bundle.profiles.listInstalledPacks(), hasLength(2));

      // Deleting external_sbp pack removes only that row & keeps progress intact.
      await bundle.profiles.deleteInstalledPack('sh-2026-g2s1-ext');
      final remaining = await bundle.profiles.listInstalledPacks();
      expect(remaining, hasLength(1));
      expect(remaining.first.packId, 'sh-2026-g1s1-starter');

      final masteryMap =
          await bundle.dungeons.getKpMasteryMap('child_pack_del');
      expect(masteryMap['sh54.g2.s1.math.u01.kp01']?.masteryScore, 85.0);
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

  test(
      'WebLocalGameStore upgrades legacy v1 JSON snapshot smoothly and preserves all v1 collections',
      () async {
    final backend = InMemoryKeyValueBackend();
    // Seed a genuine schema_version = 1 snapshot (without v2 streak/shop/pacing keys).
    final legacyV1Json = jsonEncode(<String, dynamic>{
      'schema_version': 1,
      'next_session_log_id': 2,
      'next_mistake_id': 2,
      'profiles': <Map<String, dynamic>>[
        const ChildProfile(
          id: 'web_v1',
          nickname: '旧版网页冒险家',
          avatarId: 'av_1',
          grade: 1,
          semester: 's1',
          level: 2,
          xp: 130,
          stardust: 75,
          activeCompanionId: 'cmp.mili_fox',
          onboardingCompleted: true,
          createdAt: 1000,
          updatedAt: 2000,
        ).toJson(),
      ],
      'installed_packs': const <Map<String, dynamic>>[],
      'kp_mastery': const <Map<String, dynamic>>[],
      'dungeon_progress': const <Map<String, dynamic>>[],
      'companions': <Map<String, dynamic>>[
        const CompanionStateRecord(
          profileId: 'web_v1',
          companionId: 'cmp.mili_fox',
          bondPoints: 60,
          evolutionStage: 1,
          unlockedAt: 1000,
          updatedAt: 2000,
        ).toJson(),
      ],
      'inventory': const <Map<String, dynamic>>[],
      'stories': const <Map<String, dynamic>>[],
      'session_logs': const <Map<String, dynamic>>[],
      'mistakes': const <Map<String, dynamic>>[],
      'daily_quests': const <Map<String, dynamic>>[],
      'parent_settings': <Map<String, dynamic>>[
        const ParentSettingsRecord(
          profileId: 'web_v1',
          dailyLimitMinutes: 45,
          updatedAt: 2000,
        ).toJson(),
      ],
    });
    backend.write(kWebPreviewStorageNamespace, legacyV1Json);

    final upgraded = WebLocalGameStore(backend: backend);
    final profile = await upgraded.profiles.getPrimaryProfile();
    expect(profile?.id, 'web_v1');
    expect(profile?.stardust, 75);
    expect(await upgraded.streakPacing.getStreakState('web_v1'), isNull);
    expect(await upgraded.shopPurchases.listWeeklyPurchases('web_v1'), isEmpty);

    // Writing a v2 record persists schema_version = 2 with all 14 collections.
    await upgraded.streakPacing.saveStreakState(
      const StreakStateRecord(
        profileId: 'web_v1',
        currentStreak: 3,
        longestStreak: 3,
        lastCheckinDateKey: '2026-12-30',
        restCardMonthKey: '2026-12',
        restCardsRemaining: 2,
        checkedInDates: <String>['2026-12-28', '2026-12-29', '2026-12-30'],
        claimedMilestones: <int>[3],
        updatedAt: 3000,
      ),
    );
    final persisted = jsonDecode(backend.read(kWebPreviewStorageNamespace)!)
        as Map<String, dynamic>;
    expect(persisted['schema_version'], 2);
    expect((persisted['streak_states'] as List<dynamic>), hasLength(1));

    // Reloading confirms both legacy v1 profile and new v2 streak survived.
    final reloaded = WebLocalGameStore(backend: backend);
    expect((await reloaded.profiles.getPrimaryProfile())?.stardust, 75);
    expect(
      (await reloaded.streakPacing.getStreakState('web_v1'))?.currentStreak,
      3,
    );
  });

  test(
      'WebLocalGameStore exportSnapshotJson & restoreFromSnapshotJson support full 14-collection restore and rollback safely on invalid/future versions',
      () async {
    final store = WebLocalGameStore(backend: InMemoryKeyValueBackend());
    await store.createProfileTransaction(
      const CreateProfileRequest(
        profile: ChildProfile(
          id: 'web_bak',
          nickname: '备份小勇士',
          avatarId: 'av_1',
          grade: 1,
          semester: 's1',
          level: 3,
          xp: 250,
          stardust: 180,
          activeCompanionId: 'cmp.mili_fox',
          onboardingCompleted: true,
          createdAt: 1000,
          updatedAt: 1000,
        ),
        starterCompanion: CompanionStateRecord(
          profileId: 'web_bak',
          companionId: 'cmp.mili_fox',
          bondPoints: 120,
          evolutionStage: 2,
          unlockedAt: 1000,
          updatedAt: 1000,
        ),
        initialSettings: ParentSettingsRecord(
          profileId: 'web_bak',
          dailyLimitMinutes: 35,
          updatedAt: 1000,
        ),
      ),
    );
    await store.streakPacing.saveDailyPacingState(
      const DailyPacingStateRecord(
        profileId: 'web_bak',
        dateKey: '2026-12-30',
        accumulatedSec: 600,
        continuousSec: 120,
        extraGrantedMinutes: 0,
        eyeRestBreaksTaken: 1,
        updatedAt: 2000,
      ),
    );

    final exportedJson = store.exportSnapshotJson();

    // Reject future schema_version = 99 without mutating live store.
    final futureSnapshot = jsonDecode(exportedJson) as Map<String, dynamic>;
    futureSnapshot['schema_version'] = 99;
    await expectLater(
      store.restoreFromSnapshotMap(futureSnapshot),
      throwsFormatException,
    );
    expect((await store.profiles.getPrimaryProfile())?.stardust, 180);

    // Reject beforeCommitHook failure without mutating live store.
    await expectLater(
      store.restoreFromSnapshotJson(
        jsonEncode(<String, dynamic>{'schema_version': 2}),
        beforeCommitHook: () async => throw StateError('abort restore'),
      ),
      throwsStateError,
    );
    expect((await store.profiles.getPrimaryProfile())?.stardust, 180);

    // Restore into a brand new empty store -> 100% identical state!
    final restoredStore = WebLocalGameStore(backend: InMemoryKeyValueBackend());
    expect(await restoredStore.profiles.getPrimaryProfile(), isNull);

    await restoredStore.restoreFromSnapshotJson(exportedJson);
    final restoredProfile = await restoredStore.profiles.getPrimaryProfile();
    expect(restoredProfile?.nickname, '备份小勇士');
    expect(restoredProfile?.stardust, 180);
    expect(
      (await restoredStore.streakPacing
              .getDailyPacingState('web_bak', '2026-12-30'))
          ?.accumulatedSec,
      600,
    );
  });
}
