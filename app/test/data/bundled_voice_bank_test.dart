import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:study_buddy/content_engine/pack_asset_source.dart';
import 'package:study_buddy/data/audio/audio_voice_impl.dart';
import 'package:study_buddy/data/audio/audio_voice_service.dart';
import 'package:study_buddy/data/audio/bundled_voice_bank.dart';
import 'package:study_buddy/domain/pack_models/common_models.dart';

const _math = VoiceScript(text: '算8＋3×7，先算哪一部分？', locale: 'zh-CN');
const _english = VoiceScript(
  text: 'Good morning!',
  locale: 'en-US',
  speed: 'slow',
);
const _ready = VoiceScript(
  text: 'Good morning!',
  locale: 'en-US',
  speed: 'slow',
  audioStatus: 'ready',
  audioPath: 'assets/audio/a.ogg',
);

class _Bundle extends CachingAssetBundle {
  final requests = <String>[];
  bool corruptIndex = false;
  bool corruptPart = false;
  bool truncate = false;
  bool missing = false;

  @override
  Future<ByteData> load(String key) async {
    requests.add(key);
    if (missing) throw StateError('No file');
    final data = await rootBundle.load(key);
    final isIndex = key.endsWith('index.bin');
    // Return a view with a nonzero offset to exercise both mobile and Web.
    final buffer = Uint8List(data.lengthInBytes + 16);
    buffer.setRange(8, 8 + data.lengthInBytes, Uint8List.sublistView(data));
    if (isIndex ? corruptIndex : corruptPart) {
      for (var i = 56; i < buffer.length; i += 53) {
        buffer[i] ^= 1;
      }
    }
    return ByteData.sublistView(
      buffer,
      8,
      8 + (truncate ? data.lengthInBytes ~/ 2 : data.lengthInBytes),
    );
  }
}

class _Driver implements MemorySfxDriver {
  final clips = <UriData>[];
  final paths = <String>[];
  Completer<void>? playing;
  bool fail = false;
  int stops = 0;

  @override
  Future<void> playMemoryCue(UriData clip) async {
    clips.add(clip);
    if (fail) throw StateError('Audio output missing');
    await playing?.future;
  }

  @override
  Future<void> playAsset(String assetPath) async => paths.add(assetPath);

  @override
  Future<void> playFile(String filePath) async => paths.add(filePath);

  @override
  Future<void> stop() async => stops++;

  @override
  Future<void> dispose() async {}
}

class _Tts implements OfflineTtsDriver {
  bool fail = false;
  final calls = <String>[];

  @override
  Future<void> speak({
    required String text,
    required String language,
    required double speechRate,
  }) async {
    calls.add(text);
    if (fail) throw StateError('Platform message must stay private');
  }

  @override
  Future<void> stop() async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'actual readings load on demand and match text, speed and language',
    () async {
      final bundle = _Bundle();
      final bank = BundledVoiceBank(bundle: bundle);
      expect(bundle.requests, isEmpty);
      expect(
        await bank.lookup(const VoiceScript(text: ' ', locale: 'zh-CN')),
        isNull,
      );
      expect(
        await bank.lookup(const VoiceScript(text: 'a', locale: 'en-US\nslow')),
        isNull,
      );
      expect(bundle.requests, isEmpty);
      expect(
        await bank.lookup(
          const VoiceScript(text: '算8＋3×9，先算哪一部分？不存在的句子', locale: 'zh-CN'),
        ),
        isNull,
      );
      expect(bundle.requests, ['assets/voice/index.bin']);
      final readings = await Future.wait([
        bank.lookup(_math),
        bank.lookup(_math),
      ]);
      expect(bundle.requests, hasLength(2));
      expect(readings.first.toString(), readings.last.toString());
      final clip = readings.first!;
      expect(clip.mimeType, 'audio/ogg');
      expect(clip.uri.scheme, 'data');
      expect(clip.contentAsBytes().take(4), 'OggS'.codeUnits);
      expect(clip.contentAsBytes().sublist(28, 36), 'OpusHead'.codeUnits);
      expect(clip.contentAsBytes().length, inInclusiveRange(400, 128 * 1024));
      final english = (await bank.lookup(_english))!;
      expect(english.toString(), isNot(clip.toString()));
      expect(
        (await bank.lookup(
          const VoiceScript(
            text: '  Good morning! ',
            locale: 'en-US',
            speed: 'slow',
          ),
        )).toString(),
        english.toString(),
      );
      expect(
        await bank.lookup(
          const VoiceScript(
            text: 'Good morning!',
            locale: 'en-US',
            speed: 'unsupported',
          ),
        ),
        isNull,
      );
      expect(
        await bank.lookup(
          const VoiceScript(text: 'Good morning!', locale: 'zh-CN'),
        ),
        isNull,
      );
      expect(
        bundle.requests.skip(1),
        everyElement(matches(r'^assets/voice/[0-9a-f]{2}\.bin$')),
      );
    },
  );

  test(
    'damaged and missing bundled data never play and can be retried',
    () async {
      final bundle = _Bundle();
      final bank = BundledVoiceBank(bundle: bundle);
      bundle.missing = true;
      await expectLater(bank.lookup(_math), throwsStateError);
      bundle.missing = false;
      bundle.truncate = true;
      await expectLater(bank.lookup(_math), throwsFormatException);
      bundle.truncate = false;
      bundle.corruptIndex = true;
      await expectLater(bank.lookup(_math), throwsFormatException);
      bundle.corruptIndex = false;
      bundle.corruptPart = true;
      await expectLater(bank.lookup(_math), throwsFormatException);
      bundle.corruptPart = false;
      expect(await bank.lookup(_math), isNotNull);
    },
  );

  test('ready course assets and in-memory audio win, then the exact bank, then TTS', () async {
    final driver = _Driver();
    final tts = _Tts();
    final bundle = _Bundle();
    final service = AudioVoiceImpl(
      assetDriver: driver,
      ttsDriver: tts,
      assetExists: (p) async => p.endsWith('a.ogg'),
      lookupReading: BundledVoiceBank(bundle: bundle).lookup,
    );
    addTearDown(service.dispose);
    expect(
      (await service.speak(_ready)).channel,
      VoicePlaybackChannel.assetAudio,
    );
    expect(driver.paths.single, endsWith('a.ogg'));
    final source = MemoryPackAssetSource.fromBytes({
      _ready.audioPath!: Uint8List.fromList([
        ...('OggS'.codeUnits),
        ...List.filled(64, 0),
      ]),
    });
    final memory = PackLocation(
      packId: 'my-pack',
      kind: source.locationKind,
      rootPath: source.rootPath,
      source: 'external_sbp',
      assetSource: source,
    );
    expect(
      (await service.speak(_ready, packLocation: memory)).channel,
      VoicePlaybackChannel.assetAudio,
    );
    expect(driver.clips.single.contentAsBytes(), hasLength(68));
    expect(bundle.requests, isEmpty);
    tts.fail = true;
    expect(
      (await service.speak(_english)).channel,
      VoicePlaybackChannel.bundledAudio,
    );
    expect(
      (await service.speak(_math)).channel,
      VoicePlaybackChannel.bundledAudio,
    );
    expect(tts.calls, isEmpty);
    expect(driver.clips, hasLength(3));
    tts.fail = false;
    driver.fail = true;
    expect((await service.speak(_math)).channel, VoicePlaybackChannel.tts);
    expect(tts.calls, [_math.text]);
    tts.fail = true;
    final failed = await service.speak(
      const VoiceScript(text: '外部资料独有文本', locale: 'zh-CN'),
    );
    expect(failed.channel, VoicePlaybackChannel.silentFallback);
    expect(failed.errorMessage, 'offline_voice_unavailable');
    expect(failed.interrupted, isFalse);
    expect(service.currentBgmVolume, 1);
  });

  testWidgets(
    'delayed lookup, repeated taps and stop cannot resume old recordings',
    (tester) async {
      final driver = _Driver();
      final tts = _Tts();
      final delayed = Completer<UriData?>();
      final clip = UriData.fromBytes([1, 2, 3], mimeType: 'audio/ogg');
      final service = AudioVoiceImpl(
        assetDriver: driver,
        ttsDriver: tts,
        lookupReading: (s) => s == _math ? delayed.future : Future.value(clip),
      );
      addTearDown(service.dispose);
      final first = service.speak(_math);
      await tester.pump();
      final old = driver.playing = Completer<void>();
      final second = service.speak(_english);
      await tester.pump();
      expect((await first).interrupted, isTrue);
      delayed.complete(clip);
      await tester.pump();
      expect(driver.clips, hasLength(1));
      final latest = driver.playing = Completer<void>();
      final third = service.speak(_english);
      await tester.pump();
      expect((await second).interrupted, isTrue);
      old.completeError(StateError('stale failure'));
      await tester.pump();
      expect(service.currentBgmVolume, .25);
      expect(driver.clips, hasLength(2));
      await service.stop();
      expect((await third).interrupted, isTrue);
      latest.complete();
      await tester.pump();
      expect(tts.calls, isEmpty);
      expect(service.currentBgmVolume, 1);
      expect(service.isSpeaking, isFalse);
    },
  );

  testWidgets('an unresponsive local decoder times out before falling back', (
    tester,
  ) async {
    final driver = _Driver()..playing = Completer<void>();
    final tts = _Tts();
    final service = AudioVoiceImpl(
      assetDriver: driver,
      ttsDriver: tts,
      lookupReading: (s) async =>
          UriData.fromBytes([1, 2], mimeType: 'audio/ogg'),
    );
    addTearDown(service.dispose);
    final request = service.speak(_english);
    await tester.pump();
    expect(service.currentBgmVolume, .25);
    await tester.pump(const Duration(seconds: 61));
    expect((await request).channel, VoicePlaybackChannel.tts);
    expect(driver.stops, greaterThanOrEqualTo(2));
    expect(service.currentBgmVolume, 1);
    driver.playing!.complete();
    await tester.pump();
  });
}
