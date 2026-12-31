import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:study_buddy/app.dart';
import 'package:study_buddy/app_router.dart';
import 'package:study_buddy/data/audio/audio_voice_service.dart';
import 'package:study_buddy/data/backup/backup_service.dart';
import 'package:study_buddy/data/storage/web_local_game_store.dart';
import 'package:study_buddy/domain/backup/backup.dart';
import 'package:study_buddy/domain/models/models.dart';
import 'package:study_buddy/domain/repositories/repositories.dart';
import 'package:study_buddy/features/providers/providers.dart';

import 'test_harness.dart';

const _progress = DungeonProgressRecord(
  profileId: 'profile_primary',
  dungeonId: 'dng.g1s1.math.u01_forest_bridge',
  bestStars: 3,
  clearCount: 2,
  unlocked: true,
  lastClearedAt: 1700000000000,
);
const _mastery = KpMasteryRecord(
  profileId: 'profile_primary',
  kpId: 'sh54.g1.s1.math.u01.kp01',
  masteryScore: 84.5,
  attempts: 6,
  correctCount: 5,
  lastPracticedAt: 1700000000000,
);

Finder _key(String id) => find.byKey(ValueKey('parent_backup_$id'));

Future<void> _wait(WidgetTester t, Finder finder) async {
  for (var i = 0; i < 100 && finder.evaluate().isEmpty; i++) {
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 15)),
    );
    await t.pump(const Duration(milliseconds: 24));
  }
  expect(
    finder,
    findsOneWidget,
    reason: t.widgetList<Text>(find.byType(Text)).map((e) => e.data).join(' '),
  );
  await t.pumpAndSettle();
  expect(t.takeException(), isNull);
}

Future<void> _tap(WidgetTester t, String id) async {
  final button = _key(id);
  await t.ensureVisible(button);
  await t.pumpAndSettle();
  expect(t.getSize(button).shortestSide, greaterThanOrEqualTo(56));
  await t.tap(button);
  await t.pumpAndSettle();
  expect(t.takeException(), isNull);
}

Uint8List _tamper(Uint8List source) {
  final damaged = Archive();
  for (final entry in ZipDecoder().decodeBytes(source)) {
    final payload = Uint8List.fromList(entry.content);
    if (entry.name != BackupArchiveCodec.kManifestFileName) payload[0] ^= 1;
    damaged.addFile(ArchiveFile.bytes(entry.name, payload));
  }
  return ZipEncoder().encodeBytes(damaged);
}

void main() {
  // Only Android's document chooser is simulated. Each platform uses its own
  // actual backup service, storage format, parent route and restore commit.
  for (final (size, sql) in const [
    (Size(1024, 528), true),
    (Size(1280, 800), false),
  ]) {
    testWidgets(
      'Device transfer to a new ${sql ? "SQLite" : "Web"} profile at $size',
      (t) async {
        setTabletViewport(t, size: size);
        final root = Directory.systemTemp.createTempSync('transfer_test_');
        addTearDown(() => root.deleteSync(recursive: true));
        final cache = File('${root.path}/save.sbk');
        var nextPick = 0;
        const channel = MethodChannel(
          'local.studybuddy.study_buddy/pack_picker',
        );
        final messenger =
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
        var now = 1700000000000;
        var expirePicker = false;
        Uint8List? saved;
        Uint8List? selected;

        messenger.setMockMethodCallHandler(channel, (call) async {
          switch (call.method) {
            case 'createSbk':
              cache.createSync();
              return {'path': cache.path, 'name': '外部存档.sbk'};
            case 'finishSbk':
              if (call.arguments['commit']) saved = cache.readAsBytesSync();
              return null;
            case 'pickSbk':
              if (selected == null) return null;
              if (expirePicker) {
                now += const Duration(minutes: 16).inMilliseconds;
              }
              // The native picker creates a unique scratch file per selection.
              final copy = File('${root.path}/import-${nextPick++}.sbk');
              copy.writeAsBytesSync(selected);
              return {'path': copy.path, 'name': '${"冒险档案" * 48}.sbk'};
            default:
              throw UnimplementedError(call.method);
          }
        });
        addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

        final backend = InMemoryKeyValueBackend();
        GameStorageBundle destination() => sql
            ? createDiskDriftBundle(File('${root.path}/target.sqlite'))
            : WebLocalGameStore(backend: backend);
        late ProviderContainer providers;
        late GameStorageBundle db;
        var open = false;
        Future<void> close() async {
          if (!open) return;
          final reopened = providers.read(reopenedStorageBundleProvider);
          providers.dispose();
          await (reopened ?? db).close();
          open = false;
        }

        addTearDown(close);

        Future<void> enterBackup() async {
          providers.read(parentGateTokenProvider.notifier).grantAccess();
          providers.read(appRouterProvider).go(AppRoutes.parent);
          await t.pumpAndSettle();
          await t.tap(find.byKey(const ValueKey('parent_hub_tab_backup')));
          await t.pumpAndSettle();
          for (final id in [
            'save_as_btn',
            'pick_btn',
            'export_btn',
            'refresh_btn',
          ]) {
            expect(_key(id).hitTestable(), findsOneWidget, reason: id);
            expect(t.getSize(_key(id)).shortestSide, greaterThanOrEqualTo(56));
          }
          expect(t.takeException(), isNull);
        }

        final quick = InMemoryBackupFileGateway();
        Future<void> boot({required bool source}) async {
          db = source
              ? sql
                    ? createDiskDriftBundle(File('${root.path}/source.sqlite'))
                    : WebLocalGameStore()
              : destination();
          await seedCompletedOnboardingProfile(
            db,
            nickname: source ? '原档案' : '新档案',
            initialDungeons: source ? [_progress] : [],
          );
          if (source) {
            await db.dungeons.upsertKpMastery(_mastery);
            // Installation metadata travels with progress. The course payload
            // must stay outside the archive on both platforms.
            await db.profiles.upsertInstalledPack(
              const InstalledPackRecord(
                packId: 'family-offline',
                version: '1.0.0',
                editionYear: 2026,
                source: 'external_sbp',
                checksum: 'previous',
                installedAt: 1700000000000,
              ),
            );
          }
          providers = ProviderContainer(
            overrides: [
              ...buildTestOverrides(
                storage: db,
                voiceService: RecordingAudioVoiceService(),
                clock: () => now,
              ),
              backupFileGatewayProvider.overrideWithValue(quick),
            ],
          );
          open = true;
          await t.pumpWidget(
            UncontrolledProviderScope(
              container: providers,
              child: const StudyBuddyApp(),
            ),
          );
          await t.pumpAndSettle();
          await enterBackup();
        }

        await boot(source: true);
        await _tap(t, 'save_as_btn');
        await _wait(t, _key('export_summary'));
        expect(saved, isNotNull);
        final archive = const BackupArchiveCodec().decodeAndVerifyBackup(
          saved!,
          expectedFormat: sql
              ? BackupStorageFormat.sqlite
              : BackupStorageFormat.jsonSnapshot,
        );
        expect(archive.manifest.profileSummary.nickname, '原档案');
        expect(ZipDecoder().decodeBytes(saved!).length, 2);
        expect(await quick.listBackupFiles(), isEmpty);
        expect(cache.existsSync(), isFalse);
        await t.pumpWidget(const SizedBox.shrink());
        await close();

        await boot(source: false);
        AppGameState state() =>
            providers.read(gameSessionControllerProvider).requireValue;
        await _tap(t, 'pick_btn'); // cancel picker
        expect(_key('confirm_dialog'), findsNothing);
        expect(_key('error_banner'), findsNothing);

        selected = saved;
        await _tap(t, 'pick_btn');
        await _wait(t, _key('confirm_dialog'));
        await _tap(t, 'confirm_cancel_btn');
        expect(state().profile?.nickname, '新档案');

        selected = _tamper(saved!);
        await _tap(t, 'pick_btn');
        await _wait(t, _key('confirm_dialog'));
        await _tap(t, 'confirm_ok_btn');
        await _wait(t, _key('error_banner'));
        expect(state().profile?.nickname, '新档案');
        expect(state().kpMasteryById, isEmpty);

        selected = saved;
        if (sql) {
          expirePicker = true;
          await _tap(t, 'pick_btn');
          await _wait(t, find.byKey(const ValueKey('island_parent_gate_btn')));
          expect(_key('confirm_dialog'), findsNothing);
          expirePicker = false;
        } else {
          await _tap(t, 'pick_btn');
          await _wait(t, _key('confirm_dialog'));
          now += const Duration(minutes: 16).inMilliseconds;
          await _tap(t, 'confirm_ok_btn');
        }
        expect(providers.read(parentGateTokenProvider), isNull);
        expect(state().profile?.nickname, '新档案');

        await enterBackup();
        await _tap(t, 'pick_btn');
        await _wait(t, _key('confirm_dialog'));
        await _tap(t, 'confirm_ok_btn');
        await _wait(t, _key('status_banner'));
        expect(find.textContaining('重新安装'), findsWidgets);
        expect(providers.read(parentGateTokenProvider), isNull);
        expect(
          providers
              .read(appRouterProvider)
              .routerDelegate
              .currentConfiguration
              .uri
              .path,
          AppRoutes.island,
        );
        expect(state().profile?.nickname, '原档案');
        expect(state().dungeonProgressById[_progress.dungeonId], _progress);
        expect(state().kpMasteryById[_mastery.kpId], _mastery);
        expect(
          state().installedPacks
              .singleWhere((pack) => pack.packId == 'family-offline')
              .isMissingLocalFiles,
          isTrue,
        );
        expect(
          root.listSync().where((entry) => entry.path.endsWith('.sbk')),
          isEmpty,
        );
        await t.pumpWidget(const SizedBox.shrink());
        await close();

        final restarted = destination();
        addTearDown(restarted.close);
        expect(
          (await restarted.dungeons.listDungeonProgress('profile_primary')),
          contains(_progress),
        );
        expect(
          (await restarted.dungeons.getKpMasteryMap(
            'profile_primary',
          ))[_mastery.kpId],
          _mastery,
        );
      },
    );
  }
}
