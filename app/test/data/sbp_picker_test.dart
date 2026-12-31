import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:study_buddy/data/packs/external_pack_store.dart';
import 'package:study_buddy/data/packs/sbp_picker.dart';
import 'package:study_buddy/domain/sbp/sbp.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('local.studybuddy.study_buddy/pack_picker');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('picker reads the private copy once, then cleans it up', () async {
    final dir = Directory.systemTemp.createTempSync('pack_test_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File('${dir.path}/import-001.sbp')
      ..writeAsBytesSync([2, 3, 4]);
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'pickSbp');
      expect(call.arguments, SbpArchiveCodec.kMaxTotalUncompressedBytes);
      return file.path;
    });
    expect(await pickLocalSbp(), [2, 3, 4]);
    expect(file.existsSync(), isFalse);
  });

  test(
    'cancel is silent, while an oversized file returns an actionable error',
    () async {
      messenger.setMockMethodCallHandler(channel, (call) async => null);
      expect(await pickLocalSbp(), isNull);
      messenger.setMockMethodCallHandler(channel, (call) async {
        throw PlatformException(code: 'too_large');
      });
      await expectLater(
        pickLocalSbp(),
        throwsA(
          isA<SbpPackException>().having(
            (e) => e.code,
            'code',
            SbpFailureCode.archiveLimitExceeded,
          ),
        ),
      );
    },
  );

  test(
    'manual import rejects unrelated files and bounds reads before allocation',
    () async {
      final dir = Directory.systemTemp.createTempSync('pack_gateway_');
      addTearDown(() => dir.deleteSync(recursive: true));
      final gateway = LocalDirectorySbpFileGateway(
        inboxDirectoryPath: dir.path,
      );
      final file = File('${dir.path}/test.SBP');
      file.openSync(mode: FileMode.write)
        ..truncateSync(SbpArchiveCodec.kMaxTotalUncompressedBytes + 1)
        ..closeSync();
      await expectLater(
        gateway.readSbpFile(file.path),
        throwsA(
          isA<SbpPackException>().having(
            (e) => e.code,
            'code',
            SbpFailureCode.archiveLimitExceeded,
          ),
        ),
      );
      await expectLater(
        gateway.readSbpFile('${dir.path}/backup.sbk'),
        throwsA(
          isA<SbpPackException>().having(
            (e) => e.code,
            'code',
            SbpFailureCode.invalidArchive,
          ),
        ),
      );
    },
  );
}
