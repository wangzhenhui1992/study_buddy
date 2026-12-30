import 'dart:math';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:study_buddy/data/audio/audio_voice_impl.dart';
import 'package:study_buddy/data/audio/audio_voice_service.dart';
import 'package:study_buddy/data/db/app_database.dart';
import 'package:study_buddy/data/db/drift_repositories.dart';
import 'package:study_buddy/domain/pack_models/pack_models.dart';
import 'package:study_buddy/features/providers/providers.dart';

class _StubAssetAudioDriver implements LocalAssetAudioDriver {
  final List<String> playedPaths = <String>[];
  bool shouldThrowOnPlay = false;
  bool shouldThrowOnStop = false;
  int stopCount = 0;
  bool disposed = false;

  @override
  Future<void> playAsset(String assetPath) async {
    if (shouldThrowOnPlay) {
      throw StateError('Simulated asset audio error');
    }
    playedPaths.add(assetPath);
  }

  @override
  Future<void> stop() async {
    stopCount += 1;
    if (shouldThrowOnStop) {
      throw StateError('Simulated audio stop error');
    }
  }

  @override
  Future<void> dispose() async {
    disposed = true;
  }
}

class _StubTtsDriver implements OfflineTtsDriver {
  final List<({String text, String language, double speechRate})> calls =
      <({String text, String language, double speechRate})>[];
  bool shouldThrow = false;
  int stopCount = 0;

  @override
  Future<void> speak({
    required String text,
    required String language,
    required double speechRate,
  }) async {
    if (shouldThrow) {
      throw StateError('MissingPluginException: TTS engine unavailable');
    }
    calls.add((text: text, language: language, speechRate: speechRate));
  }

  @override
  Future<void> stop() async {
    stopCount += 1;
    if (shouldThrow) {
      throw StateError('TTS stop unavailable');
    }
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AudioVoiceImpl dual-track offline audio', () {
    test('plays bundled offline audio first when audio_status == ready and exists',
        () async {
      final assetDriver = _StubAssetAudioDriver();
      final ttsDriver = _StubTtsDriver();
      final service = AudioVoiceImpl(
        assetDriver: assetDriver,
        ttsDriver: ttsDriver,
        assetExists: (path) async => true,
      );

      const script = VoiceScript(
        text: 'Good morning!',
        locale: 'en-US',
        speed: 'slow',
        audioPath: 'assets/audio/en_g1s1_u01_good_morning.mp3',
        audioStatus: 'ready',
      );

      final result = await service.speak(script);
      expect(result.channel, VoicePlaybackChannel.assetAudio);
      expect(
        assetDriver.playedPaths,
        <String>[
          'assets/packs/sh-2026-g1s1-starter/assets/audio/en_g1s1_u01_good_morning.mp3',
        ],
      );
      expect(ttsDriver.calls, isEmpty);
      expect(service.isSpeaking, isFalse);

      await service.dispose();
      expect(assetDriver.disposed, isTrue);
    });

    test('falls back to offline TTS when status is planned/tts_only or asset missing',
        () async {
      final assetDriver = _StubAssetAudioDriver();
      final ttsDriver = _StubTtsDriver();
      final service = AudioVoiceImpl(
        assetDriver: assetDriver,
        ttsDriver: ttsDriver,
        assetExists: (path) async => false,
      );

      const plannedScript = VoiceScript(
        text: 'Good morning!',
        locale: 'en-US',
        speed: 'slow',
        audioPath: 'assets/audio/en_g1s1_u01_good_morning.mp3',
        audioStatus: 'planned',
      );
      final res1 = await service.speak(plannedScript);
      expect(res1.channel, VoicePlaybackChannel.tts);
      expect(assetDriver.playedPaths, isEmpty);
      expect(ttsDriver.calls, hasLength(1));
      expect(ttsDriver.calls.first.language, 'en-US');
      expect(ttsDriver.calls.first.speechRate, closeTo(0.42, 0.001));

      // Ready status whose asset fails to load also falls back to TTS cleanly.
      assetDriver.shouldThrowOnPlay = true;
      const readyButBroken = VoiceScript(
        text: '你好小冒险家！',
        locale: 'zh-en',
        speed: 'normal',
        audioPath: 'assets/audio/missing.mp3',
        audioStatus: 'ready',
      );
      final service2 = AudioVoiceImpl(
        assetDriver: assetDriver,
        ttsDriver: ttsDriver,
        assetExists: (path) async => true,
      );
      final res2 = await service2.speak(readyButBroken);
      expect(res2.channel, VoicePlaybackChannel.tts);
      expect(ttsDriver.calls, hasLength(2));
      expect(ttsDriver.calls.last.language, 'zh-CN');
      expect(ttsDriver.calls.last.speechRate, closeTo(0.50, 0.001));
    });

    test('degrades safely to silentFallback when TTS and audio drivers throw',
        () async {
      final assetDriver = _StubAssetAudioDriver()
        ..shouldThrowOnPlay = true
        ..shouldThrowOnStop = true;
      final ttsDriver = _StubTtsDriver()..shouldThrow = true;

      final service = AudioVoiceImpl(
        assetDriver: assetDriver,
        ttsDriver: ttsDriver,
        assetExists: (path) async => true,
      );

      const script = VoiceScript(
        text: '别着急，再试一次哦！',
        locale: 'zh-CN',
        speed: 'slow',
        audioStatus: 'tts_only',
      );

      final result = await service.speak(script);
      expect(result.channel, VoicePlaybackChannel.silentFallback);
      expect(result.spokenText, '别着急，再试一次哦！');
      expect(result.errorMessage, isNotNull);
      expect(service.isSpeaking, isFalse);

      // stop() and dispose() never throw even when underlying plugins fail.
      await expectLater(service.stop(), completes);
      await expectLater(service.dispose(), completes);
    });
  });

  group('Riverpod GameSessionController integration', () {
    test('bootstraps pack, creates profile, completes opening story, and settles bridge dungeon',
        () async {
      final db = AppDatabase(NativeDatabase.memory());
      final bundle = DriftGameStorageBundle(db);
      var clockMs = 10000;

      final container = ProviderContainer(
        overrides: <Override>[
          storageBundleProvider.overrideWith((ref) async {
            ref.onDispose(() async => bundle.close());
            return bundle;
          }),
          audioVoiceServiceProvider
              .overrideWith((ref) => RecordingAudioVoiceService()),
          clockProvider.overrideWith((ref) => () => clockMs += 1000),
        ],
      );
      addTearDown(container.dispose);

      // 1) Bootstrap loads starter pack and finds no profile yet.
      final initialState =
          await container.read(gameSessionControllerProvider.future);
      expect(initialState.pack.packId, 'sh-2026-g1s1-starter');
      expect(initialState.hasProfile, isFalse);
      expect(await bundle.profiles.listInstalledPacks(), hasLength(1));

      // 2) Create profile with 米粒.
      final controller =
          container.read(gameSessionControllerProvider.notifier);
      await controller.createProfile(
        nickname: '星光小果',
        avatarId: 'av_sprout',
        grade: 1,
        companionId: 'cmp.mili_fox',
      );

      expect(container.read(profileStateProvider)?.nickname, '星光小果');
      expect(container.read(profileStateProvider)?.onboardingCompleted, isFalse);

      // 3) Complete opening story via StoryPlayerFsm.
      final storyFsm = container.read(storyPlayerFsmProvider);
      final openingStory = initialState.pack.onboardingStory()!;
      var storyState = storyFsm.start(openingStory);
      storyState = storyFsm.advance(storyState);
      storyState = storyFsm.selectChoice(storyState, 'ch_pat');
      storyState = storyFsm.advance(storyState);
      storyState = storyFsm.advance(storyState);

      final storyResult = await controller.completeStory(
        summary: storyState.completionSummary!,
      );
      expect(storyResult.unlockedPage?.pageId, 'pg.g1s1.acorn_arrival');
      expect(container.read(profileStateProvider)?.onboardingCompleted, isTrue);
      expect(container.read(activeCompanionStateProvider)?.bondPoints, 15);
      expect(container.read(collectedStorybookPagesProvider), hasLength(1));

      // 4) Clear forest bridge dungeon via PlaySessionFsm and persist atomically.
      final gameState = container.read(gameSessionControllerProvider).value!;
      final bridge =
          gameState.pack.dungeonsById['dng.g1s1.math.u01_forest_bridge']!;
      final questions = gameState.pack.questionsForDungeon(bridge.dungeonId);
      final playFsm = container.read(playSessionFsmProvider);

      var playState = playFsm.start(
        dungeon: bridge,
        questions: questions,
        previousClearCount: 0,
        activeCompanionHasMaterialBoost:
            gameState.activeCompanionHasMaterialBoost,
        startedAtMs: 5000,
      );
      playState = playFsm.submitAnswer(playState, const <String>['T4']);
      playState = playFsm.advanceAfterCorrect(
        playState,
        profileId: gameState.profile!.id,
        existingMasteryByKpId: gameState.kpMasteryById,
        nowMs: 15000,
      );
      playState = playFsm.submitAnswer(playState, 'B');
      playState = playFsm.advanceAfterCorrect(
        playState,
        profileId: gameState.profile!.id,
        existingMasteryByKpId: gameState.kpMasteryById,
        nowMs: 25000,
      );
      playState = playFsm.submitAnswer(playState, 'F');
      playState = playFsm.advanceAfterCorrect(
        playState,
        profileId: gameState.profile!.id,
        existingMasteryByKpId: gameState.kpMasteryById,
        nowMs: 35000,
        random: Random(99),
      );

      final settleResult = await controller.settleDungeonSession(
        dungeon: bridge,
        settlement: playState.settlement!,
      );
      expect(settleResult.settlement.starsEarned, 3);
      expect(
        settleResult.newlyUnlockedDungeonIds,
        contains('dng.g1s1.math.u01_pinecone_boss'),
      );

      final updated = container.read(gameSessionControllerProvider).value!;
      expect(updated.profile!.xp, 60);
      expect(updated.profile!.stardust, 20);
      expect(updated.activeCompanionState!.bondPoints, 25); // 15 + 10
      expect(
        updated.dungeonProgressById['dng.g1s1.math.u01_forest_bridge']!.bestStars,
        3,
      );
      expect(
        updated.unlockStatusFor('dng.g1s1.math.u01_pinecone_boss').isUnlocked,
        isTrue,
      );
      expect(
        updated.inventoryByRewardId['rew.mat.acorn_wood']!.quantity,
        greaterThanOrEqualTo(3),
      );
    });
  });
}
