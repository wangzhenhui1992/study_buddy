import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:study_buddy/data/audio/audio_voice_service.dart';
import 'package:study_buddy/domain/pacing/pacing.dart';
import 'package:study_buddy/domain/pack_models/common_models.dart';
import 'package:study_buddy/domain/parent/parent.dart';
import 'package:study_buddy/features/pacing/pacing.dart';
import 'package:study_buddy/features/providers/providers.dart';
import 'package:study_buddy/features/shared/art/art.dart';
import 'package:study_buddy/features/shared/theme/theme.dart';

import 'test_harness.dart';

/// Parses `A × B = ?` or `A ÷ B = ?` from the rendered Parent Gate math prompt.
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
  throw FormatException('Unexpected math prompt format: $prompt');
}

Future<void> _tapKeypadNumber(WidgetTester tester, String digits) async {
  for (final ch in digits.split('')) {
    final keyFinder = find.byKey(ValueKey<String>('parent_gate_key_$ch'));
    await tester.ensureVisible(keyFinder);
    await tester.tap(keyFinder);
    await tester.pump();
  }
}

void main() {
  group('Task 5.1 - PacingGuardOverlay & DailyCompletedScreen', () {
    testWidgets(
      'triggers eye-rest overlay at 20m with restStretch companion & voice, counts down, and completes back to active at 1024x600',
      (tester) async {
        setTabletViewport(tester, size: const Size(1024, 600));
        final storage = createMemoryDriftBundle();
        final voice = RecordingAudioVoiceService();
        addTearDown(storage.close);

        await seedCompletedOnboardingProfile(
          storage,
          nickname: '朵朵',
          companionId: 'cmp.mili_fox',
        );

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
                  home: const PacingGuardOverlay(
                    enablePeriodicTimer: false,
                    child: Scaffold(
                      key: ValueKey<String>('underlying_game_stage'),
                      body: Center(child: Text('橡果森林冒险中')),
                    ),
                  ),
                );
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('橡果森林冒险中'), findsOneWidget);
        expect(
          find.byKey(const ValueKey<String>('pacing_eye_rest_overlay')),
          findsNothing,
        );

        // Advance continuous study to 20 minutes (1200s).
        container.read(pacingNotifierProvider.notifier).tick(elapsedSeconds: 1200);
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey<String>('pacing_eye_rest_overlay')),
          findsOneWidget,
        );
        final companion = tester.widget<CompanionIllustration>(
          find.byKey(const ValueKey<String>('pacing_eye_rest_companion')),
        );
        expect(companion.expression, CompanionExpression.restStretch);
        expect(
          voice.spokenScripts.any(
            (s) => s.text.contains('20 分钟') && s.text.contains('20 秒'),
          ),
          isTrue,
        );

        // Kid-safe >= 56dp targets verified.
        expect(
          tester
              .getSize(
                find.byKey(const ValueKey<String>('pacing_eye_rest_start_btn')),
              )
              .height,
          greaterThanOrEqualTo(56),
        );
        expect(
          tester
              .getSize(
                find.byKey(
                  const ValueKey<String>('pacing_eye_rest_complete_btn'),
                ),
              )
              .height,
          greaterThanOrEqualTo(56),
        );

        // Start guided 20s countdown and tick 6s.
        await tester.tap(
          find.byKey(const ValueKey<String>('pacing_eye_rest_start_btn')),
        );
        await tester.pumpAndSettle();
        container.read(pacingNotifierProvider.notifier).tick(elapsedSeconds: 6);
        await tester.pumpAndSettle();
        expect(find.textContaining('还剩 14 秒'), findsOneWidget);

        // Tap completion button to resume adventure.
        await tester.tap(
          find.byKey(const ValueKey<String>('pacing_eye_rest_complete_btn')),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey<String>('pacing_eye_rest_overlay')),
          findsNothing,
        );
        final pacingAfter = container.read(pacingNotifierProvider);
        expect(pacingAfter?.phase, PacingPhase.active);
        expect(pacingAfter?.continuousSec, 0);
        expect(pacingAfter?.eyeRestBreaksTaken, 1);

        // Verify persisted to daily_pacing_states.
        final persisted = await storage.streakPacing.getDailyPacingState(
          'profile_primary',
          pacingAfter!.dateKey,
        );
        expect(persisted?.eyeRestBreaksTaken, 1);
        expect(persisted?.continuousSec, 0);
      },
    );

    testWidgets(
      'parent math gate skips eye-rest overlay (rejecting wrong answer and refreshing prompt) without leaving session token',
      (tester) async {
        setTabletViewport(tester, size: const Size(1024, 600));
        final storage = createMemoryDriftBundle();
        final voice = RecordingAudioVoiceService();
        addTearDown(storage.close);

        await seedCompletedOnboardingProfile(storage, nickname: '小星');

        late ProviderContainer container;
        await tester.pumpWidget(
          ProviderScope(
            overrides: <Override>[
              ...buildTestOverrides(storage: storage, voiceService: voice),
              parentGateServiceProvider.overrideWithValue(
                ParentGateService(random: Random(7)),
              ),
            ],
            child: Consumer(
              builder: (context, ref, _) {
                container = ProviderScope.containerOf(context, listen: false);
                return MaterialApp(
                  theme: buildStudyBuddyTheme(),
                  home: const PacingGuardOverlay(
                    enablePeriodicTimer: false,
                    child: Scaffold(body: Center(child: Text('森林探索'))),
                  ),
                );
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        container.read(pacingNotifierProvider.notifier).tick(elapsedSeconds: 1200);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('pacing_eye_rest_overlay')),
          findsOneWidget,
        );

        // Open Parent Gate skip dialog.
        await tester.tap(
          find.byKey(const ValueKey<String>('pacing_eye_rest_parent_skip_btn')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('parent_gate_dialog')),
          findsOneWidget,
        );

        final firstPrompt = tester
            .widget<Text>(
              find.byKey(const ValueKey<String>('parent_gate_math_prompt')),
            )
            .data!;
        final wrongAnswer = _solveMathPrompt(firstPrompt) + 5;

        await _tapKeypadNumber(tester, '$wrongAnswer');
        await tester.tap(
          find.byKey(const ValueKey<String>('parent_gate_math_submit_btn')),
        );
        await tester.pumpAndSettle();

        // Wrong answer shows gentle error, stays open, and refreshes math prompt.
        expect(
          find.byKey(const ValueKey<String>('parent_gate_error_text')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('parent_gate_dialog')),
          findsOneWidget,
        );

        final secondPrompt = tester
            .widget<Text>(
              find.byKey(const ValueKey<String>('parent_gate_math_prompt')),
            )
            .data!;
        expect(secondPrompt, isNot(firstPrompt));
        final rightAnswer = _solveMathPrompt(secondPrompt);

        await _tapKeypadNumber(tester, '$rightAnswer');
        await tester.tap(
          find.byKey(const ValueKey<String>('parent_gate_math_submit_btn')),
        );
        await tester.pumpAndSettle();

        // Overlay dismissed, break count stays 0, and no lingering session token.
        expect(
          find.byKey(const ValueKey<String>('pacing_eye_rest_overlay')),
          findsNothing,
        );
        final pacingAfter = container.read(pacingNotifierProvider);
        expect(pacingAfter?.phase, PacingPhase.active);
        expect(pacingAfter?.continuousSec, 0);
        expect(pacingAfter?.eyeRestBreaksTaken, 0);
        expect(container.read(parentGateTokenProvider), isNull);
      },
    );

    testWidgets(
      'daily limit mid-stage shows non-blocking graceful banner until stage exit, then DailyCompletedScreen allows +15m parent extension even in MaterialApp.builder',
      (tester) async {
        setTabletViewport(tester, size: const Size(1024, 600));
        final storage = createMemoryDriftBundle();
        final voice = RecordingAudioVoiceService();
        addTearDown(storage.close);

        await seedCompletedOnboardingProfile(
          storage,
          nickname: '乐乐',
          companionId: 'cmp.momo_owl',
        );

        var stageTapCount = 0;
        late ProviderContainer container;

        await tester.pumpWidget(
          ProviderScope(
            overrides: <Override>[
              ...buildTestOverrides(storage: storage, voiceService: voice),
              parentGateServiceProvider.overrideWithValue(
                ParentGateService(random: Random(19)),
              ),
            ],
            child: Consumer(
              builder: (context, ref, _) {
                container = ProviderScope.containerOf(context, listen: false);
                return MaterialApp(
                  theme: buildStudyBuddyTheme(),
                  // Mount inside MaterialApp.builder (above Navigator) to match
                  // real StudyBuddyApp top-level mounting!
                  builder: (context, child) => PacingGuardOverlay(
                    enablePeriodicTimer: false,
                    child: child ?? const SizedBox.shrink(),
                  ),
                  home: Scaffold(
                    body: Center(
                      child: ElevatedButton(
                        key: const ValueKey<String>('stage_answer_btn'),
                        onPressed: () => stageTapCount += 1,
                        child: const Text('继续作答本关最后一题'),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Enter active stage and hit 40-minute daily cap mid-stage.
        container
            .read(pacingNotifierProvider.notifier)
            .setInActivePlaySession(true);
        container
            .read(pacingNotifierProvider.notifier)
            .tick(elapsedSeconds: 2400);
        await tester.pumpAndSettle();

        // Graceful banner visible, DailyCompletedScreen NOT blocking the child!
        expect(
          find.byKey(const ValueKey<String>('pacing_graceful_finish_banner')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('daily_completed_screen')),
          findsNothing,
        );

        // Child can still tap & finish the current stage unobstructed.
        await tester.tap(find.byKey(const ValueKey<String>('stage_answer_btn')));
        await tester.pump();
        expect(stageTapCount, 1);

        // Child claims rewards and exits the stage -> DailyCompletedScreen appears.
        container
            .read(pacingNotifierProvider.notifier)
            .setInActivePlaySession(false);
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey<String>('daily_completed_screen')),
          findsOneWidget,
        );
        expect(find.textContaining('今日累计学习 40 分钟'), findsOneWidget);
        expect(
          voice.spokenScripts.any((s) => s.text.contains('今日冒险圆满结束啦')),
          isTrue,
        );
        final goodnightCompanion = tester.widget<CompanionIllustration>(
          find.byKey(const ValueKey<String>('daily_completed_companion')),
        );
        expect(goodnightCompanion.expression, CompanionExpression.restStretch);
        expect(goodnightCompanion.companionId, 'cmp.momo_owl');

        // Parent taps subtle extension button -> inline ParentGateDialog works
        // smoothly even inside MaterialApp.builder above Navigator!
        final extendBtn = find.byKey(
          const ValueKey<String>('daily_completed_parent_extend_btn'),
        );
        expect(tester.getSize(extendBtn).height, greaterThanOrEqualTo(56));
        await tester.tap(extendBtn);
        await tester.pumpAndSettle();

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
        await _tapKeypadNumber(tester, '$answer');
        await tester.tap(
          find.byKey(const ValueKey<String>('parent_gate_math_submit_btn')),
        );
        await tester.pumpAndSettle();

        // Extended by +15 minutes -> DailyCompletedScreen closes & play resumes!
        expect(
          find.byKey(const ValueKey<String>('daily_completed_screen')),
          findsNothing,
        );
        final extendedState = container.read(pacingNotifierProvider);
        expect(extendedState?.phase, PacingPhase.active);
        expect(extendedState?.extraGrantedMinutes, 15);
        expect(extendedState?.effectiveDailyLimitSec, 55 * 60);

        final persisted = await storage.streakPacing.getDailyPacingState(
          'profile_primary',
          extendedState!.dateKey,
        );
        expect(persisted?.extraGrantedMinutes, 15);
      },
    );

    testWidgets(
      'pauses and persists pacing counters when app moves to background and resumes cleanly',
      (tester) async {
        setTabletViewport(tester, size: const Size(1280, 800));
        final storage = createMemoryDriftBundle();
        final voice = RecordingAudioVoiceService();
        addTearDown(storage.close);

        await seedCompletedOnboardingProfile(storage, nickname: '奇奇');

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
                  home: const PacingGuardOverlay(
                    enablePeriodicTimer: false,
                    child: Scaffold(body: Center(child: Text('冒险主页'))),
                  ),
                );
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        container.read(pacingNotifierProvider.notifier).tick(elapsedSeconds: 180);
        await tester.pumpAndSettle();

        // Background the app -> pauses timer and persists to SQLite.
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
        await tester.pumpAndSettle();

        expect(container.read(pacingNotifierProvider)?.isPaused, isTrue);
        container.read(pacingNotifierProvider.notifier).tick(elapsedSeconds: 90);
        await tester.pumpAndSettle();
        // Ticks while paused are ignored.
        expect(container.read(pacingNotifierProvider)?.accumulatedSec, 180);

        final dateKey = container.read(pacingNotifierProvider)!.dateKey;
        final persisted = await storage.streakPacing.getDailyPacingState(
          'profile_primary',
          dateKey,
        );
        expect(persisted?.accumulatedSec, 180);

        // Resume foreground -> ticking resumes.
        tester.binding
            .handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        await tester.pumpAndSettle();
        expect(container.read(pacingNotifierProvider)?.isPaused, isFalse);

        container.read(pacingNotifierProvider.notifier).tick(elapsedSeconds: 30);
        await tester.pumpAndSettle();
        expect(container.read(pacingNotifierProvider)?.accumulatedSec, 210);
      },
    );
  });
}
