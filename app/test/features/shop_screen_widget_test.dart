import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:study_buddy/data/audio/audio_voice_service.dart';
import 'package:study_buddy/domain/economy/economy.dart';
import 'package:study_buddy/domain/models/models.dart';
import 'package:study_buddy/domain/quests/quests.dart';
import 'package:study_buddy/features/providers/providers.dart';
import 'package:study_buddy/features/shop/shop.dart';
import 'package:study_buddy/features/shared/theme/theme.dart';

import 'test_harness.dart';

void main() {
  group('Task 4.2 - StarlightShopScreen (Squirrel Ali Pure-StarDust Shop)', () {
    // Fixed deterministic local timestamp: 2026-12-30 12:00:00 local time.
    final fixedLocalDate = DateTime(2026, 12, 30, 12, 0);
    final fixedNowMs = fixedLocalDate.millisecondsSinceEpoch;
    final fixedDateKey = LocalDateKeys.formatDateKey(fixedLocalDate);
    final fixedWeekKey = StarlightShopEngine.isoWeekKeyFromDateKey(fixedDateKey);

    Future<void> tapKey(
      WidgetTester tester,
      String key, {
      bool ensureVisible = true,
      bool waitDebounce = false,
    }) async {
      if (waitDebounce) {
        await tester.pump(const Duration(milliseconds: 350));
      }
      final finder = find.byKey(ValueKey<String>(key));
      expect(finder, findsOneWidget, reason: 'Expected widget key "$key"');
      if (ensureVisible) {
        await tester.ensureVisible(finder);
        await tester.pumpAndSettle();
      }
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    testWidgets(
      'displays Squirrel Ali, pure-stardust no-gacha declaration, 4 kid-safe >=56dp shelves & voice greeting at 1024x600 with zero overflow',
      (tester) async {
        setTabletViewport(tester, size: const Size(1024, 600));
        final storage = createMemoryDriftBundle();
        final voice = RecordingAudioVoiceService();
        addTearDown(storage.close);

        await seedCompletedOnboardingProfile(
          storage,
          nickname: '小栗子',
          stardust: 200,
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: buildTestOverrides(
              storage: storage,
              voiceService: voice,
              clock: () => fixedNowMs,
            ),
            child: MaterialApp(
              theme: buildStudyBuddyTheme(),
              home: const StarlightShopScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(
          find.byKey(const ValueKey<String>('shop_squirrel_ali')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('shop_safety_declaration_badge')),
          findsOneWidget,
        );
        expect(
          find.textContaining('纯学习星尘兑换 · 零真钱 · 零盲盒 · 零广告'),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('shop_daily_deals_strip')),
          findsOneWidget,
        );

        // Verify all 4 shelf tabs & voice greeting button meet >= 56dp height
        for (final key in const <String>[
          'shop_shelf_pet_supplies',
          'shop_shelf_equipment_cosmetics',
          'shop_shelf_forge_blueprints',
          'shop_shelf_treehouse_decor',
          'shop_greeting_voice_btn',
        ]) {
          final size = tester.getSize(find.byKey(ValueKey<String>(key)));
          expect(
            size.height,
            greaterThanOrEqualTo(56),
            reason: 'Shop button $key must be >= 56dp tall',
          );
        }

        // Play Squirrel Ali slow voice greeting
        await tapKey(tester, 'shop_greeting_voice_btn');
        expect(
          voice.spokenScripts.any((s) => s.text.contains('松鼠阿栗的星光商城')),
          isTrue,
        );

        // Shelf 1: pet_supplies
        expect(find.text('蜂蜜松果'), findsWidgets);
        expect(find.text('蓝莓小饼干'), findsWidgets);
        expect(find.text('星海水果冻'), findsWidgets);

        // Shelf 2: equipment_cosmetics
        await tapKey(tester, 'shop_shelf_equipment_cosmetics', waitDebounce: true);
        expect(find.text('星星探索头箍'), findsWidgets);
        expect(find.text('松果探索书包'), findsWidgets);

        // Shelf 3: forge_blueprints
        await tapKey(tester, 'shop_shelf_forge_blueprints', waitDebounce: true);
        expect(find.text('橡果木片 ×3'), findsOneWidget);
        expect(find.text('星辰矿石 ×2'), findsOneWidget);

        // Shelf 4: treehouse_decor
        await tapKey(tester, 'shop_shelf_treehouse_decor', waitDebounce: true);
        expect(find.text('橡果星图小地球仪'), findsWidgets);
        expect(find.text('暖暖苔藓编织地毯'), findsWidgets);

        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'applies deterministic local-date offline daily deal discount (<=50%), deducts discounted stardust atomically, and marks owned decor at 1280x800',
      (tester) async {
        setTabletViewport(tester, size: const Size(1280, 800));
        final storage = createMemoryDriftBundle();
        final voice = RecordingAudioVoiceService();
        addTearDown(storage.close);

        await seedCompletedOnboardingProfile(
          storage,
          nickname: '星尘小管家',
          stardust: 200,
        );

        var navigatedToTreehouse = false;
        late ProviderContainer container;

        await tester.pumpWidget(
          ProviderScope(
            overrides: buildTestOverrides(
              storage: storage,
              voiceService: voice,
              clock: () => fixedNowMs,
            ),
            child: Consumer(
              builder: (context, ref, _) {
                container = ProviderScope.containerOf(context);
                return MaterialApp(
                  theme: buildStudyBuddyTheme(),
                  home: StarlightShopScreen(
                    onGoToTreehouse: () => navigatedToTreehouse = true,
                  ),
                );
              },
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // Compute the exact expected deterministic deals for 2026-12-30
        final gameState = container.read(gameSessionControllerProvider).value!;
        final expectedDeals = const StarlightShopEngine().computeDailyDeals(
          shop: gameState.pack.shop!,
          packId: gameState.pack.packId,
          dateKey: fixedDateKey,
        );
        expect(expectedDeals, isNotEmpty);

        final firstDeal = expectedDeals.first;
        expect(firstDeal.discountPct, inInclusiveRange(1, 50));
        expect(firstDeal.discountedPrice, lessThan(firstDeal.originalPrice));

        // Verify deal tile displays discount badge & struck-through original price
        expect(
          find.byKey(ValueKey<String>('shop_daily_deal_${firstDeal.shopItemId}')),
          findsOneWidget,
        );
        expect(
          find.byKey(
            ValueKey<String>('shop_deal_discount_${firstDeal.shopItemId}'),
          ),
          findsOneWidget,
        );
        expect(find.text('-${firstDeal.discountPct}%'), findsWidgets);

        // Buy the first daily deal item via confirmation modal
        await tapKey(tester, 'shop_deal_buy_btn_${firstDeal.shopItemId}');
        expect(
          find.byKey(const ValueKey<String>('shop_confirm_dialog')),
          findsOneWidget,
        );
        expect(
          find.textContaining('本次消耗 ${firstDeal.discountedPrice} 星尘'),
          findsOneWidget,
        );
        await tapKey(tester, 'shop_confirm_ok_btn');

        // Success modal + victory SFX + exact discounted deduction in SQLite
        expect(voice.playedSfx, contains(SfxCue.victory));
        expect(
          find.byKey(const ValueKey<String>('shop_purchase_success_dialog')),
          findsOneWidget,
        );
        await tapKey(tester, 'shop_success_close_btn');

        final afterDealProfile = await storage.profiles.getPrimaryProfile();
        final expectedAfterDealStardust = 200 - firstDeal.discountedPrice;
        expect(afterDealProfile?.stardust, expectedAfterDealStardust);

        final ownedDealReward = await storage.companionInventory.getInventoryItem(
          'profile_primary',
          firstDeal.item.rewardId,
        );
        expect(ownedDealReward?.quantity, firstDeal.item.quantity);

        // Switch to treehouse_decor and purchase `shp.g1s1.moss_rug` (120 stardust)
        await tapKey(tester, 'shop_shelf_treehouse_decor', waitDebounce: true);
        await tapKey(tester, 'shop_buy_btn_shp.g1s1.moss_rug');
        await tapKey(tester, 'shop_confirm_ok_btn');
        expect(
          find.byKey(const ValueKey<String>('shop_purchase_success_dialog')),
          findsOneWidget,
        );

        // Tap quick treehouse shortcut
        await tapKey(tester, 'shop_go_treehouse_btn');
        expect(navigatedToTreehouse, isTrue);

        // Durable decor now shows `已拥有` and cannot be repurchased
        expect(find.text('已拥有'), findsWidgets);

        final finalProfile = await storage.profiles.getPrimaryProfile();
        expect(finalProfile?.stardust, expectedAfterDealStardust - 120);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'enforces weekly purchase limit (stock_limit_per_week) and blocks insufficient stardust gracefully with zero deduction',
      (tester) async {
        setTabletViewport(tester, size: const Size(1024, 600));
        final storage = createMemoryDriftBundle();
        final voice = RecordingAudioVoiceService();
        addTearDown(storage.close);

        // Seed 35 stardust: enough for 1x acorn_wood_bundle (25 or discounted),
        // but NOT enough for star_headband (80).
        await seedCompletedOnboardingProfile(
          storage,
          nickname: '守规小宝',
          stardust: 35,
        );
        // Pre-seed 2 purchases of `shp.g1s1.acorn_wood_bundle` (limit 3/week) in current week
        await storage.shopPurchases.upsertWeeklyPurchase(
          ShopWeeklyPurchaseRecord(
            profileId: 'profile_primary',
            weekKey: fixedWeekKey,
            shopItemId: 'shp.g1s1.acorn_wood_bundle',
            purchasedCount: 2,
            updatedAt: fixedNowMs - 5000,
          ),
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: buildTestOverrides(
              storage: storage,
              voiceService: voice,
              clock: () => fixedNowMs,
            ),
            child: MaterialApp(
              theme: buildStudyBuddyTheme(),
              home: const StarlightShopScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // 1) Insufficient stardust check on equipment_cosmetics (`shp.g1s1.star_headband`, price 80)
        await tapKey(
          tester,
          'shop_shelf_equipment_cosmetics',
          waitDebounce: true,
        );
        expect(find.textContaining('还差 45 星尘'), findsWidgets);

        final headbandBtn = find.byKey(
          const ValueKey<String>('shop_buy_btn_shp.g1s1.star_headband'),
        );
        await tester.ensureVisible(headbandBtn);
        await tester.pumpAndSettle();
        await tester.tap(headbandBtn);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('shop_confirm_dialog')),
          findsNothing,
        );
        expect((await storage.profiles.getPrimaryProfile())?.stardust, 35);

        // 2) Weekly limit check on forge_blueprints (`shp.g1s1.acorn_wood_bundle`, 2/3 used -> 本周余 1/3)
        await tapKey(
          tester,
          'shop_shelf_forge_blueprints',
          waitDebounce: true,
        );
        expect(find.text('本周余 1/3'), findsOneWidget);

        // Execute 3rd purchase this week -> succeeds & grants 3 acorn_wood
        await tapKey(tester, 'shop_buy_btn_shp.g1s1.acorn_wood_bundle');
        await tapKey(tester, 'shop_confirm_ok_btn');
        await tapKey(tester, 'shop_success_close_btn');

        final woodAfter3rd = await storage.companionInventory.getInventoryItem(
          'profile_primary',
          'rew.mat.acorn_wood',
        );
        expect(woodAfter3rd?.quantity, 3);

        final profileAfter3rd = await storage.profiles.getPrimaryProfile();
        final stardustAfter3rd = profileAfter3rd!.stardust;
        expect(stardustAfter3rd, lessThan(35));

        // Now weekly limit (3/3) is reached -> card shows `本周已换完` and tapping buy does nothing!
        expect(find.text('本周已换完'), findsWidgets);
        final woodBtn = find.byKey(
          const ValueKey<String>('shop_buy_btn_shp.g1s1.acorn_wood_bundle'),
        );
        await tester.ensureVisible(woodBtn);
        await tester.pumpAndSettle();
        await tester.tap(woodBtn);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('shop_confirm_dialog')),
          findsNothing,
        );

        // Verify zero further deduction & weekly purchase count persisted at 3
        expect(
          (await storage.profiles.getPrimaryProfile())?.stardust,
          stardustAfter3rd,
        );
        final weeklyRows = await storage.shopPurchases.listWeeklyPurchases(
          'profile_primary',
          weekKey: fixedWeekKey,
        );
        final woodWeekly = weeklyRows.firstWhere(
          (r) => r.shopItemId == 'shp.g1s1.acorn_wood_bundle',
        );
        expect(woodWeekly.purchasedCount, 3);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
