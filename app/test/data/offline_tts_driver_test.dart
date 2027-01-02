import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:study_buddy/data/audio/audio_voice_impl.dart';
import 'package:study_buddy/data/audio/audio_voice_service.dart';
import 'package:study_buddy/domain/pack_models/common_models.dart';

const _script = VoiceScript(
  text: '树屋见！',
  locale: 'zh-CN',
  audioStatus: 'tts_only',
);
const _local = {
  'name': 'local',
  'locale': 'zh-CN',
  'network_required': '0',
  'features': 'embeddedTts',
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('flutter_tts');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final calls = <MethodCall>[];
  late AudioVoiceImpl service;
  late Map<String, Object?> replies;

  setUp(() {
    calls.clear();
    replies = {
      'getVoices': [_local],
      'isLanguageInstalled': true,
    };
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return replies.containsKey(call.method) ? replies[call.method] : 1;
    });
    service = AudioVoiceImpl();
  });
  tearDown(() async {
    await service.dispose();
    messenger.setMockMethodCallHandler(channel, null);
  });
  List<String> methods() => calls.map((c) => c.method).toList();

  testWidgets(
    'tries installed local candidates in locale order and skips stale ones',
    (tester) async {
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        switch (call.method) {
          case 'getVoices':
            return [
              {..._local, 'name': 'fallback', 'locale': 'cmn'},
              {..._local, 'name': 'ambiguous', 'locale': 'zh'},
              {
                ..._local,
                'name': 'ambiguous',
                'locale': 'zh',
                'network_required': '1',
              },
              {..._local, 'name': 'cantonese', 'locale': 'yue-HK'},
              {..._local, 'name': 'stale', 'locale': 'zh_Hans_CN'},
              {..._local, 'name': 'local', 'locale': 'zh-CN'},
              {..._local, 'name': 'remote', 'features': 'networkTts'},
            ];
          case 'isLanguageInstalled':
            return call.arguments != 'zh-CN';
          case 'setVoice':
            return (call.arguments as Map)['name'] == 'stale' ? 0 : 1;
          default:
            return 1;
        }
      });
      expect((await service.speak(_script)).channel, VoicePlaybackChannel.tts);
      expect(
        calls
            .where((c) => c.method == 'isLanguageInstalled')
            .map((c) => c.arguments),
        ['zh-CN', 'zh-Hans-CN', 'cmn'],
      );
      expect(
        calls
            .where((c) => c.method == 'setVoice')
            .map((c) => (c.arguments as Map)['name']),
        ['stale', 'fallback'],
      );
      expect(methods().where((m) => m == 'speak'), hasLength(1));
      expect(methods(), isNot(contains('setLanguage')));
    },
  );

  testWidgets(
    'allows confirmed local English, never uncontrolled default or remote',
    (tester) async {
      replies['getVoices'] = [
        {..._local, 'locale': 'en-US', 'network_required': '1'},
        {..._local, 'locale': 'en-GB', 'features': 'notInstalled'},
        {..._local, 'locale': 'en-AU', 'name': 'English'},
        _local,
      ];
      const english = VoiceScript(text: 'My local book.', locale: 'en-US');
      expect((await service.speak(english)).channel, VoicePlaybackChannel.tts);
      expect(calls.singleWhere((c) => c.method == 'setVoice').arguments, {
        'name': 'English',
        'locale': 'en-AU',
      });
    },
  );

  testWidgets(
    'cancelling language checks does not select or start any candidate',
    (tester) async {
      final check = Completer<bool>();
      replies['getVoices'] = [
        _local,
        {..._local, 'locale': 'cmn'},
      ];
      replies['isLanguageInstalled'] = check.future;
      final pending = service.speak(_script);
      await tester.pump();
      expect(methods(), contains('isLanguageInstalled'));
      await service.stop();
      check.complete(true);
      await tester.pump();
      expect((await pending).interrupted, isTrue);
      expect(methods(), isNot(contains('setVoice')));
      expect(methods(), isNot(contains('speak')));
    },
  );

  testWidgets('binds the installed local voice and ducks until completion', (
    tester,
  ) async {
    replies['getVoices'] = [
      {..._local, 'name': 'cloud', 'network_required': '1'},
      {..._local, 'name': 'missing', 'features': 'embeddedTts\tnotInstalled'},
      {..._local, 'name': 'foreign', 'locale': 'en-US'},
      _local,
    ];
    final ending = Completer<int>();
    replies['speak'] = ending.future;
    final result = service.speak(_script);
    await tester.pump();
    expect(
      methods(),
      containsAllInOrder([
        'getVoices',
        'isLanguageInstalled',
        'setVoice',
        'speak',
      ]),
    );
    expect(calls.singleWhere((c) => c.method == 'setVoice').arguments, {
      'name': 'local',
      'locale': 'zh-CN',
    });
    expect(
      calls.singleWhere((c) => c.method == 'awaitSpeakCompletion').arguments,
      isTrue,
    );
    expect(service.currentBgmVolume, 0.25);
    ending.complete(1);
    await tester.pump();
    expect((await result).channel, VoicePlaybackChannel.tts);
    expect(service.currentBgmVolume, 1.0);
  });

  testWidgets('never speaks through an unconfirmed voice or default engine', (
    tester,
  ) async {
    for (final voices in [
      null,
      [],
      [
        {'name': 'guess', 'locale': 'zh-CN'},
      ],
      [
        {..._local, 'network_required': '1'},
      ],
      [
        {..._local, 'features': 'notInstalled'},
      ],
      [
        {..._local, 'features': 'networkTts'},
      ],
      [
        {..._local, 'locale': 'en-US'},
      ],
      [
        _local,
        {..._local, 'network_required': '1'},
      ],
    ]) {
      replies['getVoices'] = voices;
      final result = await service.speak(_script);
      expect(
        result.channel,
        VoicePlaybackChannel.silentFallback,
        reason: '$voices',
      );
      expect(result.spokenText, _script.text);
      expect(service.currentBgmVolume, 1.0);
    }
    replies['getVoices'] = [_local];
    replies['isLanguageInstalled'] = false;
    expect(
      (await service.speak(_script)).channel,
      VoicePlaybackChannel.silentFallback,
    );
    replies['isLanguageInstalled'] = true;
    replies['setVoice'] = 0;
    expect(
      (await service.speak(_script)).channel,
      VoicePlaybackChannel.silentFallback,
    );
    expect(methods(), isNot(contains('speak')));
  });

  testWidgets('handles Android speech errors even without a result callback', (
    tester,
  ) async {
    final platformResult = Completer<int>();
    replies['speak'] = platformResult.future;
    final speech = service.speak(_script);
    await tester.pump();
    expect(service.currentBgmVolume, 0.25);
    await messenger.handlePlatformMessage(
      channel.name,
      channel.codec.encodeMethodCall(
        const MethodCall('speak.onError', 'Missing local language data'),
      ),
      null,
    );
    await tester.pump();
    expect(service.currentBgmVolume, 1);
    expect((await speech).channel, VoicePlaybackChannel.silentFallback);
    platformResult.complete(0);
  });

  testWidgets('a failed or stalled engine cannot leave the music ducked', (
    tester,
  ) async {
    replies['speak'] = 0;
    expect(
      (await service.speak(_script)).channel,
      VoicePlaybackChannel.silentFallback,
    );
    for (final operation in ['getVoices', 'speak']) {
      final pending = Completer<int>();
      replies[operation] = pending.future;
      final result = service.speak(_script);
      await tester.pump();
      await tester.pump(const Duration(minutes: 2));
      expect(service.isSpeaking, isFalse);
      expect(service.currentBgmVolume, 1);
      expect((await result).channel, VoicePlaybackChannel.silentFallback);
      pending.complete(1);
      replies['getVoices'] = [_local];
      await tester.pump();
    }
  });

  testWidgets('stop cancels pending discovery and replacement owns ducking', (
    tester,
  ) async {
    final discovery = Completer<Object?>();
    replies['getVoices'] = discovery.future;
    final first = service.speak(_script);
    await tester.pump();
    await service.stop();
    discovery.complete([_local]);
    await tester.pump();
    expect(methods(), isNot(contains('speak')));
    expect((await first).channel, VoicePlaybackChannel.silentFallback);

    replies['getVoices'] = [_local];
    final stale = Completer<int>();
    replies['speak'] = stale.future;
    final oldVoice = service.speak(_script);
    await tester.pump();
    final active = Completer<int>();
    replies['speak'] = active.future;
    final current = service.speak(_script);
    await tester.pump();
    stale.complete(1);
    await tester.pump();
    expect((await oldVoice).channel, VoicePlaybackChannel.silentFallback);
    expect(service.isSpeaking, isTrue);
    expect(service.currentBgmVolume, 0.25);
    await service.stop();
    await tester.pump();
    expect(service.currentBgmVolume, 1);
    expect((await current).channel, VoicePlaybackChannel.silentFallback);
    active.complete(0);
  });
}
