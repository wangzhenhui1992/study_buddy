import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:study_buddy/content_engine/content_engine.dart';
import 'package:study_buddy/data/backup/backup_service.dart';
import 'package:study_buddy/data/db/app_database.dart';
import 'package:study_buddy/data/db/drift_repositories.dart';
import 'package:study_buddy/domain/avatar/avatar_growth_calculator.dart';
import 'package:study_buddy/domain/backup/backup.dart';
import 'package:study_buddy/domain/dungeon/dungeon.dart';
import 'package:study_buddy/domain/economy/economy.dart';
import 'package:study_buddy/domain/equipment/equipment.dart';
import 'package:study_buddy/domain/models/models.dart';
import 'package:study_buddy/domain/pacing/pacing.dart';
import 'package:study_buddy/domain/pack_models/pack_models.dart';
import 'package:study_buddy/domain/parent/parent.dart';
import 'package:study_buddy/domain/quests/quests.dart';
import 'package:study_buddy/domain/repositories/repositories.dart';
import 'package:study_buddy/domain/srs/srs.dart';
import 'package:study_buddy/domain/story/story_player_fsm.dart';

/// Resolves the deterministic correct answer payload for any starter-pack
/// question encountered during 30-day headless bot simulations.
Object _correctAnswerForQuestion(QuestionItem question) {
  switch (question.questionId) {
    case 'q.g1s1.math.u01_kp01_001':
      return const <String>['T4'];
    case 'q.g1s1.math.u01_kp02_001':
      return 'B';
    case 'q.g1s1.math.u01_kp02_003':
      return 'F';
    case 'q.g1s1.math.u01_kp02_002':
      return const <String>['PLUS', 'N8'];
    case 'q.g1s1.literacy.u01_kp01_001':
      return const <String, String>{
        'it_banana': 'wet_waste',
        'it_bottle': 'recyclable',
        'it_box': 'recyclable',
        'it_apple': 'wet_waste',
      };
    default:
      final raw = question.answer.value;
      if (raw != null) {
        return raw;
      }
      throw StateError(
        'No deterministic bot answer defined for ${question.questionId}',
      );
  }
}

void _addItemDrop(
  Map<String, InventoryItemRecord> inventory, {
  required String profileId,
  required String rewardId,
  required String category,
  required int delta,
  required int nowMs,
}) {
  final existing = inventory[rewardId];
  if (existing == null) {
    inventory[rewardId] = InventoryItemRecord(
      profileId: profileId,
      rewardId: rewardId,
      category: category,
      quantity: delta,
      upgradeLevel: 1,
      unlockedAt: nowMs,
      updatedAt: nowMs,
    );
  } else {
    inventory[rewardId] = existing.copyWith(
      quantity: existing.quantity + delta,
      updatedAt: nowMs,
    );
  }
}

void _assertEconomyNonNegative({
  required ChildProfile profile,
  required Map<String, InventoryItemRecord> inventory,
  required String contextLabel,
}) {
  expect(
    profile.stardust,
    greaterThanOrEqualTo(0),
    reason: 'Stardust must never go negative ($contextLabel)',
  );
  expect(
    profile.xp,
    greaterThanOrEqualTo(0),
    reason: 'XP must never go negative ($contextLabel)',
  );
  expect(
    profile.level,
    greaterThanOrEqualTo(1),
    reason: 'Level must stay >= 1 ($contextLabel)',
  );
  for (final item in inventory.values) {
    expect(
      item.quantity,
      greaterThanOrEqualTo(0),
      reason:
          'Inventory item ${item.rewardId} quantity must never go negative ($contextLabel)',
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const growthCalc = AvatarGrowthCalculator();
  const playFsm = PlaySessionFsm();
  const bossFsm = BossBattleFsm();
  const storyFsm = StoryPlayerFsm();
  const bonusCalc = EquipmentBonusCalculator();
  const forgeEngine = ForgeEngine();
  const shopEngine = StarlightShopEngine();
  const questEngine = QuestBoardEngine();
  const streakEngine = StreakEngine();
  const pacingController = PacingController();
  const mistakeAssembler = MistakeDungeonAssembler();

  late LoadedContentPack pack;

  setUpAll(() async {
    final repo = PackRepository(assetSource: FlutterPackAssetSource());
    pack = await repo.loadBuiltinPack();
  });

  group('Task 6.1 - 30-day 3-portrait headless virtual player simulation', () {
    test(
      'Portrait A (Grade 1 slow starter): 30-day light preview/mainline/mistake review + quests + Squirrel Ali shop + Treehouse 3-stage pet evolution + Dingdang Bear forge/upgrade with zero negative economy and smooth growth',
      () {
        final bridge = pack.dungeonsById['dng.g1s1.math.u01_forest_bridge']!;
        final bridgeQuestions = pack.questionsForDungeon(bridge.dungeonId);
        final mistDungeon = pack.dungeonsById['dng.g1s1.math.u01_mistake_mist']!;
        final miliDef = pack.companionsById['cmp.mili_fox']!;
        final forge = pack.forge!;
        final shop = pack.shop!;
        forgeEngine.validateForgeConfig(forge);
        shopEngine.validateShopConfig(shop);

        final craftWand = pack.forgeRecipesById['rec.g1s1.craft_star_calc_wand']!;
        final craftCloak = pack.forgeRecipesById['rec.g1s1.craft_leaf_cloak']!;
        final craftScarf = pack.forgeRecipesById['rec.g1s1.craft_mili_scarf']!;
        final synthOak = pack.forgeRecipesById['rec.g1s1.synth_starlight_oak']!;
        final upgradeWandLv2 =
            pack.forgeRecipesById['rec.g1s1.upgrade_star_calc_wand_lv2']!;
        final shopSnack = pack.shopItemsById['shp.g1s1.honey_pinecone']!;
        final shopGlobe = pack.shopItemsById['shp.g1s1.acorn_desk_globe']!;

        const profileId = 'bot_a_g1_slow';
        final startDate = DateTime(2026, 12, 1, 16, 0);
        final day0Ms = startDate
            .subtract(const Duration(days: 1))
            .millisecondsSinceEpoch;

        var profile = ChildProfile(
          id: profileId,
          nickname: '慢热小芽',
          avatarId: 'av_1',
          grade: 1,
          semester: 's1',
          activeCompanionId: 'cmp.mili_fox',
          onboardingCompleted: true,
          createdAt: day0Ms,
          updatedAt: day0Ms,
        );
        var companion = CompanionStateRecord(
          profileId: profileId,
          companionId: 'cmp.mili_fox',
          bondPoints: 0,
          evolutionStage: 1,
          unlockedAt: day0Ms,
          updatedAt: day0Ms,
        );

        var mastery = <String, KpMasteryRecord>{};
        var inventory = <String, InventoryItemRecord>{};
        final mistakesByQuestionId = <String, MistakeRecord>{};
        final questsById = <String, DailyQuestRecord>{};
        final weeklyShopRecords = <String, ShopWeeklyPurchaseRecord>{};
        StreakStateRecord? streakState;

        var bridgeClearCount = 0;
        var mistClearCount = 0;
        var questsClaimedCount = 0;
        var shopSnackPurchases = 0;
        var forgeCraftCount = 0;
        var forgeUpgradeCount = 0;
        var feedCount = 0;
        final witnessedEvolutionStages = <int>{companion.evolutionStage};

        // Day 0: Opening branching story (`ch_pat` -> +15 bond & +1 honey_pinecone).
        var sState = storyFsm.start(pack.onboardingStory()!);
        sState = storyFsm.advance(sState);
        sState = storyFsm.selectChoice(sState, 'ch_pat');
        sState = storyFsm.advance(sState);
        sState = storyFsm.advance(sState);
        companion = growthCalc
            .applyCompanionBond(
              state: companion,
              bondDelta: sState.completionSummary!.totalBondDelta,
              companion: miliDef,
              nowMs: day0Ms,
            )
            .state;
        for (final rewId in sState.completionSummary!.rewardIds) {
          _addItemDrop(
            inventory,
            profileId: profileId,
            rewardId: rewId,
            category: pack.rewardsById[rewId]?.category ?? 'pet_snack',
            delta: 1,
            nowMs: day0Ms,
          );
        }

        // Helper to apply automatic learning check-in and quest progress.
        void applyLearningProgress({
          required DateTime localDate,
          required int nowMs,
          required String scenario,
          int count = 1,
          String? subject,
          required List<DailyQuestRecord> activeQuests,
        }) {
          final qUpdate = questEngine.applyActivity(
            activeQuests: activeQuests,
            packTemplates: pack.questTemplates,
            event: QuestActivityEvent(
              triggerScenario: scenario,
              count: count,
              subject: subject,
            ),
            nowMs: nowMs,
          );
          for (final changed in qUpdate.changedQuests) {
            questsById[changed.id] = changed;
          }

          final checkin = streakEngine.recordLearningCheckin(
            profileId: profileId,
            existing: streakState,
            localDate: localDate,
            nowMs: nowMs,
            profile: profile,
            growthStages: pack.growthStages,
            rewardsById: pack.rewardsById,
            questUpdates: qUpdate.changedQuests,
          );
          streakState = checkin.updatedState;
          if (checkin.updatedProfile != null) {
            profile = checkin.updatedProfile!;
          }
          for (final badgeId in checkin.unlockedBadgeIds) {
            _addItemDrop(
              inventory,
              profileId: profileId,
              rewardId: badgeId,
              category: pack.rewardsById[badgeId]?.category ?? 'badge',
              delta: 1,
              nowMs: nowMs,
            );
          }
        }

        for (var day = 1; day <= 30; day++) {
          final localDate = startDate.add(Duration(days: day - 1));
          final dateKey = LocalDateKeys.formatDateKey(localDate);
          final weekKey = LocalDateKeys.formatIsoWeekKey(localDate);
          final nowMs = localDate.millisecondsSinceEpoch;

          final prevLevel = profile.level;
          final prevBond = companion.bondPoints;
          final prevStage = companion.evolutionStage;

          // 1) Ensure daily (4) & weekly (3) quests idempotently.
          final hasActiveMistakes =
              mistakesByQuestionId.values.any((m) => m.resolvedAt == null);
          final board = questEngine.ensureQuestsForDate(
            profileId: profileId,
            packTemplates: pack.questTemplates,
            existingQuests: questsById.values.toList(),
            localDate: localDate,
            dailyQuestTarget: 4,
            hasActiveMistakes: hasActiveMistakes,
            nowMs: nowMs,
          );
          for (final created in board.newlyCreatedQuests) {
            questsById[created.id] = created;
          }

          List<DailyQuestRecord> currentActiveQuests() {
            return <DailyQuestRecord>[
              for (final q in board.allActiveQuests) questsById[q.id] ?? q,
            ];
          }

          // Recompute equipment + pet bonuses for today.
          EquipmentBonusSummary currentBonuses() => bonusCalc.compute(
                inventory: inventory.values.toList(),
                rewardsById: pack.rewardsById,
                activeCompanionState: companion,
                activeCompanionDefinition: miliDef,
              );

          // 2) Light preview on odd days (+20 XP, +10 stardust, +5 bond).
          if (day.isOdd) {
            final b = currentBonuses();
            profile = growthCalc
                .applyXp(
                  profile: profile,
                  xpDelta: 20,
                  growthStages: pack.growthStages,
                  nowMs: nowMs + 1000,
                )
                .profile;
            profile = growthCalc.applyStardust(
              profile: profile,
              delta: b.applyStardustBonus(10),
              nowMs: nowMs + 1000,
            );
            companion = growthCalc
                .applyCompanionBond(
                  state: companion,
                  bondDelta: b.applyCompanionBondBonus(5),
                  companion: miliDef,
                  nowMs: nowMs + 1000,
                )
                .state;
            applyLearningProgress(
              localDate: localDate,
              nowMs: nowMs + 1000,
              scenario: QuestTriggerScenarios.preview,
              subject: 'math',
              activeQuests: currentActiveQuests(),
            );
          }

          // 3) Mistake Mist Valley review whenever due mistakes from prior days exist.
          final activeMistakeList = mistakesByQuestionId.values
              .where((m) => m.resolvedAt == null)
              .toList();
          final dueMistakes = activeMistakeList
              .where((m) => m.nextReviewAt <= nowMs + 50000)
              .toList();
          if (dueMistakes.isNotEmpty) {
            final assembly = mistakeAssembler.assembleForDungeon(
              dungeon: mistDungeon,
              mistakes: activeMistakeList,
              questionsById: pack.questionsById,
              nowMs: nowMs + 50000,
            );
            if (!assembly.isMistCleared) {
              var mSession = playFsm.start(
                dungeon: mistDungeon,
                questions: assembly.questions,
                previousClearCount: mistClearCount,
                activeMistakesByQuestionId: assembly.mistakeRecordsByQuestionId,
                equipmentBonuses: currentBonuses(),
                startedAtMs: nowMs + 50000,
              );
              for (var qi = 0; qi < assembly.questions.length; qi++) {
                final q = assembly.questions[qi];
                mSession = playFsm.submitAnswer(
                  mSession,
                  _correctAnswerForQuestion(q),
                );
                mSession = playFsm.advanceAfterCorrect(
                  mSession,
                  profileId: profileId,
                  existingMasteryByKpId: mastery,
                  existingMistakesByQuestionId:
                      assembly.mistakeRecordsByQuestionId,
                  nowMs: nowMs + 55000 + qi * 5000,
                  random: Random(300 + day + qi),
                );
              }
              final mSettle = mSession.settlement!;
              profile = growthCalc
                  .applyXp(
                    profile: profile,
                    xpDelta: mSettle.xpEarned,
                    growthStages: pack.growthStages,
                    nowMs: nowMs + 70000,
                  )
                  .profile;
              profile = growthCalc.applyStardust(
                profile: profile,
                delta: mSettle.stardustEarned,
                nowMs: nowMs + 70000,
              );
              companion = growthCalc
                  .applyCompanionBond(
                    state: companion,
                    bondDelta: mSettle.companionBondEarned,
                    companion: miliDef,
                    nowMs: nowMs + 70000,
                  )
                  .state;
              mastery = Map<String, KpMasteryRecord>.from(mastery)
                ..addAll(mSettle.updatedKpMastery);
              for (final drop in mSettle.itemDrops.entries) {
                _addItemDrop(
                  inventory,
                  profileId: profileId,
                  rewardId: drop.key,
                  category:
                      pack.rewardsById[drop.key]?.category ?? 'craft_material',
                  delta: drop.value,
                  nowMs: nowMs + 70000,
                );
              }
              for (final mUpdate in mSettle.mistakeSrsUpdates) {
                mistakesByQuestionId[mUpdate.questionId] = mUpdate;
              }
              mistClearCount += 1;

              applyLearningProgress(
                localDate: localDate,
                nowMs: nowMs + 71000,
                scenario: QuestTriggerScenarios.mistakeReview,
                count: assembly.questions.length,
                subject: 'math',
                activeQuests: currentActiveQuests(),
              );
            }
          }

          // 4) Slow-starter Forest Bridge run (uses L1 hint + makes realistic mistakes early on, gradually improving!).
          const q1MistakeDays = <int>{1, 2, 5, 10, 15};
          const q2MistakeDays = <int>{1, 2, 3, 8, 13, 18};
          final bonusesForBridge = currentBonuses();
          var session = playFsm.start(
            dungeon: bridge,
            questions: bridgeQuestions,
            previousClearCount: bridgeClearCount,
            equipmentBonuses: bonusesForBridge,
            startedAtMs: nowMs + 2000,
          );

          // Q1: ask L1 hint, make occasional gentle mistake on early days, then correct.
          session = playFsm.requestHint(session);
          if (q1MistakeDays.contains(day)) {
            session = playFsm.submitAnswer(session, const <String>['T3']);
            expect(session.phase, PlaySessionPhase.feedbackRetry);
          }
          session = playFsm.submitAnswer(session, const <String>['T4']);
          session = playFsm.advanceAfterCorrect(
            session,
            profileId: profileId,
            existingMasteryByKpId: mastery,
            nowMs: nowMs + 15000,
          );

          // Q2: gentle mistake on early days, then correct.
          if (q2MistakeDays.contains(day)) {
            session = playFsm.submitAnswer(session, 'A');
            expect(session.phase, PlaySessionPhase.feedbackRetry);
          }
          session = playFsm.submitAnswer(session, 'B');
          session = playFsm.advanceAfterCorrect(
            session,
            profileId: profileId,
            existingMasteryByKpId: mastery,
            nowMs: nowMs + 30000,
          );

          // Q3: correct on first try.
          session = playFsm.submitAnswer(session, 'F');
          session = playFsm.advanceAfterCorrect(
            session,
            profileId: profileId,
            existingMasteryByKpId: mastery,
            nowMs: nowMs + 45000,
            random: Random(100 + day),
          );

          final bridgeSettlement = session.settlement!;
          expect(bridgeSettlement.starsEarned, greaterThanOrEqualTo(1));
          expect(bridgeSettlement.xpEarned, greaterThan(0));
          expect(bridgeSettlement.stardustEarned, greaterThan(0));

          profile = growthCalc
              .applyXp(
                profile: profile,
                xpDelta: bridgeSettlement.xpEarned,
                growthStages: pack.growthStages,
                nowMs: nowMs + 45000,
              )
              .profile;
          profile = growthCalc.applyStardust(
            profile: profile,
            delta: bridgeSettlement.stardustEarned,
            nowMs: nowMs + 45000,
          );
          companion = growthCalc
              .applyCompanionBond(
                state: companion,
                bondDelta: bridgeSettlement.companionBondEarned,
                companion: miliDef,
                nowMs: nowMs + 45000,
              )
              .state;
          mastery = Map<String, KpMasteryRecord>.from(mastery)
            ..addAll(bridgeSettlement.updatedKpMastery);
          for (final drop in bridgeSettlement.itemDrops.entries) {
            _addItemDrop(
              inventory,
              profileId: profileId,
              rewardId: drop.key,
              category: pack.rewardsById[drop.key]?.category ?? 'craft_material',
              delta: drop.value,
              nowMs: nowMs + 45000,
            );
          }
          for (final mUpdate in bridgeSettlement.mistakeSrsUpdates) {
            mistakesByQuestionId[mUpdate.questionId] = mUpdate;
          }
          bridgeClearCount += 1;

          applyLearningProgress(
            localDate: localDate,
            nowMs: nowMs + 46000,
            scenario: QuestTriggerScenarios.consolidation,
            subject: 'math',
            activeQuests: currentActiveQuests(),
          );

          // 5) Claim any completed daily & weekly quests atomically.
          for (final quest in currentActiveQuests()) {
            if (quest.isCompleted && !quest.claimed) {
              final claim = questEngine.prepareClaim(
                quest: quest,
                profile: profile,
                packTemplates: pack.questTemplates,
                growthStages: pack.growthStages,
                rewardsById: pack.rewardsById,
                nowMs: nowMs + 80000,
              );
              expect(claim.isSuccess, isTrue);
              profile = claim.updatedProfile!;
              questsById[quest.id] = claim.updatedQuest!;
              if (claim.bonusRewardId != null) {
                _addItemDrop(
                  inventory,
                  profileId: profileId,
                  rewardId: claim.bonusRewardId!,
                  category: claim.bonusRewardCategory ?? 'badge',
                  delta: 1,
                  nowMs: nowMs + 80000,
                );
              }
              questsClaimedCount += 1;
            }
          }

          // 6) Dingdang Bear 100%-success Forge: craft gear, synthesize starlight oak, upgrade wand Lv.2!
          for (final recipe in <ForgeRecipe>[
            craftWand,
            craftCloak,
            craftScarf,
          ]) {
            final res = forgeEngine.execute(
              recipe: recipe,
              profile: profile,
              inventoryByRewardId: inventory,
              rewardsById: pack.rewardsById,
              nowMs: nowMs + 90000,
              hammerTaps: forge.hammerTaps,
            );
            if (res.succeeded) {
              profile = res.updatedProfile;
              inventory = Map<String, InventoryItemRecord>.from(
                res.updatedInventoryByRewardId,
              );
              forgeCraftCount += 1;
              // Equip newly forged gear in its canonical slot!
              final outputReward = pack.rewardsById[recipe.output.rewardId]!;
              final slot = outputReward.equipmentConfig?.slot;
              if (slot == EquipmentBonusCalculator.kPetGearSlot) {
                companion = companion.copyWith(
                  equippedPetGearId: outputReward.rewardId,
                  updatedAt: nowMs + 90000,
                );
              } else if (slot != null) {
                inventory[outputReward.rewardId] =
                    inventory[outputReward.rewardId]!.copyWith(
                  equippedSlot: slot,
                  updatedAt: nowMs + 90000,
                );
              }
            }
          }

          final wandOwned = inventory['rew.equip.star_calc_wand'];
          if (wandOwned != null && wandOwned.upgradeLevel < 2) {
            if ((inventory['rew.mat.starlight_oak']?.quantity ?? 0) < 1) {
              final synthRes = forgeEngine.execute(
                recipe: synthOak,
                profile: profile,
                inventoryByRewardId: inventory,
                rewardsById: pack.rewardsById,
                nowMs: nowMs + 92000,
                hammerTaps: forge.hammerTaps,
              );
              if (synthRes.succeeded) {
                profile = synthRes.updatedProfile;
                inventory = Map<String, InventoryItemRecord>.from(
                  synthRes.updatedInventoryByRewardId,
                );
              }
            }
            final upgradeRes = forgeEngine.execute(
              recipe: upgradeWandLv2,
              profile: profile,
              inventoryByRewardId: inventory,
              rewardsById: pack.rewardsById,
              nowMs: nowMs + 94000,
              hammerTaps: forge.hammerTaps,
            );
            if (upgradeRes.succeeded) {
              profile = upgradeRes.updatedProfile;
              inventory = Map<String, InventoryItemRecord>.from(
                upgradeRes.updatedInventoryByRewardId,
              );
              forgeUpgradeCount += 1;
            }
          }

          // 7) Squirrel Ali Starlight Shop: buy pet snacks & treehouse globe with pure stardust!
          Map<String, int> currentWeekShopCounts() =>
              StarlightShopEngine.weeklyCountMapFromRecords(
                weeklyShopRecords.values.toList(),
                weekKey: weekKey,
              );

          // Buy honey_pinecone snack every 3rd day when stardust >= 60 (keeps forge budget healthy).
          if (day % 3 == 0 && profile.stardust >= 60) {
            final buyRes = shopEngine.purchase(
              shop: shop,
              item: shopSnack,
              packId: pack.packId,
              dateKey: dateKey,
              profile: profile,
              inventoryByRewardId: inventory,
              rewardsById: pack.rewardsById,
              weeklyPurchasedCountByShopItemId: currentWeekShopCounts(),
              nowMs: nowMs + 96000,
            );
            expect(buyRes.succeeded, isTrue);
            profile = buyRes.updatedProfile;
            inventory = Map<String, InventoryItemRecord>.from(
              buyRes.updatedInventoryByRewardId,
            );
            final wp = buyRes.updatedWeeklyPurchase!;
            weeklyShopRecords['${wp.weekKey}:${wp.shopItemId}'] = wp;
            shopSnackPurchases += 1;
          }

          // Also purchase Acorn Desk Globe once stardust comfortably covers it.
          if (inventory['rew.room_decor.acorn_desk_globe'] == null &&
              profile.stardust >= 140) {
            final buyGlobe = shopEngine.purchase(
              shop: shop,
              item: shopGlobe,
              packId: pack.packId,
              dateKey: dateKey,
              profile: profile,
              inventoryByRewardId: inventory,
              rewardsById: pack.rewardsById,
              weeklyPurchasedCountByShopItemId: currentWeekShopCounts(),
              nowMs: nowMs + 97000,
            );
            if (buyGlobe.succeeded) {
              profile = buyGlobe.updatedProfile;
              inventory = Map<String, InventoryItemRecord>.from(
                buyGlobe.updatedInventoryByRewardId,
              );
              final wp = buyGlobe.updatedWeeklyPurchase!;
              weeklyShopRecords['${wp.weekKey}:${wp.shopItemId}'] = wp;
            }
          }

          // 8) Treehouse pet feeding: feed 1 honey_pinecone if owned (natural 3-stage evolution!).
          final snackItem = inventory['rew.pet_snack.honey_pinecone'];
          if (snackItem != null && snackItem.quantity > 0) {
            inventory['rew.pet_snack.honey_pinecone'] = snackItem.copyWith(
              quantity: snackItem.quantity - 1,
              updatedAt: nowMs + 98000,
            );
            final feedBonuses = currentBonuses();
            final gain = feedBonuses.computeSnackBondGain(
              isFavorite:
                  miliDef.favoriteSnacks.contains('rew.pet_snack.honey_pinecone'),
            );
            final bondUpdate = growthCalc.applyCompanionBond(
              state: companion,
              bondDelta: gain,
              companion: miliDef,
              nowMs: nowMs + 98000,
            );
            companion = bondUpdate.state;
            witnessedEvolutionStages.add(companion.evolutionStage);
            feedCount += 1;
          }

          // Daily invariants: zero negative stardust/materials, monotonic growth, bounded mastery.
          _assertEconomyNonNegative(
            profile: profile,
            inventory: inventory,
            contextLabel: 'Portrait A Day $day',
          );
          expect(profile.level, greaterThanOrEqualTo(prevLevel));
          expect(companion.bondPoints, greaterThanOrEqualTo(prevBond));
          expect(companion.evolutionStage, greaterThanOrEqualTo(prevStage));
          for (final kp in mastery.values) {
            expect(kp.masteryScore, inInclusiveRange(0.0, 100.0));
          }
        }

        // End-of-30-day assertions for Portrait A:
        expect(bridgeClearCount, 30);
        expect(mistClearCount, greaterThanOrEqualTo(5));
        expect(questsClaimedCount, greaterThanOrEqualTo(30));
        expect(shopSnackPurchases, greaterThanOrEqualTo(5));
        expect(feedCount, greaterThanOrEqualTo(15));

        // Naturally crossed all 3 pet evolution stages (1 -> 2 -> 3)!
        expect(witnessedEvolutionStages, containsAll(<int>[1, 2, 3]));
        expect(companion.evolutionStage, 3);
        expect(companion.bondPoints, greaterThanOrEqualTo(300));

        // Forged all 3 starter equipment items AND 100%-upgraded star_calc_wand to Lv.2!
        expect(forgeCraftCount, 3);
        expect(forgeUpgradeCount, 1);
        expect(inventory['rew.equip.star_calc_wand']?.upgradeLevel, 2);
        expect(inventory['rew.equip.leaf_cloak']?.quantity, 1);
        expect(inventory['rew.equip.mili_leaf_scarf']?.quantity, 1);
        expect(inventory['rew.room_decor.acorn_desk_globe']?.quantity, 1);

        // Streak reached full 30 days with all 4 milestones & 7-day badge.
        expect(streakState?.currentStreak, 30);
        expect(streakState?.claimedMilestones, <int>[3, 7, 14, 30]);
        expect(
          inventory['rew.badge.streak_7days']?.quantity,
          greaterThanOrEqualTo(1),
        );

        // Smooth, healthy level progression (Forest Explorer stage, never stalled or exploded).
        expect(profile.level, inInclusiveRange(6, 18));
        expect(profile.stardust, greaterThan(0));
      },
    );

    test(
      'Portrait B (Grade 3 top achiever): 30-day high-frequency grinding enforces diminishing repeat_clear_xp, strict EquipmentBonusCalculator hard caps, and ISO weekly shop stock_limit_per_week refresh',
      () {
        final bridge = pack.dungeonsById['dng.g1s1.math.u01_forest_bridge']!;
        final bridgeQuestions = pack.questionsForDungeon(bridge.dungeonId);
        final boss = pack.dungeonsById['dng.g1s1.math.u01_pinecone_boss']!;
        final bossQuestions = pack.questionsForDungeon(boss.dungeonId);
        final shop = pack.shop!;
        shopEngine.validateShopConfig(shop);

        final woodBundle = pack.shopItemsById['shp.g1s1.acorn_wood_bundle']!;
        final headbandItem = pack.shopItemsById['shp.g1s1.star_headband']!;
        final packItem = pack.shopItemsById['shp.g1s1.pinecone_pack']!;
        expect(woodBundle.stockLimitPerWeek, 3);

        // Also stress-test EquipmentBonusCalculator with over-stacked Lv.5 high-stat gear + Momo Owl + Leaf Shield.
        const dummyVisual = MediaRef(
          path: 'assets/images/test_g3_gear.webp',
          altText: '高阶测试装备',
          status: 'planned',
        );
        const g3MegaHead = RewardItem(
          rewardId: 'rew.equip.g3_mega_head',
          category: 'equipment',
          name: '风车智者发带',
          description: '满级高阶测试装备',
          unlockSource: 'forge_craft',
          equipmentConfig: EquipmentConfig(
            slot: 'head',
            rarity: 'epic',
            maxUpgradeLevel: 5,
            statBonuses: <EquipmentStatBonus>[
              EquipmentStatBonus(code: 'mistake_xp_boost', value: 0.25),
              EquipmentStatBonus(code: 'free_l1_hint', value: 1),
            ],
          ),
          visual: dummyVisual,
        );
        const g3MegaBackpack = RewardItem(
          rewardId: 'rew.equip.g3_mega_backpack',
          category: 'equipment',
          name: '星河探索背包',
          description: '满级高阶测试装备',
          unlockSource: 'forge_craft',
          equipmentConfig: EquipmentConfig(
            slot: 'backpack',
            rarity: 'epic',
            maxUpgradeLevel: 5,
            statBonuses: <EquipmentStatBonus>[
              EquipmentStatBonus(code: 'stardust_bonus', value: 0.25),
              EquipmentStatBonus(code: 'combo_sparkle_visual', value: 3),
            ],
          ),
          visual: dummyVisual,
        );
        const g3MegaPetGear = RewardItem(
          rewardId: 'rew.equip.g3_mega_pet_gear',
          category: 'equipment',
          name: '星夜披风',
          description: '满级高阶测试装备',
          unlockSource: 'forge_craft',
          equipmentConfig: EquipmentConfig(
            slot: 'pet_gear',
            rarity: 'epic',
            maxUpgradeLevel: 5,
            statBonuses: <EquipmentStatBonus>[
              EquipmentStatBonus(code: 'companion_bond_boost', value: 0.25),
              EquipmentStatBonus(code: 'boss_shield_plus_one', value: 1),
            ],
          ),
          visual: dummyVisual,
        );

        final extendedRewardsById = <String, RewardItem>{
          ...pack.rewardsById,
          g3MegaHead.rewardId: g3MegaHead,
          g3MegaBackpack.rewardId: g3MegaBackpack,
          g3MegaPetGear.rewardId: g3MegaPetGear,
        };

        final momoDef = pack.companionsById['cmp.momo_owl']!;
        const profileId = 'bot_b_g3_ace';
        // Span 2026-12-07 (Mon, 2026-W50) -> 2027-01-05 (Tue, 2027-W01): 5 ISO weeks across year boundary!
        final startDate = DateTime(2026, 12, 7, 17, 0);

        var profile = ChildProfile(
          id: profileId,
          nickname: '三年级学霸星',
          avatarId: 'av_2',
          grade: 3,
          semester: 's1',
          activeCompanionId: 'cmp.momo_owl',
          onboardingCompleted: true,
          createdAt: startDate.millisecondsSinceEpoch,
          updatedAt: startDate.millisecondsSinceEpoch,
        );
        final companion = CompanionStateRecord(
          profileId: profileId,
          companionId: 'cmp.momo_owl',
          bondPoints: 320,
          evolutionStage: 3,
          equippedPetGearId: g3MegaPetGear.rewardId,
          unlockedAt: startDate.millisecondsSinceEpoch,
          updatedAt: startDate.millisecondsSinceEpoch,
        );

        // Full 5-slot Lv.5 equipment loadout + Leaf Shield skill!
        var inventory = <String, InventoryItemRecord>{
          g3MegaHead.rewardId: InventoryItemRecord(
            profileId: profileId,
            rewardId: g3MegaHead.rewardId,
            category: 'equipment',
            quantity: 1,
            upgradeLevel: 5,
            equippedSlot: 'head',
            unlockedAt: 1000,
            updatedAt: 1000,
          ),
          'rew.equip.leaf_cloak': const InventoryItemRecord(
            profileId: profileId,
            rewardId: 'rew.equip.leaf_cloak',
            category: 'equipment',
            quantity: 1,
            upgradeLevel: 5,
            equippedSlot: 'cloak',
            unlockedAt: 1000,
            updatedAt: 1000,
          ),
          'rew.equip.star_calc_wand': const InventoryItemRecord(
            profileId: profileId,
            rewardId: 'rew.equip.star_calc_wand',
            category: 'equipment',
            quantity: 1,
            upgradeLevel: 5,
            equippedSlot: 'weapon_tool',
            unlockedAt: 1000,
            updatedAt: 1000,
          ),
          g3MegaBackpack.rewardId: InventoryItemRecord(
            profileId: profileId,
            rewardId: g3MegaBackpack.rewardId,
            category: 'equipment',
            quantity: 1,
            upgradeLevel: 5,
            equippedSlot: 'backpack',
            unlockedAt: 1000,
            updatedAt: 1000,
          ),
          g3MegaPetGear.rewardId: InventoryItemRecord(
            profileId: profileId,
            rewardId: g3MegaPetGear.rewardId,
            category: 'equipment',
            quantity: 1,
            upgradeLevel: 5,
            unlockedAt: 1000,
            updatedAt: 1000,
          ),
          'rew.skill.leaf_shield': const InventoryItemRecord(
            profileId: profileId,
            rewardId: 'rew.skill.leaf_shield',
            category: 'skill',
            quantity: 1,
            upgradeLevel: 1,
            unlockedAt: 1000,
            updatedAt: 1000,
          ),
        };

        final weeklyShopRecords = <String, ShopWeeklyPurchaseRecord>{};
        final isoWeeksWithFullLimit = <String>{};
        var weeklyLimitBlocksCount = 0;
        var bridgeClears = 0;
        var bossClears = 0;
        var totalXpEarned = 0;

        for (var day = 1; day <= 30; day++) {
          final localDate = startDate.add(Duration(days: day - 1));
          final dateKey = LocalDateKeys.formatDateKey(localDate);
          final weekKey = LocalDateKeys.formatIsoWeekKey(localDate);
          final nowMs = localDate.millisecondsSinceEpoch;

          // Verify EquipmentBonusCalculator strict hard caps every single day!
          final cappedBonuses = bonusCalc.compute(
            inventory: inventory.values.toList(),
            rewardsById: extendedRewardsById,
            activeCompanionState: companion,
            activeCompanionDefinition: momoDef,
          );
          expect(cappedBonuses.freeL1Hint, 1);
          expect(cappedBonuses.bossShieldPlusOne, 1);
          expect(cappedBonuses.mistakeXpBoost, lessThanOrEqualTo(0.25));
          expect(cappedBonuses.stardustBonus, lessThanOrEqualTo(0.25));
          expect(cappedBonuses.companionBondBoost, lessThanOrEqualTo(0.25));
          expect(cappedBonuses.comboSparkleVisual, lessThanOrEqualTo(3));
          expect(cappedBonuses.mistakeXpBoost, closeTo(0.25, 0.0001));
          expect(cappedBonuses.stardustBonus, closeTo(0.25, 0.0001));
          expect(cappedBonuses.companionBondBoost, closeTo(0.25, 0.0001));
          expect(cappedBonuses.comboSparkleVisual, 3);

          // Verify BossBattleFsm leaf shield charges never exceed 1 despite triple stacking!
          final bossCheck = bossFsm.start(
            bossConfig: boss.bossConfig!,
            hasLeafShieldSkill: true,
            equipmentBonuses: cappedBonuses,
          );
          expect(bossCheck.leafShieldCharges, 1);

          // High-frequency daily grinding: 2x Forest Bridge + 1x Pinecone Boss per day (90 clears over 30 days!).
          for (var run = 0; run < 2; run++) {
            var session = playFsm.start(
              dungeon: bridge,
              questions: bridgeQuestions,
              previousClearCount: bridgeClears,
              equipmentBonuses: cappedBonuses,
              startedAtMs: nowMs + run * 10000,
            );
            for (final q in bridgeQuestions) {
              session = playFsm.submitAnswer(
                session,
                _correctAnswerForQuestion(q),
              );
              session = playFsm.advanceAfterCorrect(
                session,
                profileId: profileId,
                existingMasteryByKpId: const <String, KpMasteryRecord>{},
                nowMs: nowMs + run * 10000 + 3000,
                random: Random(200 + day * 10 + run),
              );
            }
            final settle = session.settlement!;
            expect(settle.starsEarned, 3);
            expect(
              settle.xpEarned,
              bridgeClears == 0 ? 60 : 25, // Diminishing repeat_clear_xp strictly enforced!
            );
            // Stardust capped at +25%: 20 * 1.25 = 25.
            expect(settle.stardustEarned, 25);

            totalXpEarned += settle.xpEarned;
            profile = growthCalc
                .applyXp(
                  profile: profile,
                  xpDelta: settle.xpEarned,
                  growthStages: pack.growthStages,
                  nowMs: nowMs + run * 10000 + 3000,
                )
                .profile;
            profile = growthCalc.applyStardust(
              profile: profile,
              delta: settle.stardustEarned,
              nowMs: nowMs + run * 10000 + 3000,
            );
            bridgeClears += 1;
          }

          // Boss run (first clear 90 XP, all 29 subsequent clears 35 XP).
          var bossSession = playFsm.start(
            dungeon: boss,
            questions: bossQuestions,
            previousClearCount: bossClears,
            hasLeafShieldSkill: true,
            equipmentBonuses: cappedBonuses,
            startedAtMs: nowMs + 30000,
          );
          for (final q in bossQuestions) {
            bossSession = playFsm.submitAnswer(
              bossSession,
              _correctAnswerForQuestion(q),
            );
            bossSession = playFsm.advanceAfterCorrect(
              bossSession,
              profileId: profileId,
              existingMasteryByKpId: const <String, KpMasteryRecord>{},
              nowMs: nowMs + 35000,
              random: Random(500 + day),
            );
          }
          final bossSettle = bossSession.settlement!;
          expect(bossSettle.starsEarned, 3);
          expect(
            bossSettle.xpEarned,
            bossClears == 0 ? 90 : 35,
          );
          // Stardust capped at +25%: (35 * 1.25).round() = 44.
          expect(bossSettle.stardustEarned, 44);

          totalXpEarned += bossSettle.xpEarned;
          profile = growthCalc
              .applyXp(
                profile: profile,
                xpDelta: bossSettle.xpEarned,
                growthStages: pack.growthStages,
                nowMs: nowMs + 35000,
              )
              .profile;
          profile = growthCalc.applyStardust(
            profile: profile,
            delta: bossSettle.stardustEarned,
            nowMs: nowMs + 35000,
          );
          bossClears += 1;

          // Purchase durable shop gear once on Day 2 & verify duplicate purchase blocked.
          if (day == 2) {
            for (final durableItem in <ShopItem>[headbandItem, packItem]) {
              final buy1 = shopEngine.purchase(
                shop: shop,
                item: durableItem,
                packId: pack.packId,
                dateKey: dateKey,
                profile: profile,
                inventoryByRewardId: inventory,
                rewardsById: pack.rewardsById,
                weeklyPurchasedCountByShopItemId:
                    StarlightShopEngine.weeklyCountMapFromRecords(
                  weeklyShopRecords.values.toList(),
                  weekKey: weekKey,
                ),
                nowMs: nowMs + 40000,
              );
              expect(buy1.succeeded, isTrue);
              profile = buy1.updatedProfile;
              inventory = Map<String, InventoryItemRecord>.from(
                buy1.updatedInventoryByRewardId,
              );

              final buyAgain = shopEngine.evaluateItem(
                shop: shop,
                item: durableItem,
                packId: pack.packId,
                dateKey: dateKey,
                profile: profile,
                inventoryByRewardId: inventory,
                rewardsById: pack.rewardsById,
              );
              expect(buyAgain.canPurchase, isFalse);
              expect(buyAgain.blockReason, ShopBlockReason.alreadyOwned);
            }
          }

          // Weekly shop limit test: every Monday (or Day 1), buy woodBundle 3x -> 4th blocked!
          if (!isoWeeksWithFullLimit.contains(weekKey) &&
              profile.stardust >= 100) {
            for (var attempt = 1; attempt <= 4; attempt++) {
              final weekCounts = StarlightShopEngine.weeklyCountMapFromRecords(
                weeklyShopRecords.values.toList(),
                weekKey: weekKey,
              );
              final prevStardust = profile.stardust;
              final res = shopEngine.purchase(
                shop: shop,
                item: woodBundle,
                packId: pack.packId,
                dateKey: dateKey,
                profile: profile,
                inventoryByRewardId: inventory,
                rewardsById: pack.rewardsById,
                weeklyPurchasedCountByShopItemId: weekCounts,
                nowMs: nowMs + 50000 + attempt * 1000,
              );
              if (attempt <= 3) {
                expect(
                  res.succeeded,
                  isTrue,
                  reason:
                      'Attempt #$attempt in week $weekKey must succeed (limit=3)',
                );
                profile = res.updatedProfile;
                inventory = Map<String, InventoryItemRecord>.from(
                  res.updatedInventoryByRewardId,
                );
                final wp = res.updatedWeeklyPurchase!;
                weeklyShopRecords['${wp.weekKey}:${wp.shopItemId}'] = wp;
              } else {
                expect(res.succeeded, isFalse);
                expect(
                  res.evaluation.blockReason,
                  ShopBlockReason.weeklyLimitReached,
                );
                expect(res.evaluation.remainingWeeklyStock, 0);
                // Zero deduction when weekly limit reached!
                expect(res.updatedProfile.stardust, prevStardust);
                weeklyLimitBlocksCount += 1;
              }
            }
            isoWeeksWithFullLimit.add(weekKey);
          }

          _assertEconomyNonNegative(
            profile: profile,
            inventory: inventory,
            contextLabel: 'Portrait B Day $day',
          );
        }

        // Exact diminishing repeat XP verification across 90 clears!
        expect(bridgeClears, 60);
        expect(bossClears, 30);
        const expectedTotalXp = (60 + 59 * 25) + (90 + 29 * 35); // 1535 + 1105 = 2640
        expect(totalXpEarned, expectedTotalXp);
        // Bounded level growth: 2640 XP -> Lv.10 (never explodes to Galaxy Guardian Lv.31+ in 30 days!).
        expect(profile.level, inInclusiveRange(9, 13));
        expect(profile.level, lessThan(20));

        // Crossed 5 ISO weeks including year boundary (2026-W50..2026-W53, 2027-W01) with automatic refresh!
        expect(isoWeeksWithFullLimit.length, 5);
        expect(isoWeeksWithFullLimit, contains('2026-W53'));
        expect(isoWeeksWithFullLimit, contains('2027-W01'));
        expect(weeklyLimitBlocksCount, 5);
        // 5 weeks * 3 purchases/week * 3 wood/bundle = 45 acorn wood.
        expect(inventory['rew.mat.acorn_wood']?.quantity, 45);
      },
    );

    test(
      'Portrait C (gap recovery, daily cap graceful finish & real disk SQLite .sbk backup/restore at Day 15 & Day 30): 2 rest cards shield gaps, excess gap resets gently to 1 keeping longestStreak, .sbk round-trip is 100% consistent and tampered .sbk leaves live DB unscathed',
      () async {
        final tempDir = Directory.systemTemp.createTempSync(
          'study_buddy_sim30_portrait_c_',
        );
        final sqliteFile = File('${tempDir.path}/live/portrait_c.sqlite');
        sqliteFile.parent.createSync(recursive: true);
        final backupDir = Directory('${tempDir.path}/backups')..createSync();
        final gateway = LocalDirectoryBackupFileGateway(
          directoryPath: backupDir.path,
        );

        var bundle = DriftGameStorageBundle(
          AppDatabase(
            NativeDatabase(sqliteFile),
            databaseFilePath: sqliteFile.path,
          ),
        );
        addTearDown(() async {
          try {
            await bundle.close();
          } catch (_) {}
          if (tempDir.existsSync()) {
            tempDir.deleteSync(recursive: true);
          }
        });

        const profileId = 'bot_c_recovery';
        final startDate = DateTime(2026, 12, 1, 18, 0);
        final t0 = startDate.millisecondsSinceEpoch;
        final bridge = pack.dungeonsById['dng.g1s1.math.u01_forest_bridge']!;
        final bridgeQuestions = pack.questionsForDungeon(bridge.dungeonId);
        final miliDef = pack.companionsById['cmp.mili_fox']!;

        await bundle.profiles.upsertInstalledPack(
          InstalledPackRecord(
            packId: pack.packId,
            version: pack.manifest.version,
            editionYear: pack.manifest.editionYear,
            source: 'builtin',
            checksum: pack.checksum,
            installedAt: t0,
          ),
        );
        await bundle.createProfileTransaction(
          CreateProfileRequest(
            profile: ChildProfile(
              id: profileId,
              nickname: '小韧芽',
              avatarId: 'av_3',
              grade: 1,
              semester: 's1',
              level: 1,
              xp: 0,
              stardust: 20,
              activeCompanionId: 'cmp.mili_fox',
              onboardingCompleted: true,
              createdAt: t0,
              updatedAt: t0,
            ),
            starterCompanion: CompanionStateRecord(
              profileId: profileId,
              companionId: 'cmp.mili_fox',
              bondPoints: 15,
              evolutionStage: 1,
              unlockedAt: t0,
              updatedAt: t0,
            ),
            initialSettings: ParentSettingsRecord(
              profileId: profileId,
              pinHash: ParentGateService().hashPin(
                '2468',
                saltHex: 'aabbccddeeff00112233445566778899',
              ),
              dailyLimitMinutes: 40,
              eyeRestIntervalMinutes: 20,
              dailyQuestTarget: 4,
              updatedAt: t0,
            ),
          ),
        );

        Future<void> playOneDayOnSqlite(int day) async {
          final localDate = startDate.add(Duration(days: day - 1));
          final nowMs = localDate.millisecondsSinceEpoch;

          final profile = (await bundle.profiles.getPrimaryProfile())!;
          final comp = (await bundle.companionInventory
              .getCompanion(profileId, 'cmp.mili_fox'))!;
          final existingMastery =
              await bundle.dungeons.getKpMasteryMap(profileId);
          final existingDp = await bundle.dungeons
              .getDungeonProgress(profileId, bridge.dungeonId);
          final clearCount = existingDp?.clearCount ?? 0;

          final existingQuests =
              await bundle.sessions.listDailyQuests(profileId);
          final board = questEngine.ensureQuestsForDate(
            profileId: profileId,
            packTemplates: pack.questTemplates,
            existingQuests: existingQuests,
            localDate: localDate,
            dailyQuestTarget: 4,
            hasActiveMistakes: false,
            nowMs: nowMs,
          );
          if (board.newlyCreatedQuests.isNotEmpty) {
            await bundle.sessions.upsertDailyQuests(board.newlyCreatedQuests);
          }

          var session = playFsm.start(
            dungeon: bridge,
            questions: bridgeQuestions,
            previousClearCount: clearCount,
            activeCompanionHasMaterialBoost: true,
            startedAtMs: nowMs + 1000,
          );
          for (final q in bridgeQuestions) {
            session = playFsm.submitAnswer(
              session,
              _correctAnswerForQuestion(q),
            );
            session = playFsm.advanceAfterCorrect(
              session,
              profileId: profileId,
              existingMasteryByKpId: existingMastery,
              nowMs: nowMs + 15000,
              random: Random(700 + day),
            );
          }
          final settle = session.settlement!;
          final xpUpdate = growthCalc.applyXp(
            profile: profile,
            xpDelta: settle.xpEarned,
            growthStages: pack.growthStages,
            nowMs: nowMs + 15000,
          );
          final updatedProfile = growthCalc.applyStardust(
            profile: xpUpdate.profile,
            delta: settle.stardustEarned,
            nowMs: nowMs + 15000,
          );
          final updatedComp = growthCalc
              .applyCompanionBond(
                state: comp,
                bondDelta: settle.companionBondEarned,
                companion: miliDef,
                nowMs: nowMs + 15000,
              )
              .state;

          await bundle.runSettlementTransaction(
            DungeonSettlementWriteRequest(
              updatedProfile: updatedProfile,
              updatedCompanion: updatedComp,
              dungeonProgress: DungeonProgressRecord(
                profileId: profileId,
                dungeonId: bridge.dungeonId,
                bestStars: 3,
                clearCount: clearCount + 1,
                unlocked: true,
                lastClearedAt: nowMs + 15000,
              ),
              kpMasteryUpdates: settle.updatedKpMastery.values.toList(),
              itemDrops: settle.itemDrops,
              rewardCategoryById: <String, String>{
                for (final id in settle.itemDrops.keys)
                  id: pack.rewardsById[id]?.category ?? 'craft_material',
              },
              sessionLog: SessionLogRecord(
                profileId: profileId,
                dungeonId: bridge.dungeonId,
                scenarioType: 'consolidation',
                subject: 'math',
                durationSec: 180,
                correctCount: 3,
                totalCount: 3,
                correctRate: 1.0,
                hintsUsed: 0,
                starsEarned: 3,
                xpEarned: settle.xpEarned,
                stardustEarned: settle.stardustEarned,
                createdAt: nowMs + 15000,
              ),
              nowMs: nowMs + 15000,
            ),
          );

          // Apply automatic learning check-in & quest updates in single transaction.
          final activeQuests = <DailyQuestRecord>[
            ...board.dailyQuests,
            ...board.weeklyQuests,
          ];
          final qUpdate = questEngine.applyActivity(
            activeQuests: activeQuests,
            packTemplates: pack.questTemplates,
            event: const QuestActivityEvent(
              triggerScenario: QuestTriggerScenarios.consolidation,
              subject: 'math',
            ),
            nowMs: nowMs + 16000,
          );
          final existingStreak =
              await bundle.streakPacing.getStreakState(profileId);
          final checkin = streakEngine.recordLearningCheckin(
            profileId: profileId,
            existing: existingStreak,
            localDate: localDate,
            nowMs: nowMs + 16000,
            profile: updatedProfile,
            growthStages: pack.growthStages,
            rewardsById: pack.rewardsById,
            questUpdates: qUpdate.changedQuests,
          );
          await bundle.recordStreakCheckinTransaction(checkin.writeRequest);
        }

        Future<Map<String, Object?>> captureDbSnapshot(
          DriftGameStorageBundle targetBundle,
          String pacingDateKey,
        ) async {
          final p = await targetBundle.profiles.getPrimaryProfile();
          final s = await targetBundle.profiles.getParentSettings(profileId);
          final comp = await targetBundle.companionInventory
              .getCompanion(profileId, 'cmp.mili_fox');
          final inv = await targetBundle.companionInventory
              .listInventory(profileId);
          final invMap = <String, String>{
            for (final item in inv)
              item.rewardId:
                  '${item.quantity}:${item.upgradeLevel}:${item.equippedSlot ?? ''}',
          };
          final dp = await targetBundle.dungeons
              .getDungeonProgress(profileId, bridge.dungeonId);
          final logs = await targetBundle.sessions.listSessionLogs(profileId);
          final streak =
              await targetBundle.streakPacing.getStreakState(profileId);
          final pacing = await targetBundle.streakPacing
              .getDailyPacingState(profileId, pacingDateKey);
          final quests = await targetBundle.sessions.listDailyQuests(profileId);

          return <String, Object?>{
            'nickname': p?.nickname,
            'level': p?.level,
            'xp': p?.xp,
            'stardust': p?.stardust,
            'pinHash': s?.pinHash,
            'bondPoints': comp?.bondPoints,
            'evolutionStage': comp?.evolutionStage,
            'inventory': invMap,
            'bridgeClearCount': dp?.clearCount,
            'sessionLogCount': logs.length,
            'currentStreak': streak?.currentStreak,
            'longestStreak': streak?.longestStreak,
            'restCardsRemaining': streak?.restCardsRemaining,
            'restCardUsedDates': streak?.restCardUsedDates,
            'claimedMilestones': streak?.claimedMilestones,
            'pacingAccumulatedSec': pacing?.accumulatedSec,
            'pacingExtraMin': pacing?.extraGrantedMinutes,
            'questCount': quests.length,
          };
        }

        Future<void> verifySbkExportTamperWipeRestore({
          required int checkpointDay,
          required String pacingDateKey,
          required bool testZipSlipToo,
        }) async {
          final expectedSnapshot =
              await captureDbSnapshot(bundle, pacingDateKey);
          final backupService = SqliteBackupService(
            bundle: bundle,
            fileGateway: gateway,
          );

          final exported = await backupService.exportBackupToFile(
            exportedAtUtc: DateTime.utc(2026, 12, checkpointDay, 20, 0),
          );
          expect(exported.savedFilePath, isNotNull);
          expect(File(exported.savedFilePath!).existsSync(), isTrue);

          // 1) Verify 1-byte tampered `.sbk` fails safely with ZERO corruption to live DB!
          final tamperedBytes = Uint8List.fromList(exported.bytes);
          tamperedBytes[tamperedBytes.length ~/ 2] ^= 0xFF;
          await expectLater(
            backupService.importBackupBytes(tamperedBytes),
            throwsA(isA<BackupException>()),
          );
          expect(
            await captureDbSnapshot(bundle, pacingDateKey),
            equals(expectedSnapshot),
            reason:
                'Tampered .sbk at Day $checkpointDay must leave live SQLite 100% unscathed',
          );

          // Optional Zip-Slip attack rejection check at Day 30.
          if (testZipSlipToo) {
            final evilArchive = Archive()
              ..addFile(
                ArchiveFile.bytes(
                  '../escape.sqlite',
                  utf8.encode('malicious'),
                ),
              );
            final evilZip = Uint8List.fromList(
              ZipEncoder().encodeBytes(evilArchive),
            );
            await expectLater(
              backupService.importBackupBytes(evilZip),
              throwsA(
                isA<BackupException>().having(
                  (e) => e.code,
                  'code',
                  BackupFailureCode.zipSlipDetected,
                ),
              ),
            );
            expect(
              await captureDbSnapshot(bundle, pacingDateKey),
              equals(expectedSnapshot),
            );
          }

          // 2) Completely wipe live SQLite DB -> reopen empty DB -> restore `.sbk` -> verify 100% match!
          await bundle.close();
          if (sqliteFile.existsSync()) {
            sqliteFile.deleteSync();
          }
          for (final suffix in const <String>['-wal', '-shm', '-journal']) {
            final sidecar = File('${sqliteFile.path}$suffix');
            if (sidecar.existsSync()) {
              sidecar.deleteSync();
            }
          }

          final emptyBundle = DriftGameStorageBundle(
            AppDatabase(
              NativeDatabase(sqliteFile),
              databaseFilePath: sqliteFile.path,
            ),
          );
          expect(await emptyBundle.profiles.getPrimaryProfile(), isNull);

          final restoreService = SqliteBackupService(
            bundle: emptyBundle,
            fileGateway: gateway,
          );
          final restored =
              await restoreService.importBackupFromFile(exported.savedFilePath!);
          bundle = restoreService.currentBundle;
          expect(restored.currentDbVersion, AppDatabase.currentSchemaVersion);
          expect(await bundle.verifyDatabaseIntegrity(), isTrue);

          final restoredSnapshot =
              await captureDbSnapshot(bundle, pacingDateKey);
          expect(
            restoredSnapshot,
            equals(expectedSnapshot),
            reason:
                'Restored SQLite at Day $checkpointDay must match pre-wipe snapshot 100%',
          );
        }

        // Scheduled gaps in December 2026:
        // - Day 6: illness gap #1 (auto-uses rest card #1 on Day 7 -> 1/2 remaining)
        // - Day 9: family trip gap #2 (auto-uses rest card #2 on Day 10 -> 0/2 remaining)
        // - Days 16, 17, 18: 3-day excess gap with 0 rest cards -> gentle restart to streak=1 on Day 19!
        const gapDays = <int>{6, 9, 16, 17, 18};

        for (var day = 1; day <= 30; day++) {
          if (gapDays.contains(day)) {
            continue;
          }

          final localDate = startDate.add(Duration(days: day - 1));
          final dateKey = LocalDateKeys.formatDateKey(localDate);
          final nowMs = localDate.millisecondsSinceEpoch;

          if (day == 15) {
            // Simulate hitting the 40-minute daily limit MID-STAGE on Day 15:
            // Child enters active stage at 39m -> hits 40m mid-stage -> finishes stage & earns rewards -> exits into dailyLimitReached!
            var pState = pacingController.initialize(
              profileId: profileId,
              localNow: localDate,
              nowMs: nowMs,
            );
            pState = pacingController.tick(
              pState,
              elapsedSeconds: 1200,
              localNow: localDate,
              nowMs: nowMs + 100,
            );
            expect(pState.phase, PacingPhase.eyeRestDue);
            pState = pacingController.completeEyeRest(
              pState,
              nowMs: nowMs + 200,
            );
            pState = pacingController.tick(
              pState,
              elapsedSeconds: 1140,
              localNow: localDate,
              nowMs: nowMs + 300,
            );
            expect(pState.accumulatedSec, 2340);

            pState = pacingController.setInActiveSession(
              pState,
              isInActiveSession: true,
              nowMs: nowMs + 400,
            );
            pState = pacingController.tick(
              pState,
              elapsedSeconds: 120,
              localNow: localDate,
              nowMs: nowMs + 500,
            );
            expect(pState.phase, PacingPhase.dailyCapGracefulFinish);
            expect(pState.shouldBlockNewSessions, isFalse);

            // Child gracefully completes the stage and receives 100% of rewards!
            final dustBefore =
                (await bundle.profiles.getPrimaryProfile())!.stardust;
            await playOneDayOnSqlite(day);
            final dustAfter =
                (await bundle.profiles.getPrimaryProfile())!.stardust;
            expect(dustAfter, greaterThan(dustBefore));

            // Exiting the stage immediately enters dailyLimitReached and persists to SQLite.
            pState = pacingController.setInActiveSession(
              pState,
              isInActiveSession: false,
              nowMs: nowMs + 20000,
            );
            expect(pState.phase, PacingPhase.dailyLimitReached);
            expect(pState.isDailyCompleted, isTrue);
            await bundle.streakPacing
                .saveDailyPacingState(pState.toPersistenceRecord());
          } else {
            await playOneDayOnSqlite(day);
          }

          final streak = await bundle.streakPacing.getStreakState(profileId);
          expect(streak, isNotNull);

          if (day == 5) {
            expect(streak!.currentStreak, 5);
            expect(streak.restCardsRemaining, 2);
            expect(streak.claimedMilestones, <int>[3]);
          } else if (day == 7) {
            // Day 6 illness gap protected by Rest Card #1!
            expect(streak!.currentStreak, 6);
            expect(streak.longestStreak, 6);
            expect(streak.restCardsRemaining, 1);
            expect(streak.restCardUsedDates, <String>['2026-12-06']);
          } else if (day == 8) {
            // Reached Day 7 streak -> 7-day badge unlocked!
            expect(streak!.currentStreak, 7);
            expect(streak.claimedMilestones, <int>[3, 7]);
            final badge = await bundle.companionInventory
                .getInventoryItem(profileId, 'rew.badge.streak_7days');
            expect(badge?.quantity, 1);
          } else if (day == 10) {
            // Day 9 trip gap protected by Rest Card #2 (0 remaining)!
            expect(streak!.currentStreak, 8);
            expect(streak.longestStreak, 8);
            expect(streak.restCardsRemaining, 0);
            expect(
              streak.restCardUsedDates,
              <String>['2026-12-06', '2026-12-09'],
            );
          } else if (day == 15) {
            expect(streak!.currentStreak, 13);
            expect(streak.longestStreak, 13);
            expect(streak.restCardsRemaining, 0);

            // Checkpoint #1: Day 15 real disk SQLite `.sbk` export -> tamper check -> wipe -> restore!
            await verifySbkExportTamperWipeRestore(
              checkpointDay: 15,
              pacingDateKey: dateKey,
              testZipSlipToo: false,
            );
          } else if (day == 19) {
            // Excess 3-day gap (Days 16-18) with 0 rest cards -> gentle restart to 1, longestStreak=13 kept, zero loss!
            expect(streak!.currentStreak, 1);
            expect(streak.longestStreak, 13);
            expect(streak.restCardsRemaining, 0);
            final p = (await bundle.profiles.getPrimaryProfile())!;
            expect(p.level, greaterThanOrEqualTo(3));
            expect(p.stardust, greaterThan(200));
          } else if (day == 30) {
            // Rebuilt streak 1..12 over Days 19..30 while preserving longestStreak == 13.
            expect(streak!.currentStreak, 12);
            expect(streak.longestStreak, 13);
            expect(streak.claimedMilestones, <int>[3, 7]); // No double claim!

            // Persist a Day 30 pacing record as well, then run Checkpoint #2 with Zip-Slip + tamper + wipe + restore!
            await bundle.streakPacing.saveDailyPacingState(
              DailyPacingStateRecord(
                profileId: profileId,
                dateKey: dateKey,
                accumulatedSec: 900,
                continuousSec: 300,
                extraGrantedMinutes: 0,
                eyeRestBreaksTaken: 1,
                updatedAt: nowMs + 25000,
              ),
            );
            await verifySbkExportTamperWipeRestore(
              checkpointDay: 30,
              pacingDateKey: dateKey,
              testZipSlipToo: true,
            );
          }
        }
      },
    );
  });
}
