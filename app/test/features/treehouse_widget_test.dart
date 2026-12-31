import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:study_buddy/app.dart';
import 'package:study_buddy/app_router.dart';
import 'package:study_buddy/data/audio/audio_voice_service.dart';
import 'package:study_buddy/features/providers/providers.dart';
import 'package:study_buddy/features/shared/art/art.dart';

import 'test_harness.dart';

void main() {
  group('Task 3.3 - Deep Secret Treehouse RPG Care, Equipment, Decor & Gallery',
      () {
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
      'petting >=72dp companion plays pet_tap voice, feeding honey_pinecone consumes snack, triggers Stage 2 evolution dialog and persists to SQLite at 1024x600',
      (tester) async {
        setTabletViewport(tester, size: const Size(1024, 600));
        final storage = createMemoryDriftBundle();
        final voice = RecordingAudioVoiceService();
        addTearDown(storage.close);

        await seedCompletedOnboardingProfile(
          storage,
          nickname: '朵朵',
          companionId: 'cmp.mili_fox',
          bondPoints: 80,
          includeOpeningStoryPage: true,
        );
        await storage.companionInventory.addInventoryQuantity(
          profileId: 'profile_primary',
          rewardId: 'rew.pet_snack.honey_pinecone',
          category: 'pet_snack',
          delta: 1,
          nowMs: 1700000002000,
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: buildTestOverrides(
              storage: storage,
              voiceService: voice,
            ),
            child: const StudyBuddyApp(),
          ),
        );
        await tester.pumpAndSettle();

        await tapKey(tester, 'island_treehouse_btn');
        expect(find.text('秘密树屋'), findsOneWidget);
        expect(find.text('已收藏 1 页'), findsOneWidget);

        // Verify all 4 tab buttons have kid-safe height >= 56dp
        for (final tabKey in const <String>[
          'treehouse_tab_companion',
          'treehouse_tab_equipment',
          'treehouse_tab_decor',
          'treehouse_tab_gallery',
        ]) {
          final size = tester.getSize(find.byKey(ValueKey<String>(tabKey)));
          expect(
            size.height,
            greaterThanOrEqualTo(56),
            reason: 'Tab $tabKey must be >= 56dp tall',
          );
        }

        // Verify companion tap hitbox >= 72dp x 72dp and triggers pet_tap voice
        final petArea =
            find.byKey(const ValueKey<String>('treehouse_companion_tap_area'));
        final petSize = tester.getSize(petArea);
        expect(petSize.width, greaterThanOrEqualTo(72));
        expect(petSize.height, greaterThanOrEqualTo(72));

        await tester.tap(petArea);
        await tester.pumpAndSettle();
        expect(find.textContaining('摸摸头好舒服呀'), findsOneWidget);
        expect(
          voice.spokenScripts.any((s) => s.text.contains('摸摸头好舒服呀')),
          isTrue,
        );

        // Feed favorite honey_pinecone snack (80 + 25 = 105 >= 100 -> Stage 2 evolution!)
        final feedBtnFinder = find.byKey(
          const ValueKey<String>(
            'treehouse_feed_rew.pet_snack.honey_pinecone',
          ),
        );
        await tester.ensureVisible(feedBtnFinder);
        await tester.pumpAndSettle();
        expect(tester.getSize(feedBtnFinder).height, greaterThanOrEqualTo(56));
        await tester.tap(feedBtnFinder);
        await tester.pumpAndSettle();

        // Plays feed_snack voice & pops Stage 2 Evolution Celebration dialog!
        expect(
          voice.spokenScripts.any((s) => s.text.contains('蜂蜜松果')),
          isTrue,
        );
        expect(
          find.byKey(const ValueKey<String>('companion_evolution_dialog')),
          findsOneWidget,
        );
        expect(find.textContaining('森林小侦探米粒'), findsWidgets);

        await tapKey(tester, 'companion_evolution_close_btn');
        expect(
          find.byKey(const ValueKey<String>('companion_evolution_dialog')),
          findsNothing,
        );

        // Live stage companion reflects Stage 2 and SQLite persisted bond=105, stage=2, qty=0
        final companionWidget = tester.widget<CompanionIllustration>(
          find.byKey(
            const ValueKey<String>('treehouse_companion_illustration'),
          ),
        );
        expect(companionWidget.evolutionStage, 2);

        final persistedMili = await storage.companionInventory
            .getCompanion('profile_primary', 'cmp.mili_fox');
        expect(persistedMili?.bondPoints, 105);
        expect(persistedMili?.evolutionStage, 2);

        final persistedSnack = await storage.companionInventory
            .getInventoryItem('profile_primary', 'rew.pet_snack.honey_pinecone');
        expect(persistedSnack?.quantity, 0);
      },
    );

    testWidgets(
      'triggers sty.g1s1.mili_bond_story at >=50 bond to collect Page 3 storybook and allows free adoption/switching to Momo Owl',
      (tester) async {
        setTabletViewport(tester, size: const Size(1024, 600));
        final storage = createMemoryDriftBundle();
        final voice = RecordingAudioVoiceService();
        addTearDown(storage.close);

        await seedCompletedOnboardingProfile(
          storage,
          nickname: '星光果果',
          companionId: 'cmp.mili_fox',
          bondPoints: 60,
          stardust: 0,
          includeOpeningStoryPage: true,
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: buildTestOverrides(
              storage: storage,
              voiceService: voice,
            ),
            child: const StudyBuddyApp(),
          ),
        );
        await tester.pumpAndSettle();

        await tapKey(tester, 'island_treehouse_btn');

        // Companion bond story CTA glows when bond >= 50
        await tapKey(tester, 'treehouse_bond_story_btn');
        expect(find.text('树屋里的蜂蜜下午茶'), findsOneWidget);

        // Complete branching dialogue -> unlocks Page 3 (pg.g1s1.mili_treehouse_tea)
        await tapKey(tester, 'story_choice_ch_draw_book');
        await tapKey(tester, 'story_continue_btn', waitDebounce: true);
        expect(find.text('新冒险绘本页已收藏！'), findsOneWidget);
        await tapKey(tester, 'storybook_modal_continue_btn');

        // Returned directly to /treehouse with Page 3 collected!
        expect(find.text('秘密树屋'), findsOneWidget);
        expect(find.text('已收藏 2 页'), findsOneWidget);
        expect(find.textContaining('树屋的温暖约定'), findsOneWidget);

        // Free adopt & switch to Momo Owl (`cmp.momo_owl`, zero stardust cost!)
        await tapKey(tester, 'treehouse_switch_companion_cmp.momo_owl');
        expect(
          voice.spokenScripts.any((s) => s.text.contains('猫头鹰墨墨')),
          isTrue,
        );

        final persistedProfile = await storage.profiles.getPrimaryProfile();
        expect(persistedProfile?.activeCompanionId, 'cmp.momo_owl');
        expect(persistedProfile?.stardust, 0);

        // Switch to Equipment tab -> Momo Owl's `free_l1_hint` skill immediately appears in bonus overview!
        await tapKey(tester, 'treehouse_tab_equipment');
        expect(find.textContaining('免费 L1 提示 ×1'), findsOneWidget);
      },
    );

    testWidgets(
      '5-slot hero + outfit + pet_gear equip/unequip updates live illustrations, plays equip_gear voice, aggregates bonuses, and syncs to Island HUD',
      (tester) async {
        setTabletViewport(tester, size: const Size(1280, 800));
        final storage = createMemoryDriftBundle();
        final voice = RecordingAudioVoiceService();
        addTearDown(storage.close);

        await seedCompletedOnboardingProfile(
          storage,
          nickname: '小探险家',
          companionId: 'cmp.mili_fox',
          bondPoints: 30,
        );
        const ownedGear = <(String, String)>[
          ('rew.equip.star_headband', 'equipment'),
          ('rew.equip.leaf_cloak', 'equipment'),
          ('rew.equip.star_calc_wand', 'equipment'),
          ('rew.equip.pinecone_pack', 'equipment'),
          ('rew.outfit.star_explorer_hat', 'outfit'),
          ('rew.equip.mili_leaf_scarf', 'equipment'),
        ];
        for (final (rewardId, category) in ownedGear) {
          await storage.companionInventory.addInventoryQuantity(
            profileId: 'profile_primary',
            rewardId: rewardId,
            category: category,
            delta: 1,
            nowMs: 1700000005000,
          );
        }

        await tester.pumpWidget(
          ProviderScope(
            overrides: buildTestOverrides(
              storage: storage,
              voiceService: voice,
            ),
            child: const StudyBuddyApp(),
          ),
        );
        await tester.pumpAndSettle();

        await tapKey(tester, 'island_treehouse_btn');
        await tapKey(tester, 'treehouse_tab_equipment');

        // Equip all 5 equipment slots + outfit
        for (final (rewardId, _) in ownedGear) {
          await tapKey(tester, 'treehouse_equip_$rewardId', waitDebounce: true);
        }

        // Verify pet_gear triggered equip_gear voice
        expect(
          voice.spokenScripts.any((s) => s.text.contains('戴上新装备好神气')),
          isTrue,
        );

        // Verify live Treehouse Hero & Companion illustrations reflect equipped gear
        final heroPreview = tester.widget<ExplorerAvatarIllustration>(
          find.byKey(const ValueKey<String>('treehouse_hero_preview')),
        );
        expect(heroPreview.equippedSlots['head'], 'rew.equip.star_headband');
        expect(heroPreview.equippedSlots['cloak'], 'rew.equip.leaf_cloak');
        expect(
          heroPreview.equippedSlots['weapon_tool'],
          'rew.equip.star_calc_wand',
        );
        expect(heroPreview.equippedSlots['backpack'], 'rew.equip.pinecone_pack');
        expect(
          heroPreview.equippedSlots['outfit'],
          'rew.outfit.star_explorer_hat',
        );

        final compPreview = tester.widget<CompanionIllustration>(
          find.byKey(
            const ValueKey<String>('treehouse_companion_illustration'),
          ),
        );
        expect(compPreview.equippedPetGearId, 'rew.equip.mili_leaf_scarf');

        // Verify real-time aggregated bonuses summary card
        final bonusSummaryCard =
            find.byKey(const ValueKey<String>('treehouse_bonus_summary_card'));
        await tester.ensureVisible(bonusSummaryCard);
        await tester.pumpAndSettle();
        expect(
          find.descendant(
            of: bonusSummaryCard,
            matching: find.textContaining('免费 L1 提示 ×1'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: bonusSummaryCard,
            matching: find.textContaining('Boss 护盾 +1'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: bonusSummaryCard,
            matching: find.textContaining('错题经验 +15%'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: bonusSummaryCard,
            matching: find.textContaining('星尘加成 +10%'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: bonusSummaryCard,
            matching: find.textContaining('亲密度 +15%'),
          ),
          findsOneWidget,
        );

        // Unequip head slot -> mistake XP bonus disappears
        await tapKey(tester, 'treehouse_unequip_head', waitDebounce: true);
        expect(
          find.descendant(
            of: bonusSummaryCard,
            matching: find.textContaining('错题经验'),
          ),
          findsNothing,
        );

        // Return to Island Map -> HUD hero & companion reflect equipped gear live!
        await tapKey(tester, 'treehouse_back_island_btn');
        final hudHero = tester.widget<ExplorerAvatarIllustration>(
          find.byKey(const ValueKey<String>('island_hud_hero_avatar')),
        );
        expect(hudHero.equippedSlots['weapon_tool'], 'rew.equip.star_calc_wand');
        expect(hudHero.equippedSlots['head'], isNull);

        final hudComp = tester.widget<CompanionIllustration>(
          find.byKey(const ValueKey<String>('island_hud_companion')),
        );
        expect(hudComp.equippedPetGearId, 'rew.equip.mili_leaf_scarf');
      },
    );

    testWidgets(
      '4-slot treehouse decor updates TreehouseBackdropPainter live, and Gallery/Badge Wall replays storybook voice cleanly at 1024x600 and 1280x800',
      (tester) async {
        for (final viewport in const <Size>[Size(1024, 600), Size(1280, 800)]) {
          setTabletViewport(tester, size: viewport);
          final storage = createMemoryDriftBundle();
          final voice = RecordingAudioVoiceService();
          addTearDown(storage.close);

          await seedCompletedOnboardingProfile(
            storage,
            nickname: '小画师',
            companionId: 'cmp.mili_fox',
            bondPoints: 20,
            includeOpeningStoryPage: true,
          );
          await storage.companionInventory.addInventoryQuantity(
            profileId: 'profile_primary',
            rewardId: 'rew.room_decor.star_lantern',
            category: 'room_decor',
            delta: 1,
            nowMs: 1700000006000,
          );
          await storage.companionInventory.addInventoryQuantity(
            profileId: 'profile_primary',
            rewardId: 'rew.room_decor.acorn_desk_globe',
            category: 'room_decor',
            delta: 1,
            nowMs: 1700000006001,
          );
          await storage.companionInventory.addInventoryQuantity(
            profileId: 'profile_primary',
            rewardId: 'rew.room_decor.moss_rug',
            category: 'room_decor',
            delta: 1,
            nowMs: 1700000006002,
          );
          await storage.companionInventory.addInventoryQuantity(
            profileId: 'profile_primary',
            rewardId: 'rew.badge.first_clear',
            category: 'badge',
            delta: 1,
            nowMs: 1700000006003,
          );

          await tester.pumpWidget(
            ProviderScope(
              key: ValueKey<String>('scope_${viewport.width.toInt()}'),
              overrides: buildTestOverrides(
                storage: storage,
                voiceService: voice,
              ),
              child: const StudyBuddyApp(),
            ),
          );
          await tester.pumpAndSettle();

          await tapKey(tester, 'island_treehouse_btn');
          await tapKey(tester, 'treehouse_tab_decor');

          // Place lantern, desk globe, and moss rug -> live TreehouseBackdropPainter reflects all 3!
          await tapKey(
            tester,
            'treehouse_decor_equip_rew.room_decor.star_lantern',
            waitDebounce: true,
          );
          await tapKey(
            tester,
            'treehouse_decor_equip_rew.room_decor.acorn_desk_globe',
            waitDebounce: true,
          );
          await tapKey(
            tester,
            'treehouse_decor_equip_rew.room_decor.moss_rug',
            waitDebounce: true,
          );

          final backdropPaint = tester.widget<CustomPaint>(
            find.byKey(const ValueKey<String>('treehouse_backdrop_canvas')),
          );
          final painter = backdropPaint.painter! as TreehouseBackdropPainter;
          expect(
            painter.equippedDecorBySlot['wall_lantern'],
            'rew.room_decor.star_lantern',
          );
          expect(
            painter.equippedDecorBySlot['desk_prop'],
            'rew.room_decor.acorn_desk_globe',
          );
          expect(
            painter.equippedDecorBySlot['floor_rug'],
            'rew.room_decor.moss_rug',
          );

          // Remove floor_rug -> cleared cleanly
          await tapKey(
            tester,
            'treehouse_decor_unequip_floor_rug',
            waitDebounce: true,
          );
          final updatedPainter = tester
              .widget<CustomPaint>(
                find.byKey(const ValueKey<String>('treehouse_backdrop_canvas')),
              )
              .painter! as TreehouseBackdropPainter;
          expect(updatedPainter.equippedDecorBySlot['floor_rug'], isNull);

          // Switch to Gallery & Badge Wall tab
          await tapKey(tester, 'treehouse_tab_gallery');
          expect(find.text('冒险故事绘本'), findsOneWidget);
          expect(find.text('星光徽章墙'), findsOneWidget);

          // Replay storybook voice via >=56dp speaker button
          final pageVoiceBtn = find.byKey(
            const ValueKey<String>('treehouse_page_voice_pg.g1s1.acorn_arrival'),
          );
          expect(tester.getSize(pageVoiceBtn).height, greaterThanOrEqualTo(56));
          await tester.tap(pageVoiceBtn);
          await tester.pumpAndSettle();
          expect(
            voice.spokenScripts.any((s) => s.text.contains('初遇小狐狸米粒')),
            isTrue,
          );

          // Open enlarged storybook viewer dialog & close it
          await tapKey(
            tester,
            'treehouse_storybook_card_pg.g1s1.acorn_arrival',
          );
          expect(find.text('合上绘本'), findsOneWidget);
          await tester.tap(find.text('合上绘本'));
          await tester.pumpAndSettle();

          // Verify Badge Wall lit & locked badges + Growth Timeline
          final badgeFirstClear = find.byKey(
            const ValueKey<String>('treehouse_badge_rew.badge.first_clear'),
          );
          await tester.ensureVisible(badgeFirstClear);
          await tester.pumpAndSettle();
          expect(
            find.descendant(
              of: badgeFirstClear,
              matching: find.text('已点亮 ★'),
            ),
            findsOneWidget,
          );
          final badgeStreak = find.byKey(
            const ValueKey<String>('treehouse_badge_rew.badge.streak_7days'),
          );
          await tester.ensureVisible(badgeStreak);
          await tester.pumpAndSettle();
          expect(
            find.descendant(
              of: badgeStreak,
              matching: find.textContaining('未解锁'),
            ),
            findsOneWidget,
          );

          final timeline = find.byKey(
            const ValueKey<String>('treehouse_timeline_section'),
          );
          await tester.ensureVisible(timeline);
          await tester.pumpAndSettle();
          expect(find.text('冒险成长时间轴'), findsOneWidget);

          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pumpAndSettle();
          await storage.close();
        }
      },
    );

    testWidgets(
      'Task 3.1 - /parent route guard blocks unauthenticated direct navigation back to /island and permits entry only with valid parentGateTokenProvider token',
      (tester) async {
        setTabletViewport(tester, size: const Size(1024, 600));
        final storage = createMemoryDriftBundle();
        final voice = RecordingAudioVoiceService();
        addTearDown(storage.close);
        await seedCompletedOnboardingProfile(storage);

        final container = ProviderContainer(
          overrides: buildTestOverrides(
            storage: storage,
            voiceService: voice,
          ),
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const StudyBuddyApp(),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('橡果森林岛'), findsOneWidget);

        // Attempt direct navigation to /parent WITHOUT token -> redirected to /island!
        container.read(appRouterProvider).go(AppRoutes.parent);
        await tester.pumpAndSettle();
        expect(find.text('橡果森林岛'), findsOneWidget);
        expect(
          find.byKey(const ValueKey<String>('parent_hub_screen')),
          findsNothing,
        );

        // Grant Parent Gate token -> /parent navigation succeeds!
        container
            .read(parentGateTokenProvider.notifier)
            .grantAccess(verificationMethod: 'pin');
        container.read(appRouterProvider).go(AppRoutes.parent);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('parent_hub_screen')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'empty equipment & decor slot hints stay pack-agnostic across Grades 1-5 without starter-pack item names',
      (tester) async {
        setTabletViewport(tester, size: const Size(1280, 800));
        final storage = createMemoryDriftBundle();
        final voice = RecordingAudioVoiceService();
        addTearDown(storage.close);
        await seedCompletedOnboardingProfile(
          storage,
          nickname: '小探险家',
          grade: 3,
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: buildTestOverrides(
              storage: storage,
              voiceService: voice,
            ),
            child: const StudyBuddyApp(),
          ),
        );
        await tester.pumpAndSettle();

        await tapKey(tester, 'island_treehouse_btn');

        const forbiddenStarterNames = <String>[
          '星星探索头箍',
          '绿叶披风',
          '星光计算魔杖',
          '松果探索书包',
          '暖暖绿叶围巾',
          '松果大王',
          '森林星光灯笼',
          '橡果星图小地球仪',
          '暖暖苔藓编织地毯',
          '叮当熊',
        ];

        // 1) Equipment tab with zero owned equipment items.
        await tapKey(tester, 'treehouse_tab_equipment');
        expect(find.textContaining('探索可爱的冒险头饰'), findsOneWidget);
        expect(find.textContaining('专属的魔法学习工具'), findsOneWidget);
        expect(find.textContaining('为学习伙伴打造专属装备'), findsOneWidget);
        for (final starterName in forbiddenStarterNames) {
          expect(
            find.textContaining(starterName),
            findsNothing,
            reason:
                'Equipment empty hints must not hardcode starter-pack item "$starterName"',
          );
        }

        // 2) Decor tab with zero owned decor items.
        await tapKey(tester, 'treehouse_tab_decor');
        expect(find.textContaining('挑战单元 Boss'), findsOneWidget);
        expect(find.textContaining('有趣的书桌摆件'), findsOneWidget);
        expect(find.textContaining('让秘密树屋更温馨'), findsOneWidget);
        for (final starterName in forbiddenStarterNames) {
          expect(
            find.textContaining(starterName),
            findsNothing,
            reason:
                'Decor empty hints must not hardcode starter-pack item "$starterName"',
          );
        }
      },
    );
  });
}
