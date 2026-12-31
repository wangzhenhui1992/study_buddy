import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:study_buddy/content_engine/content_engine.dart';
import 'package:study_buddy/data/audio/audio_ducking_controller.dart';
import 'package:study_buddy/data/audio/audio_voice_impl.dart';
import 'package:study_buddy/data/audio/audio_voice_service.dart';
import 'package:study_buddy/data/db/app_database.dart';
import 'package:study_buddy/data/db/drift_repositories.dart';
import 'package:study_buddy/domain/pack_models/pack_models.dart';
import 'package:study_buddy/features/providers/providers.dart';

class _OptionalAudioBundle extends CachingAssetBundle {
  final requests = <String>[];

  @override
  Future<ByteData> load(String key) async {
    requests.add(key);
    if (key != 'AssetManifest.bin') throw StateError('Unexpected read: $key');
    return const StandardMessageCodec().encodeMessage(
      {'tap.mp3': [{'asset': 'tap.mp3'}]},
    )!;
  }
}

class _StubAssetAudioDriver implements LocalAssetAudioDriver {
  final List<String> playedPaths = <String>[];
  final List<String> playedFilePaths = <String>[];
  bool shouldThrowOnPlay = false;
  bool shouldThrowOnPlayFile = false;
  bool shouldThrowOnStop = false;
  int stopCount = 0;
  bool disposed = false;
  void Function()? onBeforePlay;
  Completer<void>? pendingPlayCompleter;

  @override
  Future<void> playAsset(String assetPath) async {
    onBeforePlay?.call();
    if (shouldThrowOnPlay) {
      throw StateError('Simulated asset audio error');
    }
    playedPaths.add(assetPath);
    if (pendingPlayCompleter != null) {
      await pendingPlayCompleter!.future;
    }
  }

  @override
  Future<void> playFile(String filePath) async {
    onBeforePlay?.call();
    if (shouldThrowOnPlay || shouldThrowOnPlayFile) {
      throw StateError('Simulated local file audio error');
    }
    playedFilePaths.add(filePath);
    if (pendingPlayCompleter != null) {
      await pendingPlayCompleter!.future;
    }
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
  void Function()? onDuringSpeak;
  Completer<void>? pendingSpeakCompleter;

  @override
  Future<void> speak({
    required String text,
    required String language,
    required double speechRate,
  }) async {
    onDuringSpeak?.call();
    if (shouldThrow) {
      throw StateError('MissingPluginException: TTS engine unavailable');
    }
    calls.add((text: text, language: language, speechRate: speechRate));
    if (pendingSpeakCompleter != null) {
      await pendingSpeakCompleter!.future;
    }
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

  group('AudioDuckingController (pure Dart 1.0 <-> 0.25 + mute guard)', () {
    test('ducks BGM to 0.25 during voice and restores smoothly to 1.0 after', () {
      final volumeLog = <double>[];
      final ducking = AudioDuckingController(
        bgmEnabled: true,
        sfxEnabled: true,
        onBgmVolumeChanged: volumeLog.add,
      );

      expect(ducking.currentBgmVolume, closeTo(1.0, 0.001));
      expect(ducking.isDucked, isFalse);

      expect(ducking.beginVoice(), closeTo(0.25, 0.001));
      expect(ducking.isVoiceActive, isTrue);
      expect(ducking.isDucked, isTrue);

      // Nested voice clip keeps BGM ducked until both finish.
      expect(ducking.beginVoice(), closeTo(0.25, 0.001));
      expect(ducking.endVoice(), closeTo(0.25, 0.001));
      expect(ducking.isDucked, isTrue);

      expect(ducking.endVoice(), closeTo(1.0, 0.001));
      expect(ducking.isVoiceActive, isFalse);
      expect(ducking.isDucked, isFalse);
      expect(volumeLog, <double>[0.25, 1.0]);
    });

    test('keeps BGM strictly 0.0 when bgmEnabled == false and restores on exception in runWithVoiceDucking',
        () async {
      final ducking = AudioDuckingController(bgmEnabled: false);
      expect(ducking.currentBgmVolume, 0.0);
      expect(ducking.beginVoice(), 0.0);
      expect(ducking.isDucked, isFalse);
      expect(ducking.endVoice(), 0.0);

      // Re-enabling BGM restores 1.0 and recovers after error in runWithVoiceDucking.
      expect(ducking.setBgmEnabled(true), closeTo(1.0, 0.001));
      double? midVolume;
      await expectLater(
        ducking.runWithVoiceDucking(() async {
          midVolume = ducking.currentBgmVolume;
          throw StateError('playback boom');
        }),
        throwsStateError,
      );
      expect(midVolume, closeTo(0.25, 0.001));
      expect(ducking.currentBgmVolume, closeTo(1.0, 0.001));
      expect(ducking.isVoiceActive, isFalse);
    });
  });

  group('AudioVoiceImpl dual-track offline audio, ducking & SFX', () {
    test('optional sounds consult the bundle index without a failed fetch', () async {
      final bundle = _OptionalAudioBundle();
      final exists = bundledAssetLookup(bundle);
      expect(await exists('missing.mp3'), isFalse);
      expect(await exists('tap.mp3'), isTrue);
      expect(await exists('missing-again.mp3'), isFalse);
      expect(bundle.requests, ['AssetManifest.bin']);
    });

    test('leaving during an asset check cannot restart audio or TTS', () async {
      for (final exists in [true, false]) {
        final asset = _StubAssetAudioDriver();
        final tts = _StubTtsDriver();
        final check = Completer<bool>();
        final service = AudioVoiceImpl(
          assetDriver: asset,
          ttsDriver: tts,
          assetExists: (_) => check.future,
        );
        const script = VoiceScript(
          text: '下一站',
          locale: 'zh-CN',
          audioPath: 'assets/audio/next.mp3',
          audioStatus: 'ready',
        );
        final pending = service.speak(script);
        await Future<void>.delayed(Duration.zero);
        expect(service.isSpeaking, isTrue);
        await service.stop();
        check.complete(exists);
        expect((await pending).channel, VoicePlaybackChannel.silentFallback);
        await service.dispose();
        expect((await service.speak(script)).channel,
            VoicePlaybackChannel.silentFallback);
        expect(service.currentBgmVolume, 1);
        expect(asset.playedPaths, isEmpty);
        expect(tts.calls, isEmpty);
      }
    });

    test('plays bundled offline audio first, ducks BGM to 0.25 during playback, and restores to 1.0',
        () async {
      final ducking = AudioDuckingController();
      final assetDriver = _StubAssetAudioDriver();
      final sfxDriver = _StubAssetAudioDriver();
      final ttsDriver = _StubTtsDriver();

      double? volumeDuringPlay;
      assetDriver.onBeforePlay = () {
        volumeDuringPlay = ducking.currentBgmVolume;
      };

      final service = AudioVoiceImpl(
        assetDriver: assetDriver,
        sfxDriver: sfxDriver,
        ttsDriver: ttsDriver,
        duckingController: ducking,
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
      expect(volumeDuringPlay, closeTo(0.25, 0.001));
      expect(service.currentBgmVolume, closeTo(1.0, 0.001));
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
      expect(sfxDriver.disposed, isTrue);
    });

    test('falls back to offline TTS and ducks/restores cleanly when status is planned/tts_only or asset missing',
        () async {
      final ducking = AudioDuckingController();
      final assetDriver = _StubAssetAudioDriver();
      final ttsDriver = _StubTtsDriver();
      double? volumeDuringTts;
      ttsDriver.onDuringSpeak = () {
        volumeDuringTts = ducking.currentBgmVolume;
      };

      final service = AudioVoiceImpl(
        assetDriver: assetDriver,
        ttsDriver: ttsDriver,
        duckingController: ducking,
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
      expect(volumeDuringTts, closeTo(0.25, 0.001));
      expect(service.currentBgmVolume, closeTo(1.0, 0.001));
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
      expect(service2.currentBgmVolume, closeTo(1.0, 0.001));
    });

    test('degrades safely to silentFallback and restores BGM via try/finally when drivers throw',
        () async {
      final ducking = AudioDuckingController();
      final assetDriver = _StubAssetAudioDriver()
        ..shouldThrowOnPlay = true
        ..shouldThrowOnStop = true;
      final ttsDriver = _StubTtsDriver()..shouldThrow = true;

      final service = AudioVoiceImpl(
        assetDriver: assetDriver,
        ttsDriver: ttsDriver,
        duckingController: ducking,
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
      expect(service.currentBgmVolume, closeTo(1.0, 0.001));

      // stop() and dispose() never throw even when underlying plugins fail.
      await expectLater(service.stop(), completes);
      await expectLater(service.dispose(), completes);
    });

    test('playSfx degrades silently when asset missing, respects sfxEnabled mute, and never interrupts ongoing speech',
        () async {
      final ducking = AudioDuckingController();
      final voiceDriver = _StubAssetAudioDriver();
      final sfxDriver = _StubAssetAudioDriver();
      final ttsDriver = _StubTtsDriver()
        ..pendingSpeakCompleter = Completer<void>();

      // Case 1: Missing SFX assets degrade silently without throwing or touching ongoing speech.
      final service = AudioVoiceImpl(
        assetDriver: voiceDriver,
        sfxDriver: sfxDriver,
        ttsDriver: ttsDriver,
        duckingController: ducking,
        assetExists: (path) async => false,
      );

      final speakFuture = service.speak(
        const VoiceScript(
          text: '正在朗读题目',
          locale: 'zh-CN',
          speed: 'slow',
          audioStatus: 'tts_only',
        ),
      );
      await Future<void>.delayed(Duration.zero);
      expect(service.isSpeaking, isTrue);
      expect(service.currentBgmVolume, closeTo(0.25, 0.001));

      final missingRes = await service.playSfx(SfxCue.beamHit);
      expect(missingRes.played, isFalse);
      expect(missingRes.muted, isFalse);
      expect(missingRes.fallbackReason, 'asset_missing');
      // Ongoing voice was NOT interrupted!
      expect(service.isSpeaking, isTrue);
      expect(service.currentBgmVolume, closeTo(0.25, 0.001));

      ttsDriver.pendingSpeakCompleter!.complete();
      await speakFuture;
      expect(service.isSpeaking, isFalse);
      expect(service.currentBgmVolume, closeTo(1.0, 0.001));

      // Case 2: Ready SFX asset plays on dedicated sfxDriver; muted skips cleanly.
      final serviceWithAssets = AudioVoiceImpl(
        assetDriver: voiceDriver,
        sfxDriver: sfxDriver,
        ttsDriver: _StubTtsDriver(),
        duckingController: ducking,
        assetExists: (path) async => path.contains('sfx_correct.mp3'),
      );
      final playedRes = await serviceWithAssets.playSfx(SfxCue.correct);
      expect(playedRes.played, isTrue);
      expect(sfxDriver.playedPaths.last, endsWith('assets/sfx/sfx_correct.mp3'));

      serviceWithAssets.setAudioPreferences(sfxEnabled: false);
      final mutedRes = await serviceWithAssets.playSfx(SfxCue.victory);
      expect(mutedRes.played, isFalse);
      expect(mutedRes.muted, isTrue);
    });

    test('RecordingAudioVoiceService records SfxCues, PackLocation, and transitions ducking state',
        () async {
      final recorder = RecordingAudioVoiceService();
      final memSource = MemoryPackAssetSource(const <String, String>{});
      final memLocation = PackLocation(
        packId: 'sh-2026-g2s1-ext',
        kind: PackLocationKind.inMemoryBytes,
        rootPath: memSource.rootPath,
        source: 'external_sbp',
        assetSource: memSource,
      );

      await recorder.speak(
        const VoiceScript(
          text: '你好',
          locale: 'zh-CN',
          speed: 'slow',
          audioStatus: 'tts_only',
        ),
        packLocation: memLocation,
      );
      expect(recorder.bgmVolumesDuringSpeak, <double>[0.25]);
      expect(recorder.currentBgmVolume, closeTo(1.0, 0.001));
      expect(recorder.spokenPackLocations, <PackLocation?>[memLocation]);

      await recorder.playSfx(SfxCue.tap, packLocation: memLocation);
      await recorder.playSfx(SfxCue.beamHit);
      expect(recorder.playedSfx, <SfxCue>[SfxCue.tap, SfxCue.beamHit]);
      expect(
        recorder.playedSfxPackLocations,
        <PackLocation?>[memLocation, null],
      );

      recorder.setAudioPreferences(bgmEnabled: false, sfxEnabled: false);
      expect(recorder.currentBgmVolume, 0.0);
      final muted = await recorder.playSfx(SfxCue.victory);
      expect(muted.muted, isTrue);
      expect(recorder.playedSfx, hasLength(2));
    });

    test(
        'plays external PackLocation.localDirectory audio via playFile with BGM ducking and falls back to TTS when missing or errored',
        () async {
      final tempDir = Directory.systemTemp.createTempSync('audio_ext_pack_');
      addTearDown(() {
        if (tempDir.existsSync()) {
          tempDir.deleteSync(recursive: true);
        }
      });

      final audioFile = File('${tempDir.path}/assets/audio/vid_sc01.mp3')
        ..createSync(recursive: true)
        ..writeAsBytesSync(const <int>[0x49, 0x44, 0x33, 0x03]);
      final sfxFile = File('${tempDir.path}/assets/sfx/sfx_correct.mp3')
        ..createSync(recursive: true)
        ..writeAsBytesSync(const <int>[0x49, 0x44, 0x33, 0x04]);

      final dirSource = DirectoryPackAssetSource(directoryPath: tempDir.path);
      final localLocation = PackLocation(
        packId: 'sh-2026-g2s1-ext',
        kind: PackLocationKind.localDirectory,
        rootPath: dirSource.rootPath,
        source: 'external_sbp',
        assetSource: dirSource,
      );

      final ducking = AudioDuckingController();
      final assetDriver = _StubAssetAudioDriver();
      final sfxDriver = _StubAssetAudioDriver();
      final ttsDriver = _StubTtsDriver();

      double? bgmDuringFilePlay;
      assetDriver.onBeforePlay = () {
        bgmDuringFilePlay = ducking.currentBgmVolume;
      };

      final service = AudioVoiceImpl(
        assetDriver: assetDriver,
        sfxDriver: sfxDriver,
        ttsDriver: ttsDriver,
        duckingController: ducking,
        assetExists: (_) async => false,
      );

      // 1) Ready local file exists -> routes to playFile & ducks/restores BGM cleanly.
      const readyScript = VoiceScript(
        text: '一起来看看新微课吧！',
        locale: 'zh-CN',
        speed: 'slow',
        audioPath: 'assets/audio/vid_sc01.mp3',
        audioStatus: 'ready',
      );
      final fileRes = await service.speak(
        readyScript,
        packLocation: localLocation,
      );
      expect(fileRes.channel, VoicePlaybackChannel.localFileAudio);
      expect(fileRes.resolvedAssetPath, audioFile.resolveSymbolicLinksSync());
      expect(assetDriver.playedFilePaths, hasLength(1));
      expect(assetDriver.playedPaths, isEmpty);
      expect(ttsDriver.calls, isEmpty);
      expect(bgmDuringFilePlay, closeTo(0.25, 0.001));
      expect(service.currentBgmVolume, closeTo(1.0, 0.001));
      expect(service.isSpeaking, isFalse);

      // Local SFX also routes through playFile when present in external pack.
      final sfxRes = await service.playSfx(
        SfxCue.correct,
        packLocation: localLocation,
      );
      expect(sfxRes.played, isTrue);
      expect(sfxRes.resolvedAssetPath, sfxFile.resolveSymbolicLinksSync());
      expect(sfxDriver.playedFilePaths, hasLength(1));

      // 2) Missing local file -> smoothly falls back to TTS and restores BGM ducking.
      double? bgmDuringFallbackTts;
      ttsDriver.onDuringSpeak = () {
        bgmDuringFallbackTts = ducking.currentBgmVolume;
      };
      const missingLocalScript = VoiceScript(
        text: '文件不见了也会温柔朗读！',
        locale: 'zh-CN',
        speed: 'slow',
        audioPath: 'assets/audio/missing_scene.mp3',
        audioStatus: 'ready',
      );
      final missingRes = await service.speak(
        missingLocalScript,
        packLocation: localLocation,
      );
      expect(missingRes.channel, VoicePlaybackChannel.tts);
      expect(bgmDuringFallbackTts, closeTo(0.25, 0.001));
      expect(service.currentBgmVolume, closeTo(1.0, 0.001));
      expect(service.isSpeaking, isFalse);
      expect(ttsDriver.calls, hasLength(1));
      expect(ttsDriver.calls.first.text, '文件不见了也会温柔朗读！');

      // 3) playFile throws exception -> falls back to TTS and restores BGM via try/finally.
      assetDriver.shouldThrowOnPlayFile = true;
      final errorFallbackRes = await service.speak(
        readyScript,
        packLocation: localLocation,
      );
      expect(errorFallbackRes.channel, VoicePlaybackChannel.tts);
      expect(service.currentBgmVolume, closeTo(1.0, 0.001));
      expect(service.isSpeaking, isFalse);
      expect(ttsDriver.calls, hasLength(2));

      // 4) PackLocation.inMemoryBytes -> smoothly uses offline TTS without touching playFile.
      final memSource = MemoryPackAssetSource(const <String, String>{});
      final memLocation = PackLocation(
        packId: 'sh-2026-web-ext',
        kind: PackLocationKind.inMemoryBytes,
        rootPath: memSource.rootPath,
        source: 'external_sbp',
        assetSource: memSource,
      );
      final memRes = await service.speak(
        readyScript,
        packLocation: memLocation,
      );
      expect(memRes.channel, VoicePlaybackChannel.tts);
      expect(service.currentBgmVolume, closeTo(1.0, 0.001));
      expect(ttsDriver.calls, hasLength(3));
    });
  });

  group('Riverpod GameSessionController integration (M1 + M2 preview/homework/SRS)',
      () {
    test('bootstraps pack, creates profile, completes story, preview, homework mistake, bridge & mist valley SRS',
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

      // 4) Complete preview guide material (`mat.g1s1.math.u01_add10_preview`).
      final previewMat =
          initialState.pack.materialsById['mat.g1s1.math.u01_add10_preview']!;
      final previewRes = await controller.completePreviewMaterial(
        material: previewMat,
        quickCheckCorrectCount: 2,
        quickCheckTotalCount: 2,
      );
      expect(previewRes.stardustEarned, 10);
      expect(container.read(profileStateProvider)?.xp, 20);
      expect(container.read(profileStateProvider)?.stardust, 10);
      expect(
        container
            .read(gameSessionControllerProvider)
            .value!
            .isMaterialPreviewed(previewMat.materialId),
        isTrue,
      );

      // 5) Record a wrong practice attempt in Homework Lab -> persists immediately to activeMistakes.
      final q1 = initialState.pack.questionsById['q.g1s1.math.u01_kp01_001']!;
      final wrongEval = container
          .read(questionEvaluatorProvider)
          .evaluate(q1, const <String>['T3']);
      final savedMistake = await controller.recordPracticeAttempt(
        question: q1,
        evaluation: wrongEval,
      );
      expect(savedMistake, isNotNull);
      expect(container.read(activeMistakeCountProvider), 1);

      // 6) Clear forest bridge dungeon via PlaySessionFsm and persist atomically.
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
      // 20 (preview) + 60 (bridge) = 80 XP; 10 + 20 = 30 stardust; 15 + 5 + 10 = 30 bond
      expect(updated.profile!.xp, 80);
      expect(updated.profile!.stardust, 30);
      expect(updated.activeCompanionState!.bondPoints, 30);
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

      // 7) Assemble Mist Valley (`dng.g1s1.math.u01_mistake_mist`) dynamically & clear on first try -> promotes SRS stage 0 -> 1!
      final mistDungeon =
          updated.pack.dungeonsById['dng.g1s1.math.u01_mistake_mist']!;
      final assembly = container.read(mistakeDungeonAssemblerProvider).assembleForDungeon(
            dungeon: mistDungeon,
            mistakes: updated.activeMistakes,
            questionsById: updated.pack.questionsById,
            nowMs: clockMs,
          );
      expect(assembly.questions, hasLength(1));
      expect(assembly.questions.first.questionId, q1.questionId);

      var mistState = playFsm.start(
        dungeon: mistDungeon,
        questions: assembly.questions,
        previousClearCount: 0,
        activeMistakesByQuestionId: assembly.mistakeRecordsByQuestionId,
        startedAtMs: clockMs,
      );
      mistState = playFsm.submitAnswer(mistState, const <String>['T4']);
      mistState = playFsm.advanceAfterCorrect(
        mistState,
        profileId: updated.profile!.id,
        existingMasteryByKpId: updated.kpMasteryById,
        nowMs: clockMs + 5000,
        random: Random(7),
      );
      await controller.settleDungeonSession(
        dungeon: mistDungeon,
        settlement: mistState.settlement!,
      );

      final afterMist = container.read(activeMistakesProvider);
      expect(afterMist, hasLength(1));
      expect(afterMist.first.srsStage, 1);
    });
  });
}
