import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:study_buddy/data/audio/audio_voice_service.dart';
import 'package:study_buddy/data/packs/external_pack_store.dart';
import 'package:study_buddy/data/packs/grade_library.dart';
import 'package:study_buddy/data/storage/web_local_game_store.dart';
import 'package:study_buddy/domain/sbp/sbp.dart';
import 'package:study_buddy/features/parent_hub/parent_hub.dart';
import 'package:study_buddy/features/providers/providers.dart';
import 'package:study_buddy/features/shared/theme/theme.dart';
import 'package:study_buddy/features/video_theater/video_theater.dart';

import 'test_harness.dart';

const _base = String.fromEnvironment(
  'STUDY_BUDDY_GRADE_LIBRARY',
  defaultValue: 'assets/grade_library',
);

class _LibraryAssets extends CachingAssetBundle {
  final reads = <String>[];
  Completer<void>? hold;
  bool corrupt = false;
  bool wrongPath = false;
  List<Object>? schoolNotes;

  @override
  Future<ByteData> load(String key) async {
    final file = key.split('/').last;
    expect(key, 'assets/grade_library/$file');
    var bytes = File('$_base/$file').readAsBytesSync();
    if (file.endsWith('.sbp')) {
      reads.add(file);
      if (hold != null) await hold!.future;
      if (corrupt) bytes[bytes.length ~/ 2] ^= 1;
    } else if (wrongPath || schoolNotes != null) {
      final index = jsonDecode(utf8.decode(bytes));
      if (wrongPath) index['packs'][0]['file'] = '../untrusted.sbp';
      if (schoolNotes != null) index['packs'][1]['school_notes'] = schoolNotes;
      bytes = Uint8List.fromList(utf8.encode(jsonEncode(index)));
    }
    return ByteData.sublistView(bytes);
  }
}

class _SlowInbox extends InMemorySbpFileGateway {
  final reading = Completer<void>();
  final resume = Completer<void>();

  @override
  Future<Uint8List> readSbpFile(String path) async {
    reading.complete();
    await resume.future;
    return super.readSbpFile(path);
  }
}

class _SlowRemovalStore extends ExternalPackStoreWeb {
  _SlowRemovalStore(SbpFileGateway gateway) : super(fileGateway: gateway);

  final checking = Completer<void>();
  final resume = Completer<void>();
  bool holdRemoval = false;

  @override
  Future<bool> hasLocalPackPayload(String packId) async {
    if (holdRemoval && !checking.isCompleted) {
      checking.complete();
      await resume.future;
    }
    return super.hasLocalPackPayload(packId);
  }
}

Finder _key(String key) => find.byKey(ValueKey(key));

Uint8List _withVersion(
  GradeEdition book,
  String version, {
  GradeEdition? dependency,
}) {
  const codec = SbpArchiveCodec();
  final archived = codec.decodeAndVerify(
    File('$_base/${book.file}').readAsBytesSync(),
  );
  const path = 'pack.manifest.json';
  final manifest = jsonDecode(utf8.decode(archived.filesByPath[path]!));
  manifest['version'] = version;
  if (dependency != null) manifest['dependencies'].add(dependency.packId);
  return codec
      .encodeSbp(
        packId: book.packId,
        packVersion: version,
        filesByPath: {
          ...archived.filesByPath,
          path: Uint8List.fromList(utf8.encode(jsonEncode(manifest))),
        },
        generatedAtUtc: DateTime.utc(2025),
      )
      .bytes;
}

Future<ProviderContainer> _mount(
  WidgetTester tester,
  Size size,
  _LibraryAssets bundle, {
  ExternalPackStore? store,
}) async {
  setTabletViewport(tester, size: size);
  final storage = createMemoryDriftBundle();
  addTearDown(storage.close);
  await seedCompletedOnboardingProfile(storage, grade: 2, stardust: 40);
  final c = ProviderContainer(
    overrides: [
      ...buildTestOverrides(
        storage: storage,
        voiceService: RecordingAudioVoiceService(),
        externalPackStore: store,
      ),
      gradeLibraryProvider.overrideWithValue(GradeLibrary(bundle: bundle)),
    ],
  );
  addTearDown(c.dispose);
  c.read(parentGateTokenProvider.notifier).grantAccess();
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: c,
      child: MaterialApp(
        theme: buildStudyBuddyTheme(),
        home: const ParentHubScreen(initialTab: ParentHubTab.packs),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return c;
}

void main() {
  test(
    'course versions are numeric, unknown labels never imply an upgrade',
    () {
      expect(compareCourseVersions('1.10.0', '1.9.9'), greaterThan(0));
      expect(compareCourseVersions('1.2.3', '1.20.0'), lessThan(0));
      expect(compareCourseVersions('2.0.0', '1.99.99'), greaterThan(0));
      expect(compareCourseVersions('1.0.1', '1.0.0'), greaterThan(0));
      expect(compareCourseVersions('1.0.01', '1.0.1'), 0);
      expect(compareCourseVersions('1.0.0', 'preview'), isNull);
      expect(compareCourseVersions('local', '1.0.0'), isNull);
      expect(compareCourseVersions('1.0.0-alpha', '1.0.0'), isNull);
    },
  );

  test('an incomplete semester pair cannot mislabel a grade', () async {
    for (final notes in <List<Object>>[
      ['一上'],
      ['一上', '  '],
      ['一上', 1],
    ]) {
      final bundle = _LibraryAssets()..schoolNotes = notes;
      await expectLater(
        GradeLibrary(bundle: bundle).readIndex(),
        throwsFormatException,
      );
    }
  });

  testWidgets('the shelf offers an update only for an older installed edition', (
    tester,
  ) async {
    final assets = _LibraryAssets()..schoolNotes = ['第二册上学期说明', '第二册下学期说明'];
    final c = await _mount(tester, const Size(1024, 528), assets);
    final book = (await c.read(gradeEditionsProvider.future))[1];
    final controller = c.read(gameSessionControllerProvider.notifier);
    await tester.tap(_key('grade_sources'));
    await tester.pumpAndSettle();
    expect(find.text('2 年级用书对照'), findsOneWidget);
    expect(find.text('第二册上学期说明'), findsOneWidget);
    expect(find.text('第二册下学期说明'), findsOneWidget);
    await tester.tap(_key('grade_sources_close'));
    await tester.pumpAndSettle();
    const previous = String.fromEnvironment('STUDY_BUDDY_PREVIOUS_LIBRARY');
    final prior = previous.isEmpty
        ? _withVersion(book, '1.0.0')
        : File('$previous/${book.file}').readAsBytesSync();
    await controller.importExternalSbpBytes(prior);
    await tester.pumpAndSettle();
    InstalledPackSummary installed() => c.read(installedPacksProvider).last;
    final original = installed();
    final install = _key('grade_install_2');
    expect(find.text('更新课程'), findsOneWidget);
    expect(
      find.textContaining('v${original.version} → v${book.version}'),
      findsOneWidget,
    );
    if (previous.isNotEmpty) {
      expect(
        find.textContaining(
          '多 ${book.units - original.unitCount} 课、${book.questions - original.questionCount} 题',
        ),
        findsOneWidget,
      );
    }
    expect(assets.reads, isEmpty);
    await tester.tap(install);
    await tester.pumpAndSettle();
    expect(find.text('更新2年级课程？'), findsOneWidget);
    expect(find.text('等待家长确认…'), findsOneWidget);
    expect(find.text('正在安装年级课程…'), findsNothing);
    expect(assets.reads, isEmpty);
    expect(
      find.descendant(
        of: _key('parent_packs_confirm_dialog'),
        matching: find.textContaining('保留学习记录'),
      ),
      findsOneWidget,
    );
    await tester.tap(_key('parent_packs_confirm_cancel_btn'));
    await tester.pumpAndSettle();
    expect(installed().checksum, original.checksum);
    expect(assets.reads, isEmpty);
    await tester.pump(const Duration(milliseconds: 310));
    await tester.tap(install);
    await tester.pumpAndSettle();
    await tester.tap(find.text('确认更新'));
    await tester.pumpAndSettle();
    expect(assets.reads, [book.file]);
    expect(book.matches(installed()), isTrue);
    expect(_key('grade_update_summary'), findsNothing);
    expect(find.text('已安装'), findsOneWidget);
    expect(find.textContaining('已更新'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'a newer external copy shows a downgrade warning and is not updated automatically',
    (tester) async {
      final assets = _LibraryAssets();
      final c = await _mount(tester, const Size(1024, 528), assets);
      final book = (await c.read(gradeEditionsProvider.future))[1];
      final controller = c.read(gameSessionControllerProvider.notifier);
      await controller.importExternalSbpBytes(_withVersion(book, '1.10.0'));
      await tester.pumpAndSettle();
      expect(find.text('更新课程'), findsNothing);
      expect(find.text('切换版本'), findsOneWidget);
      await tester.tap(_key('grade_install_2'));
      await tester.pumpAndSettle();
      expect(find.textContaining('本机课程版本更高'), findsOneWidget);
      await tester.tap(_key('parent_packs_confirm_cancel_btn'));
      await tester.pumpAndSettle();
      expect(c.read(installedPacksProvider).last.version, '1.10.0');
      expect(assets.reads, isEmpty);
    },
  );

  test(
    'file, bytes and removal retain the original parent through commit',
    () async {
      final inbox = _SlowInbox();
      final store = _SlowRemovalStore(inbox);
      final storage = createMemoryDriftBundle();
      addTearDown(storage.close);
      await seedCompletedOnboardingProfile(storage, stardust: 34);
      final c = ProviderContainer(
        overrides: buildTestOverrides(
          storage: storage,
          voiceService: RecordingAudioVoiceService(),
          sbpFileGateway: inbox,
          externalPackStore: store,
        ),
      );
      addTearDown(c.dispose);
      await c.read(gameSessionControllerProvider.future);
      final controller = c.read(gameSessionControllerProvider.notifier);
      final bundle = _LibraryAssets();
      final assets = GradeLibrary(bundle: bundle);
      final grade = (await assets.readIndex()).first;
      final bytes = await assets.readVerified(grade);
      final path = inbox.putSbpFile(fileName: grade.file, bytes: bytes);
      await expectLater(
        controller.importExternalSbpBytes(bytes),
        throwsStateError,
      );
      await expectLater(
        controller.importExternalSbpFile(path),
        throwsStateError,
      );
      await expectLater(
        controller.uninstallExternalPack(grade.packId),
        throwsStateError,
      );
      expect(inbox.reading.isCompleted, isFalse);

      final gate = c.read(parentGateTokenProvider.notifier);
      gate.grantAccess();
      final read = expectLater(
        controller.importExternalSbpFile(path),
        throwsA(
          isA<SbpPackException>().having(
            (e) => e.rolledBack,
            'rolledBack',
            true,
          ),
        ),
      );
      await inbox.reading.future;
      final queued = expectLater(
        controller.importExternalSbpBytes(bytes),
        throwsStateError,
      );
      gate.revoke();
      gate.grantAccess();
      inbox.resume.complete();
      await Future.wait([read, queued]);
      expect(await store.hasLocalPackPayload(grade.packId), isFalse);
      expect(await storage.profiles.listInstalledPacks(), hasLength(1));

      await controller.importExternalSbpBytes(bytes);
      store.holdRemoval = true;
      final removal = expectLater(
        controller.uninstallExternalPack(grade.packId),
        throwsStateError,
      );
      await store.checking.future;
      gate.revoke();
      gate.grantAccess();
      store.resume.complete();
      await removal;
      expect(await store.hasLocalPackPayload(grade.packId), isTrue);
      expect(await storage.profiles.listInstalledPacks(), hasLength(2));
      expect((await storage.profiles.getPrimaryProfile())!.stardust, 34);
      await controller.uninstallExternalPack(grade.packId);
      expect(c.read(installedPacksProvider), hasLength(1));
    },
  );

  test(
    'a path outside the catalogue cannot redirect the bundled read',
    () async {
      final bundle = _LibraryAssets()..wrongPath = true;
      await expectLater(
        GradeLibrary(bundle: bundle).readIndex(),
        throwsFormatException,
      );
      expect(bundle.reads, isEmpty);
    },
  );

  for (final size in const [Size(1024, 528), Size(1280, 800)]) {
    testWidgets(
      'offline shelf only opens chosen edition, rejects repeat taps and reinstalls at $size',
      (tester) async {
        final assets = _LibraryAssets();
        final c = await _mount(tester, size, assets);
        final index = await c.read(gradeEditionsProvider.future);
        expect(index.map((e) => e.grade), [1, 2, 3, 4, 5]);
        expect(assets.reads, isEmpty);
        expect(find.text(index[1].title), findsOneWidget);
        await tester.tap(_key('grade_sources'));
        await tester.pumpAndSettle();
        expect(find.textContaining('肖杨'), findsOneWidget);
        expect(find.textContaining('旧版过渡'), findsOneWidget);
        await tester.tap(_key('grade_sources_close'));
        await tester.pumpAndSettle();
        expect(assets.reads, isEmpty);
        for (var i = 1; i <= 5; i++) {
          expect(
            tester.getSize(_key('grade_pick_$i')).shortestSide,
            greaterThanOrEqualTo(56),
          );
        }
        await tester.tap(_key('grade_pick_3'));
        await tester.pumpAndSettle();
        expect(find.text(index[2].title), findsOneWidget);
        final install = _key('grade_install_3');
        await tester.tap(install);
        await tester.tap(install);
        await tester.pumpAndSettle();
        expect(assets.reads, [index[2].file]);
        expect(find.text('已安装'), findsOneWidget);
        expect(c.read(installedPacksProvider), hasLength(2));
        final controller = c.read(gameSessionControllerProvider.notifier);
        await expectLater(
          controller.installGradeEdition(index[2]),
          throwsStateError,
        );
        final remove = _key('parent_packs_uninstall_${index[2].packId}');
        await tester.ensureVisible(remove);
        await tester.pumpAndSettle();
        await tester.tap(remove);
        await tester.pumpAndSettle();
        await tester.tap(_key('parent_packs_confirm_ok_btn'));
        await tester.pumpAndSettle();
        expect(c.read(installedPacksProvider), hasLength(1));
        await tester.ensureVisible(install);
        await tester.pumpAndSettle();
        await tester.tap(install);
        await tester.pumpAndSettle();
        expect(c.read(installedPacksProvider), hasLength(2));
        expect(assets.reads, [index[2].file, index[2].file]);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'a different local edition requires confirmation even with the same version',
    (tester) async {
      final bundle = _LibraryAssets();
      final c = await _mount(tester, const Size(1024, 528), bundle);
      final book = (await c.read(gradeEditionsProvider.future))[1];
      final provider = c.read(gameSessionControllerProvider.notifier);
      final catalog = await GradeLibrary(bundle: bundle).readVerified(book);
      const codec = SbpArchiveCodec();
      final contents = codec.decodeAndVerify(catalog);
      // Same pack ID and version, different packaging and archive checksum.
      final other = codec.encodeSbp(
        packId: book.packId,
        packVersion: book.version,
        filesByPath: contents.filesByPath,
        generatedAtUtc: DateTime.utc(2025),
      );
      await provider.importExternalSbpBytes(other.bytes);
      await tester.pumpAndSettle();
      InstalledPackSummary installed() => c.read(installedPacksProvider).last;
      expect(installed().checksum, other.archiveSha256);
      expect(find.text('切换版本'), findsOneWidget);
      await expectLater(provider.installGradeEdition(book), throwsStateError);
      await expectLater(
        provider.installGradeEdition(book, replacingChecksum: 'old'),
        throwsStateError,
      );

      final install = _key('grade_install_2');
      await tester.tap(install);
      await tester.pumpAndSettle();
      expect(find.textContaining('文件内容不同'), findsOneWidget);
      await tester.tap(_key('parent_packs_confirm_cancel_btn'));
      await tester.pumpAndSettle();
      expect(installed().checksum, other.archiveSha256);

      await tester.pump(const Duration(milliseconds: 310));
      await tester.tap(install);
      await tester.pumpAndSettle();
      await tester.tap(_key('parent_packs_confirm_ok_btn'));
      await tester.pumpAndSettle();
      expect(book.matches(installed()), isTrue);
      expect(find.textContaining('已重新安装'), findsOneWidget);
      expect(find.textContaining('已更新'), findsNothing);
      expect(find.text('已安装'), findsOneWidget);

      // A transferred snapshot has metadata but not the actual course payload.
      final store = c.read(externalPackStoreProvider) as ExternalPackStoreWeb;
      await store.deleteLocalPackPayload(book.packId);
      await provider.reload();
      await tester.pumpAndSettle();
      expect(installed().isMissingLocalFiles, isTrue);
      expect(find.text(book.title), findsNWidgets(2));
      expect(find.textContaining('请在上方选择相应年级'), findsOneWidget);
      await tester.ensureVisible(install);
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 310));
      await tester.tap(install);
      await tester.pumpAndSettle();
      expect(installed().isMissingLocalFiles, isFalse);
      expect(book.matches(installed()), isTrue);
      expect(c.read(profileStateProvider)?.stardust, 40);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'an unreadable newer edition still needs confirmation before replacement',
    (tester) async {
      final assets = _LibraryAssets();
      final c = await _mount(tester, const Size(1024, 528), assets);
      final index = await c.read(gradeEditionsProvider.future);
      final book = index[1], dependency = index[2];
      final controller = c.read(gameSessionControllerProvider.notifier);
      final store = c.read(externalPackStoreProvider) as ExternalPackStoreWeb;
      InstalledPackSummary current() => c
          .read(installedPacksProvider)
          .singleWhere((pack) => pack.packId == book.packId);
      await controller.importExternalSbpBytes(
        File('$_base/${dependency.file}').readAsBytesSync(),
      );
      await controller.importExternalSbpBytes(
        _withVersion(book, '9.0.0', dependency: dependency),
      );
      expect(current().loadError, isNull);
      await store.deleteLocalPackPayload(dependency.packId);
      await controller.reload();
      await tester.pumpAndSettle();
      final blocked = current();
      expect(blocked.loadError, contains('前置'));
      expect(blocked.isMissingLocalFiles, isFalse);
      expect(await store.hasLocalPackPayload(book.packId), isTrue);
      expect(find.textContaining('替换同编号的课程文件'), findsOneWidget);
      expect(find.text('更新课程'), findsNothing);
      expect(find.text('切换版本'), findsOneWidget);
      await expectLater(controller.installGradeEdition(book), throwsStateError);
      await tester.tap(_key('grade_install_2'));
      await tester.pumpAndSettle();
      expect(find.textContaining('本机课程版本更高'), findsOneWidget);
      expect(find.textContaining('暂时无法加载'), findsOneWidget);
      await tester.tap(_key('parent_packs_confirm_cancel_btn'));
      await tester.pumpAndSettle();
      expect(assets.reads, isEmpty);
      expect(current().checksum, blocked.checksum);

      // Restoring the dependency after cancelling should revive this edition.
      await controller.importExternalSbpBytes(
        File('$_base/${dependency.file}').readAsBytesSync(),
      );
      await tester.pumpAndSettle();
      expect(current().loadError, isNull);
      expect(current().version, '9.0.0');
      expect(current().checksum, blocked.checksum);

      // A pending replacement must not also replace a newly imported version.
      assets.hold = Completer<void>();
      final stale = expectLater(
        controller.installGradeEdition(
          book,
          replacingChecksum: blocked.checksum,
        ),
        throwsStateError,
      );
      expect(assets.reads, [book.file]);
      await controller.importExternalSbpBytes(_withVersion(book, '9.1.0'));
      assets.hold!.complete();
      await stale;
      await tester.pumpAndSettle();
      expect(current().version, '9.1.0');
      expect(current().checksum, isNot(blocked.checksum));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'IO retains downgrade confirmation when only the manifest is missing',
    (tester) async {
      final root = Directory.systemTemp.createTempSync('grade_io_');
      addTearDown(() => root.deleteSync(recursive: true));
      final store = ExternalPackStoreIo(installedPacksRootPath: root.path);
      final assets = _LibraryAssets();
      final c = await _mount(
        tester,
        const Size(1024, 528),
        assets,
        store: store,
      );
      final book = (await c.read(gradeEditionsProvider.future))[1];
      final controller = c.read(gameSessionControllerProvider.notifier);
      InstalledPackSummary current() => c.read(installedPacksProvider).last;
      final dir = Directory('${root.path}/${book.packId}');
      final curriculum = File('${dir.path}/curriculum.json');
      await tester.runAsync(() async {
        await controller.importExternalSbpBytes(_withVersion(book, '9.0.0'));
        await File('${dir.path}/pack.manifest.json').delete();
        await controller.reload();
      });
      await tester.pumpAndSettle();
      expect(curriculum.existsSync(), isTrue);
      expect(current().isMissingLocalFiles, isFalse);
      expect(current().loadError, isNotNull);
      await expectLater(controller.installGradeEdition(book), throwsStateError);
      await tester.tap(_key('grade_install_2'));
      await tester.pumpAndSettle();
      expect(find.textContaining('本机课程版本更高'), findsOneWidget);
      await tester.tap(_key('parent_packs_confirm_cancel_btn'));
      await tester.pumpAndSettle();
      expect(current().version, '9.0.0');
      expect(curriculum.existsSync(), isTrue);
      expect(assets.reads, isEmpty);

      await tester.runAsync(() async {
        await dir.delete(recursive: true);
        await controller.reload();
        expect(current().isMissingLocalFiles, isTrue);
        await controller.installGradeEdition(book);
      });
      await tester.pumpAndSettle();
      expect(book.matches(current()), isTrue);
      expect(assets.reads, [book.file]);
      expect(c.read(profileStateProvider)?.stardust, 40);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'an unreadable matching edition can be repaired without losing progress',
    (tester) async {
      final kv = InMemoryKeyValueBackend();
      final store = ExternalPackStoreWeb(kvBackend: kv);
      final assets = _LibraryAssets();
      final c = await _mount(
        tester,
        const Size(1024, 528),
        assets,
        store: store,
      );
      final book = (await c.read(gradeEditionsProvider.future))[1];
      final controller = c.read(gameSessionControllerProvider.notifier);
      InstalledPackSummary current() => c.read(installedPacksProvider).last;
      await controller.importExternalSbpBytes(
        File('$_base/${book.file}').readAsBytesSync(),
      );
      final raw = jsonDecode(kv.read(store.storageKey)!);
      raw[book.packId]['sbp_base64'] = 'damaged';
      kv.write(store.storageKey, jsonEncode(raw));
      await controller.reload();
      await tester.pumpAndSettle();
      expect(current().loadError, isNotNull);
      expect(current().checksum, 'sha256:${book.digest}');
      expect(book.matches(current()), isFalse);
      await expectLater(controller.installGradeEdition(book), throwsStateError);
      expect(find.text('修复课程'), findsOneWidget);
      expect(find.text('已安装'), findsNothing);
      expect(find.text('更新课程'), findsNothing);
      await tester.tap(_key('grade_install_2'));
      await tester.pumpAndSettle();
      expect(find.text('确认修复'), findsOneWidget);
      expect(find.textContaining('文件内容不同'), findsNothing);
      expect(assets.reads, isEmpty);
      // A new parent session cannot accept the previous session's dialog.
      final gate = c.read(parentGateTokenProvider.notifier);
      gate.revoke();
      gate.grantAccess();
      await tester.tap(_key('parent_packs_confirm_ok_btn'));
      await tester.pumpAndSettle();
      expect(assets.reads, isEmpty);
      expect(kv.read(store.storageKey), jsonEncode(raw));
      expect(current().loadError, isNotNull);

      await tester.pump(const Duration(milliseconds: 310));
      await tester.tap(_key('grade_install_2'));
      await tester.pumpAndSettle();
      await tester.tap(_key('parent_packs_confirm_ok_btn'));
      await tester.pumpAndSettle();
      expect(find.textContaining('已重新安装'), findsOneWidget);
      expect(find.text('已安装'), findsOneWidget);
      await controller.reload();
      await tester.pumpAndSettle();
      expect(current().loadError, isNull);
      expect(book.matches(current()), isTrue);
      expect(c.read(profileStateProvider)?.stardust, 40);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'checksum mismatch leaves progress and files intact and can be retried',
    (tester) async {
      final assets = _LibraryAssets()..corrupt = true;
      final c = await _mount(tester, const Size(1024, 600), assets);
      await tester.tap(_key('grade_install_2'));
      await tester.pumpAndSettle();
      expect(find.textContaining('课程文件与本机目录不符'), findsOneWidget);
      expect(c.read(installedPacksProvider), hasLength(1));
      assets.corrupt = false;
      // The previous tap retains the shared 300 ms accidental-tap guard.
      await tester.pump(const Duration(milliseconds: 301));
      await tester.tap(_key('grade_install_2'));
      await tester.pumpAndSettle();
      expect(assets.reads, hasLength(2));
      expect(c.read(installedPacksProvider), hasLength(2));
      expect(
        c.read(gameSessionControllerProvider).requireValue.profile!.stardust,
        40,
      );
    },
  );

  testWidgets(
    'young readers can toggle full narration pinyin without a voice engine',
    (tester) async {
      final c = await _mount(tester, const Size(1024, 528), _LibraryAssets());
      final edition = (await c.read(gradeEditionsProvider.future))[1];
      await c
          .read(gameSessionControllerProvider.notifier)
          .installGradeEdition(edition);
      await tester.pumpAndSettle();
      final pack = c.read(gameSessionControllerProvider).requireValue.pack;
      final guide = pack.materials.firstWhere(
        (m) => m.grade == 2 && m.subject == 'math',
      );
      final slide = guide.slides.first;
      expect(slide.pinyinText, isNotEmpty);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: c,
          child: MaterialApp(
            theme: buildStudyBuddyTheme(),
            home: VideoLessonPlayerScreen(videoId: guide.relatedVideoId!),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(slide.bodyText), findsOneWidget);
      expect(find.text(slide.pinyinText!), findsOneWidget);
      await tester.tap(_key('video_pinyin_btn'));
      await tester.pumpAndSettle();
      expect(find.text(slide.pinyinText!), findsNothing);
      expect(find.text(slide.bodyText), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'gate revoked or replaced before the read completes leaves only the starter',
    (tester) async {
      final assets = _LibraryAssets()..hold = Completer<void>();
      final c = await _mount(tester, const Size(1024, 600), assets);
      final book = (await c.read(gradeEditionsProvider.future)).first;
      final controller = c.read(gameSessionControllerProvider.notifier);
      final pending = expectLater(
        controller.installGradeEdition(book),
        throwsStateError,
      );
      final gate = c.read(parentGateTokenProvider.notifier);
      gate.revoke();
      await expectLater(controller.installGradeEdition(book), throwsStateError);
      gate.grantAccess();
      assets.hold!.complete();
      await pending;
      await tester.pumpAndSettle();
      expect(assets.reads, hasLength(1));
      expect(c.read(installedPacksProvider), hasLength(1));
    },
  );
}
