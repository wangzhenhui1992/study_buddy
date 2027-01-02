import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:study_buddy/app.dart';
import 'package:study_buddy/app_router.dart';
import 'package:study_buddy/data/audio/audio_voice_impl.dart';
import 'package:study_buddy/data/audio/audio_voice_service.dart';
import 'package:study_buddy/features/providers/providers.dart';

import 'test_harness.dart';

class _DeviceSpeech implements OfflineTtsDriver {
  bool fail = true;
  int attempts = 0;
  Completer<void>? pending;

  @override
  Future<void> speak({
    required String text,
    required String language,
    required double speechRate,
  }) async {
    attempts++;
    if (fail) throw StateError('Private device log');
    await pending?.future;
  }

  @override
  Future<void> stop() async {}
}

Finder _key(String id) => find.byKey(ValueKey(id));

Future<void> _tap(WidgetTester tester, String id) async {
  expect(_key(id).hitTestable(), findsOneWidget, reason: id);
  await tester.tap(_key(id));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 330));
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull, reason: id);
}

Future<ProviderContainer> _setup(
  WidgetTester tester,
  AudioVoiceService service,
) async {
  setTabletViewport(tester, size: const Size(1024, 600));
  final storage = createMemoryDriftBundle();
  addTearDown(storage.close);
  await seedCompletedOnboardingProfile(storage, voiceAutoPlay: false);
  final container = ProviderContainer(
    overrides: buildTestOverrides(storage: storage, voiceService: service),
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: const StudyBuddyApp(),
    ),
  );
  await tester.pumpAndSettle();
  await _tap(tester, 'map_node_dng.g1s1.math.u01_forest_bridge');
  return container;
}

void main() {
  testWidgets(
    'auto off still permits story, question, preview and homework replay',
    (tester) async {
      final voice = RecordingAudioVoiceService();
      final c = await _setup(tester, voice);
      expect(c.read(parentSettingsProvider)!.voiceAutoPlay, isFalse);
      expect(voice.spokenScripts, isEmpty);
      await _tap(tester, 'story_replay_voice_btn');
      expect(voice.spokenScripts, hasLength(1));
      await _tap(tester, 'story_choice_ch_ready_calm');
      await _tap(tester, 'story_continue_btn');
      expect(voice.spokenScripts, hasLength(1));
      await _tap(tester, 'bridge_prompt_voice_btn');
      await _tap(tester, 'bridge_prompt_voice_btn');
      expect(voice.spokenScripts, hasLength(3));
      expect(voice.spokenScripts[1].text, voice.spokenScripts.last.text);
      await _tap(tester, 'fill_tile_q.g1s1.math.u01_kp01_001_T4');
      await _tap(tester, 'fill_blank_submit_btn_q.g1s1.math.u01_kp01_001');
      await _tap(tester, 'bridge_next_question_btn');
      expect(voice.spokenScripts, hasLength(3));
      final guide = c
          .read(gameSessionControllerProvider)
          .requireValue
          .availableMaterials
          .first;
      final router = c.read(appRouterProvider);
      router.go('/preview/${guide.materialId}');
      await tester.pumpAndSettle();
      expect(voice.spokenScripts, hasLength(3));
      await _tap(tester, 'preview_slide_voice_btn');
      expect(
        voice.spokenScripts.last.text,
        guide.slides.first.voiceScript.text,
      );
      router.go(AppRoutes.homework);
      await tester.pumpAndSettle();
      expect(voice.spokenScripts, hasLength(4));
      await _tap(tester, 'homework_prompt_voice_btn');
      expect(voice.spokenScripts, hasLength(5));
    },
  );

  testWidgets(
    'real failure is brief and non-blocking, success and cancellation clear it',
    (tester) async {
      final speech = _DeviceSpeech();
      final voice = AudioVoiceImpl(ttsDriver: speech);
      addTearDown(voice.dispose);
      final c = await _setup(tester, voice);
      final notice = _key('voice_unavailable_notice');
      expect(speech.attempts, 0);
      await _tap(tester, 'story_replay_voice_btn');
      expect(notice, findsOneWidget);
      expect(find.textContaining('device log'), findsNothing);
      expect(tester.widget<IgnorePointer>(notice).ignoring, isTrue);
      await _tap(tester, 'story_replay_voice_btn');
      expect(notice, findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      expect(notice, findsNothing);
      await _tap(tester, 'story_replay_voice_btn');
      expect(notice, findsOneWidget);
      speech.fail = false;
      await _tap(tester, 'story_replay_voice_btn');
      expect(speech.attempts, 4);
      expect(notice, findsNothing);
      speech.pending = Completer<void>();
      await _tap(tester, 'story_replay_voice_btn');
      expect(voice.isSpeaking, isTrue);
      c.read(appRouterProvider).go(AppRoutes.island);
      await tester.pumpAndSettle();
      expect(voice.isSpeaking, isFalse);
      speech.pending!.completeError(StateError('Late failure'));
      await tester.pump();
      expect(notice, findsNothing);
      expect(voice.currentBgmVolume, 1);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'backgrounding during speech stops playback without reporting an error',
    (tester) async {
      final speech = _DeviceSpeech()
        ..fail = false
        ..pending = Completer<void>();
      final voice = AudioVoiceImpl(ttsDriver: speech);
      addTearDown(voice.dispose);
      await _setup(tester, voice);
      await _tap(tester, 'story_replay_voice_btn');
      expect(voice.isSpeaking, isTrue);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      await tester.pump();
      expect(voice.isSpeaking, isFalse);
      speech.pending!.complete();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(_key('voice_unavailable_notice'), findsNothing);
      expect(speech.attempts, 1);
    },
  );
}
