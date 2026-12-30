import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:study_buddy/app.dart';
import 'package:study_buddy/data/audio/audio_voice_service.dart';

import 'test_harness.dart';

void main() {
  group('Task 5.4 - Secret Treehouse Companion Petting & Storybook Gallery', () {
    testWidgets(
      'tapping >=72dp companion triggers pet_tap bubble + voice, and storybook gallery replays collected page offline',
      (tester) async {
        setTabletViewport(tester, size: const Size(1024, 600));
        final storage = createMemoryDriftBundle();
        final voice = RecordingAudioVoiceService();
        addTearDown(storage.close);

        await seedCompletedOnboardingProfile(
          storage,
          nickname: '朵朵',
          companionId: 'cmp.mili_fox',
          bondPoints: 15,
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

        // Enter Secret Treehouse from Island Map HUD
        await tester.tap(
          find.byKey(const ValueKey<String>('island_treehouse_btn')),
        );
        await tester.pumpAndSettle();

        expect(find.text('秘密树屋'), findsOneWidget);
        expect(find.text('冒险故事绘本'), findsOneWidget);
        expect(find.text('已收藏 1 页'), findsOneWidget);

        // Verify companion tap area >= 72dp x 72dp
        final petArea =
            find.byKey(const ValueKey<String>('treehouse_companion_tap_area'));
        final petSize = tester.getSize(petArea);
        expect(petSize.width, greaterThanOrEqualTo(72));
        expect(petSize.height, greaterThanOrEqualTo(72));

        // Tap companion -> displays pet_interactions.pet_tap text and plays voice
        await tester.tap(petArea);
        await tester.pumpAndSettle();

        expect(
          find.textContaining('摸摸头好舒服呀'),
          findsOneWidget,
        );
        expect(
          voice.spokenScripts.any((s) => s.text.contains('摸摸头好舒服呀')),
          isTrue,
        );

        // Collected storybook page appears in gallery & speaker button replays voice
        expect(find.textContaining('初遇小狐狸米粒'), findsOneWidget);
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

        // Tapping card opens enlarged picture-book viewer dialog
        await tester.tap(
          find.byKey(
            const ValueKey<String>(
              'treehouse_storybook_card_pg.g1s1.acorn_arrival',
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('合上绘本'), findsOneWidget);
      },
    );
  });
}
