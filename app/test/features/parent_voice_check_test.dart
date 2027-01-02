import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:study_buddy/app.dart';
import 'package:study_buddy/app_router.dart';
import 'package:study_buddy/data/audio/audio_voice_impl.dart';
import 'package:study_buddy/data/audio/bundled_voice_bank.dart';
import 'package:study_buddy/features/providers/providers.dart';

import 'test_harness.dart';

class _BankAssets extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async =>
      ByteData.sublistView(File(key).readAsBytesSync());
}

class _LocalPlayer implements MemorySfxDriver {
  final data = <String>[];
  final plays = <Completer<void>>[];
  int stops = 0;

  @override
  Future<void> playMemoryCue(UriData clip) {
    data.add(clip.toString());
    final pending = Completer<void>();
    plays.add(pending);
    return pending.future;
  }

  @override
  Future<void> playFile(String filePath) async => fail('Unexpected file');
  @override
  Future<void> playAsset(String assetPath) async => fail('Unexpected asset');
  @override
  Future<void> stop() async => stops++;
  @override
  Future<void> dispose() async {}
}

class _NoTts implements OfflineTtsDriver {
  int attempts = 0;
  @override
  Future<void> speak({
    required String text,
    required String language,
    required double speechRate,
  }) async {
    attempts++;
    throw StateError('Internal platform message');
  }

  @override
  Future<void> stop() async {}
}

Finder _key(String value) => find.byKey(ValueKey(value));

Future<void> _tap(WidgetTester tester, String id) async {
  final button = _key(id);
  await tester.ensureVisible(button);
  await tester.pumpAndSettle();
  expect(tester.getSize(button).shortestSide, greaterThanOrEqualTo(56));
  expect(button.hitTestable(), findsOneWidget);
  await tester.tap(button);
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
}

void main() {
  for (final viewport in [const Size(1024, 528), const Size(800, 400)]) {
    testWidgets(
      'guarded local voice check, replacement, cancellation and errors at $viewport',
      (tester) async {
        setTabletViewport(tester, size: viewport);
        final db = createMemoryDriftBundle();
        addTearDown(db.close);
        await seedCompletedOnboardingProfile(db, voiceAutoPlay: false);
        final player = _LocalPlayer();
        final tts = _NoTts();
        final service = AudioVoiceImpl(
          lookupReading: BundledVoiceBank(bundle: _BankAssets()).lookup,
          assetDriver: player,
          ttsDriver: tts,
        );
        addTearDown(service.dispose);
        final c = ProviderContainer(
          overrides: buildTestOverrides(storage: db, voiceService: service),
        );
        addTearDown(c.dispose);
        await tester.pumpWidget(
          UncontrolledProviderScope(container: c, child: const StudyBuddyApp()),
        );
        await tester.pumpAndSettle();
        final router = c.read(appRouterProvider);
        router.go(AppRoutes.parent);
        await tester.pumpAndSettle();
        expect(_key('parent_try_zh'), findsNothing);
        expect(player.plays, isEmpty);
        c.read(parentGateTokenProvider.notifier).grantAccess();
        router.go(AppRoutes.parent);
        await tester.pumpAndSettle();
        final initial = c.read(gameSessionControllerProvider).requireValue;
        expect(find.textContaining('媒体音量'), findsOneWidget);
        expect(find.textContaining('蓝牙'), findsOneWidget);
        expect(find.textContaining('关闭后仍可点小喇叭'), findsOneWidget);
        for (final (key, label) in [
          ('parent_try_zh', '试听中文'),
          ('parent_try_en', '试听英语'),
        ]) {
          expect(tester.getSize(_key(key)).height, greaterThanOrEqualTo(56));
          final text = tester.element(find.text(label));
          expect(
            DefaultTextStyle.of(text).style.fontFamilyFallback,
            contains('Noto Sans SC'),
          );
        }
        await _tap(tester, 'parent_try_zh');
        expect(player.plays, hasLength(1));
        expect(find.textContaining('一起读故事'), findsOneWidget);
        expect(service.isSpeaking, isTrue);
        await _tap(tester, 'parent_try_en');
        expect(player.plays, hasLength(2));
        expect(player.data.toSet(), hasLength(2));
        expect(
          player.data.every((s) => s.startsWith('data:audio/ogg;base64,')),
          isTrue,
        );
        player.plays.first.completeError(StateError('Stale result'));
        await tester.pump();
        expect(find.textContaining('Let us read'), findsOneWidget);
        expect(service.currentBgmVolume, 0.25);
        player.plays.last.complete();
        await tester.pumpAndSettle();
        expect(find.text('英语 · 内置语音播放完成'), findsOneWidget);
        expect(tts.attempts, 0);
        await _tap(tester, 'parent_try_zh');
        player.plays.last.complete();
        await tester.pumpAndSettle();
        expect(find.text('中文 · 内置语音播放完成'), findsOneWidget);
        await _tap(tester, 'parent_try_en');
        await _tap(tester, 'parent_try_en');
        expect(service.isSpeaking, isFalse);
        expect(find.text('已停止试听'), findsOneWidget);
        player.plays.last.complete();
        await tester.pump();
        await _tap(tester, 'parent_try_zh');
        player.plays.last.completeError(StateError('Decoder failure'));
        await tester.pumpAndSettle();
        expect(tts.attempts, 1);
        expect(find.textContaining('中文试听未能播放'), findsOneWidget);
        expect(find.textContaining('Internal platform'), findsNothing);
        expect(_key('voice_unavailable_notice'), findsNothing);
        await _tap(tester, 'parent_try_zh');
        final stops = player.stops;
        await _tap(tester, 'parent_hub_tab_report');
        expect(player.stops, greaterThan(stops));
        expect(service.isSpeaking, isFalse);
        player.plays.last.complete();
        await _tap(tester, 'parent_hub_tab_settings');
        expect(find.textContaining('点击试听'), findsOneWidget);
        expect(c.read(parentSettingsProvider)!.voiceAutoPlay, isFalse);
        final after = c.read(gameSessionControllerProvider).requireValue;
        expect(after.profile?.xp, initial.profile?.xp);
        expect(after.recentSessions.length, initial.recentSessions.length);
        await _tap(tester, 'parent_try_en');
        await _tap(tester, 'parent_hub_back_btn');
        player.plays.last.complete();
        await tester.pumpAndSettle();
        expect(c.read(parentGateTokenProvider), isNull);
        expect(service.isSpeaking, isFalse);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
