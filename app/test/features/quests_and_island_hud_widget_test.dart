import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:study_buddy/app.dart';
import 'package:study_buddy/app_router.dart';
import 'package:study_buddy/data/audio/audio_voice_service.dart';
import 'package:study_buddy/domain/models/models.dart';
import 'package:study_buddy/domain/pacing/pacing.dart';
import 'package:study_buddy/domain/parent/parent.dart';
import 'package:study_buddy/domain/quests/quests.dart';
import 'package:study_buddy/features/providers/providers.dart';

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
  throw FormatException('Unexpected math prompt: $prompt');
}

Future<void> _tapKeypadDigits(WidgetTester tester, String digits) async {
  for (final ch in digits.split('')) {
    final finder = find.byKey(ValueKey<String>('parent_gate_key_$ch'));
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await tester.pump();
  }
}

void main() {
  final fixedLocalDate = DateTime(2026, 12, 30, 10, 30);
  final fixedNowMs = fixedLocalDate.millisecondsSinceEpoch;
  final fixedDateKey = LocalDateKeys.formatDateKey(fixedLocalDate);
  final fixedMonthKey = LocalDateKeys.formatMonthKey(fixedLocalDate);

  group('Task 4.3 / 5.1 / 5.2 - QuestBoardScreen, Island HUD, Camp Routes & Pacing/Parent Integration', () {
    for (final viewport in const <Size>[
      Size(1024, 600),
      Size(1280, 800),
      Size(820, 600),
    ]) {
      testWidgets(
        'IslandMapScreen renders top camp entries (/treehouse, /forge, /shop, /quests), bottom 4 dock entries, and corner 2s Parent Gate button all >=56dp with zero overflow at ${viewport.width.toInt()}x${viewport.height.toInt()}',
        (tester) async {
          setTabletViewport(tester, size: viewport);
          final storage = createMemoryDriftBundle();
          final voice = RecordingAudioVoiceService();
          addTearDown(storage.close);

          await seedCompletedOnboardingProfile(
            storage,
            nickname: '星光小豆',
            stardust: 120,
          );

          await tester.pumpWidget(
            ProviderScope(
              overrides: buildTestOverrides(
                storage: storage,
                voiceService: voice,
                clock: () => fixedNowMs,
              ),
              child: const StudyBuddyApp(),
            ),
          );
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(find.text('橡果森林岛'), findsOneWidget);
          expect(find.text('星光小豆'), findsOneWidget);
          expect(find.text('星尘 120'), findsOneWidget);

          // All 4 camp buttons + 4 bottom dock buttons + corner parent gate >= 56dp
          const requiredButtons = <String>[
            'island_treehouse_btn',
            'island_forge_btn',
            'island_shop_btn',
            'island_quests_btn',
            'island_parent_gate_btn',
            'island_dock_preview_btn',
            'island_dock_homework_btn',
            'island_dock_mistakes_btn',
            'island_dock_literacy_btn',
          ];
          for (final key in requiredButtons) {
            final finder = find.byKey(ValueKey<String>(key));
            expect(finder, findsOneWidget, reason: 'Missing HUD button $key');
            final size = tester.getSize(finder);
            expect(
              size.height,
              greaterThanOrEqualTo(56),
              reason: 'Button $key must be >= 56dp tall for children',
            );
          }

          // No completed quests initially -> claimable badge hidden
          expect(
            find.byKey(const ValueKey<String>('island_quests_claimable_badge')),
            findsNothing,
          );
        },
      );
    }

    testWidgets(
      'IslandMapScreen routes cleanly to /forge, /shop, /quests (with dynamic claimable badge), /treehouse, and 2-second long-press Parent Gate -> /parent',
      (tester) async {
        setTabletViewport(tester, size: const Size(1024, 600));
        final storage = createMemoryDriftBundle();
        final voice = RecordingAudioVoiceService();
        addTearDown(storage.close);

        await seedCompletedOnboardingProfile(
          storage,
          nickname: '小探险家',
          stardust: 80,
        );

        final container = ProviderContainer(
          overrides: <Override>[
            ...buildTestOverrides(
              storage: storage,
              voiceService: voice,
              clock: () => fixedNowMs,
            ),
            parentGateServiceProvider.overrideWithValue(
              ParentGateService(random: Random(17)),
            ),
          ],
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

        // Complete a preview material -> auto-completes daily preview quest & shows badge "1" on island_quests_btn!
        final gameState =
            container.read(gameSessionControllerProvider).requireValue;
        final previewMat =
            gameState.pack.materialsById['mat.g1s1.math.u01_add10_preview']!;
        await container
            .read(gameSessionControllerProvider.notifier)
            .completePreviewMaterial(material: previewMat);
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey<String>('island_quests_claimable_badge')),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(
              const ValueKey<String>('island_quests_claimable_badge'),
            ),
            matching: find.text('1'),
          ),
          findsOneWidget,
        );

        // 1. Tap Forge -> StarlightForgeScreen -> back to Island
        await tester.tap(find.byKey(const ValueKey<String>('island_forge_btn')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('forge_guaranteed_banner')),
          findsOneWidget,
        );
        await tester
            .tap(find.byKey(const ValueKey<String>('forge_back_island_btn')));
        await tester.pumpAndSettle();
        expect(find.text('橡果森林岛'), findsOneWidget);

        // 2. Tap Shop -> StarlightShopScreen -> back to Island
        await tester.tap(find.byKey(const ValueKey<String>('island_shop_btn')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('shop_safety_declaration_badge')),
          findsOneWidget,
        );
        await tester
            .tap(find.byKey(const ValueKey<String>('shop_back_island_btn')));
        await tester.pumpAndSettle();
        expect(find.text('橡果森林岛'), findsOneWidget);

        // 3. Tap Quests -> QuestBoardScreen -> back to Island
        await tester
            .tap(find.byKey(const ValueKey<String>('island_quests_btn')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('quest_board_screen')),
          findsOneWidget,
        );
        await tester
            .tap(find.byKey(const ValueKey<String>('quests_back_island_btn')));
        await tester.pumpAndSettle();
        expect(find.text('橡果森林岛'), findsOneWidget);

        // 4. Tap Treehouse -> TreehouseScreen -> back to Island
        await tester
            .tap(find.byKey(const ValueKey<String>('island_treehouse_btn')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('treehouse_back_island_btn')),
          findsOneWidget,
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('treehouse_back_island_btn')),
        );
        await tester.pumpAndSettle();
        expect(find.text('橡果森林岛'), findsOneWidget);

        // 5. Corner Parent Gate: short tap & 1s hold MUST NOT open ParentGateDialog
        final parentBtn =
            find.byKey(const ValueKey<String>('island_parent_gate_btn'));
        await tester.tap(parentBtn);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('parent_gate_dialog')),
          findsNothing,
        );

        final center = tester.getCenter(parentBtn);
        final shortHold = await tester.startGesture(center);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 1000));
        await shortHold.up();
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('parent_gate_dialog')),
          findsNothing,
        );

        // 6. Full 2-second hold opens ParentGateDialog -> wrong answer rejected -> right answer enters /parent!
        final fullHold = await tester.startGesture(center);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 2100));
        await fullHold.up();
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('parent_gate_dialog')),
          findsOneWidget,
        );

        final prompt1 = tester
            .widget<Text>(
              find.byKey(const ValueKey<String>('parent_gate_math_prompt')),
            )
            .data!;
        final wrongAnswer = _solveMathPrompt(prompt1) + 3;
        await _tapKeypadDigits(tester, '$wrongAnswer');
        await tester.tap(
          find.byKey(const ValueKey<String>('parent_gate_math_submit_btn')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('parent_gate_error_text')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('parent_hub_screen')),
          findsNothing,
        );

        final prompt2 = tester
            .widget<Text>(
              find.byKey(const ValueKey<String>('parent_gate_math_prompt')),
            )
            .data!;
        final rightAnswer = _solveMathPrompt(prompt2);
        await _tapKeypadDigits(tester, '$rightAnswer');
        await tester.tap(
          find.byKey(const ValueKey<String>('parent_gate_math_submit_btn')),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey<String>('parent_hub_screen')),
          findsOneWidget,
        );

        // Exiting /parent revokes ParentGateToken and blocks direct re-entry
        await tester
            .tap(find.byKey(const ValueKey<String>('parent_hub_back_btn')));
        await tester.pumpAndSettle();
        expect(find.text('橡果森林岛'), findsOneWidget);
        expect(container.read(parentGateTokenProvider), isNull);

        container.read(appRouterProvider).go(AppRoutes.parent);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('parent_hub_screen')),
          findsNothing,
        );
        expect(find.text('橡果森林岛'), findsOneWidget);
      },
    );

    for (final viewport in const <Size>[
      Size(1024, 600),
      Size(1280, 800),
    ]) {
      testWidgets(
        'QuestBoardScreen renders daily/weekly quests, automatic check-in, monthly 2 rest cards, 3/7/14/30 milestones, voice playback, and atomic duplicate-safe reward claim at ${viewport.width.toInt()}x${viewport.height.toInt()}',
        (tester) async {
          setTabletViewport(tester, size: viewport);
          final storage = createMemoryDriftBundle();
          final voice = RecordingAudioVoiceService();
          addTearDown(storage.close);

          await seedCompletedOnboardingProfile(
            storage,
            nickname: '小勤奋',
            stardust: 40,
          );
          // Seed prior streak with 1 rest card used (1/2 remaining) & 3-day milestone claimed
          final yesterdayKey = LocalDateKeys.formatDateKey(
            fixedLocalDate.subtract(const Duration(days: 1)),
          );
          final twoDaysAgoKey = LocalDateKeys.formatDateKey(
            fixedLocalDate.subtract(const Duration(days: 2)),
          );
          await storage.streakPacing.saveStreakState(
            StreakStateRecord(
              profileId: 'profile_primary',
              currentStreak: 5,
              longestStreak: 5,
              lastCheckinDateKey: yesterdayKey,
              restCardMonthKey: fixedMonthKey,
              restCardsRemaining: 1,
              checkedInDates: <String>[yesterdayKey],
              restCardUsedDates: <String>[twoDaysAgoKey],
              claimedMilestones: const <int>[3],
              updatedAt: fixedNowMs - 86400000,
            ),
          );

          final container = ProviderContainer(
            overrides: buildTestOverrides(
              storage: storage,
              voiceService: voice,
              clock: () => fixedNowMs,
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

          // Navigate to /quests via HUD button
          await tester
              .tap(find.byKey(const ValueKey<String>('island_quests_btn')));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(
            find.byKey(const ValueKey<String>('quest_board_screen')),
            findsOneWidget,
          );

          // Verify diary panel: streak 5 days, rest cards 1/2, all 4 milestones rendered
          expect(find.text('连续打卡 5 天'), findsOneWidget);
          expect(find.text('今日待点亮 · 完成任意学习自动签到'), findsOneWidget);
          expect(find.text('本月温和休息卡：1/2 张'), findsOneWidget);
          for (final days in const <int>[3, 7, 14, 30]) {
            expect(
              find.byKey(ValueKey<String>('quests_milestone_$days')),
              findsOneWidget,
            );
          }

          // Daily tab (4 quests by default) & Weekly tab (3 quests) >= 56dp
          final dailyTab = find.byKey(const ValueKey<String>('quests_tab_daily'));
          final weeklyTab =
              find.byKey(const ValueKey<String>('quests_tab_weekly'));
          expect(tester.getSize(dailyTab).height, greaterThanOrEqualTo(56));
          expect(tester.getSize(weeklyTab).height, greaterThanOrEqualTo(56));

          final beforeState =
              container.read(gameSessionControllerProvider).requireValue;
          expect(beforeState.dailyQuests.length, inInclusiveRange(3, 5));
          expect(beforeState.weeklyQuests.length, 3);

          // Switch to weekly tab and back to daily tab
          await tester.tap(weeklyTab);
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey<String>('quests_list_weekly')),
            findsOneWidget,
          );
          await tester.tap(dailyTab);
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey<String>('quests_list_daily')),
            findsOneWidget,
          );

          // Tap voice button on first daily quest
          final firstDaily = beforeState.dailyQuests.first;
          final voiceBtn =
              find.byKey(ValueKey<String>('quest_voice_${firstDaily.id}'));
          await tester.ensureVisible(voiceBtn);
          await tester.tap(voiceBtn);
          await tester.pump();
          expect(voice.spokenScripts, isNotEmpty);

          // Complete a learning preview -> triggers automatic check-in (5 -> 6 days)
          // and completes daily preview quest!
          final previewMat = beforeState
              .pack.materialsById['mat.g1s1.math.u01_add10_preview']!;
          await container
              .read(gameSessionControllerProvider.notifier)
              .completePreviewMaterial(material: previewMat);
          await tester.pumpAndSettle();

          expect(find.text('连续打卡 6 天'), findsOneWidget);
          expect(find.text('今日已完成学习自动签到 ✓'), findsOneWidget);
          expect(
            find.byKey(const ValueKey<String>('quests_claimable_header_badge')),
            findsOneWidget,
          );

          final updatedState =
              container.read(gameSessionControllerProvider).requireValue;
          final claimableQuest = updatedState.dailyQuests
              .firstWhere((q) => q.isCompleted && !q.claimed);
          final stardustBeforeClaim = updatedState.profile!.stardust;
          final template =
              updatedState.resolvedQuestTemplatesById[claimableQuest.templateId]!;

          // Claim quest reward atomically
          final claimBtn = find.byKey(
            ValueKey<String>('quest_claim_btn_${claimableQuest.id}'),
          );
          await tester.ensureVisible(claimBtn);
          await tester.pumpAndSettle();
          expect(tester.getSize(claimBtn).height, greaterThanOrEqualTo(56));
          await tester.tap(claimBtn);
          await tester.pumpAndSettle();

          expect(
            find.byKey(const ValueKey<String>('quests_celebration_banner')),
            findsOneWidget,
          );
          expect(
            find.byKey(
              ValueKey<String>('quest_claimed_badge_${claimableQuest.id}'),
            ),
            findsOneWidget,
          );

          final afterClaim =
              container.read(gameSessionControllerProvider).requireValue;
          expect(
            afterClaim.profile!.stardust,
            stardustBeforeClaim + template.stardustReward,
          );

          // Duplicate claim guard: calling claimQuestReward again fails with zero extra stardust
          final duplicateResult = await container
              .read(gameSessionControllerProvider.notifier)
              .claimQuestReward(claimableQuest.id);
          expect(duplicateResult.isSuccess, isFalse);
          expect(
            container
                .read(gameSessionControllerProvider)
                .requireValue
                .profile!
                .stardust,
            stardustBeforeClaim + template.stardustReward,
          );

          // Persisted to SQLite
          final persistedQuest = await storage.sessions
              .getDailyQuest('profile_primary', claimableQuest.id);
          expect(persistedQuest?.claimed, isTrue);
          final persistedStreak =
              await storage.streakPacing.getStreakState('profile_primary');
          expect(persistedStreak?.currentStreak, 6);
          expect(persistedStreak?.lastCheckinDateKey, fixedDateKey);
        },
      );
    }

    testWidgets(
      'StudyBuddyApp top-level PacingGuardOverlay syncs active PlaySessionScreen & PreviewGuideScreen so daily cap shows non-blocking banner mid-stage and DailyCompletedScreen immediately on exit',
      (tester) async {
        setTabletViewport(tester, size: const Size(1024, 600));
        final storage = createMemoryDriftBundle();
        final voice = RecordingAudioVoiceService();
        addTearDown(storage.close);

        await seedCompletedOnboardingProfile(
          storage,
          nickname: '护眼小星',
          initialDungeons: const <DungeonProgressRecord>[
            DungeonProgressRecord(
              profileId: 'profile_primary',
              dungeonId: 'dng.g1s1.math.u01_forest_bridge',
              bestStars: 3,
              clearCount: 1,
              unlocked: true,
              lastClearedAt: 1700000005000,
            ),
          ],
        );

        final container = ProviderContainer(
          overrides: <Override>[
            ...buildTestOverrides(
              storage: storage,
              voiceService: voice,
              clock: () => fixedNowMs,
            ),
            parentGateServiceProvider.overrideWithValue(
              ParentGateService(random: Random(23)),
            ),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const StudyBuddyApp(),
          ),
        );
        await tester.pumpAndSettle();

        // On Island Map -> not in active play session
        expect(container.read(pacingNotifierProvider)?.isInActiveSession, isFalse);

        // Enter Pinecone Boss dungeon (PlaySessionScreen)
        await tester.tap(
          find.byKey(
            const ValueKey<String>('map_node_dng.g1s1.math.u01_pinecone_boss'),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('顽皮松果大王的考场'), findsOneWidget);
        expect(container.read(pacingNotifierProvider)?.isInActiveSession, isTrue);

        // Hit 40-minute daily limit while inside PlaySessionScreen!
        container
            .read(pacingNotifierProvider.notifier)
            .tick(elapsedSeconds: 2400);
        await tester.pumpAndSettle();

        // Graceful finish banner appears, DailyCompletedScreen does NOT block mid-stage!
        expect(
          container.read(pacingNotifierProvider)?.phase,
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

        // Exit PlaySessionScreen back to map -> DailyCompletedScreen immediately appears!
        await tester.tap(find.byKey(const ValueKey<String>('bridge_exit_btn')));
        await tester.pumpAndSettle();
        await tester
            .tap(find.byKey(const ValueKey<String>('bridge_confirm_exit_btn')));
        await tester.pumpAndSettle();

        expect(container.read(pacingNotifierProvider)?.isInActiveSession, isFalse);
        expect(
          container.read(pacingNotifierProvider)?.phase,
          PacingPhase.dailyLimitReached,
        );
        expect(
          find.byKey(const ValueKey<String>('daily_completed_screen')),
          findsOneWidget,
        );

        // Parent grants +15 min extension right inside MaterialApp.builder overlay -> returns to Island Map!
        await tester.tap(
          find.byKey(const ValueKey<String>('daily_completed_parent_extend_btn')),
        );
        await tester.pumpAndSettle();
        final prompt = tester
            .widget<Text>(
              find.byKey(const ValueKey<String>('parent_gate_math_prompt')),
            )
            .data!;
        await _tapKeypadDigits(tester, '${_solveMathPrompt(prompt)}');
        await tester.tap(
          find.byKey(const ValueKey<String>('parent_gate_math_submit_btn')),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey<String>('daily_completed_screen')),
          findsNothing,
        );
        expect(find.text('橡果森林岛'), findsOneWidget);

        // Enter PreviewGuideScreen -> isInActiveSession becomes true!
        container
            .read(appRouterProvider)
            .go('/preview/mat.g1s1.math.u01_add10_preview');
        await tester.pumpAndSettle();
        expect(container.read(pacingNotifierProvider)?.isInActiveSession, isTrue);

        // Direct handoff PreviewGuideScreen -> PlaySessionScreen keeps isInActiveSession == true!
        container
            .read(appRouterProvider)
            .go('/dungeon/dng.g1s1.math.u01_pinecone_boss');
        await tester.pumpAndSettle();
        expect(container.read(pacingNotifierProvider)?.isInActiveSession, isTrue);

        // Leaving PlaySessionScreen back to /island resets isInActiveSession to false
        container.read(appRouterProvider).go(AppRoutes.island);
        await tester.pumpAndSettle();
        expect(container.read(pacingNotifierProvider)?.isInActiveSession, isFalse);
      },
    );
  });
}
