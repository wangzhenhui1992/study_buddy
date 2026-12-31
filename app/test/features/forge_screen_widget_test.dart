import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:study_buddy/data/audio/audio_voice_service.dart';
import 'package:study_buddy/features/forge/forge.dart';
import 'package:study_buddy/features/shared/theme/theme.dart';

import 'test_harness.dart';

void main() {
  group('Task 4.1 - StarlightForgeScreen (Dingdang Bear 100% Success Workshop)',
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

    Future<void> performHammerRitual(
      WidgetTester tester, {
      int taps = 3,
    }) async {
      expect(
        find.byKey(const ValueKey<String>('forge_hammer_dialog')),
        findsOneWidget,
      );
      final hammerBtn =
          find.byKey(const ValueKey<String>('forge_hammer_tap_btn'));
      expect(hammerBtn, findsOneWidget);
      final hammerSize = tester.getSize(hammerBtn);
      expect(
        hammerSize.height,
        greaterThanOrEqualTo(72),
        reason: 'Hammer tap button must be >= 72dp tall for young children',
      );

      for (var i = 0; i < taps; i++) {
        await tester.pump(const Duration(milliseconds: 140));
        await tester.tap(hammerBtn);
        await tester.pumpAndSettle();
      }
    }

    testWidgets(
      'renders 100% success banner, Dingdang Bear voice, dynamic material bag, crafts leaf_cloak via 3-tap hammer ritual and persists to SQLite at 1024x600 with zero overflow',
      (tester) async {
        setTabletViewport(tester, size: const Size(1024, 600));
        final storage = createMemoryDriftBundle();
        final voice = RecordingAudioVoiceService();
        addTearDown(storage.close);

        await seedCompletedOnboardingProfile(
          storage,
          nickname: '小锤宝',
          level: 1,
          stardust: 30,
        );
        await storage.companionInventory.addInventoryQuantity(
          profileId: 'profile_primary',
          rewardId: 'rew.mat.acorn_wood',
          category: 'craft_material',
          delta: 2,
          nowMs: 1700000002000,
        );

        var wentToTreehouse = false;

        await tester.pumpWidget(
          ProviderScope(
            overrides: buildTestOverrides(
              storage: storage,
              voiceService: voice,
            ),
            child: MaterialApp(
              theme: buildStudyBuddyTheme(),
              home: StarlightForgeScreen(
                onGoToTreehouse: () => wentToTreehouse = true,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Zero overflow & key workshop UI elements present
        expect(tester.takeException(), isNull);
        expect(
          find.byKey(const ValueKey<String>('forge_guaranteed_banner')),
          findsOneWidget,
        );
        expect(find.textContaining('100% 必定成功'), findsWidgets);
        expect(
          find.byKey(const ValueKey<String>('forge_dingdang_bear')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('forge_materials_bag')),
          findsOneWidget,
        );
        expect(find.text('橡果木片 ×2'), findsOneWidget);
        expect(find.text('星辰矿石 ×0'), findsOneWidget);
        expect(find.text('星光橡木 ×0'), findsOneWidget);

        // Verify all 3 mode tabs and voice speaker button are >= 56dp
        for (final key in const <String>[
          'forge_tab_craft',
          'forge_tab_upgrade',
          'forge_tab_synthesize',
          'forge_greeting_voice_btn',
        ]) {
          final size = tester.getSize(find.byKey(ValueKey<String>(key)));
          expect(
            size.height,
            greaterThanOrEqualTo(56),
            reason: 'Interactive button $key must be >= 56dp tall',
          );
        }

        // Play Dingdang Bear slow greeting voice
        await tapKey(tester, 'forge_greeting_voice_btn');
        expect(
          voice.spokenScripts.any((s) => s.text.contains('叮当叮当')),
          isTrue,
        );

        // Start forging `rec.g1s1.craft_leaf_cloak` (2 acorn_wood + 25 stardust)
        await tapKey(tester, 'forge_start_btn_rec.g1s1.craft_leaf_cloak');
        await performHammerRitual(tester, taps: 3);

        // Verify 3 stageAdvance hammer taps + victory SFX & celebration modal
        expect(
          voice.playedSfx.where((cue) => cue == SfxCue.stageAdvance).length,
          greaterThanOrEqualTo(3),
        );
        expect(voice.playedSfx, contains(SfxCue.victory));
        expect(
          find.byKey(const ValueKey<String>('forge_success_dialog')),
          findsOneWidget,
        );
        expect(find.text('绿叶披风'), findsWidgets);

        // Tap quick equip shortcut -> routes to Treehouse
        await tapKey(tester, 'forge_go_treehouse_btn');
        expect(wentToTreehouse, isTrue);

        // Verify atomic SQLite persistence (30 - 25 = 5 stardust, 0 wood, 1 leaf_cloak)
        final profile = await storage.profiles.getPrimaryProfile();
        expect(profile?.stardust, 5);
        final wood = await storage.companionInventory.getInventoryItem(
          'profile_primary',
          'rew.mat.acorn_wood',
        );
        expect(wood?.quantity, 0);
        final cloak = await storage.companionInventory.getInventoryItem(
          'profile_primary',
          'rew.equip.leaf_cloak',
        );
        expect(cloak?.quantity, 1);
        expect(cloak?.upgradeLevel, 1);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'executes craft -> synthesize -> upgrade (Lv.2) full 3-mode forge pipeline at 1280x800 with zero overflow',
      (tester) async {
        setTabletViewport(tester, size: const Size(1280, 800));
        final storage = createMemoryDriftBundle();
        final voice = RecordingAudioVoiceService();
        addTearDown(storage.close);

        // Spec scenario: Lv.2, stardust=100, acorn_wood=6, star_ore=5
        await seedCompletedOnboardingProfile(
          storage,
          nickname: '星光匠人',
          level: 2,
          stardust: 100,
        );
        await storage.companionInventory.addInventoryQuantity(
          profileId: 'profile_primary',
          rewardId: 'rew.mat.acorn_wood',
          category: 'craft_material',
          delta: 6,
          nowMs: 1700000002000,
        );
        await storage.companionInventory.addInventoryQuantity(
          profileId: 'profile_primary',
          rewardId: 'rew.mat.star_ore',
          category: 'craft_material',
          delta: 5,
          nowMs: 1700000002000,
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: buildTestOverrides(
              storage: storage,
              voiceService: voice,
            ),
            child: MaterialApp(
              theme: buildStudyBuddyTheme(),
              home: const StarlightForgeScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // 1) CRAFT: `rec.g1s1.craft_star_calc_wand` (-3 wood, -2 ore, -30 stardust)
        await tapKey(tester, 'forge_start_btn_rec.g1s1.craft_star_calc_wand');
        await performHammerRitual(tester, taps: 3);
        expect(
          find.byKey(const ValueKey<String>('forge_success_dialog')),
          findsOneWidget,
        );
        await tapKey(tester, 'forge_success_close_btn');

        // 2) SYNTHESIZE: `rec.g1s1.synth_starlight_oak` (-3 wood, -1 ore, -10 stardust -> +1 oak)
        await tapKey(tester, 'forge_tab_synthesize', waitDebounce: true);
        await tapKey(tester, 'forge_start_btn_rec.g1s1.synth_starlight_oak');
        await performHammerRitual(tester, taps: 3);
        expect(
          find.byKey(const ValueKey<String>('forge_success_dialog')),
          findsOneWidget,
        );
        expect(find.text('星光橡木'), findsWidgets);
        await tapKey(tester, 'forge_success_close_btn');

        // 3) UPGRADE: `rec.g1s1.upgrade_star_calc_wand_lv2` (-1 oak, -2 ore, -40 stardust -> Lv.2)
        await tapKey(tester, 'forge_tab_upgrade', waitDebounce: true);
        expect(find.text('Lv.1 → Lv.2'), findsOneWidget);
        await tapKey(
          tester,
          'forge_start_btn_rec.g1s1.upgrade_star_calc_wand_lv2',
        );
        await performHammerRitual(tester, taps: 3);
        expect(
          find.byKey(const ValueKey<String>('forge_success_dialog')),
          findsOneWidget,
        );
        expect(find.text('星光计算魔杖 · Lv.2'), findsOneWidget);
        await tapKey(tester, 'forge_success_close_btn');

        // Verify final exact balances matching spec scenario:
        // stardust=20, acorn_wood=0, star_ore=0, starlight_oak=0, wand Lv.2
        final profile = await storage.profiles.getPrimaryProfile();
        expect(profile?.stardust, 20);

        final wood = await storage.companionInventory.getInventoryItem(
          'profile_primary',
          'rew.mat.acorn_wood',
        );
        final ore = await storage.companionInventory.getInventoryItem(
          'profile_primary',
          'rew.mat.star_ore',
        );
        final oak = await storage.companionInventory.getInventoryItem(
          'profile_primary',
          'rew.mat.starlight_oak',
        );
        final wand = await storage.companionInventory.getInventoryItem(
          'profile_primary',
          'rew.equip.star_calc_wand',
        );
        expect(wood?.quantity, 0);
        expect(ore?.quantity, 0);
        expect(oak?.quantity, 0);
        expect(wand?.quantity, 1);
        expect(wand?.upgradeLevel, 2);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'gracefully blocks insufficient materials & stardust with 去冒险收集 guidance and zero deduction',
      (tester) async {
        setTabletViewport(tester, size: const Size(1024, 600));
        final storage = createMemoryDriftBundle();
        final voice = RecordingAudioVoiceService();
        addTearDown(storage.close);

        // Enough wood for leaf_cloak (2), but insufficient stardust (10 < 25)
        // and insufficient materials for star_calc_wand (needs 3 wood, 2 ore)
        await seedCompletedOnboardingProfile(
          storage,
          nickname: '小萌新',
          level: 1,
          stardust: 10,
        );
        await storage.companionInventory.addInventoryQuantity(
          profileId: 'profile_primary',
          rewardId: 'rew.mat.acorn_wood',
          category: 'craft_material',
          delta: 2,
          nowMs: 1700000002000,
        );

        var navigatedToCollect = false;

        await tester.pumpWidget(
          ProviderScope(
            overrides: buildTestOverrides(
              storage: storage,
              voiceService: voice,
            ),
            child: MaterialApp(
              theme: buildStudyBuddyTheme(),
              home: StarlightForgeScreen(
                onGoToIslandForMaterials: () => navigatedToCollect = true,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Both recipes show friendly blocked state and 去冒险收集 guidance
        expect(find.text('材料不足'), findsWidgets);
        expect(find.text('星尘不足'), findsWidgets);
        expect(find.text('去冒险收集'), findsWidgets);

        // Tapping disabled forge button does not open hammer dialog or deduct anything
        final leafBtn = find.byKey(
          const ValueKey<String>('forge_start_btn_rec.g1s1.craft_leaf_cloak'),
        );
        await tester.ensureVisible(leafBtn);
        await tester.pumpAndSettle();
        await tester.tap(leafBtn);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('forge_hammer_dialog')),
          findsNothing,
        );

        final profile = await storage.profiles.getPrimaryProfile();
        expect(profile?.stardust, 10);

        // Tapping 去冒险收集 invokes island material collection navigation
        await tapKey(
          tester,
          'forge_collect_btn_rec.g1s1.craft_leaf_cloak',
        );
        expect(navigatedToCollect, isTrue);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
