import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:study_buddy/data/backup/backup_documents.dart';
import 'package:study_buddy/data/backup/backup_service.dart';
import 'package:study_buddy/data/storage/web_local_game_store.dart';
import 'package:study_buddy/domain/backup/backup.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('local.studybuddy.study_buddy/pack_picker');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const limit = BackupArchiveCodec.kMaxTotalUncompressedBytes;
  late Directory dir;
  late File scratch;
  late BackupExportResult export;

  setUpAll(() async {
    final store = WebLocalGameStore(backend: InMemoryKeyValueBackend());
    export = await createBackupService(bundle: store).exportBackupBytes();
    await store.close();
  });

  setUp(() {
    dir = Directory.systemTemp.createTempSync('sbk_document_test_');
    scratch = File('${dir.path}/cache.sbk');
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
    dir.deleteSync(recursive: true);
  });

  for (final active in [true, false]) {
    test(
      'picked document is cleared after return, session active=$active',
      () async {
        var authorized = true;
        messenger.setMockMethodCallHandler(channel, (call) async {
          expect(call.method, 'pickSbk');
          expect(call.arguments, limit);
          authorized = active;
          scratch.writeAsBytesSync(export.bytes);
          return {'path': scratch.path, 'name': 'saved.SBK'};
        });
        final selected = await pickBackupDocument(() => authorized);
        if (active) {
          expect(selected?.bytes, export.bytes);
          expect(selected?.name, 'saved.SBK');
        } else {
          expect(selected, isNull);
        }
        expect(scratch.existsSync(), isFalse);
      },
    );

    test(
      'save requires a second authorization before commit, active=$active',
      () async {
        var authorized = true;
        final calls = <String>[];
        messenger.setMockMethodCallHandler(channel, (call) async {
          calls.add(call.method);
          if (call.method == 'createSbk') {
            expect(call.arguments['limit'], limit);
            expect(call.arguments['name'], export.suggestedFileName);
            scratch.createSync();
            authorized = active;
            return {'path': scratch.path, 'name': 'renamed.sbk'};
          }
          expect(call.arguments['path'], scratch.path);
          expect(call.arguments['commit'], active);
          expect(scratch.readAsBytesSync(), active ? export.bytes : isEmpty);
          return null;
        });
        final name = await saveBackupDocument(export, () => authorized);
        expect(name, active ? 'renamed.sbk' : null);
        expect(calls, ['createSbk', 'finishSbk']);
        expect(scratch.existsSync(), isFalse);
      },
    );
  }

  test(
    'cancellation is quiet and inactive sessions never reach the host',
    () async {
      final calls = <String>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call.method);
        return null;
      });
      for (final active in [false, true]) {
        expect(await pickBackupDocument(() => active), isNull);
        expect(await saveBackupDocument(export, () => active), isNull);
      }
      expect(calls, ['pickSbk', 'createSbk']);
      expect(dir.listSync(), isEmpty);
    },
  );

  test(
    'an occupied destination is refused and application staging is removed',
    () async {
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'createSbk') {
          scratch.createSync();
          return {'path': scratch.path, 'name': 'existing.sbk'};
        }
        throw PlatformException(code: 'exists');
      });
      await expectLater(
        saveBackupDocument(export, () => true),
        throwsA(
          isA<BackupException>().having(
            (e) => e.message,
            'reason',
            contains('另选名称'),
          ),
        ),
      );
      expect(scratch.existsSync(), isFalse);
    },
  );

  test(
    'oversized and unrelated documents are rejected before reading',
    () async {
      final gateway = LocalDirectoryBackupFileGateway(directoryPath: dir.path);
      for (final name in ['backup.sbp', 'large.sbk']) {
        final file = File('${dir.path}/$name')..createSync();
        if (name.endsWith('.sbk')) {
          file.openSync(mode: FileMode.write)
            ..truncateSync(limit + 1)
            ..closeSync();
        }
        await expectLater(
          gateway.readBackupFile(file.path),
          throwsA(isA<BackupException>()),
        );
        expect(file.existsSync(), isTrue);
        messenger.setMockMethodCallHandler(channel, (call) async {
          scratch.openSync(mode: FileMode.write)
            ..truncateSync(file.lengthSync())
            ..closeSync();
          return {'path': scratch.path, 'name': name};
        });
        await expectLater(
          pickBackupDocument(() => true),
          throwsA(isA<BackupException>()),
        );
        expect(scratch.existsSync(), isFalse);
      }
    },
  );

  test('quick exports in the same second preserve both versions on disk and in memory', () async {
    for (final gateway in <BackupFileGateway>[
      InMemoryBackupFileGateway(),
      LocalDirectoryBackupFileGateway(directoryPath: dir.path),
    ]) {
      final first = await gateway.writeBackupFile(
        fileName: 'family.sbk',
        bytes: Uint8List.fromList([1]),
      );
      final second = await gateway.writeBackupFile(
        fileName: 'family.sbk',
        bytes: Uint8List.fromList([2]),
      );
      expect(first, isNot(second));
      expect(await gateway.readBackupFile(first), [1]);
      expect(await gateway.readBackupFile(second), [2]);
      final list = await gateway.listBackupFiles();
      expect(list.map((entry) => entry.fileName).toSet(), hasLength(2));
    }
  });
}
