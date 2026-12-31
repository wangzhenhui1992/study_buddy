import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:study_buddy/data/audio/audio_voice_service.dart';
import 'package:study_buddy/data/db/drift_repositories.dart';
import 'package:study_buddy/data/storage/web_local_game_store.dart';
import 'package:study_buddy/domain/dungeon/dungeon.dart';
import 'package:study_buddy/domain/models/models.dart';
import 'package:study_buddy/domain/repositories/repositories.dart';
import 'package:study_buddy/domain/video/video.dart';
import 'package:study_buddy/features/providers/providers.dart';

import '../features/test_harness.dart';

// Reject the write that changes the specified collection, even when earlier
// writes have already persisted part of the result.
class _QuotaBackend extends InMemoryKeyValueBackend {
  String? reject;
  int writes = 0;

  @override
  void write(String key, String value) {
    writes++;
    if (reject != null &&
        jsonEncode(jsonDecode(read(key)!)[reject]) !=
            jsonEncode(jsonDecode(value)[reject])) {
      throw StateError('injected write failure');
    }
    super.write(key, value);
  }
}

class _ReadbackFault extends DelegatingGameStorageBundle {
  _ReadbackFault(super.inner);
  bool fail = false;

  @override
  StoryProgressRepository get stories {
    if (fail) throw StateError('injected readback failure');
    return super.stories;
  }
}

const _id = 'profile_primary';
const _wood = 'rew.mat.acorn_wood';
const _snack = 'rew.pet_snack.honey_pinecone';

Future<Map<String, Object?>> _snapshot(GameStorageBundle db) async => {
  'profile': await db.profiles.getPrimaryProfile(),
  'pets': await db.companionInventory.listCompanions(_id),
  'items': await db.companionInventory.listInventory(_id),
  'dungeons': await db.dungeons.listDungeonProgress(_id),
  'mastery': await db.dungeons.listKpMastery(_id),
  'mistakes': await db.dungeons.listMistakes(_id),
  'logs': await db.sessions.listSessionLogs(_id),
  'streak': await db.streakPacing.getStreakState(_id),
  'quests': await db.sessions.listDailyQuests(_id),
};

void main() {
  for (final web in [false, true]) {
    group(web ? 'Web' : 'Drift', () {
      late GameStorageBundle db;
      late _ReadbackFault guarded;
      late _QuotaBackend backend;
      late ProviderContainer container;
      late GameSessionController controller;
      late DateTime now;
      late File sqlite;

      AppGameState game() =>
          container.read(gameSessionControllerProvider).requireValue;
      int progress(String template) => game().allActiveQuests
          .singleWhere((q) => q.templateId == template)
          .progressCount;

      Future<void> open({bool seed = false}) async {
        db = web
            ? WebLocalGameStore(backend: backend)
            : createDiskDriftBundle(sqlite);
        if (seed) await seedCompletedOnboardingProfile(db, stardust: 80);
        guarded = _ReadbackFault(db);
        container = ProviderContainer(
          overrides: buildTestOverrides(
            storage: guarded,
            voiceService: RecordingAudioVoiceService(),
            clock: () => now.millisecondsSinceEpoch,
          ),
        );
        await container.read(gameSessionControllerProvider.future);
        controller = container.read(gameSessionControllerProvider.notifier);
      }

      Future<void> close() async {
        container.dispose();
        await db.close();
      }

      Future<void> restart() async {
        final before = await _snapshot(db);
        await close();
        await open();
        expect(await _snapshot(db), before);
      }

      setUp(() async {
        now = DateTime(2026, 12, 27, 23, 59); // Sunday
        backend = _QuotaBackend();
        if (!web) {
          final dir = await Directory.systemTemp.createTemp('activity_');
          addTearDown(() => dir.delete(recursive: true));
          sqlite = File('${dir.path}/game.sqlite');
        }
        await open(seed: true);
        addTearDown(close);
      });

      Future<void> expectRollback(
        String table,
        Future<void> Function() submit,
      ) async {
        final before = await _snapshot(db);
        final published = game();
        final diskBefore = backend.read(kWebPreviewStorageNamespace);
        final sql = web ? null : (db as DriftGameStorageBundle).database;
        backend.reject = table;
        // Let rollover create empty tasks. Fail on the later progress write.
        final onProgress = table == 'daily_quests'
            ? 'WHEN NEW.progress_count > 0'
            : '';
        await sql?.customStatement('''
          CREATE TEMP TRIGGER reject_write BEFORE INSERT ON $table $onProgress
          BEGIN SELECT RAISE(ABORT, 'injected write failure'); END
        ''');
        try {
          await expectLater(
            submit(),
            throwsA(
              predicate<Object>(
                (error) => error.toString().contains('injected write failure'),
              ),
            ),
          );
          expect(await _snapshot(db), before);
          expect(game(), same(published));
          expect(backend.read(kWebPreviewStorageNamespace), diskBefore);
        } finally {
          backend.reject = null;
          await sql?.customStatement('DROP TRIGGER reject_write');
        }
      }

      Future<void> clearBridge() async {
        final state = game();
        final dungeon =
            state.pack.dungeonsById['dng.g1s1.math.u01_forest_bridge']!;
        await controller.settleDungeonSession(
          dungeon: dungeon,
          settlement: DungeonSettlementResult(
            dungeonId: dungeon.dungeonId,
            isFirstClear: true,
            starsEarned: 3,
            firstAttemptCorrectCount: 3,
            totalQuestions: 3,
            firstAttemptAccuracy: 1,
            hintsUsedTotal: 0,
            xpEarned: 60,
            stardustEarned: 20,
            companionBondEarned: 10,
            itemDrops: const {_wood: 3},
            updatedKpMastery: const {},
            recordedMistakes: const [],
            durationSec: 30,
            victoryStoryId: null,
          ),
        );
      }

      test(
        'failing to reload an activity rolls back the entire result',
        () async {
          final before = await _snapshot(db);
          guarded.fail = true;
          await expectLater(clearBridge(), throwsStateError);
          expect(await _snapshot(db), before);
          guarded.fail = false;
          await clearBridge();
          expect(game().recentSessions, hasLength(1));
          expect(game().inventoryByRewardId[_wood]!.quantity, 3);
        },
      );

      test(
        'one clear, one drop and one log after quest write failure and retry',
        () async {
          await expectRollback('daily_quests', clearBridge);
          await restart();
          final writes = backend.writes;
          await clearBridge();
          if (web) expect(backend.writes, writes + 1);
          await restart();
          final saved = game();
          expect(saved.profile!.xp, 60);
          expect(saved.inventoryByRewardId[_wood]!.quantity, 3);
          expect(saved.recentSessions, hasLength(1));
          expect(saved.streakState!.currentStreak, 1);
          expect(progress('qt.daily.clear_one_stage'), 1);
          expect(progress('qt.weekly.five_adventures'), 1);
        },
      );

      test('Sunday to Monday uses the new board, retains prior weeks and claimed rewards', () async {
        final sunday = game().allActiveQuests;
        now = DateTime(2026, 12, 28, 8);
        await expectRollback('daily_quests', clearBridge);
        await clearBridge();
        for (final q in sunday) {
          final stored = await db.sessions.getDailyQuest(_id, q.id);
          expect(stored!.toJson(), q.toJson());
        }
        expect(game().dailyQuests.first.dateKey, '2026-12-28');
        expect(game().weeklyQuests.first.dateKey, '2026-W53');
        expect(progress('qt.daily.clear_one_stage'), 1);
        expect(progress('qt.weekly.five_adventures'), 1);
        final completed = game().dailyQuests.firstWhere((q) => q.isCompleted);
        expect(
          (await controller.claimQuestReward(completed.id)).isSuccess,
          isTrue,
        );
        await clearBridge();
        expect(progress('qt.weekly.five_adventures'), 2);
        expect(
          (await controller.claimQuestReward(completed.id)).isSuccess,
          isFalse,
        );
        expect(game().streakState!.currentStreak, 1);
      });

      test(
        'daily rollover keeps weekly progress and awards the third day once',
        () async {
          await clearBridge();
          now = DateTime(2026, 12, 28, 8);
          await clearBridge();
          now = DateTime(2026, 12, 29, 8);
          await expectRollback('streak_states', clearBridge);
          final writes = backend.writes;
          await clearBridge();
          if (web) expect(backend.writes, writes + 1);
          expect(game().streakState!.claimedMilestones, [3]);
          expect(game().profile!.stardust, 80 + 3 * 20 + 20);
          await clearBridge();
          await restart();
          expect(game().profile!.stardust, 80 + 4 * 20 + 20);
          expect(game().streakState!.currentStreak, 3);
          expect(progress('qt.weekly.five_adventures'), 3);
          expect(progress('qt.daily.clear_one_stage'), 1);
        },
      );

      test('practice saves mistakes, mastery and check-in together', () async {
        final q = game().pack.questionsById['q.g1s1.math.u01_kp01_001']!;
        final evaluator = container.read(questionEvaluatorProvider);
        Future<MistakeRecord?> answer(String tile) =>
            controller.recordPracticeAttempt(
              question: q,
              evaluation: evaluator.evaluate(q, [tile]),
            );
        await expectRollback('kp_mastery', () => answer('T3'));
        final wrong = await answer('T3');
        expect(wrong!.id, isNotNull);
        expect(game().activeMistakes.single.id, wrong.id);
        expect(game().streakState!.currentStreak, 0);
        await expectRollback('streak_states', () => answer('T4'));
        expect(await answer('T4'), isNull);
        expect(game().streakState!.currentStreak, 1);
        final kp = game().kpMasteryById[q.kpIds.first]!;
        expect(kp.attempts, 2);
        expect(kp.correctCount, 1);
        expect(game().recentSessions, isEmpty);
      });

      test(
        'review promotion, quest credit and check-in survive only on success',
        () async {
          final q = game().pack.questionsById['q.g1s1.math.u01_kp01_001']!;
          final wrong = await controller.recordPracticeAttempt(
            question: q,
            evaluation: container.read(questionEvaluatorProvider).evaluate(q, [
              'T3',
            ]),
          );
          now = DateTime(2026, 12, 29, 8);
          final stage =
              game().pack.dungeonsById['dng.g1s1.math.u01_mistake_mist']!;
          const fsm = PlaySessionFsm();
          final start = fsm.start(
            dungeon: stage,
            questions: [q],
            previousClearCount: 0,
            activeMistakesByQuestionId: {q.questionId: wrong!},
            startedAtMs: now.millisecondsSinceEpoch - 5000,
          );
          final result = fsm.advanceAfterCorrect(
            fsm.submitAnswer(start, ['T4']),
            profileId: _id,
            existingMasteryByKpId: game().kpMasteryById,
            nowMs: now.millisecondsSinceEpoch,
          );
          Future<void> review() => controller.settleDungeonSession(
            dungeon: stage,
            settlement: result.settlement!,
          );
          await expectRollback('daily_quests', review);
          await review();
          await restart();
          expect(game().activeMistakes.single.srsStage, 1);
          expect(progress('qt.daily.clear_mistakes'), 1);
          expect(progress('qt.builtin.weekly_clear_mistakes'), 1);
          expect(game().recentSessions.single.scenarioType, 'mistake_review');
        },
      );

      for (final video in [false, true]) {
        test(
          '${video ? 'video' : 'preview'} rewards and check-in roll back with the quest',
          () async {
            final pack = game().pack;
            Future<void> complete() async {
              if (!video) {
                await controller.completePreviewMaterial(
                  material: pack.materials.first,
                );
                return;
              }
              final lesson = game().playableVideos.first;
              const fsm = VideoLessonSessionFsm();
              var session = fsm.start(lesson: lesson, localMp4Available: false);
              for (
                var i = 0;
                i <= session.scenes.length && !session.isCompleted;
                i++
              ) {
                session = session.isPausedForCheck
                    ? fsm.completePauseCheck(
                        session,
                        session.activePauseSceneId!,
                      )
                    : fsm.nextScene(session);
              }
              await controller.completeVideoLesson(
                video: lesson,
                completion: session.completionResult!,
              );
            }

            await expectRollback('daily_quests', complete);
            await complete();
            expect(
              game().recentSessions.single.scenarioType,
              video ? 'video_lesson' : 'preview',
            );
            expect(game().streakState!.currentStreak, 1);
            expect(progress('qt.daily.preview_one'), 1);
          },
        );
      }

      test(
        'care and forging consume items once, without a learning check-in',
        () async {
          for (final item in {
            _wood: 3,
            'rew.mat.star_ore': 2,
            _snack: 2,
          }.entries) {
            await db.companionInventory.addInventoryQuantity(
              profileId: _id,
              rewardId: item.key,
              delta: item.value,
              category: item.key == _snack ? 'pet_snack' : 'craft_material',
              nowMs: now.millisecondsSinceEpoch,
            );
          }
          await controller.reload();
          Future<void> feed() =>
              controller.feedActiveCompanion(snackRewardId: _snack);
          Future<void> forge() =>
              controller.executeForgeRecipe('rec.g1s1.craft_star_calc_wand');
          await expectRollback('daily_quests', feed);
          await feed();
          expect(game().inventoryByRewardId[_snack]!.quantity, 1);
          expect(progress('qt.builtin.weekly_habit_care'), 1);
          final lastWeek = game().weeklyQuests.singleWhere(
            (q) => q.templateId == 'qt.builtin.weekly_habit_care',
          );
          now = DateTime(2026, 12, 28, 9);
          await expectRollback('daily_quests', forge);
          await forge();
          await restart();
          final saved = await db.sessions.getDailyQuest(_id, lastWeek.id);
          expect(saved!.toJson(), lastWeek.toJson());
          expect(progress('qt.builtin.weekly_habit_care'), 1);
          expect(
            game().inventoryByRewardId['rew.equip.star_calc_wand']!.quantity,
            1,
          );
          expect(game().profile!.stardust, 50);
          expect(game().streakState!.currentStreak, 0);
          expect(game().recentSessions, isEmpty);
        },
      );
    });
  }
}
