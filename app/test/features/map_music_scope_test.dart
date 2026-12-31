import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:study_buddy/app.dart';
import 'package:study_buddy/app_router.dart';
import 'package:study_buddy/data/audio/audio_voice_service.dart';
import 'package:study_buddy/features/providers/providers.dart';

import '../data/fake_map_music_driver.dart';
import 'test_harness.dart';

Finder _key(String name) => find.byKey(ValueKey(name));

Future<ProviderContainer> _open(
  WidgetTester tester,
  List<FakeMapMusicDriver> loops, {
  bool waitForGesture = false,
}) async {
  setTabletViewport(tester, size: const Size(1024, 600));
  final db = createMemoryDriftBundle();
  addTearDown(db.close);
  await seedCompletedOnboardingProfile(db);
  final container = ProviderContainer(
    overrides: buildTestOverrides(
      storage: db,
      voiceService: RecordingAudioVoiceService(),
      waitForMusicGesture: waitForGesture,
      createMusicDriver: () {
        final player = FakeMapMusicDriver();
        loops.add(player);
        return player;
      },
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
  expect(_key('island_parent_gate_btn'), findsOneWidget);
  return container;
}

void main() {
  testWidgets(
    'gesture unlocks one loop, the parent gate pauses it, leaving releases it',
    (tester) async {
      final players = <FakeMapMusicDriver>[];
      final app = await _open(tester, players, waitForGesture: true);
      expect(players, isEmpty);
      await tester.tap(_key('island_hud_hero_avatar'));
      await tester.pumpAndSettle();
      final music = players.single;
      expect(music.playing, isTrue);
      final gate = _key('island_parent_gate_btn');
      final gesture = await tester.startGesture(tester.getCenter(gate));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 2100));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(music.stopped, isTrue);
      await tester.tap(_key('parent_gate_cancel_btn'));
      await tester.pumpAndSettle();
      expect(music.playing, isTrue);
      expect(music.starts, 2);
      final router = app.read(appRouterProvider);
      router.go(AppRoutes.videos);
      await tester.pumpAndSettle();
      expect(music.playing, isFalse);
      expect(music.disposals, 1);
      expect(players, hasLength(1));
      router.go(AppRoutes.island);
      await tester.pumpAndSettle();
      expect(players, hasLength(2));
      expect(players.last.playing, isTrue);
      expect(players.last.starts, 1);
    },
  );

  testWidgets(
    'background, eye breaks and daily completion silence the map and respect mute on return',
    (tester) async {
      final players = <FakeMapMusicDriver>[];
      final app = await _open(tester, players);
      final music = players.single;
      final ducking = app.read(audioDuckingControllerProvider);
      final pacing = app.read(pacingNotifierProvider.notifier);
      expect(music.playing, isTrue);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pumpAndSettle();
      expect(music.stopped, isTrue);
      ducking.setBgmEnabled(false);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(music.stopped, isTrue);
      ducking.setBgmEnabled(true);
      await tester.pumpAndSettle();
      expect(music.playing, isTrue);
      pacing.tick(elapsedSeconds: 1200);
      await tester.pumpAndSettle();
      expect(music.stopped, isTrue);
      await tester.tap(_key('pacing_eye_rest_complete_btn'));
      await tester.pumpAndSettle();
      expect(music.playing, isTrue);
      pacing.tick(elapsedSeconds: 1200);
      await tester.pumpAndSettle();
      expect(_key('daily_completed_screen'), findsOneWidget);
      expect(music.stopped, isTrue);
      expect(players, hasLength(1));
    },
  );
}
