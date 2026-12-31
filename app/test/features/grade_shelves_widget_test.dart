import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:study_buddy/data/audio/audio_voice_service.dart';
import 'package:study_buddy/features/homework_lab/homework_lab.dart';
import 'package:study_buddy/features/literacy_explore/literacy_explore.dart';
import 'package:study_buddy/features/mistake_station/mistake_station.dart';
import 'package:study_buddy/features/play_session/play_session.dart';
import 'package:study_buddy/features/preview_guide/preview_guide.dart';
import 'package:study_buddy/features/providers/providers.dart';
import 'package:study_buddy/features/shared/theme/theme.dart';
import 'package:study_buddy/features/video_theater/video_theater.dart';

import 'test_harness.dart';

void main() {
  testWidgets(
    'shelves and empty review warmups never default to another grade',
    (t) async {
      setTabletViewport(t, size: const Size(1024, 528));
      final db = createMemoryDriftBundle();
      addTearDown(db.close);
      await seedCompletedOnboardingProfile(db, grade: 3);
      final providers = ProviderContainer(
        overrides: buildTestOverrides(
          storage: db,
          voiceService: RecordingAudioVoiceService(),
        ),
      );
      addTearDown(providers.dispose);
      final game = await providers.read(gameSessionControllerProvider.future);
      final controller = providers.read(gameSessionControllerProvider.notifier);
      final guide = game.availableMaterials.first;
      final literacy = game.availableMaterials.firstWhere(
        (m) => m.subject == 'literacy',
      );
      final video = game.playableVideos.first;
      Finder key(String id) => find.byKey(ValueKey(id));
      final cases = [
        (
          const PreviewGuideHubScreen(),
          key('preview_material_card_${guide.materialId}'),
        ),
        (const VideoTheaterHubScreen(), key('video_card_${video.videoId}')),
        (const HomeworkLabScreen(), find.byType(QuestionInteractionPanel)),
        (
          const LiteracyExploreScreen(),
          key('literacy_material_${literacy.materialId}'),
        ),
        (const MistakeStationScreen(), key('mistake_empty_warmup_btn')),
        (
          const PlaySessionScreen(isAllMistakesStation: true),
          key('mist_cleared_warmup_btn'),
        ),
      ];
      // Exercise each shelf independently of the router's grade redirect.
      for (final visit in [false, true]) {
        if (visit) {
          await controller.selectIsland(game.allIslands.single.islandId);
        }
        for (final (screen, activity) in cases) {
          await t.pumpWidget(
            UncontrolledProviderScope(
              container: providers,
              child: MaterialApp(theme: buildStudyBuddyTheme(), home: screen),
            ),
          );
          await t.pumpAndSettle();
          expect(t.takeException(), isNull);
          expect(
            activity,
            visit ? findsOneWidget : findsNothing,
            reason: '${screen.runtimeType}, explicit visit: $visit',
          );
        }
      }
    },
  );
}
