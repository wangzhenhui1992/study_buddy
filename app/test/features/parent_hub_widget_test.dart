import 'dart:io';
import 'dart:math';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:study_buddy/app.dart';
import 'package:study_buddy/app_router.dart';
import 'package:study_buddy/data/audio/audio_voice_service.dart';
import 'package:study_buddy/data/backup/backup_service.dart';
import 'package:study_buddy/data/db/app_database.dart';
import 'package:study_buddy/data/db/drift_repositories.dart';
import 'package:study_buddy/domain/models/models.dart';
import 'package:study_buddy/domain/parent/parent.dart';
import 'package:study_buddy/features/parent_hub/parent_hub.dart';
import 'package:study_buddy/features/providers/providers.dart';
import 'package:study_buddy/features/shared/theme/theme.dart';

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
  for (final size in const [Size(1024, 600), Size(1280, 800)]) {
    testWidgets(
      'All four guarded tabs are reachable at $size and leaving the route revokes access',
      (tester) async {
        setTabletViewport(tester, size: size);
        final storage = createMemoryDriftBundle();
        addTearDown(storage.close);
        await seedCompletedOnboardingProfile(storage);
        final container = ProviderContainer(
          overrides: buildTestOverrides(
            storage: storage,
            voiceService: RecordingAudioVoiceService(),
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
        final router = container.read(appRouterProvider);
        container.read(parentGateTokenProvider.notifier).grantAccess();
        router.go(AppRoutes.parent);
        await tester.pumpAndSettle();

        for (final entry in {
          'settings': ParentSettingsTab,
          'report': ParentReportTab,
          'backup': ParentBackupTab,
          'packs': ParentPacksTab,
        }.entries) {
          final button = find.byKey(ValueKey('parent_hub_tab_${entry.key}'));
          expect(tester.getSize(button).shortestSide, greaterThanOrEqualTo(56));
          final tabY = tester.getTopLeft(button).dy;
          final backY = tester
              .getTopLeft(find.byKey(const ValueKey('parent_hub_back_btn')))
              .dy;
          expect(tabY > backY + 40, size.width < 1080);
          await tester.tap(button);
          await tester.pumpAndSettle();
          expect(find.byType(entry.value), findsOneWidget);
          expect(tester.takeException(), isNull);
        }
        if (size.width < 1080) {
          await tester.tap(find.byKey(const ValueKey('parent_hub_back_btn')));
        } else {
          // Leaving through browser history or a route change must not leave
          // a valid token for a child to reuse later.
          router.go(AppRoutes.island);
        }
        await tester.pumpAndSettle();
        expect(container.read(parentGateTokenProvider), isNull);
        for (final path in [AppRoutes.parent, '/Parent', '/PARENT/?tab=packs']) {
          router.go(path);
          await tester.pumpAndSettle();
          expect(find.byType(ParentHubScreen), findsNothing);
          expect(router.routerDelegate.currentConfiguration.uri.path,
              AppRoutes.island);
        }
        container.read(parentGateTokenProvider.notifier).grantAccess(ttlMs: 5000);
        router.go(AppRoutes.parent);
        await tester.pumpAndSettle();
        expect(find.byType(ParentHubScreen), findsOneWidget);
        await tester.pump(const Duration(seconds: 6));
        await tester.pumpAndSettle();
        expect(find.byType(ParentHubScreen), findsNothing);
        expect(
          router.routerDelegate.currentConfiguration.uri.path,
          AppRoutes.island,
        );
      },
    );
  }

  group('Task 5.2 - ParentGateDialog, Long-Press Guard & ParentHubScreen', () {
    testWidgets(
      'ParentGateLongPressButton rejects short tap & 1s hold, triggers callback only after full 2s hold',
      (tester) async {
        setTabletViewport(tester, size: const Size(1024, 600));
        var triggerCount = 0;

        await tester.pumpWidget(
          MaterialApp(
            theme: buildStudyBuddyTheme(),
            home: Scaffold(
              body: Center(
                child: ParentGateLongPressButton(
                  key: const ValueKey<String>('island_parent_gate_btn'),
                  onLongPressCompleted: () => triggerCount += 1,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final btnFinder =
            find.byKey(const ValueKey<String>('island_parent_gate_btn'));
        expect(tester.getSize(btnFinder).height, greaterThanOrEqualTo(56));

        // 1. Short tap does NOT trigger.
        await tester.tap(btnFinder);
        await tester.pumpAndSettle();
        expect(triggerCount, 0);

        // 2. Holding 1 second (< 2s) and releasing does NOT trigger.
        final center = tester.getCenter(btnFinder);
        final shortHold = await tester.startGesture(center);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 1000));
        await shortHold.up();
        await tester.pumpAndSettle();
        expect(triggerCount, 0);

        // 3. Holding full 2 seconds DOES trigger exactly once.
        final fullHold = await tester.startGesture(center);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 2100));
        await fullHold.up();
        await tester.pumpAndSettle();
        expect(triggerCount, 1);
      },
    );

    testWidgets(
      'ParentGateDialog supports 4-digit PIN verification, wrong-PIN rejection, and Forgot PIN math fallback',
      (tester) async {
        setTabletViewport(tester, size: const Size(1024, 600));
        final storage = createMemoryDriftBundle();
        final voice = RecordingAudioVoiceService();
        addTearDown(storage.close);

        await seedCompletedOnboardingProfile(storage, nickname: '朵朵');
        final gateService = ParentGateService(random: Random(11));
        final saltedHash = gateService.hashPin('2580');
        final existingSettings =
            await storage.profiles.getParentSettings('profile_primary');
        await storage.profiles.saveParentSettings(
          existingSettings!.copyWith(pinHash: saltedHash),
        );

        bool? dialogResult;
        late ProviderContainer container;

        await tester.pumpWidget(
          ProviderScope(
            overrides: <Override>[
              ...buildTestOverrides(storage: storage, voiceService: voice),
              parentGateServiceProvider.overrideWithValue(gateService),
            ],
            child: Consumer(
              builder: (context, ref, _) {
                container = ProviderScope.containerOf(context, listen: false);
                return MaterialApp(
                  theme: buildStudyBuddyTheme(),
                  home: Scaffold(
                    body: Builder(
                      builder: (innerContext) => Center(
                        child: ElevatedButton(
                          key: const ValueKey<String>('open_gate_btn'),
                          onPressed: () async {
                            dialogResult = await ParentGateDialog.show(
                              innerContext,
                            );
                          },
                          child: const Text('打开门禁'),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Open gate -> PIN mode active.
        await tester.tap(find.byKey(const ValueKey<String>('open_gate_btn')));
        await tester.pumpAndSettle();
        expect(find.text('请输入 4 位家长 PIN 码'), findsOneWidget);

        // Keypad keys are >= 56dp tall.
        expect(
          tester
              .getSize(find.byKey(const ValueKey<String>('parent_gate_key_1')))
              .height,
          greaterThanOrEqualTo(56),
        );

        // Wrong PIN 1111 rejected with gentle message, dialog remains open.
        await _tapKeypadDigits(tester, '1111');
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('parent_gate_error_text')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('parent_gate_dialog')),
          findsOneWidget,
        );

        // Correct PIN 2580 succeeds and grants session token.
        await _tapKeypadDigits(tester, '2580');
        await tester.pumpAndSettle();
        expect(dialogResult, isTrue);
        expect(
          container.read(parentGateTokenProvider)?.verificationMethod,
          'pin',
        );

        // Re-open gate and test "Forgot PIN" math fallback!
        container.read(parentGateTokenProvider.notifier).revoke();
        dialogResult = null;
        await tester.tap(find.byKey(const ValueKey<String>('open_gate_btn')));
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const ValueKey<String>('parent_gate_forgot_pin_btn')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('parent_gate_math_prompt')),
          findsOneWidget,
        );

        final prompt = tester
            .widget<Text>(
              find.byKey(const ValueKey<String>('parent_gate_math_prompt')),
            )
            .data!;
        final answer = _solveMathPrompt(prompt);
        await _tapKeypadDigits(tester, '$answer');
        await tester.tap(
          find.byKey(const ValueKey<String>('parent_gate_math_submit_btn')),
        );
        await tester.pumpAndSettle();

        expect(dialogResult, isTrue);
        expect(
          container.read(parentGateTokenProvider)?.verificationMethod,
          'math',
        );
      },
    );

    testWidgets(
      'Tab 1 saves grade/semester/subjects/limits/quests/BGM/salted-PIN to SQLite with zero plaintext and revokes token on exit at 1024x600',
      (tester) async {
        setTabletViewport(tester, size: const Size(1024, 600));
        final storage = createMemoryDriftBundle();
        final voice = RecordingAudioVoiceService();
        addTearDown(storage.close);

        await seedCompletedOnboardingProfile(storage, nickname: '星光果果');

        var exited = false;
        late ProviderContainer container;

        await tester.pumpWidget(
          ProviderScope(
            overrides: buildTestOverrides(
              storage: storage,
              voiceService: voice,
            ),
            child: Consumer(
              builder: (context, ref, _) {
                container = ProviderScope.containerOf(context, listen: false);
                return MaterialApp(
                  theme: buildStudyBuddyTheme(),
                  home: ParentHubScreen(
                    onExit: () => exited = true,
                  ),
                );
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Simulate granted Parent Gate token prior to entering `/parent`.
        container
            .read(parentGateTokenProvider.notifier)
            .grantAccess(verificationMethod: 'math');
        expect(container.read(parentGateTokenProvider), isNotNull);

        // Verify all 4 top tabs & back button have >= 56dp height.
        for (final key in const <String>[
          'parent_hub_back_btn',
          'parent_hub_tab_settings',
          'parent_hub_tab_report',
          'parent_hub_tab_backup',
          'parent_hub_tab_packs',
        ]) {
          expect(
            tester.getSize(find.byKey(ValueKey<String>(key))).height,
            greaterThanOrEqualTo(56),
            reason: '$key must be >= 56dp tall',
          );
        }

        // Change grade to 2 and semester to s2.
        await tester.tap(find.byKey(const ValueKey<String>('parent_grade_2')));
        await tester.tap(
          find.byKey(const ValueKey<String>('parent_semester_s2')),
        );
        await tester.pumpAndSettle();

        // Subject floor guard: attempting to disable all subjects keeps >= 1 enabled.
        for (final subj in const <String>[
          'chinese',
          'math',
          'english',
          'literacy',
        ]) {
          final chip = find.byKey(ValueKey<String>('parent_subject_$subj'));
          await tester.ensureVisible(chip);
          await tester.pumpAndSettle();
          await tester.tap(chip);
          await tester.pumpAndSettle();
        }
        expect(find.textContaining('至少需要保留 1 门启蒙学科'), findsOneWidget);

        // Re-enable Chinese and Math (leaving Chinese, Math, Literacy enabled; English disabled).
        for (final subj in const <String>['chinese', 'math']) {
          final chip = find.byKey(ValueKey<String>('parent_subject_$subj'));
          await tester.ensureVisible(chip);
          await tester.pumpAndSettle();
          await tester.tap(chip);
          await tester.pumpAndSettle();
        }

        // Adjust daily limit from 40 -> 30 (-5 twice) and eye rest 20 -> 15 (-5 once).
        final dailyMinus = find.byKey(
          const ValueKey<String>('parent_daily_limit_minus_btn'),
        );
        await tester.ensureVisible(dailyMinus);
        await tester.pumpAndSettle();
        await tester.tap(dailyMinus);
        await tester.pump();
        await tester.tap(dailyMinus);
        await tester.pump();

        final eyeMinus = find.byKey(
          const ValueKey<String>('parent_eye_rest_minus_btn'),
        );
        await tester.ensureVisible(eyeMinus);
        await tester.pumpAndSettle();
        await tester.tap(eyeMinus);
        await tester.pump();

        // Select 4 daily quests.
        final quest4 = find.byKey(
          const ValueKey<String>('parent_quest_target_4'),
        );
        await tester.ensureVisible(quest4);
        await tester.pumpAndSettle();
        await tester.tap(quest4);
        await tester.pump();

        // Turn BGM off.
        final bgmSwitch = find.byKey(const ValueKey<String>('parent_toggle_bgm'));
        await tester.ensureVisible(bgmSwitch);
        await tester.pumpAndSettle();
        await tester.tap(bgmSwitch);
        await tester.pump();

        // Set 4-digit PIN 2580 (salted SHA-256).
        final pinInput = find.byKey(const ValueKey<String>('parent_pin_input'));
        await tester.ensureVisible(pinInput);
        await tester.pumpAndSettle();
        await tester.enterText(pinInput, '2580');
        final pinConfirm = find.byKey(
          const ValueKey<String>('parent_pin_confirm_input'),
        );
        await tester.ensureVisible(pinConfirm);
        await tester.pumpAndSettle();
        await tester.enterText(pinConfirm, '2580');
        await tester.pumpAndSettle();

        // Save settings.
        final saveBtn = find.byKey(
          const ValueKey<String>('parent_settings_save_btn'),
        );
        await tester.ensureVisible(saveBtn);
        await tester.pumpAndSettle();
        await tester.tap(saveBtn);
        await tester.pumpAndSettle();

        final statusBanner = find.byKey(
          const ValueKey<String>('parent_settings_status_banner'),
        );
        expect(statusBanner, findsOneWidget);
        final bannerText = tester
            .widget<Text>(
              find.descendant(of: statusBanner, matching: find.byType(Text)),
            )
            .data;
        expect(bannerText, '家长配置已保存并立即生效！');

        // Verify persisted SQLite records & zero plaintext PIN!
        final savedProfile = await storage.profiles.getPrimaryProfile();
        final savedSettings =
            await storage.profiles.getParentSettings('profile_primary');
        expect(savedProfile?.grade, 2);
        expect(savedProfile?.semester, 's2');
        expect(savedSettings?.dailyLimitMinutes, 30);
        expect(savedSettings?.eyeRestIntervalMinutes, 15);
        expect(savedSettings?.dailyQuestTarget, 4);
        expect(savedSettings?.bgmEnabled, isFalse);
        expect(
          savedSettings?.enabledSubjects,
          const <String>['chinese', 'math', 'literacy'],
        );
        expect(savedSettings?.pinHash, isNotNull);
        expect(savedSettings!.pinHash, startsWith(r'sha256$'));
        expect(savedSettings.pinHash, isNot(contains('2580')));
        expect(
          ParentGateService().verifyPin(
            inputPin: '2580',
            storedPinHash: savedSettings.pinHash,
          ),
          isTrue,
        );
        expect(
          container.read(audioDuckingControllerProvider).bgmEnabled,
          isFalse,
        );

        // Exit revokes Parent Gate token immediately.
        await tester.tap(find.byKey(const ValueKey<String>('parent_hub_back_btn')));
        await tester.pumpAndSettle();
        expect(exited, isTrue);
        expect(container.read(parentGateTokenProvider), isNull);
      },
    );

    testWidgets(
      'Tab 2 renders full offline learning report (heatbars, Top-3 error tags, 7d CustomPainter chart, streak) with zero overflow at 1024x600 & 1280x800',
      (tester) async {
        const nowMs = 1767000000000; // 2025-12-29
        const dayMs = 24 * 60 * 60 * 1000;

        for (final viewport in const <Size>[
          Size(1024, 600),
          Size(1280, 800),
        ]) {
          setTabletViewport(tester, size: viewport);
          final storage = createMemoryDriftBundle();
          final voice = RecordingAudioVoiceService();
          addTearDown(storage.close);

          await seedCompletedOnboardingProfile(storage, nickname: '小果果');

          // Seed multi-subject kp_mastery
          await storage.dungeons.upsertKpMastery(
            const KpMasteryRecord(
              profileId: 'profile_primary',
              kpId: 'sh54.g1.s1.math.u01.kp01',
              masteryScore: 88.0,
              attempts: 6,
              correctCount: 5,
              lastPracticedAt: nowMs - 1000,
            ),
          );
          await storage.dungeons.upsertKpMastery(
            const KpMasteryRecord(
              profileId: 'profile_primary',
              kpId: 'sh54.g1.s1.chinese.u01.kp01',
              masteryScore: 62.0,
              attempts: 4,
              correctCount: 3,
              lastPracticedAt: nowMs - 2000,
            ),
          );
          await storage.dungeons.upsertKpMastery(
            const KpMasteryRecord(
              profileId: 'profile_primary',
              kpId: 'sh54.g1.s1.english.u01.kp01',
              masteryScore: 35.0,
              attempts: 3,
              correctCount: 1,
              lastPracticedAt: nowMs - 3000,
            ),
          );

          // Seed mistakes with distinct error tags (due, active, resolved)
          await storage.dungeons.upsertMistakeOnWrong(
            const MistakeRecord(
              profileId: 'profile_primary',
              questionId: 'q.math.1',
              kpId: 'sh54.g1.s1.math.u01.kp01',
              wrongAnswerJson: '"a"',
              errorTags: <String>['counting_off_by_one'],
              srsStage: 0,
              nextReviewAt: nowMs - 10000,
              createdAt: nowMs - dayMs,
            ),
          );
          await storage.dungeons.upsertMistakeOnWrong(
            const MistakeRecord(
              profileId: 'profile_primary',
              questionId: 'q.math.2',
              kpId: 'sh54.g1.s1.math.u01.kp01',
              wrongAnswerJson: '"b"',
              errorTags: <String>['counting_off_by_one'],
              srsStage: 1,
              nextReviewAt: nowMs + dayMs,
              createdAt: nowMs - dayMs,
            ),
          );
          await storage.dungeons.upsertMistakeOnWrong(
            const MistakeRecord(
              profileId: 'profile_primary',
              questionId: 'q.cn.1',
              kpId: 'sh54.g1.s1.chinese.u01.kp01',
              wrongAnswerJson: '"c"',
              errorTags: <String>['similar_char_confusion'],
              srsStage: 0,
              nextReviewAt: nowMs - 5000,
              createdAt: nowMs - dayMs,
            ),
          );

          // Seed cross-day session logs
          for (var offset = 0; offset < 4; offset++) {
            await storage.sessions.insertSessionLog(
              SessionLogRecord(
                profileId: 'profile_primary',
                dungeonId: 'dng.g1s1.math.u01_forest_bridge',
                scenarioType: 'consolidation',
                subject: 'math',
                durationSec: 420 + offset * 60,
                correctCount: 4,
                totalCount: 5,
                correctRate: 0.8,
                hintsUsed: 1,
                starsEarned: 3,
                xpEarned: 60,
                stardustEarned: 25,
                createdAt: nowMs - offset * dayMs,
              ),
            );
          }

          // Seed streak state
          await storage.streakPacing.saveStreakState(
            const StreakStateRecord(
              profileId: 'profile_primary',
              currentStreak: 5,
              longestStreak: 8,
              lastCheckinDateKey: '2025-12-29',
              restCardMonthKey: '2025-12',
              restCardsRemaining: 1,
              checkedInDates: <String>['2025-12-27', '2025-12-28', '2025-12-29'],
              restCardUsedDates: <String>['2025-12-26'],
              claimedMilestones: <int>[3],
              updatedAt: nowMs,
            ),
          );

          await tester.pumpWidget(
            ProviderScope(
              overrides: buildTestOverrides(
                storage: storage,
                voiceService: voice,
                clock: () => nowMs,
              ),
              child: MaterialApp(
                theme: buildStudyBuddyTheme(),
                home: const ParentHubScreen(initialTab: ParentHubTab.report),
              ),
            ),
          );
          await tester.pumpAndSettle();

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

          expect(find.textContaining('5 天'), findsWidgets);
          expect(find.textContaining('8 天'), findsWidgets);
          expect(find.textContaining('数数差一步'), findsOneWidget);
          expect(find.textContaining('形近字小分身'), findsOneWidget);
          expect(find.text('数学'), findsOneWidget);
          expect(find.text('语文'), findsOneWidget);

          // Unmount & close cleanly before switching viewport size.
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pumpAndSettle();
          await storage.close();
        }
      },
    );

    testWidgets(
      'Tab 3 exports real SQLite .sbk backup, rejects tampered .sbk with zero data loss, and atomically restores valid .sbk at 1024x600',
      (tester) async {
        setTabletViewport(tester, size: const Size(1024, 600));
        final tempRoot = Directory.systemTemp.createTempSync(
          'study_buddy_parent_hub_test_',
        );
        final sqliteFile = File('${tempRoot.path}/study_buddy.sqlite');
        final backupsDir = Directory('${tempRoot.path}/backups')..createSync();
        final diskStorage = DriftGameStorageBundle(
          AppDatabase(
            NativeDatabase(sqliteFile),
            databaseFilePath: sqliteFile.path,
          ),
        );
        final fileGateway = LocalDirectoryBackupFileGateway(
          directoryPath: backupsDir.path,
        );
        final voice = RecordingAudioVoiceService();

        addTearDown(() async {
          try {
            await diskStorage.close();
          } catch (_) {}
          if (tempRoot.existsSync()) {
            tempRoot.deleteSync(recursive: true);
          }
        });

        await seedCompletedOnboardingProfile(
          diskStorage,
          nickname: '星光原档',
          level: 3,
          stardust: 180,
        );

        late ProviderContainer container;
        await tester.pumpWidget(
          ProviderScope(
            overrides: <Override>[
              ...buildTestOverrides(
                storage: diskStorage,
                voiceService: voice,
                clock: () => 1767000000000,
              ),
              backupFileGatewayProvider.overrideWithValue(fileGateway),
            ],
            child: Consumer(
              builder: (context, ref, _) {
                container = ProviderScope.containerOf(context, listen: false);
                return MaterialApp(
                  theme: buildStudyBuddyTheme(),
                  home: const ParentHubScreen(initialTab: ParentHubTab.backup),
                );
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        // This test mounts the tab without the router. The tab itself still
        // requires a verified parent before showing files or export actions.
        expect(find.byKey(const ValueKey('parent_backup_export_btn')), findsNothing);
        expect(find.byKey(const ValueKey('parent_backup_pick_btn')), findsNothing);
        container.read(parentGateTokenProvider.notifier).grantAccess();
        await tester.pumpAndSettle();

        Future<void> waitForFinder(Finder target) async {
          for (var i = 0; i < 30; i++) {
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

        // 1. Export real .sbk backup to local backupsDir.
        final exportBtn = find.byKey(
          const ValueKey<String>('parent_backup_export_btn'),
        );
        expect(tester.getSize(exportBtn).height, greaterThanOrEqualTo(56));
        await tester.tap(exportBtn);
        await waitForFinder(
          find.byKey(const ValueKey<String>('parent_backup_export_summary')),
        );

        final errBanner = find.byKey(
          const ValueKey<String>('parent_backup_error_banner'),
        );
        if (errBanner.evaluate().isNotEmpty) {
          final errText = tester
              .widget<Text>(
                find.descendant(of: errBanner, matching: find.byType(Text)),
              )
              .data;
          fail('Unexpected backup export error banner: $errText');
        }
        expect(
          find.byKey(const ValueKey<String>('parent_backup_export_summary')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('parent_backup_export_sha256')),
          findsOneWidget,
        );
        await waitForFinder(
          find.byKey(const ValueKey<String>('parent_backup_restore_entry_0')),
        );
        expect(
          find.byKey(const ValueKey<String>('parent_backup_restore_entry_0')),
          findsOneWidget,
        );

        // Locate exported .sbk and write a 1-byte tampered copy outside list.
        final exportedFiles = backupsDir
            .listSync()
            .whereType<File>()
            .where((f) => f.path.endsWith('.sbk'))
            .toList();
        expect(exportedFiles.length, 1);

        final tamperedBytes = exportedFiles.first.readAsBytesSync().toList();
        tamperedBytes[tamperedBytes.length ~/ 2] ^= 0xFF;
        final tamperedFile = File('${tempRoot.path}/tampered.sbk')
          ..writeAsBytesSync(tamperedBytes);

        // 2. Attempt restoring tampered .sbk -> gentle error & zero corruption!
        final pathInput = find.byKey(
          const ValueKey<String>('parent_backup_manual_path_input'),
        );
        await tester.ensureVisible(pathInput);
        await tester.pumpAndSettle();
        await tester.enterText(pathInput, tamperedFile.path);
        final manualRestoreBtn = find.byKey(
          const ValueKey<String>('parent_backup_manual_restore_btn'),
        );
        await tester.ensureVisible(manualRestoreBtn);
        await tester.pumpAndSettle();
        await tester.tap(manualRestoreBtn);
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey<String>('parent_backup_confirm_dialog')),
          findsOneWidget,
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('parent_backup_confirm_ok_btn')),
        );
        await waitForFinder(
          find.byKey(const ValueKey<String>('parent_backup_error_banner')),
        );

        expect(
          find.byKey(const ValueKey<String>('parent_backup_error_banner')),
          findsOneWidget,
        );
        expect(find.textContaining('完整无损'), findsOneWidget);
        expect(
          container.read(profileStateProvider)?.nickname,
          '星光原档',
        );
        expect(container.read(profileStateProvider)?.stardust, 180);

        // 3. Mutate live database to simulate later loss/change, then restore
        //    the valid .sbk entry from the list and verify 100% restoration!
        final currentProfile = await diskStorage.profiles.getPrimaryProfile();
        await diskStorage.profiles.saveProfile(
          currentProfile!.copyWith(
            nickname: '被改写档案',
            level: 1,
            stardust: 5,
          ),
        );
        await container.read(gameSessionControllerProvider.notifier).reload();
        await tester.pumpAndSettle();
        expect(container.read(profileStateProvider)?.nickname, '被改写档案');
        expect(container.read(profileStateProvider)?.stardust, 5);

        final restoreEntryBtn = find.byKey(
          const ValueKey<String>('parent_backup_restore_entry_0'),
        );
        await tester.ensureVisible(restoreEntryBtn);
        await tester.pumpAndSettle();
        await tester.tap(restoreEntryBtn);
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const ValueKey<String>('parent_backup_confirm_ok_btn')),
        );
        await waitForFinder(
          find.byKey(const ValueKey<String>('parent_backup_status_banner')),
        );

        expect(
          find.byKey(const ValueKey<String>('parent_backup_status_banner')),
          findsOneWidget,
        );
        expect(find.textContaining('原子还原'), findsOneWidget);
        expect(container.read(profileStateProvider)?.nickname, '星光原档');
        expect(container.read(profileStateProvider)?.level, 3);
        expect(container.read(profileStateProvider)?.stardust, 180);
      },
    );
  });
}
