import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:study_buddy/app.dart';
import 'package:study_buddy/data/audio/audio_voice_service.dart';

import 'test_harness.dart';

void main() {
  group('Task 6.1 - Acorn Forest Island 2D Fog-of-War Map', () {
    for (final viewport in <Size>[
      const Size(1024, 600),
      const Size(1280, 800),
    ]) {
      testWidgets(
        'renders all 4 pack map nodes with >=56dp targets and zero overflow at ${viewport.width.toInt()}x${viewport.height.toInt()}',
        (tester) async {
          setTabletViewport(tester, size: viewport);
          final storage = createMemoryDriftBundle();
          final voice = RecordingAudioVoiceService();
          addTearDown(storage.close);

          await seedCompletedOnboardingProfile(
            storage,
            nickname: '果果',
            stardust: 25,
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

          // Top HUD bar & island title rendered from pack
          expect(find.text('果果'), findsOneWidget);
          expect(find.text('星尘 25'), findsOneWidget);
          expect(find.text('橡果森林岛'), findsOneWidget);

          // All 4 declarative map nodes rendered from g1s1-starter-dungeons.json
          const nodeIds = <String>[
            'dng.g1s1.math.u01_forest_bridge',
            'dng.g1s1.math.u01_pinecone_boss',
            'dng.g1s1.math.u01_mistake_mist',
            'dng.g1s1.literacy.u01_green_island',
          ];
          for (final id in nodeIds) {
            final nodeFinder = find.byKey(ValueKey<String>('map_node_$id'));
            expect(nodeFinder, findsOneWidget);
            final size = tester.getSize(nodeFinder);
            expect(size.width, greaterThanOrEqualTo(56));
            expect(size.height, greaterThanOrEqualTo(56));
          }

          // Forest bridge is open & playable; Pinecone boss is locked behind fog
          expect(find.text('可挑战'), findsOneWidget);
          expect(find.text('待解锁'), findsOneWidget);
          expect(
            find.byKey(
              const ValueKey<String>(
                'map_fog_dng.g1s1.math.u01_pinecone_boss',
              ),
            ),
            findsOneWidget,
          );
        },
      );
    }

    testWidgets(
      'tapping locked boss shows locked notice and tapping M2 node shows data-driven companion teaser with voice',
      (tester) async {
        setTabletViewport(tester, size: const Size(1024, 600));
        final storage = createMemoryDriftBundle();
        final voice = RecordingAudioVoiceService();
        addTearDown(storage.close);

        await seedCompletedOnboardingProfile(storage);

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

        // 1. Tap locked boss node -> gentle locked notice
        await tester.tap(
          find.byKey(
            const ValueKey<String>('map_node_dng.g1s1.math.u01_pinecone_boss'),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('map_locked_dialog')),
          findsOneWidget,
        );
        expect(voice.spokenScripts, isNotEmpty);

        await tester.tap(
          find.byKey(const ValueKey<String>('map_dialog_close_btn')),
        );
        await tester.pumpAndSettle();

        // 2. Tap M2 upcoming mode node (bubble_sorting) -> gentle teaser with dynamic CTA
        final spokenBeforeTeaser = voice.spokenScripts.length;
        await tester.tap(
          find.byKey(
            const ValueKey<String>(
              'map_node_dng.g1s1.literacy.u01_green_island',
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('map_teaser_dialog')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('map_teaser_go_playable_btn')),
          findsOneWidget,
        );
        expect(find.text('去森林数字桥'), findsOneWidget);
        expect(voice.spokenScripts.length, greaterThan(spokenBeforeTeaser));
      },
    );
  });
}
