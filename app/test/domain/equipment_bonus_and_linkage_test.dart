import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:study_buddy/content_engine/content_engine.dart';
import 'package:study_buddy/domain/dungeon/dungeon.dart';
import 'package:study_buddy/domain/equipment/equipment.dart';
import 'package:study_buddy/domain/models/models.dart';
import 'package:study_buddy/domain/pack_models/pack_models.dart';
import 'package:study_buddy/domain/srs/srs.dart';

const _dummyVisual = MediaRef(
  path: 'assets/images/test_item.webp',
  altText: '测试装备',
  status: 'planned',
);

const _dummyVoice = VoiceScript(
  text: '测试语音',
  locale: 'zh-CN',
  speed: 'slow',
  audioStatus: 'tts_only',
);

InventoryItemRecord _inv({
  required String rewardId,
  String category = 'equipment',
  int quantity = 1,
  int upgradeLevel = 1,
  String? equippedSlot,
  int updatedAt = 1000,
}) {
  return InventoryItemRecord(
    profileId: 'p1',
    rewardId: rewardId,
    category: category,
    quantity: quantity,
    upgradeLevel: upgradeLevel,
    equippedSlot: equippedSlot,
    unlockedAt: 1000,
    updatedAt: updatedAt,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const calculator = EquipmentBonusCalculator();
  const playFsm = PlaySessionFsm();
  const bossFsm = BossBattleFsm();

  late LoadedContentPack pack;

  setUpAll(() async {
    final repo = PackRepository(assetSource: FlutterPackAssetSource());
    pack = await repo.loadBuiltinPack();
  });

  group('EquipmentBonusCalculator (5 slots, upgrade scaling, pet skills, global caps)',
      () {
    test('returns EquipmentBonusSummary.zero when unequipped and preserves base settlement values',
        () {
      final summary = calculator.compute(
        inventory: const <InventoryItemRecord>[],
        rewardsById: pack.rewardsById,
      );

      expect(summary, EquipmentBonusSummary.zero);
      expect(summary.hasAnyBonus, isFalse);
      expect(summary.freeL1Hint, 0);
      expect(summary.bossShieldPlusOne, 0);
      expect(summary.mistakeXpBoost, 0.0);
      expect(summary.stardustBonus, 0.0);
      expect(summary.companionBondBoost, 0.0);
      expect(summary.comboSparkleVisual, 0);
      expect(summary.materialDropBoost, isFalse);
      expect(summary.slowVoiceEcho, isFalse);
      expect(summary.applyStardustBonus(20), 20);
      expect(summary.applyMistakeXpBonus(65), 65);
      expect(summary.applyCompanionBondBonus(10), 10);
      expect(summary.computeSnackBondGain(isFavorite: true), 25);
      expect(summary.computeSnackBondGain(isFavorite: false), 15);
    });

    test('aggregates all 5 starter-pack slots + Mili pet skill + gentle Lv.2/Lv.5 upgrade scaling',
        () {
      final miliDef = pack.companionsById['cmp.mili_fox']!;
      const miliState = CompanionStateRecord(
        profileId: 'p1',
        companionId: 'cmp.mili_fox',
        bondPoints: 120,
        evolutionStage: 2,
        equippedPetGearId: 'rew.equip.mili_leaf_scarf',
        unlockedAt: 1000,
        updatedAt: 2000,
      );

      // Lv.1 full 5-slot loadout.
      final invLv1 = <InventoryItemRecord>[
        _inv(rewardId: 'rew.equip.star_headband', equippedSlot: 'head'),
        _inv(rewardId: 'rew.equip.leaf_cloak', equippedSlot: 'cloak'),
        _inv(rewardId: 'rew.equip.star_calc_wand', equippedSlot: 'weapon_tool'),
        _inv(rewardId: 'rew.equip.pinecone_pack', equippedSlot: 'backpack'),
        _inv(rewardId: 'rew.equip.mili_leaf_scarf'),
      ];

      final lv1 = calculator.compute(
        inventory: invLv1,
        rewardsById: pack.rewardsById,
        activeCompanionState: miliState,
        activeCompanionDefinition: miliDef,
      );

      expect(lv1.freeL1Hint, 1);
      expect(lv1.bossShieldPlusOne, 1);
      expect(lv1.mistakeXpBoost, closeTo(0.15, 0.0001));
      expect(lv1.stardustBonus, closeTo(0.10, 0.0001));
      expect(lv1.companionBondBoost, closeTo(0.15, 0.0001));
      expect(lv1.comboSparkleVisual, 1);
      expect(lv1.materialDropBoost, isTrue);
      expect(lv1.slowVoiceEcho, isFalse);
      expect(lv1.activePetSkillCode, 'material_drop_boost');
      expect(lv1.equippedRewardIdsBySlot, <String, String>{
        'head': 'rew.equip.star_headband',
        'cloak': 'rew.equip.leaf_cloak',
        'weapon_tool': 'rew.equip.star_calc_wand',
        'backpack': 'rew.equip.pinecone_pack',
        'pet_gear': 'rew.equip.mili_leaf_scarf',
      });
      // Snack bond gain with +15%: favorite 25*1.15=28.75->29, normal 15*1.15=17.25->17.
      expect(lv1.computeSnackBondGain(isFavorite: true), 29);
      expect(lv1.computeSnackBondGain(isFavorite: false), 17);

      // Lv.2 upgrade scaling: +0.02 per level above Lv.1 for %, +1 for sparkle visual.
      final invLv2 = <InventoryItemRecord>[
        _inv(
          rewardId: 'rew.equip.star_headband',
          equippedSlot: 'head',
          upgradeLevel: 2,
        ),
        _inv(
          rewardId: 'rew.equip.star_calc_wand',
          equippedSlot: 'weapon_tool',
          upgradeLevel: 2,
        ),
        _inv(
          rewardId: 'rew.equip.pinecone_pack',
          equippedSlot: 'backpack',
          upgradeLevel: 2,
        ),
        _inv(
          rewardId: 'rew.equip.mili_leaf_scarf',
          upgradeLevel: 2,
        ),
      ];
      final lv2 = calculator.compute(
        inventory: invLv2,
        rewardsById: pack.rewardsById,
        activeCompanionState: miliState,
        activeCompanionDefinition: miliDef,
      );
      expect(lv2.mistakeXpBoost, closeTo(0.17, 0.0001));
      expect(lv2.stardustBonus, closeTo(0.12, 0.0001));
      expect(lv2.companionBondBoost, closeTo(0.17, 0.0001));
      expect(lv2.comboSparkleVisual, 2);

      // Single-item preview matches Lv.2 wand sparkle upgrade.
      final wandPreview = calculator.computeItemPreview(
        reward: pack.rewardsById['rew.equip.star_calc_wand']!,
        upgradeLevel: 2,
      );
      expect(wandPreview.freeL1Hint, 1);
      expect(wandPreview.comboSparkleVisual, 2);
    });

    test('reads pet_gear solely from companion_states.equipped_pet_gear_id and ignores inventory equippedSlot=pet_gear',
        () {
      const miliWithoutGear = CompanionStateRecord(
        profileId: 'p1',
        companionId: 'cmp.mili_fox',
        equippedPetGearId: null,
        unlockedAt: 1000,
        updatedAt: 1000,
      );

      final summary = calculator.compute(
        inventory: <InventoryItemRecord>[
          // Misplaced equippedSlot='pet_gear' on inventory MUST be ignored!
          _inv(
            rewardId: 'rew.equip.mili_leaf_scarf',
            equippedSlot: 'pet_gear',
          ),
        ],
        rewardsById: pack.rewardsById,
        activeCompanionState: miliWithoutGear,
        activeCompanionDefinition: pack.companionsById['cmp.mili_fox'],
      );

      expect(summary.companionBondBoost, 0.0);
      expect(summary.equippedRewardIdsBySlot.containsKey('pet_gear'), isFalse);
    });

    test('resolves Momo owl free_l1_hint and Paopao dolphin slow_voice_echo pet skills',
        () {
      final momo = calculator.compute(
        inventory: const <InventoryItemRecord>[],
        rewardsById: pack.rewardsById,
        activeCompanionDefinition: pack.companionsById['cmp.momo_owl'],
      );
      expect(momo.freeL1Hint, 1);
      expect(momo.materialDropBoost, isFalse);
      expect(momo.slowVoiceEcho, isFalse);

      final paopao = calculator.compute(
        inventory: const <InventoryItemRecord>[],
        rewardsById: pack.rewardsById,
        activeCompanionDefinition: pack.companionsById['cmp.paopao_dolphin'],
      );
      expect(paopao.slowVoiceEcho, isTrue);
      expect(paopao.freeL1Hint, 0);
      expect(paopao.materialDropBoost, isFalse);
    });

    test('strictly enforces global hard caps when stacking Lv.5 high-stat gear, skills, and pet skills',
        () {
      const megaHead = RewardItem(
        rewardId: 'rew.equip.test_mega_head',
        category: 'equipment',
        name: '测试头冠',
        description: '测试极限堆叠',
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
        visual: _dummyVisual,
      );
      const megaBackpack = RewardItem(
        rewardId: 'rew.equip.test_mega_pack',
        category: 'equipment',
        name: '测试书包',
        description: '测试极限堆叠',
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
        visual: _dummyVisual,
      );
      const megaPetGear = RewardItem(
        rewardId: 'rew.equip.test_mega_pet_gear',
        category: 'equipment',
        name: '测试宠物披风',
        description: '测试极限堆叠',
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
        visual: _dummyVisual,
      );
      const shieldCompanion = CompanionDefinition(
        companionId: 'cmp.test_shield_turtle',
        name: '盾盾',
        species: '小海龟',
        personality: '稳重',
        starterAvailable: true,
        visual: _dummyVisual,
        favoriteSnacks: <String>['rew.pet_snack.honey_pinecone'],
        greetingVoice: _dummyVoice,
        petSkill: PetSkill(
          skillCode: 'boss_shield_plus_one',
          name: '安心龟壳',
          description: 'Boss护盾+1',
        ),
        allowedGearSlot: 'pet_gear',
      );

      final customRewards = <String, RewardItem>{
        ...pack.rewardsById,
        megaHead.rewardId: megaHead,
        megaBackpack.rewardId: megaBackpack,
        megaPetGear.rewardId: megaPetGear,
      };

      final summary = calculator.compute(
        inventory: <InventoryItemRecord>[
          _inv(
            rewardId: megaHead.rewardId,
            equippedSlot: 'head',
            upgradeLevel: 5,
          ),
          _inv(
            rewardId: 'rew.equip.leaf_cloak',
            equippedSlot: 'cloak',
            upgradeLevel: 5,
          ),
          _inv(
            rewardId: 'rew.equip.star_calc_wand',
            equippedSlot: 'weapon_tool',
            upgradeLevel: 5,
          ),
          _inv(
            rewardId: megaBackpack.rewardId,
            equippedSlot: 'backpack',
            upgradeLevel: 5,
          ),
          _inv(
            rewardId: megaPetGear.rewardId,
            upgradeLevel: 5,
          ),
          _inv(
            rewardId: 'rew.skill.leaf_shield',
            category: 'skill',
          ),
        ],
        rewardsById: customRewards,
        activeCompanionState: const CompanionStateRecord(
          profileId: 'p1',
          companionId: 'cmp.test_shield_turtle',
          equippedPetGearId: 'rew.equip.test_mega_pet_gear',
          unlockedAt: 1000,
          updatedAt: 1000,
        ),
        activeCompanionDefinition: shieldCompanion,
      );

      expect(summary.freeL1Hint, 1);
      expect(summary.bossShieldPlusOne, 1);
      expect(summary.mistakeXpBoost, 0.25);
      expect(summary.stardustBonus, 0.25);
      expect(summary.companionBondBoost, 0.25);
      expect(summary.comboSparkleVisual, 3);
    });
  });

  group('PlaySessionFsm & BossBattleFsm real equipment linkage', () {
    test('star_calc_wand + pinecone_pack + mili_leaf_scarf boost stardust, bond, material drops, and preserve 1.0 mastery on 1st free L1 hint',
        () {
      final bridge = pack.dungeonsById['dng.g1s1.math.u01_forest_bridge']!;
      final questions = pack.questionsForDungeon(bridge.dungeonId);

      final bonuses = calculator.compute(
        inventory: <InventoryItemRecord>[
          _inv(rewardId: 'rew.equip.star_headband', equippedSlot: 'head'),
          _inv(
            rewardId: 'rew.equip.star_calc_wand',
            equippedSlot: 'weapon_tool',
          ),
          _inv(rewardId: 'rew.equip.pinecone_pack', equippedSlot: 'backpack'),
          _inv(rewardId: 'rew.equip.mili_leaf_scarf'),
        ],
        rewardsById: pack.rewardsById,
        activeCompanionState: const CompanionStateRecord(
          profileId: 'p1',
          companionId: 'cmp.mili_fox',
          equippedPetGearId: 'rew.equip.mili_leaf_scarf',
          unlockedAt: 1000,
          updatedAt: 1000,
        ),
        activeCompanionDefinition: pack.companionsById['cmp.mili_fox'],
      );

      var state = playFsm.start(
        dungeon: bridge,
        questions: questions,
        previousClearCount: 0,
        equipmentBonuses: bonuses,
        startedAtMs: 10000,
      );
      expect(state.freeL1HintsRemaining, 1);
      expect(state.hasFreeL1HintGuardAvailable, isTrue);
      expect(state.comboSparkleVisualLevel, 1);

      // Q1: request L1 hint -> consumes the 1 free L1 guard (1.0 mastery retention!)
      state = playFsm.requestHint(state);
      expect(state.revealedHintLevel, 1);
      expect(state.freeL1HintsRemaining, 0);
      expect(state.isCurrentQuestionFreeL1Protected, isTrue);
      state = playFsm.submitAnswer(state, const <String>['T4']);
      state = playFsm.advanceAfterCorrect(
        state,
        profileId: 'p1',
        existingMasteryByKpId: const <String, KpMasteryRecord>{},
        nowMs: 20000,
      );

      // Q2: request L1 hint -> free guard already spent, uses normal 0.95 coeff.
      state = playFsm.requestHint(state);
      expect(state.revealedHintLevel, 1);
      expect(state.isCurrentQuestionFreeL1Protected, isFalse);
      state = playFsm.submitAnswer(state, 'B');
      state = playFsm.advanceAfterCorrect(
        state,
        profileId: 'p1',
        existingMasteryByKpId: const <String, KpMasteryRecord>{},
        nowMs: 30000,
      );

      // Q3: solve without hints & settle.
      state = playFsm.submitAnswer(state, 'F');
      state = playFsm.advanceAfterCorrect(
        state,
        profileId: 'p1',
        existingMasteryByKpId: const <String, KpMasteryRecord>{},
        nowMs: 50000,
        random: Random(42),
      );

      final settlement = state.settlement!;
      expect(settlement.starsEarned, 3);
      // Normal dungeon XP is NOT boosted by mistake_xp_boost (remains 60).
      expect(settlement.xpEarned, 60);
      // Base stardust 20 * 1.10 = 22!
      expect(settlement.stardustEarned, 22);
      // Base dungeon clear bond 10 * 1.15 = 11.5 -> 12!
      expect(settlement.companionBondEarned, 12);
      expect(settlement.appliedBonuses, bonuses);
      // Mili's material_drop_boost via equipmentBonuses gives +1 on acorn_wood (2..3 -> 3..4).
      expect(settlement.itemDrops['rew.mat.acorn_wood'], inInclusiveRange(3, 4));

      // Q1 kp01 mastery: +15.0 * 1.0 * 1.0 (free L1 guard!) = 15.0 (NOT 14.25!)
      expect(
        settlement.updatedKpMastery['sh54.g1.s1.math.u01.kp01']!.masteryScore,
        closeTo(15.0, 0.001),
      );
      // Q2 (L1 unprotected: 15.0*1.0*0.95 = 14.25) + Q3 (no hint: 15.0*1.1 = 16.5) = 30.75
      expect(
        settlement.updatedKpMastery['sh54.g1.s1.math.u01.kp02']!.masteryScore,
        closeTo(30.75, 0.001),
      );
    });

    test('mistake_xp_boost boosts mistake dungeon XP by +15% and escalating protected L1 to L2 still applies 0.70',
        () {
      const dayMs = SrsScheduler.kMsPerDay;
      const nowMs = 100 * dayMs;
      final mistDungeon = pack.dungeonsById['dng.g1s1.math.u01_mistake_mist']!;
      final q1 = pack.questionsById['q.g1s1.math.u01_kp01_001']!;

      final bonuses = calculator.compute(
        inventory: <InventoryItemRecord>[
          _inv(rewardId: 'rew.equip.star_headband', equippedSlot: 'head'),
          _inv(
            rewardId: 'rew.equip.star_calc_wand',
            equippedSlot: 'weapon_tool',
          ),
        ],
        rewardsById: pack.rewardsById,
      );

      var state = playFsm.start(
        dungeon: mistDungeon,
        questions: <QuestionItem>[q1],
        previousClearCount: 0,
        equipmentBonuses: bonuses,
        startedAtMs: nowMs - 4000,
      );

      // Reveal L1 (protected) then escalate to L2 -> L2 overrides to 0.70 retention.
      state = playFsm.requestHint(state);
      expect(state.isCurrentQuestionFreeL1Protected, isTrue);
      state = playFsm.requestHint(state);
      expect(state.revealedHintLevel, 2);

      state = playFsm.submitAnswer(state, const <String>['T4']);
      state = playFsm.advanceAfterCorrect(
        state,
        profileId: 'p1',
        existingMasteryByKpId: const <String, KpMasteryRecord>{},
        nowMs: nowMs,
        random: Random(1),
      );

      final settlement = state.settlement!;
      final expectedMistakeXp =
          (mistDungeon.rewards.firstClearXp * 1.15).round();
      expect(settlement.xpEarned, expectedMistakeXp);
      expect(settlement.xpEarned, greaterThan(mistDungeon.rewards.firstClearXp));
      // L2 hint still uses 0.70 -> 20.0 * 1.0 * 0.70 = 14.0
      expect(
        settlement.updatedKpMastery['sh54.g1.s1.math.u01.kp01']!.masteryScore,
        closeTo(14.0, 0.001),
      );
    });

    test('wearing leaf_cloak activates BossBattleFsm leaf shield without rew.skill.leaf_shield and caps total charges at 1',
        () {
      final bossDungeon = pack.dungeonsById['dng.g1s1.math.u01_pinecone_boss']!;
      final questions = pack.questionsForDungeon(bossDungeon.dungeonId);

      final cloakOnlyBonuses = calculator.compute(
        inventory: <InventoryItemRecord>[
          _inv(rewardId: 'rew.equip.leaf_cloak', equippedSlot: 'cloak'),
        ],
        rewardsById: pack.rewardsById,
      );
      expect(cloakOnlyBonuses.bossShieldPlusOne, 1);

      // Without rew.skill.leaf_shield, leaf_cloak still grants 1 leaf shield charge!
      var state = playFsm.start(
        dungeon: bossDungeon,
        questions: questions,
        previousClearCount: 0,
        hasLeafShieldSkill: false,
        equipmentBonuses: cloakOnlyBonuses,
      );
      expect(state.bossState!.leafShieldCharges, 1);
      expect(state.bossState!.remainingHearts, 3);

      // 1st wrong answer absorbed harmlessly by leaf_cloak shield!
      state = playFsm.submitAnswer(state, const <String>['T3']);
      expect(state.bossState!.leafShieldCharges, 0);
      expect(state.bossState!.leafShieldConsumedCount, 1);
      expect(state.bossState!.remainingHearts, 3);
      expect(state.bossState!.lastAction, BossBattleAction.leafShieldAbsorbed);

      // Stacking skill + cloak + override > 1 MUST still cap at 1 charge!
      final stackedBoss = bossFsm.start(
        bossConfig: bossDungeon.bossConfig!,
        hasLeafShieldSkill: true,
        equipmentBonuses: cloakOnlyBonuses,
        leafShieldChargesOverride: 3,
      );
      expect(stackedBoss.leafShieldCharges, 1);

      // helperSkillAllowed == false disables shield even when wearing leaf_cloak.
      const strictBoss = BossConfig(
        bossName: '测试无技能Boss',
        bossVisual: _dummyVisual,
        shieldPoints: 2,
        helperSkillAllowed: false,
      );
      final strictState = bossFsm.start(
        bossConfig: strictBoss,
        equipmentBonuses: cloakOnlyBonuses,
      );
      expect(strictState.leafShieldCharges, 0);
    });
  });

  group('MistakeDungeonAssembler.buildAllSubjectStationDungeon (M2 QA #1 zero starter-pack hardcoding)',
      () {
    test('contains zero hardcoded starter-pack KP or reward IDs by default', () {
      final station = MistakeDungeonAssembler.buildAllSubjectStationDungeon();

      expect(station.kpIds, isEmpty);
      expect(station.rewards.guaranteedDrops, isEmpty);
      expect(station.rewards.materialDrops, isEmpty);
      expect(station.kpIds, isNot(contains('sh54.g1.s1.math.u01.kp01')));
      expect(
        station.rewards.guaranteedDrops,
        isNot(contains('rew.pet_snack.honey_pinecone')),
      );
      expect(
        station.rewards.materialDrops.map((m) => m.rewardId),
        isNot(contains('rew.mat.star_ore')),
      );
    });

    test('injects custom pack kpIds, guaranteedDrops, and materialDrops verbatim',
        () {
      final customStation =
          MistakeDungeonAssembler.buildAllSubjectStationDungeon(
        grade: 3,
        semester: 's2',
        subject: 'english',
        kpIds: const <String>['sh54.g3.s2.english.u02.kp01'],
        guaranteedDrops: const <String>['rew.pet_snack.windmill_tart'],
        materialDrops: const <MaterialDropRule>[
          MaterialDropRule(
            rewardId: 'rew.mat.coral_crystal',
            minQty: 2,
            maxQty: 3,
          ),
        ],
      );

      expect(customStation.grade, 3);
      expect(customStation.semester, 's2');
      expect(customStation.subject, 'english');
      expect(customStation.kpIds, <String>['sh54.g3.s2.english.u02.kp01']);
      expect(
        customStation.rewards.guaranteedDrops,
        <String>['rew.pet_snack.windmill_tart'],
      );
      expect(customStation.rewards.materialDrops, hasLength(1));
      expect(
        customStation.rewards.materialDrops.first.rewardId,
        'rew.mat.coral_crystal',
      );
    });

    test('dynamically resolves pet_snack and craft_material when availableRewards is provided',
        () {
      const customPackRewards = <RewardItem>[
        RewardItem(
          rewardId: 'rew.badge.g2_intro',
          category: 'badge',
          name: '二年级徽章',
          description: '徽章',
          unlockSource: 'dungeon_drop',
          visual: _dummyVisual,
        ),
        RewardItem(
          rewardId: 'rew.pet_snack.coral_biscuit',
          category: 'pet_snack',
          name: '珊瑚饼干',
          description: '点心',
          unlockSource: 'dungeon_drop',
          visual: _dummyVisual,
        ),
        RewardItem(
          rewardId: 'rew.mat.wind_feather',
          category: 'craft_material',
          name: '风车羽毛',
          description: '材料',
          unlockSource: 'dungeon_drop',
          visual: _dummyVisual,
        ),
      ];

      final station = MistakeDungeonAssembler.buildAllSubjectStationDungeon(
        grade: 2,
        kpIds: const <String>['sh54.g2.s1.math.u01.kp01'],
        availableRewards: customPackRewards,
      );

      expect(
        station.rewards.guaranteedDrops,
        <String>['rew.pet_snack.coral_biscuit'],
      );
      expect(station.rewards.materialDrops, hasLength(1));
      expect(
        station.rewards.materialDrops.first.rewardId,
        'rew.mat.wind_feather',
      );
    });
  });
}
