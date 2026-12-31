import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:study_buddy/app.dart';
import 'package:study_buddy/data/audio/audio_voice_service.dart';

import 'test_harness.dart';

void main() {
  group('Task 5.2 - Zero-account Onboarding & GoRouter boot guard', () {
    testWidgets('grades stay visible above Android system bars', (tester) async {
      setTabletViewport(tester, size: const Size(1024, 528));
      final storage = createMemoryDriftBundle();
      addTearDown(storage.close);
      await tester.pumpWidget(ProviderScope(
        overrides: buildTestOverrides(
          storage: storage,
          voiceService: RecordingAudioVoiceService(),
        ),
        child: const StudyBuddyApp(),
      ));
      await tester.pumpAndSettle();
      for (var grade = 1; grade <= 5; grade++) {
        final option = find.byKey(ValueKey('onboarding_grade_$grade'));
        expect(option.hitTestable(), findsOneWidget);
        expect(tester.getBottomRight(option).dy, lessThan(528));
        expect(tester.getSize(option).shortestSide, greaterThanOrEqualTo(56));
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'first launch on 1024x600 routes to onboarding with >=56dp buttons, creates profile, and enters opening story',
      (tester) async {
        setTabletViewport(tester, size: const Size(1024, 600));
        final storage = createMemoryDriftBundle();
        final voice = RecordingAudioVoiceService();
        addTearDown(storage.close);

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

        // Zero-account check: directly on onboarding, zero phone/email/password/login words
        expect(find.text('1. 给自己取个冒险昵称'), findsOneWidget);
        expect(find.textContaining('手机号'), findsNothing);
        expect(find.textContaining('密码'), findsNothing);
        expect(find.textContaining('登录'), findsNothing);

        // Starter companions dynamically loaded from starter pack
        expect(find.byKey(const ValueKey<String>('onboarding_companion_cmp.mili_fox')), findsOneWidget);
        expect(find.byKey(const ValueKey<String>('onboarding_companion_cmp.momo_owl')), findsOneWidget);
        expect(find.byKey(const ValueKey<String>('onboarding_companion_cmp.paopao_dolphin')), findsOneWidget);

        // Assert child-safe >= 56dp button heights
        final startBtnFinder =
            find.byKey(const ValueKey<String>('onboarding_start_adventure_btn'));
        expect(tester.getSize(startBtnFinder).height, greaterThanOrEqualTo(56));

        final presetFinder =
            find.byKey(const ValueKey<String>('preset_nickname_星光小果'));
        expect(tester.getSize(presetFinder).height, greaterThanOrEqualTo(56));

        final grade1Finder =
            find.byKey(const ValueKey<String>('onboarding_grade_1'));
        expect(tester.getSize(grade1Finder).height, greaterThanOrEqualTo(56));

        // Select preset nickname, grade 1, companion Mili Fox, then start adventure
        await tester.tap(presetFinder);
        await tester.pumpAndSettle();

        await tester.tap(grade1Finder);
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const ValueKey<String>('onboarding_companion_cmp.mili_fox')),
        );
        await tester.pumpAndSettle();
        expect(voice.spokenScripts, isNotEmpty);

        await tester.tap(startBtnFinder);
        await tester.pumpAndSettle();

        // Profile persisted locally with Lv.1, 0 XP, 0 stardust, grade 1, onboarding_completed=false
        final savedProfile = await storage.profiles.getPrimaryProfile();
        expect(savedProfile, isNotNull);
        expect(savedProfile!.nickname, '星光小果');
        expect(savedProfile.grade, 1);
        expect(savedProfile.level, 1);
        expect(savedProfile.xp, 0);
        expect(savedProfile.stardust, 0);
        expect(savedProfile.activeCompanionId, 'cmp.mili_fox');
        expect(savedProfile.onboardingCompleted, isFalse);

        // Automatically routed into opening 60s story theater
        expect(find.text('你好！橡果森林岛'), findsOneWidget);
      },
    );

    testWidgets(
      'existing profile with completed onboarding skips onboarding and opens island map directly',
      (tester) async {
        setTabletViewport(tester, size: const Size(1280, 800));
        final storage = createMemoryDriftBundle();
        final voice = RecordingAudioVoiceService();
        addTearDown(storage.close);

        await seedCompletedOnboardingProfile(
          storage,
          nickname: '小星',
          stardust: 30,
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

        expect(find.text('小星'), findsOneWidget);
        expect(find.text('橡果森林岛'), findsOneWidget);
        expect(find.text('1. 给自己取个冒险昵称'), findsNothing);
      },
    );
  });
}
