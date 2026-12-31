import 'dart:io';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:study_buddy/app.dart';
import 'package:study_buddy/data/audio/audio_voice_service.dart';
import 'package:study_buddy/data/backup/backup_service.dart';
import 'package:study_buddy/domain/pacing/pacing.dart';
import 'package:study_buddy/domain/pack_models/common_models.dart';
import 'package:study_buddy/domain/parent/parent.dart';
import 'package:study_buddy/domain/quests/quests.dart';
import 'package:study_buddy/domain/repositories/repositories.dart';
import 'package:study_buddy/features/providers/providers.dart';
import 'package:study_buddy/features/shared/art/art.dart';

import 'test_harness.dart';

int _solveMathPrompt(String prompt) {
  final cleaned = prompt.replaceAll('= ?', '').trim();
  if (cleaned.contains('×')) {
    final parts = cleaned.split('×');
    return int.parse(parts[0].trim()) * int.parse(parts[1].trim());
  }
  if (cleaned.contains('÷')) {
    final parts = cleaned.split('÷');
    return int.parse(parts[0].trim()) ~/ int.parse(parts[1].trim());
  }
  throw FormatException('Unexpected Parent Gate math prompt: $prompt');
}

Future<void> _tapParentKeypadDigits(WidgetTester tester, String digits) async {
  for (final ch in digits.split('')) {
    final finder = find.byKey(ValueKey<String>('parent_gate_key_$ch'));
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await tester.pump();
  }
}

Future<void> _solveOpenParentGateMathDialog(WidgetTester tester) async {
  expect(
    find.byKey(const ValueKey<String>('parent_gate_dialog')),
    findsOneWidget,
  );
  final prompt = tester
      .widget<Text>(
        find.byKey(const ValueKey<String>('parent_gate_math_prompt')),
      )
      .data!;
  final answer = _solveMathPrompt(prompt);
  await _tapParentKeypadDigits(tester, '$answer');
  final submitBtn = find.byKey(
    const ValueKey<String>('parent_gate_math_submit_btn'),
  );
  await tester.ensureVisible(submitBtn);
  await tester.tap(submitBtn);
  await tester.pumpAndSettle();
}

Future<void> _tapKey(
  WidgetTester tester,
  String key, {
  bool waitDebounce = false,
  bool ensureVisible = true,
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

Future<void> _waitForFinder(WidgetTester tester, Finder target) async {
  for (var i = 0; i < 40; i++) {
    await tester.pump();
    if (target.evaluate().isNotEmpty) {
      await tester.pumpAndSettle();
      return;
    }
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 25)),
    );
    await tester.pump();
  }
  await tester.pumpAndSettle();
}

Future<void> _performHammerRitual(
  WidgetTester tester, {
  required int taps,
}) async {
  expect(
    find.byKey(const ValueKey<String>('forge_hammer_dialog')),
    findsOneWidget,
  );
  final hammerBtn =
      find.byKey(const ValueKey<String>('forge_hammer_tap_btn'));
  expect(hammerBtn, findsOneWidget);
  for (var i = 0; i < taps; i++) {
    await tester.pump(const Duration(milliseconds: 140));
    await tester.tap(hammerBtn);
    await tester.pumpAndSettle();
  }
}

Future<void> _clearPineconeBossStage(WidgetTester tester) async {
  // Q1: `q.g1s1.math.u01_kp01_001` -> T4
  await _tapKey(tester, 'fill_tile_q.g1s1.math.u01_kp01_001_T4');
  await _tapKey(tester, 'fill_blank_submit_btn_q.g1s1.math.u01_kp01_001');
  await _tapKey(tester, 'bridge_next_question_btn');

  // Q2: `q.g1s1.math.u01_kp02_003` -> F
  await _tapKey(tester, 'answer_tf_q.g1s1.math.u01_kp02_003_F');
  await _tapKey(tester, 'bridge_next_question_btn', waitDebounce: true);

  // Q3: `q.g1s1.math.u01_kp02_002` (`step_by_step_guided`: PLUS -> N8)
  await _tapKey(tester, 'guided_opt_q.g1s1.math.u01_kp02_002_0_PLUS');
  await _tapKey(tester, 'guided_opt_q.g1s1.math.u01_kp02_002_1_N8');
  await _tapKey(tester, 'bridge_next_question_btn', waitDebounce: true);
}

Future<void> _clearGreenIslandStage(WidgetTester tester) async {
  await _tapKey(tester, 'sort_item_q.g1s1.literacy.u01_kp01_001_it_banana');
  await _tapKey(tester, 'sort_bucket_q.g1s1.literacy.u01_kp01_001_wet_waste');

  await _tapKey(tester, 'sort_item_q.g1s1.literacy.u01_kp01_001_it_bottle');
  await _tapKey(tester, 'sort_bucket_q.g1s1.literacy.u01_kp01_001_recyclable');

  await _tapKey(tester, 'sort_item_q.g1s1.literacy.u01_kp01_001_it_box');
  await _tapKey(tester, 'sort_bucket_q.g1s1.literacy.u01_kp01_001_recyclable');

  await _tapKey(tester, 'sort_item_q.g1s1.literacy.u01_kp01_001_it_apple');
  await _tapKey(tester, 'sort_bucket_q.g1s1.literacy.u01_kp01_001_wet_waste');

  await _tapKey(tester, 'sort_submit_btn_q.g1s1.literacy.u01_kp01_001');
  await _tapKey(tester, 'bridge_next_question_btn');
}

void main() {
  group(
    'Task 6.2 - M3 Full Offline E2E RPG Camp, Forge, Shop, Quests, Pacing, Parent Backup & Cold SQLite Restart',
    () {
      testWidgets(
        'onboarding -> dungeon drops -> /forge 3-tap wand & scarf -> /shop snack & globe -> /treehouse feed evolution + mili_bond_story Page 3 + 5-slot equip & decor -> /quests auto check-in & claim -> 20m eye rest + mid-stage 40m graceful finish + parent +15m -> 2s Parent Gate -> /parent report & .sbk export -> pollute DB -> atomic restore -> cold SQLite restart retains 100% progress with zero overflow at 1024x600',
        (tester) async {
          setTabletViewport(tester, size: const Size(1024, 600));

          final tempDir = Directory.systemTemp.createTempSync(
            'study_buddy_m3_e2e_',
          );
          final sqliteFile = File('${tempDir.path}/live/study_buddy_m3.sqlite')
            ..parent.createSync(recursive: true);
          final backupsDir = Directory('${tempDir.path}/backups')
            ..createSync(recursive: true);
          final fileGateway = LocalDirectoryBackupFileGateway(
            directoryPath: backupsDir.path,
          );

          final baseLocalDate = DateTime(2026, 12, 30, 10, 0);
          final expectedDateKey = LocalDateKeys.formatDateKey(baseLocalDate);
          var clockMs = baseLocalDate.millisecondsSinceEpoch;

          final storage1 = createDiskDriftBundle(sqliteFile);
          final voice1 = RecordingAudioVoiceService();
          final container1 = ProviderContainer(
            overrides: <Override>[
              ...buildTestOverrides(
                storage: storage1,
                voiceService: voice1,
                clock: () {
                  clockMs += 1000;
                  return clockMs;
                },
              ),
              backupFileGatewayProvider.overrideWithValue(fileGateway),
              parentGateServiceProvider.overrideWithValue(
                ParentGateService(random: Random(42)),
              ),
            ],
          );

          var container1Disposed = false;
          addTearDown(() async {
            if (!container1Disposed) {
              final reopened = container1.read(reopenedStorageBundleProvider);
              container1.dispose();
              if (reopened != null) {
                try {
                  await reopened.close();
                } catch (_) {}
              }
            }
            try {
              await storage1.close();
            } catch (_) {}
            if (tempDir.existsSync()) {
              tempDir.deleteSync(recursive: true);
            }
          });

          // ============================================================
          // SESSION 1: Complete Full M3 Offline RPG + Parent Backup Loop
          // ============================================================
          await tester.pumpWidget(
            UncontrolledProviderScope(
              container: container1,
              child: const StudyBuddyApp(),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          // ------------------------------------------------------------
          // 1. Create Grade 1 Explorer & Opening Story Theater (Page 1)
          // ------------------------------------------------------------
          expect(find.text('1. 给自己取个冒险昵称'), findsOneWidget);
          await _tapKey(tester, 'preset_nickname_星光小果');
          await _tapKey(tester, 'onboarding_grade_1');
          await _tapKey(tester, 'onboarding_companion_cmp.mili_fox');
          await _tapKey(tester, 'onboarding_start_adventure_btn');

          expect(find.text('你好！橡果森林岛'), findsOneWidget);
          await _tapKey(tester, 'story_continue_btn');
          await _tapKey(tester, 'story_choice_ch_pat'); // +15 bond, +1 honey_pinecone
          await _tapKey(tester, 'story_continue_btn', waitDebounce: true);
          await _tapKey(tester, 'story_continue_btn', waitDebounce: true);

          expect(find.text('新冒险绘本页已收藏！'), findsOneWidget);
          await _tapKey(tester, 'storybook_modal_continue_btn');
          expect(find.text('橡果森林岛'), findsOneWidget);

          // ------------------------------------------------------------
          // 2. Real Gameplay Progression: Preview -> Forest Bridge ->
          //    Pinecone Boss (Page 2) -> Green Island -> Boss Replays
          //    (All stardust, materials, XP, bond & quests earned organically!)
          // ------------------------------------------------------------
          // 2a. Preview Guide (`mat.g1s1.math.u01_add10_preview`: +10 stardust, +5 bond)
          await _tapKey(tester, 'island_dock_preview_btn');
          await _tapKey(tester, 'preview_open_mat.g1s1.math.u01_add10_preview');
          await _tapKey(tester, 'preview_action_btn_s01');
          await _tapKey(tester, 'preview_next_slide_btn');
          await _tapKey(tester, 'preview_action_btn_s02');
          await _tapKey(tester, 'preview_next_slide_btn');
          await _tapKey(tester, 'fill_tile_q.g1s1.math.u01_kp01_001_T4');
          await _tapKey(tester, 'fill_blank_submit_btn_q.g1s1.math.u01_kp01_001');
          await _tapKey(tester, 'preview_qc_next_btn');
          await _tapKey(tester, 'answer_opt_q.g1s1.math.u01_kp02_001_B');
          await _tapKey(tester, 'preview_qc_next_btn');
          await _tapKey(tester, 'preview_go_dungeon_btn');

          // 2b. Forest Bridge (`dng.g1s1.math.u01_forest_bridge`: +20 stardust, +15 bond, wood & ore, auto check-in!)
          expect(find.text('点亮森林数字桥'), findsOneWidget);
          await _tapKey(tester, 'story_choice_ch_ready_fast'); // +5 bond
          await _tapKey(tester, 'story_continue_btn', waitDebounce: true);
          await _tapKey(tester, 'fill_tile_q.g1s1.math.u01_kp01_001_T4');
          await _tapKey(tester, 'fill_blank_submit_btn_q.g1s1.math.u01_kp01_001');
          await _tapKey(tester, 'bridge_next_question_btn');
          await _tapKey(tester, 'answer_opt_q.g1s1.math.u01_kp02_001_B');
          await _tapKey(tester, 'bridge_next_question_btn', waitDebounce: true);
          await _tapKey(tester, 'answer_tf_q.g1s1.math.u01_kp02_003_F');
          await _tapKey(tester, 'bridge_next_question_btn', waitDebounce: true);
          expect(find.text('+60 XP'), findsOneWidget);
          await _tapKey(tester, 'settlement_continue_btn');
          expect(find.text('橡果森林岛'), findsOneWidget);

          // Verify automatic check-in & claimable quest badge appeared right after Forest Bridge!
          expect(container1.read(streakStateProvider)?.currentStreak, 1);
          expect(
            container1.read(streakStateProvider)?.lastCheckinDateKey,
            expectedDateKey,
          );
          expect(
            find.byKey(const ValueKey<String>('island_quests_claimable_badge')),
            findsOneWidget,
          );

          // 2c. Pinecone King Boss #1 (+35 stardust, +20 bond incl. victory story, star_lantern, Page 2!)
          await _tapKey(tester, 'map_node_dng.g1s1.math.u01_pinecone_boss');
          await _clearPineconeBossStage(tester);
          await _tapKey(tester, 'settlement_continue_btn');
          expect(find.text('松果大王的新朋友'), findsOneWidget);
          await _tapKey(tester, 'story_choice_ch_next_match'); // +10 bond
          await _tapKey(tester, 'story_continue_btn', waitDebounce: true);
          await _tapKey(tester, 'story_continue_btn', waitDebounce: true);
          expect(find.text('新冒险绘本页已收藏！'), findsOneWidget);
          await _tapKey(tester, 'storybook_modal_continue_btn');
          expect(find.text('橡果森林岛'), findsOneWidget);

          // 2d. Green Island (+20 stardust, +10 bond, completes literacy daily quest)
          await _tapKey(tester, 'map_node_dng.g1s1.literacy.u01_green_island');
          await _clearGreenIslandStage(tester);
          await _tapKey(tester, 'settlement_continue_btn');
          expect(find.text('橡果森林岛'), findsOneWidget);

          // 2e. 3 quick Pinecone Boss replays (+105 stardust -> 190 total, +30 bond -> 95 total Stage 1, 5 consolidation clears -> completes weekly quest!)
          for (var replay = 0; replay < 3; replay++) {
            await _tapKey(tester, 'map_node_dng.g1s1.math.u01_pinecone_boss');
            await _clearPineconeBossStage(tester);
            await _tapKey(tester, 'settlement_continue_btn');
            expect(find.text('橡果森林岛'), findsOneWidget);
          }

          // Confirm organic balances right before entering Forge:
          // stardust == 190, bond == 95 (Stage 1, ready for Stage 2 evolution on 1 snack feed!).
          expect(container1.read(profileStateProvider)?.stardust, 190);
          expect(container1.read(activeCompanionStateProvider)?.bondPoints, 95);
          expect(
            container1.read(activeCompanionStateProvider)?.evolutionStage,
            1,
          );

          // ------------------------------------------------------------
          // 3. Dingdang Bear Starlight Forge (`/forge`):
          //    Hammer 3 taps (matching `hammer_taps`) -> 100% craft
          //    Star Calc Wand & Mili Leaf Scarf!
          // ------------------------------------------------------------
          await _tapKey(tester, 'island_forge_btn');
          expect(tester.takeException(), isNull);
          expect(
            find.byKey(const ValueKey<String>('forge_guaranteed_banner')),
            findsOneWidget,
          );

          final expectedHammerTaps =
              container1.read(loadedPackProvider)!.forge!.hammerTaps;
          expect(expectedHammerTaps, 3);

          // Craft Star Calc Wand (-30 stardust, -3 wood, -2 ore)
          await _tapKey(tester, 'forge_start_btn_rec.g1s1.craft_star_calc_wand');
          await _performHammerRitual(tester, taps: expectedHammerTaps);
          expect(
            find.byKey(const ValueKey<String>('forge_success_dialog')),
            findsOneWidget,
          );
          expect(find.text('星光计算魔杖'), findsWidgets);
          await _tapKey(tester, 'forge_success_close_btn');

          // Craft Mili Leaf Scarf (-35 stardust, -2 wood, -1 ore) for pet_gear slot!
          await _tapKey(
            tester,
            'forge_start_btn_rec.g1s1.craft_mili_scarf',
            waitDebounce: true,
          );
          await _performHammerRitual(tester, taps: expectedHammerTaps);
          expect(
            find.byKey(const ValueKey<String>('forge_success_dialog')),
            findsOneWidget,
          );
          expect(find.text('米粒绿叶围巾'), findsWidgets);
          await _tapKey(tester, 'forge_success_close_btn');

          expect(container1.read(profileStateProvider)?.stardust, 125);
          await _tapKey(tester, 'forge_back_island_btn');
          expect(find.text('橡果森林岛'), findsOneWidget);

          // ------------------------------------------------------------
          // 4. Squirrel Ali Starlight Shop (`/shop`):
          //    Verify pure-stardust no-gacha declaration, buy Honey Pinecone
          //    snack & Acorn Desk Globe treehouse decor!
          // ------------------------------------------------------------
          await _tapKey(tester, 'island_shop_btn');
          expect(tester.takeException(), isNull);
          expect(
            find.byKey(const ValueKey<String>('shop_safety_declaration_badge')),
            findsOneWidget,
          );
          expect(
            find.textContaining('纯学习星尘兑换 · 零真钱 · 零盲盒 · 零广告'),
            findsOneWidget,
          );

          // Buy Honey Pinecone snack (`pet_supplies` default shelf)
          await _tapKey(tester, 'shop_buy_btn_shp.g1s1.honey_pinecone');
          expect(
            find.byKey(const ValueKey<String>('shop_confirm_dialog')),
            findsOneWidget,
          );
          await _tapKey(tester, 'shop_confirm_ok_btn');
          expect(
            find.byKey(const ValueKey<String>('shop_purchase_success_dialog')),
            findsOneWidget,
          );
          await _tapKey(tester, 'shop_success_close_btn');

          // Switch to `treehouse_decor` shelf and buy Acorn Desk Globe
          await _tapKey(
            tester,
            'shop_shelf_treehouse_decor',
            waitDebounce: true,
          );
          await _tapKey(tester, 'shop_buy_btn_shp.g1s1.acorn_desk_globe');
          await _tapKey(tester, 'shop_confirm_ok_btn');
          expect(
            find.byKey(const ValueKey<String>('shop_purchase_success_dialog')),
            findsOneWidget,
          );
          await _tapKey(tester, 'shop_success_close_btn');

          expect(
            container1
                .read(inventoryMapProvider)['rew.room_decor.acorn_desk_globe']
                ?.quantity,
            1,
          );
          await _tapKey(tester, 'shop_back_island_btn');
          expect(find.text('橡果森林岛'), findsOneWidget);

          // ------------------------------------------------------------
          // 5. Secret Treehouse (`/treehouse`):
          //    Feed Honey Pinecone -> Stage 2 evolution dialog ->
          //    Play `sty.g1s1.mili_bond_story` (Page 3 storybook) ->
          //    Equip hero wand/hat + pet scarf -> Place desk globe & lantern!
          // ------------------------------------------------------------
          await _tapKey(tester, 'island_treehouse_btn');
          expect(tester.takeException(), isNull);
          expect(find.text('秘密树屋'), findsOneWidget);
          expect(find.text('已收藏 2 页'), findsOneWidget);

          // Feed Honey Pinecone (95 + 25 = 120 >= 100 -> Stage 2 Evolution!)
          await _tapKey(tester, 'treehouse_feed_rew.pet_snack.honey_pinecone');
          expect(
            find.byKey(const ValueKey<String>('companion_evolution_dialog')),
            findsOneWidget,
          );
          expect(find.textContaining('森林小侦探米粒'), findsWidgets);
          await _tapKey(tester, 'companion_evolution_close_btn');

          final evolvedCompanion = tester.widget<CompanionIllustration>(
            find.byKey(
              const ValueKey<String>('treehouse_companion_illustration'),
            ),
          );
          expect(evolvedCompanion.evolutionStage, 2);

          // Trigger `sty.g1s1.mili_bond_story` -> collects Page 3 (`pg.g1s1.mili_treehouse_tea`)!
          await _tapKey(tester, 'treehouse_bond_story_btn');
          expect(find.text('树屋里的蜂蜜下午茶'), findsOneWidget);
          await _tapKey(tester, 'story_choice_ch_draw_book'); // +20 bond
          await _tapKey(tester, 'story_continue_btn', waitDebounce: true);
          expect(find.text('新冒险绘本页已收藏！'), findsOneWidget);
          expect(find.textContaining('树屋的温暖约定'), findsOneWidget);
          await _tapKey(tester, 'storybook_modal_continue_btn');

          // Back in Treehouse with all 3 storybook pages collected!
          expect(find.text('秘密树屋'), findsOneWidget);
          expect(find.text('已收藏 3 页'), findsOneWidget);

          // Equip Hero weapon_tool (Star Calc Wand), outfit (Star Explorer Hat), and pet_gear (Mili Leaf Scarf)
          await _tapKey(tester, 'treehouse_tab_equipment');
          await _tapKey(
            tester,
            'treehouse_equip_rew.equip.star_calc_wand',
            waitDebounce: true,
          );
          await _tapKey(
            tester,
            'treehouse_equip_rew.outfit.star_explorer_hat',
            waitDebounce: true,
          );
          await _tapKey(
            tester,
            'treehouse_equip_rew.equip.mili_leaf_scarf',
            waitDebounce: true,
          );

          final heroPreview = tester.widget<ExplorerAvatarIllustration>(
            find.byKey(const ValueKey<String>('treehouse_hero_preview')),
          );
          expect(
            heroPreview.equippedSlots['weapon_tool'],
            'rew.equip.star_calc_wand',
          );
          expect(
            heroPreview.equippedSlots['outfit'],
            'rew.outfit.star_explorer_hat',
          );
          final compWithScarf = tester.widget<CompanionIllustration>(
            find.byKey(
              const ValueKey<String>('treehouse_companion_illustration'),
            ),
          );
          expect(compWithScarf.equippedPetGearId, 'rew.equip.mili_leaf_scarf');

          // Place Acorn Desk Globe & Star Lantern on Treehouse Decor tab
          await _tapKey(tester, 'treehouse_tab_decor');
          await _tapKey(
            tester,
            'treehouse_decor_equip_rew.room_decor.acorn_desk_globe',
            waitDebounce: true,
          );
          await _tapKey(
            tester,
            'treehouse_decor_equip_rew.room_decor.star_lantern',
            waitDebounce: true,
          );
          final backdropPainter = tester
              .widget<CustomPaint>(
                find.byKey(const ValueKey<String>('treehouse_backdrop_canvas')),
              )
              .painter! as TreehouseBackdropPainter;
          expect(
            backdropPainter.equippedDecorBySlot['desk_prop'],
            'rew.room_decor.acorn_desk_globe',
          );
          expect(
            backdropPainter.equippedDecorBySlot['wall_lantern'],
            'rew.room_decor.star_lantern',
          );

          await _tapKey(tester, 'treehouse_back_island_btn');
          expect(find.text('橡果森林岛'), findsOneWidget);

          // ------------------------------------------------------------
          // 6. Quest Board (`/quests`):
          //    Verify automatic check-in, 2/2 monthly rest cards, and
          //    claim completed daily + weekly quest rewards!
          // ------------------------------------------------------------
          await _tapKey(tester, 'island_quests_btn');
          expect(tester.takeException(), isNull);
          expect(
            find.byKey(const ValueKey<String>('quest_board_screen')),
            findsOneWidget,
          );
          expect(find.text('连续打卡 1 天'), findsOneWidget);
          expect(find.text('今日已完成学习自动签到 ✓'), findsOneWidget);
          expect(find.text('本月温和休息卡：2/2 张'), findsOneWidget);

          final claimableDailyIds = container1
              .read(dailyQuestsProvider)
              .where((q) => q.isCompleted && !q.claimed)
              .map((q) => q.id)
              .toList();
          expect(claimableDailyIds, isNotEmpty);

          final dustBeforeQuestClaims =
              container1.read(profileStateProvider)!.stardust;
          for (final qId in claimableDailyIds) {
            await _tapKey(tester, 'quest_claim_btn_$qId', waitDebounce: true);
            expect(
              find.byKey(ValueKey<String>('quest_claimed_badge_$qId')),
              findsOneWidget,
            );
          }

          // Switch to Weekly tab & claim completed `qt.weekly.five_adventures`!
          await _tapKey(tester, 'quests_tab_weekly', waitDebounce: true);
          final claimableWeeklyIds = container1
              .read(weeklyQuestsProvider)
              .where((q) => q.isCompleted && !q.claimed)
              .map((q) => q.id)
              .toList();
          expect(claimableWeeklyIds, isNotEmpty);
          for (final qId in claimableWeeklyIds) {
            await _tapKey(tester, 'quest_claim_btn_$qId', waitDebounce: true);
            expect(
              find.byKey(ValueKey<String>('quest_claimed_badge_$qId')),
              findsOneWidget,
            );
          }
          expect(
            container1.read(profileStateProvider)!.stardust,
            greaterThan(dustBeforeQuestClaims),
          );

          await _tapKey(tester, 'quests_back_island_btn');
          expect(find.text('橡果森林岛'), findsOneWidget);

          // ------------------------------------------------------------
          // 7. Global Pacing Guard:
          //    20m eye-rest overlay -> complete rest -> enter stage ->
          //    hit 40m daily cap mid-stage (graceful finish, NO kickout!) ->
          //    finish & claim stage rewards -> exit to DailyCompletedScreen ->
          //    Parent Gate math extension (+15m) back to Island Map!
          // ------------------------------------------------------------
          container1
              .read(pacingNotifierProvider.notifier)
              .tick(elapsedSeconds: 1200);
          await tester.pumpAndSettle();

          expect(
            find.byKey(const ValueKey<String>('pacing_eye_rest_overlay')),
            findsOneWidget,
          );
          final eyeRestComp = tester.widget<CompanionIllustration>(
            find.byKey(const ValueKey<String>('pacing_eye_rest_companion')),
          );
          expect(eyeRestComp.expression, CompanionExpression.restStretch);

          await _tapKey(tester, 'pacing_eye_rest_start_btn');
          container1
              .read(pacingNotifierProvider.notifier)
              .tick(elapsedSeconds: 20);
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey<String>('pacing_eye_rest_overlay')),
            findsNothing,
          );
          expect(
            container1.read(pacingNotifierProvider)?.eyeRestBreaksTaken,
            1,
          );

          // Enter Green Island playable stage and cross 40m daily limit mid-stage!
          final stardustBeforeGracefulStage =
              container1.read(profileStateProvider)!.stardust;
          await _tapKey(tester, 'map_node_dng.g1s1.literacy.u01_green_island');
          expect(
            container1.read(pacingNotifierProvider)?.isInActiveSession,
            isTrue,
          );

          container1
              .read(pacingNotifierProvider.notifier)
              .tick(elapsedSeconds: 1200);
          await tester.pumpAndSettle();

          // Non-blocking graceful finish banner appears; DailyCompletedScreen MUST NOT block!
          expect(
            container1.read(pacingNotifierProvider)?.phase,
            PacingPhase.dailyCapGracefulFinish,
          );
          expect(
            find.byKey(const ValueKey<String>('pacing_graceful_finish_banner')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey<String>('daily_completed_screen')),
            findsNothing,
          );

          // Child finishes Green Island & receives full stardust reward!
          await _clearGreenIslandStage(tester);
          expect(
            container1.read(profileStateProvider)!.stardust,
            greaterThan(stardustBeforeGracefulStage),
          );

          // Exiting settlement back to map immediately shows DailyCompletedScreen!
          await _tapKey(tester, 'settlement_continue_btn');
          expect(
            container1.read(pacingNotifierProvider)?.phase,
            PacingPhase.dailyLimitReached,
          );
          expect(
            find.byKey(const ValueKey<String>('daily_completed_screen')),
            findsOneWidget,
          );

          // Parent extends playtime by +15 min via math verification!
          await _tapKey(tester, 'daily_completed_parent_extend_btn');
          await _solveOpenParentGateMathDialog(tester);
          expect(
            find.byKey(const ValueKey<String>('daily_completed_screen')),
            findsNothing,
          );
          expect(
            container1.read(pacingNotifierProvider)?.extraGrantedMinutes,
            15,
          );
          expect(find.text('橡果森林岛'), findsOneWidget);

          // ------------------------------------------------------------
          // 8. 2-Second Long-Press Parent Gate -> `/parent` Offline Report ->
          //    Export `.sbk` -> Pollute Live DB -> Atomic Restore ->
          //    Full Process Kill & Cold SQLite Restart Verification!
          // ------------------------------------------------------------
          final parentBtn = find.byKey(
            const ValueKey<String>('island_parent_gate_btn'),
          );
          final hold = await tester.startGesture(tester.getCenter(parentBtn));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 2100));
          await hold.up();
          await tester.pumpAndSettle();

          await _solveOpenParentGateMathDialog(tester);
          expect(
            find.byKey(const ValueKey<String>('parent_hub_screen')),
            findsOneWidget,
          );

          // Tab 2: Local Offline Learning Report renders cleanly with zero overflow!
          await _tapKey(tester, 'parent_hub_tab_report');
          expect(tester.takeException(), isNull);
          expect(
            find.byKey(const ValueKey<String>('parent_report_weekly_chart')),
            findsOneWidget,
          );
          expect(
            find.byKey(
              const ValueKey<String>('parent_report_subject_mastery_section'),
            ),
            findsOneWidget,
          );
          expect(
            find.byKey(
              const ValueKey<String>('parent_report_mistakes_section'),
            ),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey<String>('parent_report_streak_section')),
            findsOneWidget,
          );

          // Snapshot exact authoritative state at the backup point!
          final preBackupState =
              container1.read(gameSessionControllerProvider).requireValue;
          final expectedNickname = preBackupState.profile!.nickname;
          final expectedLevel = preBackupState.profile!.level;
          final expectedXp = preBackupState.profile!.xp;
          final expectedStardust = preBackupState.profile!.stardust;
          final expectedBond = preBackupState.activeCompanionState!.bondPoints;
          final expectedStage =
              preBackupState.activeCompanionState!.evolutionStage;
          final expectedPetGear =
              preBackupState.activeCompanionState!.equippedPetGearId;
          final expectedHeroSlots = Map<String, String>.from(
            preBackupState.equippedHeroBySlot,
          );
          final expectedDecorSlots = Map<String, String>.from(
            preBackupState.equippedTreehouseBySlot,
          );
          final expectedPageIds = preBackupState.collectedStorybookPages
              .map((p) => p.pageId)
              .toList();
          final expectedClaimedQuestIds = preBackupState.allActiveQuests
              .where((q) => q.claimed)
              .map((q) => q.id)
              .toSet();
          final expectedStreakDays = preBackupState.streakState!.currentStreak;
          final expectedRestCards =
              preBackupState.streakState!.restCardsRemaining;

          expect(expectedNickname, '星光小果');
          expect(expectedStage, 2);
          expect(expectedBond, greaterThanOrEqualTo(100));
          expect(expectedPetGear, 'rew.equip.mili_leaf_scarf');
          expect(
            expectedHeroSlots['weapon_tool'],
            'rew.equip.star_calc_wand',
          );
          expect(
            expectedDecorSlots['desk_prop'],
            'rew.room_decor.acorn_desk_globe',
          );
          expect(expectedPageIds, <String>[
            'pg.g1s1.acorn_arrival',
            'pg.g1s1.pinecone_king_friends',
            'pg.g1s1.mili_treehouse_tea',
          ]);
          expect(expectedClaimedQuestIds, isNotEmpty);

          // Tab 3: Export real `.sbk` archive!
          await _tapKey(tester, 'parent_hub_tab_backup');
          expect(tester.takeException(), isNull);
          await _tapKey(tester, 'parent_backup_export_btn');
          await _waitForFinder(
            tester,
            find.byKey(const ValueKey<String>('parent_backup_export_summary')),
          );
          expect(
            find.byKey(const ValueKey<String>('parent_backup_export_summary')),
            findsOneWidget,
          );
          await _waitForFinder(
            tester,
            find.byKey(const ValueKey<String>('parent_backup_restore_entry_0')),
          );
          expect(
            find.byKey(const ValueKey<String>('parent_backup_restore_entry_0')),
            findsOneWidget,
          );

          // Pollute / corrupt live local DB state after export (overwrite nickname,
          // wipe stardust/level, unequip wand & globe, demote companion to stage 1).
          final pollutedProfile = preBackupState.profile!.copyWith(
            nickname: '被污染临时档',
            level: 1,
            xp: 0,
            stardust: 3,
            updatedAt: clockMs + 5000,
          );
          await storage1.profiles.saveProfile(pollutedProfile);
          await storage1.companionInventory.upsertCompanion(
            preBackupState.activeCompanionState!.copyWith(
              bondPoints: 0,
              evolutionStage: 1,
              clearEquippedPetGear: true,
              updatedAt: clockMs + 5000,
            ),
          );
          await storage1.equipInventorySlotTransaction(
            EquipInventorySlotRequest(
              profileId: 'profile_primary',
              slot: 'weapon_tool',
              rewardId: null,
              nowMs: clockMs + 5000,
            ),
          );
          await storage1.equipInventorySlotTransaction(
            EquipInventorySlotRequest(
              profileId: 'profile_primary',
              slot: 'desk_prop',
              rewardId: null,
              nowMs: clockMs + 5000,
            ),
          );
          await container1
              .read(gameSessionControllerProvider.notifier)
              .reload();
          await tester.pumpAndSettle();

          expect(container1.read(profileStateProvider)?.nickname, '被污染临时档');
          expect(container1.read(profileStateProvider)?.stardust, 3);
          expect(
            container1.read(activeCompanionStateProvider)?.evolutionStage,
            1,
          );
          expect(container1.read(equippedHeroBySlotProvider)['weapon_tool'], isNull);
          expect(
            container1.read(equippedTreehouseBySlotProvider)['desk_prop'],
            isNull,
          );

          // Atomically restore from the exported `.sbk` archive!
          await _tapKey(tester, 'parent_backup_restore_entry_0');
          expect(
            find.byKey(const ValueKey<String>('parent_backup_confirm_dialog')),
            findsOneWidget,
          );
          await _tapKey(tester, 'parent_backup_confirm_ok_btn');
          await _waitForFinder(
            tester,
            find.byKey(const ValueKey<String>('parent_backup_status_banner')),
          );
          expect(
            find.byKey(const ValueKey<String>('parent_backup_status_banner')),
            findsOneWidget,
          );
          expect(find.textContaining('原子还原'), findsOneWidget);
          expect(
            container1.read(profileStateProvider)?.nickname,
            expectedNickname,
          );
          expect(
            container1.read(profileStateProvider)?.stardust,
            expectedStardust,
          );

          // ============================================================
          // SESSION 2: SIMULATE FULL PROCESS KILL & COLD SQLITE RESTART
          // ============================================================
          final reopenedAfterRestore =
              container1.read(reopenedStorageBundleProvider);
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pumpAndSettle();
          container1.dispose();
          container1Disposed = true;
          if (reopenedAfterRestore != null) {
            try {
              await reopenedAfterRestore.close();
            } catch (_) {}
          }
          try {
            await storage1.close();
          } catch (_) {}

          final storage2 = createDiskDriftBundle(sqliteFile);
          final voice2 = RecordingAudioVoiceService();
          final container2 = ProviderContainer(
            overrides: <Override>[
              ...buildTestOverrides(
                storage: storage2,
                voiceService: voice2,
                clock: () => clockMs + 60000,
              ),
              backupFileGatewayProvider.overrideWithValue(fileGateway),
            ],
          );
          addTearDown(() async {
            container2.dispose();
            await storage2.close();
          });

          await tester.pumpWidget(
            UncontrolledProviderScope(
              container: container2,
              child: const StudyBuddyApp(),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          // 1) Island Map HUD reflects exact restored profile, gear & pet evolution!
          expect(find.text('橡果森林岛'), findsOneWidget);
          expect(find.text(expectedNickname), findsOneWidget);
          expect(find.textContaining('Lv.$expectedLevel'), findsOneWidget);
          expect(find.text('星尘 $expectedStardust'), findsOneWidget);

          final hudHero = tester.widget<ExplorerAvatarIllustration>(
            find.byKey(const ValueKey<String>('island_hud_hero_avatar')),
          );
          expect(
            hudHero.equippedSlots['weapon_tool'],
            'rew.equip.star_calc_wand',
          );
          expect(
            hudHero.equippedSlots['outfit'],
            'rew.outfit.star_explorer_hat',
          );

          final hudCompanion = tester.widget<CompanionIllustration>(
            find.byKey(const ValueKey<String>('island_hud_companion')),
          );
          expect(hudCompanion.evolutionStage, expectedStage);
          expect(hudCompanion.equippedPetGearId, 'rew.equip.mili_leaf_scarf');

          // 2) Treehouse UI after cold restart: Stage 2 pet + scarf + globe + lantern + 3 storybook pages!
          await _tapKey(tester, 'island_treehouse_btn');
          expect(tester.takeException(), isNull);
          expect(find.text('秘密树屋'), findsOneWidget);
          expect(find.text('已收藏 3 页'), findsOneWidget);

          final restartedBackdrop = tester
              .widget<CustomPaint>(
                find.byKey(const ValueKey<String>('treehouse_backdrop_canvas')),
              )
              .painter! as TreehouseBackdropPainter;
          expect(
            restartedBackdrop.equippedDecorBySlot['desk_prop'],
            'rew.room_decor.acorn_desk_globe',
          );
          expect(
            restartedBackdrop.equippedDecorBySlot['wall_lantern'],
            'rew.room_decor.star_lantern',
          );

          await _tapKey(tester, 'treehouse_tab_gallery');
          expect(find.textContaining('初遇小狐狸米粒'), findsWidgets);
          expect(find.textContaining('顽皮松果大王的掌声'), findsWidgets);
          expect(find.textContaining('树屋的温暖约定'), findsWidgets);
          await _tapKey(tester, 'treehouse_back_island_btn');

          // 3) Quest Board UI after cold restart: streak 1, auto check-in & 2/2 rest cards intact!
          await _tapKey(tester, 'island_quests_btn');
          expect(tester.takeException(), isNull);
          expect(find.text('连续打卡 $expectedStreakDays 天'), findsOneWidget);
          expect(find.text('今日已完成学习自动签到 ✓'), findsOneWidget);
          expect(
            find.text('本月温和休息卡：$expectedRestCards/2 张'),
            findsOneWidget,
          );

          // 4) Direct SQLite verification: 100% match with backup snapshot!
          final restoredProfile = await storage2.profiles.getPrimaryProfile();
          expect(restoredProfile?.nickname, expectedNickname);
          expect(restoredProfile?.level, expectedLevel);
          expect(restoredProfile?.xp, expectedXp);
          expect(restoredProfile?.stardust, expectedStardust);

          final restoredMili = await storage2.companionInventory
              .getCompanion('profile_primary', 'cmp.mili_fox');
          expect(restoredMili?.bondPoints, expectedBond);
          expect(restoredMili?.evolutionStage, expectedStage);
          expect(restoredMili?.equippedPetGearId, expectedPetGear);

          final restoredWand = await storage2.companionInventory
              .getInventoryItem('profile_primary', 'rew.equip.star_calc_wand');
          expect(restoredWand?.quantity, 1);
          expect(restoredWand?.equippedSlot, 'weapon_tool');

          final restoredGlobe = await storage2.companionInventory
              .getInventoryItem(
            'profile_primary',
            'rew.room_decor.acorn_desk_globe',
          );
          expect(restoredGlobe?.quantity, 1);
          expect(restoredGlobe?.equippedSlot, 'desk_prop');

          final restoredPages = await storage2.stories
              .listCollectedStorybookPages('profile_primary');
          expect(
            restoredPages.map((p) => p.storybookPageId).toList(),
            containsAll(expectedPageIds),
          );
          expect(restoredPages.length, 3);

          final restoredQuests =
              await storage2.sessions.listDailyQuests('profile_primary');
          final restoredClaimedIds = restoredQuests
              .where((q) => q.claimed)
              .map((q) => q.id)
              .toSet();
          expect(restoredClaimedIds, equals(expectedClaimedQuestIds));

          final restoredStreak =
              await storage2.streakPacing.getStreakState('profile_primary');
          expect(restoredStreak?.currentStreak, expectedStreakDays);
          expect(restoredStreak?.restCardsRemaining, expectedRestCards);
          expect(restoredStreak?.lastCheckinDateKey, expectedDateKey);

          final restoredPacing = await storage2.streakPacing
              .getDailyPacingState('profile_primary', expectedDateKey);
          expect(restoredPacing?.extraGrantedMinutes, 15);
          expect(restoredPacing?.eyeRestBreaksTaken, 1);
          expect(tester.takeException(), isNull);
        },
      );
    },
  );
}
