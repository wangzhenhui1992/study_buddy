import 'package:flutter_test/flutter_test.dart';
import 'package:study_buddy/content_engine/content_engine.dart';
import 'package:study_buddy/domain/economy/economy.dart';
import 'package:study_buddy/domain/models/models.dart';
import 'package:study_buddy/domain/pack_models/pack_models.dart';

const _dummyVisual = MediaRef(
  path: 'assets/images/test_shop.webp',
  altText: '测试图标',
  status: 'planned',
);

const _dummyVoice = VoiceScript(
  text: '欢迎光临',
  locale: 'zh-CN',
  speed: 'slow',
  audioStatus: 'tts_only',
);

ChildProfile _profile({
  int level = 2,
  int stardust = 100,
}) {
  return ChildProfile(
    id: 'p1',
    nickname: '小探险家',
    avatarId: 'avt.default',
    grade: 1,
    semester: 's1',
    level: level,
    xp: 0,
    stardust: stardust,
    activeCompanionId: 'cmp.mili_fox',
    onboardingCompleted: true,
    createdAt: 1000,
    updatedAt: 1000,
  );
}

InventoryItemRecord _inv(
  String rewardId, {
  String category = 'craft_material',
  int quantity = 1,
  int upgradeLevel = 1,
}) {
  return InventoryItemRecord(
    profileId: 'p1',
    rewardId: rewardId,
    category: category,
    quantity: quantity,
    upgradeLevel: upgradeLevel,
    unlockedAt: 1000,
    updatedAt: 1000,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const forgeEngine = ForgeEngine();
  const shopEngine = StarlightShopEngine();

  late LoadedContentPack pack;

  setUpAll(() async {
    final repo = PackRepository(assetSource: FlutterPackAssetSource());
    pack = await repo.loadBuiltinPack();
  });

  group('ForgeEngine (craft/upgrade/synthesize, 100% success safety guard)', () {
    test('executes spec chain: craft wand -> synthesize starlight oak -> upgrade wand Lv.2',
        () {
      final forge = pack.forge!;
      forgeEngine.validateForgeConfig(forge);

      final craftWand = forge.recipes
          .firstWhere((r) => r.recipeId == 'rec.g1s1.craft_star_calc_wand');
      final synthOak = forge.recipes
          .firstWhere((r) => r.recipeId == 'rec.g1s1.synth_starlight_oak');
      final upgradeWand = forge.recipes
          .firstWhere((r) => r.recipeId == 'rec.g1s1.upgrade_star_calc_wand_lv2');

      var profile = _profile(level: 2, stardust: 100);
      var inventory = <String, InventoryItemRecord>{
        'rew.mat.acorn_wood': _inv('rew.mat.acorn_wood', quantity: 6),
        'rew.mat.star_ore': _inv('rew.mat.star_ore', quantity: 5),
      };

      // 1) Craft star_calc_wand (-30 stardust, -3 wood, -2 ore -> +1 wand Lv.1)
      final step1 = forgeEngine.execute(
        recipe: craftWand,
        profile: profile,
        inventoryByRewardId: inventory,
        rewardsById: pack.rewardsById,
        nowMs: 5000,
        hammerTaps: forge.hammerTaps,
      );
      expect(step1.succeeded, isTrue);
      expect(step1.evaluation.blockReason, ForgeBlockReason.none);
      expect(step1.plan!.hammerTaps, 3);
      expect(step1.transactionRequest!.recipeType, 'craft');
      expect(step1.transactionRequest!.stardustCost, 30);
      expect(step1.transactionRequest!.outputRewardId, 'rew.equip.star_calc_wand');
      profile = step1.updatedProfile;
      inventory = step1.updatedInventoryByRewardId;
      expect(profile.stardust, 70);
      expect(inventory['rew.mat.acorn_wood']!.quantity, 3);
      expect(inventory['rew.mat.star_ore']!.quantity, 3);
      expect(inventory['rew.equip.star_calc_wand']!.quantity, 1);
      expect(inventory['rew.equip.star_calc_wand']!.upgradeLevel, 1);

      // Re-crafting an already owned durable equipment is blocked cleanly.
      final duplicateCraft = forgeEngine.evaluate(
        recipe: craftWand,
        profile: profile,
        inventoryByRewardId: inventory,
        rewardsById: pack.rewardsById,
      );
      expect(duplicateCraft.canExecute, isFalse);
      expect(duplicateCraft.blockReason, ForgeBlockReason.alreadyOwned);

      // 2) Synthesize starlight_oak (-10 stardust, -3 wood, -1 ore -> +1 starlight_oak)
      final step2 = forgeEngine.execute(
        recipe: synthOak,
        profile: profile,
        inventoryByRewardId: inventory,
        rewardsById: pack.rewardsById,
        nowMs: 6000,
      );
      expect(step2.succeeded, isTrue);
      expect(step2.transactionRequest!.recipeType, 'synthesize');
      profile = step2.updatedProfile;
      inventory = step2.updatedInventoryByRewardId;
      expect(profile.stardust, 60);
      expect(inventory['rew.mat.acorn_wood']!.quantity, 0);
      expect(inventory['rew.mat.star_ore']!.quantity, 2);
      expect(inventory['rew.mat.starlight_oak']!.quantity, 1);

      // 3) Upgrade star_calc_wand to Lv.2 (-40 stardust, -1 starlight_oak, -2 ore -> Lv.2)
      final step3 = forgeEngine.execute(
        recipe: upgradeWand,
        profile: profile,
        inventoryByRewardId: inventory,
        rewardsById: pack.rewardsById,
        nowMs: 7000,
      );
      expect(step3.succeeded, isTrue);
      expect(step3.transactionRequest!.recipeType, 'upgrade');
      expect(step3.transactionRequest!.targetUpgradeLevel, 2);
      profile = step3.updatedProfile;
      inventory = step3.updatedInventoryByRewardId;
      expect(profile.stardust, 20);
      expect(inventory['rew.mat.acorn_wood']!.quantity, 0);
      expect(inventory['rew.mat.star_ore']!.quantity, 0);
      expect(inventory['rew.mat.starlight_oak']!.quantity, 0);
      expect(inventory['rew.equip.star_calc_wand']!.quantity, 1);
      expect(inventory['rew.equip.star_calc_wand']!.upgradeLevel, 2);

      // Attempting Lv.2 upgrade again is blocked (alreadyAtOrAboveTargetLevel).
      final repeatUpgrade = forgeEngine.evaluate(
        recipe: upgradeWand,
        profile: _profile(level: 3, stardust: 500),
        inventoryByRewardId: <String, InventoryItemRecord>{
          ...inventory,
          'rew.mat.starlight_oak': _inv('rew.mat.starlight_oak', quantity: 5),
          'rew.mat.star_ore': _inv('rew.mat.star_ore', quantity: 5),
        },
        rewardsById: pack.rewardsById,
      );
      expect(repeatUpgrade.canExecute, isFalse);
      expect(
        repeatUpgrade.blockReason,
        ForgeBlockReason.alreadyAtOrAboveTargetLevel,
      );
    });

    test('synthesize is repeatable while upgrade enforces ownership, unlockLevel, and maxUpgradeLevel',
        () {
      final forge = pack.forge!;
      final synthOak = forge.recipes
          .firstWhere((r) => r.recipeId == 'rec.g1s1.synth_starlight_oak');
      final upgradeWand = forge.recipes
          .firstWhere((r) => r.recipeId == 'rec.g1s1.upgrade_star_calc_wand_lv2');

      // Already owning 2 starlight_oak still allows synthesizing another!
      final synthEval = forgeEngine.evaluate(
        recipe: synthOak,
        profile: _profile(level: 1, stardust: 50),
        inventoryByRewardId: <String, InventoryItemRecord>{
          'rew.mat.starlight_oak': _inv('rew.mat.starlight_oak', quantity: 2),
          'rew.mat.acorn_wood': _inv('rew.mat.acorn_wood', quantity: 3),
          'rew.mat.star_ore': _inv('rew.mat.star_ore', quantity: 1),
        },
        rewardsById: pack.rewardsById,
      );
      expect(synthEval.canExecute, isTrue);

      // Upgrade blocked when target equipment is not owned.
      final unownedEval = forgeEngine.evaluate(
        recipe: upgradeWand,
        profile: _profile(level: 2, stardust: 100),
        inventoryByRewardId: <String, InventoryItemRecord>{
          'rew.mat.starlight_oak': _inv('rew.mat.starlight_oak', quantity: 2),
          'rew.mat.star_ore': _inv('rew.mat.star_ore', quantity: 5),
        },
        rewardsById: pack.rewardsById,
      );
      expect(unownedEval.canExecute, isFalse);
      expect(unownedEval.blockReason, ForgeBlockReason.targetNotOwned);

      // Upgrade blocked when profile level < unlock_level (Lv.1 < Lv.2).
      final lowLevelEval = forgeEngine.evaluate(
        recipe: upgradeWand,
        profile: _profile(level: 1, stardust: 100),
        inventoryByRewardId: <String, InventoryItemRecord>{
          'rew.equip.star_calc_wand': _inv(
            'rew.equip.star_calc_wand',
            category: 'equipment',
            upgradeLevel: 1,
          ),
          'rew.mat.starlight_oak': _inv('rew.mat.starlight_oak', quantity: 2),
          'rew.mat.star_ore': _inv('rew.mat.star_ore', quantity: 5),
        },
        rewardsById: pack.rewardsById,
      );
      expect(lowLevelEval.canExecute, isFalse);
      expect(lowLevelEval.blockReason, ForgeBlockReason.levelTooLow);

      // Upgrade blocked when equipment is already at maxUpgradeLevel (Lv.5).
      final maxLvEval = forgeEngine.evaluate(
        recipe: upgradeWand,
        profile: _profile(level: 5, stardust: 100),
        inventoryByRewardId: <String, InventoryItemRecord>{
          'rew.equip.star_calc_wand': _inv(
            'rew.equip.star_calc_wand',
            category: 'equipment',
            upgradeLevel: 5,
          ),
          'rew.mat.starlight_oak': _inv('rew.mat.starlight_oak', quantity: 2),
          'rew.mat.star_ore': _inv('rew.mat.star_ore', quantity: 5),
        },
        rewardsById: pack.rewardsById,
      );
      expect(maxLvEval.canExecute, isFalse);
      expect(maxLvEval.blockReason, ForgeBlockReason.alreadyMaxLevel);

      // Upgrade targeting level > maxUpgradeLevel (e.g. 6 > 5) is rejected cleanly.
      const overMaxRecipe = ForgeRecipe(
        recipeId: 'rec.test.upgrade_over_max',
        recipeType: 'upgrade',
        name: '超限升星测试',
        description: '测试',
        guaranteedSuccess: true,
        stardustCost: 10,
        ingredients: <ForgeIngredient>[
          ForgeIngredient(rewardId: 'rew.mat.star_ore', quantity: 1),
        ],
        output: ForgeOutput(
          rewardId: 'rew.equip.star_calc_wand',
          quantity: 1,
          targetLevel: 6,
        ),
      );
      final overMaxEval = forgeEngine.evaluate(
        recipe: overMaxRecipe,
        profile: _profile(level: 5, stardust: 100),
        inventoryByRewardId: <String, InventoryItemRecord>{
          'rew.equip.star_calc_wand': _inv(
            'rew.equip.star_calc_wand',
            category: 'equipment',
            upgradeLevel: 4,
          ),
          'rew.mat.star_ore': _inv('rew.mat.star_ore', quantity: 5),
        },
        rewardsById: pack.rewardsById,
      );
      expect(overMaxEval.canExecute, isFalse);
      expect(overMaxEval.blockReason, ForgeBlockReason.invalidUpgradeTarget);
    });

    test('blocks insufficient materials or stardust with exact shortfalls and zero deductions',
        () {
      final craftCloak = pack.forge!.recipes
          .firstWhere((r) => r.recipeId == 'rec.g1s1.craft_leaf_cloak');

      final profileLowDust = _profile(level: 1, stardust: 10);
      final invEnoughWood = <String, InventoryItemRecord>{
        'rew.mat.acorn_wood': _inv('rew.mat.acorn_wood', quantity: 2),
      };
      final lowDustResult = forgeEngine.execute(
        recipe: craftCloak,
        profile: profileLowDust,
        inventoryByRewardId: invEnoughWood,
        rewardsById: pack.rewardsById,
        nowMs: 3000,
      );
      expect(lowDustResult.succeeded, isFalse);
      expect(
        lowDustResult.evaluation.blockReason,
        ForgeBlockReason.insufficientStardust,
      );
      expect(lowDustResult.evaluation.stardustShortfall, 15);
      expect(lowDustResult.updatedProfile.stardust, 10);
      expect(lowDustResult.updatedInventoryByRewardId['rew.mat.acorn_wood']!.quantity, 2);
      expect(lowDustResult.plan, isNull);

      final lowWoodResult = forgeEngine.execute(
        recipe: craftCloak,
        profile: _profile(level: 1, stardust: 100),
        inventoryByRewardId: <String, InventoryItemRecord>{
          'rew.mat.acorn_wood': _inv('rew.mat.acorn_wood', quantity: 1),
        },
        rewardsById: pack.rewardsById,
        nowMs: 3000,
      );
      expect(lowWoodResult.succeeded, isFalse);
      expect(
        lowWoodResult.evaluation.blockReason,
        ForgeBlockReason.insufficientMaterials,
      );
      expect(lowWoodResult.evaluation.missingIngredients, <String, int>{
        'rew.mat.acorn_wood': 1,
      });
      expect(lowWoodResult.updatedProfile.stardust, 100);
      expect(
        lowWoodResult.updatedInventoryByRewardId['rew.mat.acorn_wood']!.quantity,
        1,
      );
    });

    test('hard-intercepts guaranteed_success == false recipes with ForgeSafetyException',
        () {
      const unsafeRecipe = ForgeRecipe(
        recipeId: 'rec.unsafe.gacha_break',
        recipeType: 'craft',
        name: '危险概率强化',
        description: '非法配方',
        guaranteedSuccess: false,
        stardustCost: 10,
        ingredients: <ForgeIngredient>[
          ForgeIngredient(rewardId: 'rew.mat.acorn_wood', quantity: 1),
        ],
        output: ForgeOutput(rewardId: 'rew.equip.leaf_cloak', quantity: 1),
      );

      expect(
        () => forgeEngine.evaluate(
          recipe: unsafeRecipe,
          profile: _profile(stardust: 100),
          inventoryByRewardId: const <String, InventoryItemRecord>{},
          rewardsById: pack.rewardsById,
        ),
        throwsA(isA<ForgeSafetyException>()),
      );
      expect(
        () => forgeEngine.execute(
          recipe: unsafeRecipe,
          profile: _profile(stardust: 100),
          inventoryByRewardId: const <String, InventoryItemRecord>{},
          rewardsById: pack.rewardsById,
          nowMs: 1000,
        ),
        throwsA(isA<ForgeSafetyException>()),
      );

      const unsafeForge = ForgeConfig(
        npcName: '测试铁匠',
        npcVisual: _dummyVisual,
        greetingVoice: _dummyVoice,
        hammerTaps: 3,
        recipes: <ForgeRecipe>[unsafeRecipe],
      );
      expect(
        () => forgeEngine.validateForgeConfig(unsafeForge),
        throwsA(isA<ForgeSafetyException>()),
      );

      // evaluateAll covers all 5 starter recipes cleanly.
      final allEvals = forgeEngine.evaluateAll(
        forge: pack.forge!,
        profile: _profile(level: 1, stardust: 500),
        inventoryByRewardId: <String, InventoryItemRecord>{
          'rew.mat.acorn_wood': _inv('rew.mat.acorn_wood', quantity: 10),
          'rew.mat.star_ore': _inv('rew.mat.star_ore', quantity: 10),
        },
        rewardsById: pack.rewardsById,
      );
      expect(allEvals, hasLength(5));
      expect(
        allEvals.where((e) => e.canExecute).map((e) => e.recipe.recipeId),
        containsAll(<String>[
          'rec.g1s1.craft_star_calc_wand',
          'rec.g1s1.craft_leaf_cloak',
          'rec.g1s1.craft_mili_scarf',
          'rec.g1s1.synth_starlight_oak',
        ]),
      );
    });
  });

  group('StarlightShopEngine (anti-monetization guard, offline daily deals, ISO weeks, weekly limits)',
      () {
    test('computes accurate ISO-8601 week keys across year & leap-year boundaries',
        () {
      expect(StarlightShopEngine.isoWeekKeyFromDateKey('2026-12-30'), '2026-W53');
      expect(StarlightShopEngine.isoWeekKeyFromDateKey('2026-12-31'), '2026-W53');
      expect(StarlightShopEngine.isoWeekKeyFromDateKey('2027-01-01'), '2026-W53');
      expect(StarlightShopEngine.isoWeekKeyFromDateKey('2027-01-03'), '2026-W53');
      expect(StarlightShopEngine.isoWeekKeyFromDateKey('2027-01-04'), '2027-W01');
      expect(StarlightShopEngine.isoWeekKeyFromDateKey('2025-12-29'), '2026-W01');
      expect(StarlightShopEngine.isoWeekKeyFromDateKey('2024-02-29'), '2024-W09');

      expect(
        () => StarlightShopEngine.isoWeekKeyFromDateKey('2026-02-30'),
        throwsFormatException,
      );
      expect(
        () => StarlightShopEngine.isoWeekKeyFromDateKey('not-a-date'),
        throwsFormatException,
      );
    });

    test('computes deterministic offline YYYY-MM-DD daily deals with <=50% discount and floored non-negative prices',
        () {
      final shop = pack.shop!;

      final dec30Run1 = shopEngine.computeDailyDeals(
        shop: shop,
        packId: pack.packId,
        dateKey: '2026-12-30',
      );
      final dec30Run2 = shopEngine.computeDailyDeals(
        shop: shop,
        packId: pack.packId,
        dateKey: '2026-12-30',
      );
      final dec31 = shopEngine.computeDailyDeals(
        shop: shop,
        packId: pack.packId,
        dateKey: '2026-12-31',
      );

      expect(dec30Run1, hasLength(2));
      expect(dec30Run1, dec30Run2);
      expect(
        dec30Run1.map((d) => d.shopItemId).toSet(),
        isNot(equals(dec31.map((d) => d.shopItemId).toSet())),
      );

      // Across 4 consecutive days, all 4 pool entries appear fairly.
      final seenAcross4Days = <String>{};
      for (final dateKey in const <String>[
        '2026-12-28',
        '2026-12-29',
        '2026-12-30',
        '2026-12-31',
      ]) {
        final deals = shopEngine.computeDailyDeals(
          shop: shop,
          packId: pack.packId,
          dateKey: dateKey,
        );
        for (final deal in deals) {
          seenAcross4Days.add(deal.shopItemId);
          expect(deal.discountPct, inInclusiveRange(0, 50));
          expect(deal.discountedPrice, greaterThanOrEqualTo(0));
          expect(deal.discountedPrice, lessThanOrEqualTo(deal.originalPrice));
        }
      }
      expect(seenAcross4Days, hasLength(4));

      // Verify clamping >50% discount and floor rounding!
      expect(
        StarlightShopEngine.computeDiscountedPrice(
          originalPrice: 25,
          discountPct: 15,
        ),
        21, // 25 * 0.85 = 21.25 -> floor 21
      );
      expect(
        StarlightShopEngine.computeDiscountedPrice(
          originalPrice: 100,
          discountPct: 80, // clamped to 50%!
        ),
        50,
      );
      expect(
        StarlightShopEngine.computeDiscountedPrice(
          originalPrice: 1,
          discountPct: 50,
        ),
        1, // positive base price floors at >= 1 stardust even after 50% off
      );
      expect(
        StarlightShopEngine.computeDiscountedPrice(
          originalPrice: 1,
          discountPct: 80, // clamped to 50%, still >= 1
        ),
        1,
      );
      expect(
        StarlightShopEngine.computeDiscountedPrice(
          originalPrice: 2,
          discountPct: 50,
        ),
        1,
      );
      expect(
        StarlightShopEngine.computeDiscountedPrice(
          originalPrice: 0,
          discountPct: 50,
        ),
        0, // zero base price stays 0
      );
      expect(
        StarlightShopEngine.computeDiscountedPrice(
          originalPrice: 0,
          discountPct: 0,
        ),
        0,
      );
    });

    test('enforces weekly purchase limits across ISO weeks and refreshes in next week',
        () {
      final shop = pack.shop!;
      final woodBundle = shop.items
          .firstWhere((i) => i.shopItemId == 'shp.g1s1.acorn_wood_bundle');
      expect(woodBundle.stockLimitPerWeek, 3);

      var profile = _profile(stardust: 200);
      var inventory = <String, InventoryItemRecord>{};
      final weeklyCounts = <String, int>{};

      // Purchase 3 times in 2026-W53 (all succeed).
      for (var n = 1; n <= 3; n++) {
        final res = shopEngine.purchase(
          shop: shop,
          item: woodBundle,
          packId: pack.packId,
          dateKey: '2026-12-30',
          profile: profile,
          inventoryByRewardId: inventory,
          rewardsById: pack.rewardsById,
          weeklyPurchasedCountByShopItemId: weeklyCounts,
          nowMs: 1000 * n,
        );
        expect(res.succeeded, isTrue);
        expect(res.plan!.weekKey, '2026-W53');
        expect(res.transactionRequest!.weekKey, '2026-W53');
        expect(res.updatedWeeklyPurchase!.purchasedCount, n);
        weeklyCounts[woodBundle.shopItemId] =
            res.updatedWeeklyPurchase!.purchasedCount;
        profile = res.updatedProfile;
        inventory = res.updatedInventoryByRewardId;
      }
      expect(inventory['rew.mat.acorn_wood']!.quantity, 9); // 3 * 3 wood!
      final dustAfter3 = profile.stardust;

      // 4th attempt in same ISO week 2026-W53 (even on 2027-01-01 which is still 2026-W53!) -> blocked!
      final blockedSameWeek = shopEngine.purchase(
        shop: shop,
        item: woodBundle,
        packId: pack.packId,
        dateKey: '2027-01-01',
        profile: profile,
        inventoryByRewardId: inventory,
        rewardsById: pack.rewardsById,
        weeklyPurchasedCountByShopItemId: weeklyCounts,
        nowMs: 4000,
      );
      expect(blockedSameWeek.succeeded, isFalse);
      expect(
        blockedSameWeek.evaluation.blockReason,
        ShopBlockReason.weeklyLimitReached,
      );
      expect(blockedSameWeek.evaluation.remainingWeeklyStock, 0);
      expect(blockedSameWeek.updatedProfile.stardust, dustAfter3);
      expect(
        blockedSameWeek.updatedInventoryByRewardId['rew.mat.acorn_wood']!.quantity,
        9,
      );

      // Next ISO week (2027-01-04 == 2027-W01) -> weekly count resets, purchase succeeds!
      final nextWeekRecords = <ShopWeeklyPurchaseRecord>[
        const ShopWeeklyPurchaseRecord(
          profileId: 'p1',
          weekKey: '2026-W53',
          shopItemId: 'shp.g1s1.acorn_wood_bundle',
          purchasedCount: 3,
          updatedAt: 3000,
        ),
      ];
      final nextWeekCounts = StarlightShopEngine.weeklyCountMapFromRecords(
        nextWeekRecords,
        weekKey: StarlightShopEngine.isoWeekKeyFromDateKey('2027-01-04'),
      );
      expect(nextWeekCounts, isEmpty);

      final nextWeekPurchase = shopEngine.purchase(
        shop: shop,
        item: woodBundle,
        packId: pack.packId,
        dateKey: '2027-01-04',
        profile: profile,
        inventoryByRewardId: inventory,
        rewardsById: pack.rewardsById,
        weeklyPurchasedCountByShopItemId: nextWeekCounts,
        nowMs: 5000,
      );
      expect(nextWeekPurchase.succeeded, isTrue);
      expect(nextWeekPurchase.plan!.weekKey, '2027-W01');
      expect(
        nextWeekPurchase.updatedInventoryByRewardId['rew.mat.acorn_wood']!.quantity,
        12,
      );
    });

    test('blocks duplicate purchase of durable equipment/decor and insufficient stardust with zero deduction',
        () {
      final shop = pack.shop!;
      final globe = shop.items
          .firstWhere((i) => i.shopItemId == 'shp.g1s1.acorn_desk_globe');
      final pinecone = shop.items
          .firstWhere((i) => i.shopItemId == 'shp.g1s1.honey_pinecone');

      // Buy globe once -> succeeds; trying again (even with 0 weekly count next week) -> alreadyOwned!
      final buyGlobe = shopEngine.purchase(
        shop: shop,
        item: globe,
        packId: pack.packId,
        dateKey: '2026-12-30',
        profile: _profile(stardust: 150),
        inventoryByRewardId: const <String, InventoryItemRecord>{},
        rewardsById: pack.rewardsById,
        nowMs: 1000,
      );
      expect(buyGlobe.succeeded, isTrue);
      expect(
        buyGlobe.updatedInventoryByRewardId['rew.room_decor.acorn_desk_globe']!
            .quantity,
        1,
      );

      final repeatGlobeNextWeek = shopEngine.evaluateItem(
        shop: shop,
        item: globe,
        packId: pack.packId,
        dateKey: '2027-01-04',
        profile: _profile(stardust: 200),
        inventoryByRewardId: buyGlobe.updatedInventoryByRewardId,
        rewardsById: pack.rewardsById,
      );
      expect(repeatGlobeNextWeek.canPurchase, isFalse);
      expect(repeatGlobeNextWeek.blockReason, ShopBlockReason.alreadyOwned);

      // Insufficient stardust blocks cleanly with exact shortfall and zero deduction.
      final poorRes = shopEngine.purchase(
        shop: shop,
        item: pinecone,
        packId: pack.packId,
        dateKey: '2026-12-30',
        profile: _profile(stardust: 5),
        inventoryByRewardId: const <String, InventoryItemRecord>{},
        rewardsById: pack.rewardsById,
        nowMs: 2000,
      );
      expect(poorRes.succeeded, isFalse);
      expect(poorRes.evaluation.blockReason, ShopBlockReason.insufficientStardust);
      expect(poorRes.evaluation.stardustShortfall, greaterThan(0));
      expect(poorRes.updatedProfile.stardust, 5);
      expect(poorRes.updatedInventoryByRewardId, isEmpty);
    });

    test('hard-intercepts non-stardust currency and non-compliant anti_monetization_declaration with ShopSafetyException',
        () {
      final validShop = pack.shop!;

      // 1) no_gacha_or_lootbox == false
      final gachaShop = ShopConfig(
        npcName: validShop.npcName,
        npcVisual: validShop.npcVisual,
        greetingVoice: validShop.greetingVoice,
        antiMonetizationDeclaration: const AntiMonetizationDeclaration(
          noRealMoney: true,
          noGachaOrLootbox: false,
          noAdsUnlock: true,
        ),
        items: validShop.items,
        dailyRotationPool: validShop.dailyRotationPool,
      );
      expect(
        () => shopEngine.computeDailyDeals(
          shop: gachaShop,
          packId: pack.packId,
          dateKey: '2026-12-30',
        ),
        throwsA(isA<ShopSafetyException>()),
      );

      // 2) no_real_money == false
      final iapShop = ShopConfig(
        npcName: validShop.npcName,
        npcVisual: validShop.npcVisual,
        greetingVoice: validShop.greetingVoice,
        antiMonetizationDeclaration: const AntiMonetizationDeclaration(
          noRealMoney: false,
          noGachaOrLootbox: true,
          noAdsUnlock: true,
        ),
        items: validShop.items,
        dailyRotationPool: validShop.dailyRotationPool,
      );
      expect(
        () => shopEngine.validateShopConfig(iapShop),
        throwsA(isA<ShopSafetyException>()),
      );

      // 3) no_ads_unlock == false
      final adsShop = ShopConfig(
        npcName: validShop.npcName,
        npcVisual: validShop.npcVisual,
        greetingVoice: validShop.greetingVoice,
        antiMonetizationDeclaration: const AntiMonetizationDeclaration(
          noRealMoney: true,
          noGachaOrLootbox: true,
          noAdsUnlock: false,
        ),
        items: validShop.items,
        dailyRotationPool: validShop.dailyRotationPool,
      );
      expect(
        () => shopEngine.validateShopConfig(adsShop),
        throwsA(isA<ShopSafetyException>()),
      );

      // 4) Non-stardust currency ("cny")
      const cnyItem = ShopItem(
        shopItemId: 'shp.unsafe.cny_item',
        shelf: 'pet_supplies',
        rewardId: 'rew.pet_snack.honey_pinecone',
        quantity: 1,
        currency: 'cny',
        price: 6,
      );
      final cnyShop = ShopConfig(
        npcName: validShop.npcName,
        npcVisual: validShop.npcVisual,
        greetingVoice: validShop.greetingVoice,
        antiMonetizationDeclaration: validShop.antiMonetizationDeclaration,
        items: <ShopItem>[cnyItem],
        dailyRotationPool: const <DailyRotationEntry>[],
      );
      expect(
        () => shopEngine.purchase(
          shop: cnyShop,
          item: cnyItem,
          packId: pack.packId,
          dateKey: '2026-12-30',
          profile: _profile(stardust: 999),
          inventoryByRewardId: const <String, InventoryItemRecord>{},
          rewardsById: pack.rewardsById,
          nowMs: 1000,
        ),
        throwsA(isA<ShopSafetyException>()),
      );

      // 5) Standalone tampered item passed to evaluateItem against valid shop
      expect(
        () => shopEngine.evaluateItem(
          shop: validShop,
          item: cnyItem,
          packId: pack.packId,
          dateKey: '2026-12-30',
          profile: _profile(stardust: 999),
          inventoryByRewardId: const <String, InventoryItemRecord>{},
          rewardsById: pack.rewardsById,
        ),
        throwsA(isA<ShopSafetyException>()),
      );

      // 6) Negative stardust price is hard-intercepted
      const negativePriceItem = ShopItem(
        shopItemId: 'shp.unsafe.neg_price',
        shelf: 'pet_supplies',
        rewardId: 'rew.pet_snack.honey_pinecone',
        quantity: 1,
        currency: 'stardust',
        price: -10,
      );
      expect(
        () => shopEngine.assertItemSafe(negativePriceItem),
        throwsA(isA<ShopSafetyException>()),
      );
    });

    test('evaluates all 4 shelves via evaluateCatalog, applies daily deal discounts, and enforces unlockLevel',
        () {
      final shop = pack.shop!;
      final fullCatalog = shopEngine.evaluateCatalog(
        shop: shop,
        packId: pack.packId,
        dateKey: '2026-12-30',
        profile: _profile(level: 1, stardust: 200),
        inventoryByRewardId: const <String, InventoryItemRecord>{},
        rewardsById: pack.rewardsById,
      );
      expect(fullCatalog, hasLength(9));
      expect(fullCatalog.where((e) => e.isDailyDeal), hasLength(2));

      final petShelf = shopEngine.evaluateCatalog(
        shop: shop,
        packId: pack.packId,
        dateKey: '2026-12-30',
        profile: _profile(level: 1, stardust: 200),
        inventoryByRewardId: const <String, InventoryItemRecord>{},
        rewardsById: pack.rewardsById,
        shelfFilter: 'pet_supplies',
      );
      expect(petShelf, hasLength(3));
      expect(petShelf.every((e) => e.item.shelf == 'pet_supplies'), isTrue);

      // Purchase a daily deal item and verify discounted stardust price is charged.
      final dealEval = fullCatalog.firstWhere((e) => e.isDailyDeal);
      expect(dealEval.effectivePrice, lessThan(dealEval.originalPrice));
      final dealBuy = shopEngine.purchase(
        shop: shop,
        item: dealEval.item,
        packId: pack.packId,
        dateKey: '2026-12-30',
        profile: _profile(level: 1, stardust: 200),
        inventoryByRewardId: const <String, InventoryItemRecord>{},
        rewardsById: pack.rewardsById,
        nowMs: 9000,
      );
      expect(dealBuy.succeeded, isTrue);
      expect(dealBuy.plan!.stardustPrice, dealEval.effectivePrice);
      expect(dealBuy.updatedProfile.stardust, 200 - dealEval.effectivePrice);

      // unlockLevel gate check on a high-level item.
      const lockedItem = ShopItem(
        shopItemId: 'shp.test.lv5_item',
        shelf: 'treehouse_decor',
        rewardId: 'rew.room_decor.moss_rug',
        quantity: 1,
        currency: 'stardust',
        price: 120,
        unlockLevel: 5,
      );
      final lockedEval = shopEngine.evaluateItem(
        shop: shop,
        item: lockedItem,
        packId: pack.packId,
        dateKey: '2026-12-30',
        profile: _profile(level: 2, stardust: 500),
        inventoryByRewardId: const <String, InventoryItemRecord>{},
        rewardsById: pack.rewardsById,
      );
      expect(lockedEval.canPurchase, isFalse);
      expect(lockedEval.blockReason, ShopBlockReason.levelTooLow);
    });
  });
}
