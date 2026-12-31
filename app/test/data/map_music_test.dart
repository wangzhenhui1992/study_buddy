import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:study_buddy/content_engine/content_engine.dart';
import 'package:study_buddy/data/audio/audio_ducking_controller.dart';
import 'package:study_buddy/data/audio/audio_voice_impl.dart';
import 'package:study_buddy/data/audio/audio_voice_service.dart';
import 'package:study_buddy/data/audio/map_music.dart';

import 'fake_map_music_driver.dart';

class _Effects implements MemorySfxDriver {
  final clips = <UriData>[];
  @override
  Future<void> playMemoryCue(UriData clip) async {
    clips.add(clip);
    if (failFiles) throw StateError('bad track');
  }

  final paths = <String>[];
  int stops = 0;
  bool failFiles = false;

  @override
  Future<void> playFile(String path) async {
    paths.add(path);
    if (failFiles) throw StateError('damaged');
  }

  @override
  Future<void> playAsset(String path) async {
    paths.add(path);
  }

  @override
  Future<void> stop() async {
    stops++;
  }

  @override
  Future<void> dispose() async {}
}

Future<void> _flush() => Future<void>.delayed(Duration.zero);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'the map loop and every short cue are bundled and readable offline',
    () async {
      final lookup = bundledAssetLookup(rootBundle);
      final paths = [
        'assets/sound/map.mp3',
        for (final cue in SfxCue.values)
          'assets/sound/${AudioVoiceImpl.sfxAssetFileName(cue)}',
      ];
      for (final path in paths) {
        expect(await lookup(path), isTrue, reason: path);
        expect(
          (await rootBundle.load(path)).lengthInBytes,
          greaterThan(0),
          reason: path,
        );
      }
    },
  );

  test(
    'a single loop follows speech, parent preferences and map visibility',
    () async {
      final ducking = AudioDuckingController();
      final player = FakeMapMusicDriver();
      final music = MapMusic(
        ducking,
        createDriver: () => player,
        waitForGesture: true,
      );
      addTearDown(music.dispose);
      final map = Object();
      music.setVisible(map, true);
      await _flush();
      expect(player.preparations, 0);
      music.userGesture();
      music.userGesture();
      await _flush();
      expect(player.volume, MapMusic.baseVolume);
      expect(player.starts, 1);
      ducking.beginVoice();
      ducking.beginVoice();
      ducking.endVoice();
      await _flush();
      expect(player.volume, MapMusic.baseVolume * .25);
      ducking.syncPreferences(bgmEnabled: false, sfxEnabled: true);
      await _flush();
      expect(player.stopped, isTrue);
      ducking.endVoice();
      await _flush();
      expect(player.stopped, isTrue);
      ducking.syncPreferences(bgmEnabled: true, sfxEnabled: false);
      await _flush();
      expect(player.volume, MapMusic.baseVolume);
      expect(player.starts, 2);
      expect(player.preparations, 1);
      music.leave(map);
      ducking.beginVoice();
      await _flush();
      expect(player.disposals, 1);
      expect(player.playing, isFalse);
    },
  );

  test('returning while a pause is pending does not overlap loops', () async {
    final driver = FakeMapMusicDriver();
    final music = MapMusic(
      AudioDuckingController(),
      createDriver: () => driver,
    );
    addTearDown(music.dispose);
    final first = Object();
    final next = Object();
    music.setVisible(first, true);
    await _flush();
    driver.pausing = Completer<void>();
    music.setVisible(first, false);
    music.setVisible(next, true);
    music.leave(first);
    await _flush();
    expect(driver.starts, 1);
    expect(driver.volume, 0);
    driver.pausing!.complete();
    await _flush();
    expect(driver.starts, 2);
    expect(driver.preparations, 1);
    expect(driver.playing, isTrue);
    music.leave(next);
    expect(driver.disposals, 1);
  });

  test(
    'late readiness, mute and failed decodes never revive old music',
    () async {
      final ducking = AudioDuckingController();
      final map = Object();
      final abandoned = FakeMapMusicDriver()..loading = Completer<void>();
      final failed = FakeMapMusicDriver()..loading = Completer<void>();
      final good = FakeMapMusicDriver()..loading = Completer<void>();
      final players = [abandoned, failed, good];
      final music = MapMusic(ducking, createDriver: () => players.removeAt(0));
      addTearDown(music.dispose);
      music.setVisible(map, true);
      music.leave(map);
      music.setVisible(map, true);
      abandoned.loading!.complete();
      failed.loading!.completeError(StateError('no decoder'));
      await _flush();
      expect(abandoned.starts, 0);
      expect(abandoned.disposals, 1);
      expect(failed.disposals, 1);
      music.leave(map);
      music.setVisible(map, true);
      ducking.setBgmEnabled(false);
      good.loading!.complete();
      await _flush();
      expect(good.starts, 0);
      ducking.setBgmEnabled(true);
      await _flush();
      expect(good.starts, 1);
      music.dispose();
      ducking.beginVoice();
      expect(good.disposals, 1);
    },
  );

  test('all seven cues can fall back to the bundled app assets', () async {
    final effects = _Effects();
    final service = AudioVoiceImpl(
      sfxDriver: effects,
      assetExists: (path) async => path.startsWith('assets/sound/'),
    );
    addTearDown(service.dispose);
    for (final cue in SfxCue.values) {
      final result = await service.playSfx(cue);
      expect(result.played, isTrue);
      expect(
        result.resolvedAssetPath,
        'assets/sound/${AudioVoiceImpl.sfxAssetFileName(cue)}',
      );
    }
    expect(effects.paths.toSet(), hasLength(7));
  });

  test(
    'the owning file takes priority, then a damaged file can fall back safely',
    () async {
      final effects = _Effects();
      final pack = PackLocation(
        packId: 'forest',
        kind: PackLocationKind.localDirectory,
        rootPath: '/packs/forest',
        source: 'external_sbp',
        assetSource: DirectoryPackAssetSource(directoryPath: '/packs/forest'),
      );
      final service = AudioVoiceImpl(
        sfxDriver: effects,
        fileExists: (_) async => true,
        assetExists: (path) async => path.startsWith('assets/sound/'),
      );
      addTearDown(service.dispose);
      await service.playSfx(SfxCue.tap, packLocation: pack);
      expect(effects.paths.single, '/packs/forest/assets/sfx/sfx_tap.mp3');
      effects.failFiles = true;
      final fallback = await service.playSfx(SfxCue.tap, packLocation: pack);
      expect(fallback.played, isTrue);
      expect(effects.paths.last, 'assets/sound/sfx_tap.mp3');
    },
  );

  test('Web short MP3s stay in memory and use one cached data payload per installation', () async {
    final sound = await rootBundle.load('assets/sound/sfx_tap.mp3');
    final bytes = Uint8List.sublistView(sound);
    const path = 'assets/sfx/sfx_tap.mp3';
    PackLocation pack(Uint8List data) => PackLocation(
      packId: 'web',
      kind: PackLocationKind.inMemoryBytes,
      rootPath: 'memory',
      source: 'external_sbp',
      assetSource: MemoryPackAssetSource.fromBytes({path: data}),
    );
    final first = pack(bytes);
    final effects = _Effects();
    final service = AudioVoiceImpl(
      sfxDriver: effects,
      assetExists: (path) async => path.startsWith('assets/sound/'),
    );
    addTearDown(service.dispose);
    for (final location in [first, first, pack(bytes)]) {
      final result = await service.playSfx(SfxCue.tap, packLocation: location);
      expect(result.played, isTrue);
    }
    expect(effects.paths, isEmpty);
    expect(effects.clips.first.mimeType, 'audio/mpeg');
    expect(effects.clips.first.contentAsBytes(), bytes);
    expect(identical(effects.clips[0], effects.clips[1]), isTrue);
    expect(identical(effects.clips[1], effects.clips[2]), isFalse);

    final oversized = Uint8List(128 * 1024 + 1)..setAll(0, bytes);
    for (final invalid in [
      Uint8List.fromList([0x49, 0x44, 0x33]),
      Uint8List.fromList([0, 1, 2, 3, 4]),
      oversized,
    ]) {
      final fallback = await service.playSfx(
        SfxCue.tap,
        packLocation: pack(invalid),
      );
      expect(fallback.resolvedAssetPath, 'assets/sound/sfx_tap.mp3');
    }
    expect(effects.clips, hasLength(3));
    effects.failFiles = true;
    final fallback = await service.playSfx(SfxCue.tap, packLocation: first);
    expect(fallback.resolvedAssetPath, 'assets/sound/sfx_tap.mp3');
  });

  test('memory pack limits apply to bytes, not code units, and keep defensive copies', () {
    final memory = MemoryPackAssetSource(
      {'text': '树'},
      binaryFiles: {
        'clip': Uint8List.fromList([5, 6, 7]),
      },
    );
    expect(memory.tryReadBytesSync('clip', maxBytes: 2), isNull);
    expect(memory.tryReadBytesSync('text', maxBytes: 2), isNull);
    final copy = memory.tryReadBytesSync('clip', maxBytes: 3)!;
    copy[0] = 9;
    expect(memory.tryReadBytesSync('clip'), [5, 6, 7]);
    expect(memory.tryReadBytesSync('text', maxBytes: 3), hasLength(3));
  });

  test('parent mute stops effects immediately and cancels delayed lookup even after unmute', () async {
    final effects = _Effects();
    final ducking = AudioDuckingController();
    final exists = Completer<bool>();
    final service = AudioVoiceImpl(
      duckingController: ducking,
      sfxDriver: effects,
      assetExists: (_) => exists.future,
    );
    final attempt = service.playSfx(SfxCue.correct);
    ducking.syncPreferences(sfxEnabled: false);
    expect(effects.stops, 1);
    expect((await service.playSfx(SfxCue.tap)).muted, isTrue);
    ducking.setSfxEnabled(true);
    exists.complete(true);
    expect((await attempt).played, isFalse);
    expect(effects.paths, isEmpty);
    await service.playSfx(SfxCue.tap);
    expect(effects.paths, hasLength(1));
    await service.dispose();
    final stops = effects.stops;
    ducking.setSfxEnabled(false);
    expect(effects.stops, stops);
  });
}
