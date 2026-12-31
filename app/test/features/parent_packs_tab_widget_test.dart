import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:study_buddy/data/audio/audio_voice_service.dart';
import 'package:study_buddy/data/packs/external_pack_store.dart';
import 'package:study_buddy/domain/models/models.dart';
import 'package:study_buddy/domain/sbp/sbp.dart';
import 'package:study_buddy/features/parent_hub/parent_hub.dart';
import 'package:study_buddy/features/providers/providers.dart';
import 'package:study_buddy/features/shared/theme/theme.dart';

import 'test_harness.dart';

const _builtinId = 'sh-2026-g1s1-starter';
const _extraId = 'sh-2026-g2s1-ext';
const _addonId = 'sh-2026-g3s1-addon';

class _UnavailableInbox extends InMemorySbpFileGateway {
  @override
  Future<List<SbpFileEntry>> listSbpFiles() =>
      Future.error(StateError('inbox not readable'));
}

// Use a genuine .sbp with one independent math unit so the widget exercises
// the same parser, validation and hot reload as an import on a tablet.
Future<Uint8List> _archive({
  String packId = _extraId,
  String version = '1.0.0',
  List<String> dependencies = const [_builtinId],
  String title = '风车谷数学拓展',
}) async {
  final source = createSyncedStarterPackSource();
  Future<Map<String, dynamic>> read(String file) async =>
      jsonDecode(await source.readString(file)) as Map<String, dynamic>;

  final grade = packId == _extraId ? 2 : 3;
  final manifest = await read('pack.manifest.json');
  final curriculum = await read('curriculum.json');
  final unit = curriculum['units'].first as Map<String, dynamic>;
  final kp = unit['knowledge_points'].first as Map<String, dynamic>;
  final id = 'sh54.g$grade.s1.math.u01';
  kp['kp_id'] = '$id.kp01';
  unit.addAll({
    'unit_id': id,
    'grade': grade,
    'knowledge_points': [kp],
  });
  curriculum.addAll({
    'pack_id': packId,
    'units': [unit],
  });
  manifest.addAll({
    'pack_id': packId,
    'title': title,
    'version': version,
    'subjects': ['math'],
    'grades': [grade],
    'dependencies': dependencies,
    'files': {
      'curriculum': 'curriculum.json',
      'questions': [],
      'videos': [],
      'dungeons': [],
      'materials': [],
      'gamification': [],
    },
  });
  return const SbpArchiveCodec()
      .encodeSbpFromUtf8Files(
        packId: packId,
        packVersion: version,
        textFiles: {
          'pack.manifest.json': jsonEncode(manifest),
          'curriculum.json': jsonEncode(curriculum),
        },
      )
      .bytes;
}

Uint8List _tamper(Uint8List bytes) {
  final archive = ZipDecoder().decodeBytes(bytes);
  final modified = Archive();
  for (final file in archive) {
    final copy = Uint8List.fromList(file.content);
    if (file.name == 'curriculum.json') copy[0] ^= 1;
    modified.addFile(ArchiveFile.bytes(file.name, copy));
  }
  return ZipEncoder().encodeBytes(modified);
}

Finder _key(String id) => find.byKey(ValueKey<String>('parent_packs_$id'));

Future<void> _tap(WidgetTester tester, String id) async {
  final finder = _key(id);
  expect(finder, findsOneWidget);
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  expect(tester.getSize(finder).shortestSide, greaterThanOrEqualTo(56));
  await tester.tap(finder);
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
}

Future<void> _manual(WidgetTester tester, String path) async {
  final input = _key('manual_path_input');
  await tester.ensureVisible(input);
  await tester.enterText(input, path);
  await tester.pumpAndSettle();
  await _tap(tester, 'manual_import_btn');
}

Future<ProviderContainer> _mount(
  WidgetTester tester, {
  Size size = const Size(1024, 600),
  SbpFileGateway? gateway,
  int Function()? clock,
  bool missing = false,
  Future<Uint8List?> Function()? picker,
}) async {
  setTabletViewport(tester, size: size);
  final storage = createMemoryDriftBundle();
  addTearDown(storage.close);
  await seedCompletedOnboardingProfile(storage, stardust: 173);
  if (missing) {
    await storage.profiles.upsertInstalledPack(
      const InstalledPackRecord(
        packId: _extraId,
        version: '1.0.0',
        editionYear: 2026,
        source: kExternalSbpPackSource,
        checksum: 'prior',
        installedAt: 1700000000000,
      ),
    );
  }
  final container = ProviderContainer(
    overrides: buildTestOverrides(
      storage: storage,
      voiceService: RecordingAudioVoiceService(),
      sbpFileGateway: gateway,
      clock: clock,
    ),
  );
  addTearDown(container.dispose);
  container.read(parentGateTokenProvider.notifier).grantAccess();
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: buildStudyBuddyTheme(),
        home: picker == null
            ? const ParentHubScreen(initialTab: ParentHubTab.packs)
            : Scaffold(
                body: Consumer(
                  builder: (context, ref, _) {
                    final state = ref
                        .watch(gameSessionControllerProvider)
                        .valueOrNull;
                    return state == null
                        ? const SizedBox.shrink()
                        : ParentPacksTab(gameState: state, pickFile: picker);
                  },
                ),
              ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return container;
}

void main() {
  for (final size in const [Size(1024, 600), Size(1280, 800)]) {
    testWidgets('Scan, import, upgrade and confirm removal at $size', (
      tester,
    ) async {
      final inbox = InMemorySbpFileGateway(namespace: '/local/sbp_inbox');
      final container = await _mount(tester, size: size, gateway: inbox);
      expect(find.text('系统内置 · 不可卸载'), findsOneWidget);
      expect(_key('uninstall_$_builtinId'), findsNothing);
      expect(_key('installed_$_builtinId'), findsOneWidget);
      expect(_key('import_entry_0'), findsNothing);
      expect(
        tester.getSize(_key('picker_btn')).shortestSide,
        greaterThanOrEqualTo(56),
      );
      final longTitle = '沿着小河前往风车谷 · 数学拓展与思维挑战 · 下雨天也能玩的趣味乐园';
      inbox.putSbpFile(
        fileName: '$longTitle.sbp',
        bytes: await _archive(title: longTitle),
      );
      await _tap(tester, 'scan_btn');
      await _tap(tester, 'import_entry_0');
      expect(_key('status_banner'), findsOneWidget);
      expect(find.textContaining('SHA-256'), findsWidgets);
      expect(_key('installed_$_extraId'), findsOneWidget);
      expect(find.textContaining('2 年级'), findsWidgets);
      expect(find.textContaining('数学'), findsWidgets);
      expect(find.textContaining('安装于'), findsWidgets);
      expect(container.read(installedPacksProvider), hasLength(2));

      final newFile = inbox.putSbpFile(
        fileName: 'windmill-v2.sbp',
        bytes: await _archive(version: '1.1.0'),
      );
      await _manual(tester, '  $newFile  ');
      expect(find.textContaining('更新'), findsWidgets);
      expect(find.textContaining('1.1.0'), findsWidgets);
      expect(container.read(installedPacksProvider).last.version, '1.1.0');
      expect(container.read(installedPacksProvider), hasLength(2));

      await _tap(tester, 'uninstall_$_extraId');
      expect(_key('confirm_dialog'), findsOneWidget);
      expect(find.textContaining('保留'), findsWidgets);
      await _tap(tester, 'confirm_cancel_btn');
      expect(_key('installed_$_extraId'), findsOneWidget);
      await _tap(tester, 'uninstall_$_extraId');
      await _tap(tester, 'confirm_ok_btn');
      expect(_key('installed_$_extraId'), findsNothing);
      expect(_key('status_banner'), findsOneWidget);
      expect(container.read(installedPacksProvider).single.isBuiltin, isTrue);
      expect(container.read(profileStateProvider)?.stardust, 173);
    });
  }

  testWidgets(
    'Rejects malformed paths, wrong SHA-256 and forbidden external content without replacing installed content',
    (tester) async {
      final inbox = InMemorySbpFileGateway(namespace: '/local/sbp_inbox');
      final valid = await _archive();
      final clean = inbox.putSbpFile(fileName: 'v1.sbp', bytes: valid);
      final damaged = inbox.putSbpFile(
        fileName: 'bad.sbp',
        bytes: _tamper(valid),
      );
      final unsafe = inbox.putSbpFile(
        fileName: 'unsafe.sbp',
        bytes: await _archive(title: '外链 https://example.invalid'),
      );
      final container = await _mount(tester, gateway: inbox);
      await _manual(tester, clean);
      final checksum = container.read(installedPacksProvider).last.checksum;
      for (final entry in {
        '  ': '路径',
        '/not-a-pack.sbk': '.sbp',
        'https://example.invalid/unsafe.sbp': '路径',
        '//example.invalid/shared.sbp': '路径',
        '/absent.sbp': '未找到',
        damaged: 'SHA-256',
        unsafe: '外部链接',
      }.entries) {
        await _manual(tester, entry.key);
        expect(_key('error_banner'), findsOneWidget);
        expect(_key('status_banner'), findsNothing);
        expect(
          find.descendant(
            of: _key('error_banner'),
            matching: find.textContaining(entry.value),
          ),
          findsOneWidget,
        );
        expect(container.read(installedPacksProvider).last.checksum, checksum);
        expect(container.read(profileStateProvider)?.stardust, 173);
      }
    },
  );

  testWidgets(
    'Missing restored files can be reimported and dependencies prevent unsafe uninstall',
    (tester) async {
      final inbox = InMemorySbpFileGateway(namespace: '/local/sbp_inbox');
      final base = inbox.putSbpFile(
        fileName: 'base.sbp',
        bytes: await _archive(),
      );
      final addon = inbox.putSbpFile(
        fileName: 'addon.sbp',
        bytes: await _archive(
          packId: _addonId,
          dependencies: [_extraId],
          title: '山谷拓展',
        ),
      );
      final container = await _mount(tester, gateway: inbox, missing: true);
      expect(find.textContaining('本地文件缺失'), findsOneWidget);
      await _manual(tester, addon);
      expect(_key('error_banner'), findsOneWidget);
      expect(find.textContaining('前置'), findsWidgets);
      await _manual(tester, base);
      expect(find.textContaining('本地文件缺失'), findsNothing);
      await _manual(tester, addon);
      expect(container.read(installedPacksProvider), hasLength(3));
      expect(_key('uninstall_$_extraId'), findsNothing);
      expect(find.textContaining('山谷拓展'), findsWidgets);
      await _tap(tester, 'uninstall_$_addonId');
      await _tap(tester, 'confirm_ok_btn');
      expect(_key('uninstall_$_extraId'), findsOneWidget);
    },
  );

  testWidgets(
    'Picker cancellation is quiet and local bytes are verified on selection',
    (tester) async {
      var calls = 0;
      final bytes = await _archive();
      final container = await _mount(
        tester,
        picker: () async => ++calls == 1 ? null : bytes,
      );
      await _tap(tester, 'picker_btn');
      expect(_key('error_banner'), findsNothing);
      expect(_key('status_banner'), findsNothing);
      await _tap(tester, 'picker_btn');
      expect(_key('status_banner'), findsOneWidget);
      expect(container.read(installedPacksProvider).last.packId, _extraId);
    },
  );

  testWidgets(
    'Unreadable inbox and picker errors are recoverable using a fresh file selection',
    (tester) async {
      final bytes = await _archive();
      var first = true;
      final container = await _mount(
        tester,
        gateway: _UnavailableInbox(),
        picker: () async {
          if (first) {
            first = false;
            throw const SbpPackException(
              code: SbpFailureCode.storageUnavailable,
              message: '无法读取所选文件，请重新选择本机内容包。',
            );
          }
          return bytes;
        },
      );
      expect(find.textContaining('无法读取收件箱'), findsOneWidget);
      await _tap(tester, 'picker_btn');
      expect(_key('error_banner'), findsOneWidget);
      expect(find.textContaining('无法读取所选文件'), findsOneWidget);
      expect(container.read(installedPacksProvider).single.isBuiltin, isTrue);
      await _tap(tester, 'picker_btn');
      expect(_key('error_banner'), findsNothing);
      expect(_key('installed_$_extraId'), findsOneWidget);
    },
  );

  testWidgets(
    'Confirming after a parent session has expired cannot remove content',
    (tester) async {
      final gateway = InMemorySbpFileGateway();
      gateway.putSbpFile(fileName: 'local.sbp', bytes: await _archive());
      var now = 1700000000000;
      final container = await _mount(
        tester,
        gateway: gateway,
        clock: () => now,
      );
      await _tap(tester, 'import_entry_0');
      await _tap(tester, 'uninstall_$_extraId');
      now += const Duration(minutes: 16).inMilliseconds;
      await _tap(tester, 'confirm_ok_btn');
      expect(container.read(installedPacksProvider).last.packId, _extraId);
      expect(container.read(parentGateTokenProvider), isNull);
      expect(_key('installed_$_extraId'), findsNothing);
      expect(find.textContaining('重新验证'), findsWidgets);
    },
  );

  testWidgets(
    'A picker returning after parent authorization expires cannot install',
    (tester) async {
      final selection = Completer<Uint8List?>();
      var now = 1700000000000;
      final container = await _mount(
        tester,
        picker: () => selection.future,
        clock: () => now,
      );
      await tester.tap(_key('picker_btn'));
      await tester.pump();
      now += const Duration(minutes: 16).inMilliseconds;
      selection.complete(await _archive());
      await tester.pumpAndSettle();
      expect(container.read(installedPacksProvider).single.isBuiltin, isTrue);
      expect(_key('picker_btn'), findsNothing);
      expect(find.textContaining('重新验证'), findsWidgets);
    },
  );
}
