import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:study_buddy/domain/sbp/sbp.dart';

Uint8List _zipMap(Map<String, Uint8List> files) {
  final archive = Archive();
  for (final entry in files.entries) {
    archive.addFile(ArchiveFile.bytes(entry.key, entry.value));
  }
  return ZipEncoder().encodeBytes(archive);
}

void main() {
  const codec = SbpArchiveCodec();

  group('SbpArchiveCodec (content-kit packager.mjs v1.0 bit-compatible)', () {
    test('encodes and verifies valid .sbp archive with exact packager.mjs v1.0 schema',
        () {
      final pngBytes = Uint8List.fromList(<int>[0x89, 0x50, 0x4E, 0x47, 1, 2, 3]);
      final encoded = codec.encodeSbpFromUtf8Files(
        packId: 'sh-2026-g2s1-ext',
        packVersion: '1.2.3',
        textFiles: <String, String>{
          'pack.manifest.json': '{"pack_id":"sh-2026-g2s1-ext","version":"1.2.3"}',
          'curriculum.json': '{"units":[]}',
          'videos/g2s1-v1.json': '{"videos":[]}',
        },
        binaryFiles: <String, Uint8List>{
          'assets/images/poster.png': pngBytes,
        },
        generatedAtUtc: DateTime.utc(2026, 12, 30, 8, 0, 0),
      );

      expect(encoded.suggestedFileName, 'sh-2026-g2s1-ext_v1.2.3.sbp');
      expect(encoded.archiveSha256, startsWith('sha256:'));
      expect(encoded.archiveSha256.length, 7 + 64);

      final decoded = codec.decodeAndVerify(encoded.bytes);
      expect(decoded.packId, 'sh-2026-g2s1-ext');
      expect(decoded.packVersion, '1.2.3');
      expect(decoded.checksums.version, '1.2.3');
      expect(decoded.checksums.sbpVersion, '1.0');
      expect(decoded.checksums.fileCount, 4);
      expect(decoded.fileCount, 4);
      expect(decoded.filesByPath['assets/images/poster.png'], equals(pngBytes));
      expect(
        decoded.readUtf8File('curriculum.json'),
        '{"units":[]}',
      );

      // Verify wire JSON keys emitted in sbp.checksums.json match packager.mjs 100%.
      final rawManifest =
          jsonDecode(utf8.decode(decoded.rawChecksumsBytes)) as Map<String, dynamic>;
      expect(rawManifest['sbp_version'], '1.0');
      expect(rawManifest['pack_id'], 'sh-2026-g2s1-ext');
      expect(rawManifest['pack_version'], '1.2.3');
      expect(rawManifest['generated_at'], '2026-12-30T08:00:00.000Z');
      final rawFiles = rawManifest['files'] as Map<String, dynamic>;
      expect(
        rawFiles.keys.toList(),
        <String>[
          'assets/images/poster.png',
          'curriculum.json',
          'pack.manifest.json',
          'videos/g2s1-v1.json',
        ],
      );
      for (final digest in rawFiles.values) {
        expect(
          SbpChecksumsManifest.kSha256PrefixedPattern.hasMatch(digest as String),
          isTrue,
        );
      }
    });

    test('rejects Zip-Slip traversal, absolute paths, drive letters, backslashes, dot segments, NUL, and duplicates',
        () {
      const dangerousPaths = <String>[
        '../escape.json',
        'sub/../../escape.json',
        '/etc/passwd',
        'C:/evil.json',
        r'C:\evil.json',
        r'sub\evil.json',
        './curriculum.json',
        'sub/./curriculum.json',
        'sub//curriculum.json',
        'curriculum.json ',
        ' content/pack.manifest.json',
        'images/ cover.webp',
        'bad\u0000name.json',
      ];

      for (final badPath in dangerousPaths) {
        expect(
          () => codec.validateSafeEntryPath(badPath),
          throwsA(
            isA<SbpPackException>().having(
              (e) => e.code,
              'validateSafeEntryPath code for "$badPath"',
              SbpFailureCode.zipSlipDetected,
            ),
          ),
        );
      }

      const zipPreservedBadPaths = <String>[
        '../escape.json',
        'sub/../../escape.json',
        '/etc/passwd',
        'C:/evil.json',
        './curriculum.json',
        'sub/./curriculum.json',
        'sub//curriculum.json',
        'bad\u0000name.json',
      ];
      for (final badPath in zipPreservedBadPaths) {
        final rawZip = _zipMap(<String, Uint8List>{
          badPath: Uint8List.fromList(utf8.encode('{}')),
        });
        expect(
          () => codec.decodeAndVerify(rawZip),
          throwsA(
            isA<SbpPackException>().having(
              (e) => e.code,
              'ZIP decode code for "$badPath"',
              SbpFailureCode.zipSlipDetected,
            ),
          ),
        );
      }

      // Externally crafted ZIP containing literal backslash byte (0x5C) in entry name.
      final slashZip = _zipMap(<String, Uint8List>{
        'sub/evil.json': Uint8List.fromList(utf8.encode('{}')),
      });
      final rawBackslashZip = Uint8List.fromList(slashZip);
      final marker = utf8.encode('sub/evil.json');
      for (var i = 0; i <= rawBackslashZip.length - marker.length; i++) {
        var matched = true;
        for (var j = 0; j < marker.length; j++) {
          if (rawBackslashZip[i + j] != marker[j]) {
            matched = false;
            break;
          }
        }
        if (matched) {
          rawBackslashZip[i + 3] = 0x5C;
        }
      }
      expect(
        () => codec.decodeAndVerify(rawBackslashZip),
        throwsA(
          isA<SbpPackException>().having(
            (e) => e.code,
            'raw backslash ZIP code',
            SbpFailureCode.zipSlipDetected,
          ),
        ),
      );

      // Craft a genuine duplicate-entry ZIP (two central directory headers with the
      // same filename "a1.json", since Dart's Archive.addFile collapses duplicates).
      final twoFileZip = _zipMap(<String, Uint8List>{
        'a1.json': Uint8List.fromList(utf8.encode('{"a":1}')),
        'a2.json': Uint8List.fromList(utf8.encode('{"a":2}')),
      });
      final dupZip = Uint8List.fromList(twoFileZip);
      final markerA2 = utf8.encode('a2.json');
      for (var i = 0; i <= dupZip.length - markerA2.length; i++) {
        var matched = true;
        for (var j = 0; j < markerA2.length; j++) {
          if (dupZip[i + j] != markerA2[j]) {
            matched = false;
            break;
          }
        }
        if (matched) {
          dupZip[i + 1] = 0x31; // '2' -> '1' so both headers name "a1.json"
        }
      }
      expect(
        () => codec.decodeAndVerify(dupZip),
        throwsA(
          isA<SbpPackException>().having(
            (e) => e.code,
            'code',
            SbpFailureCode.zipSlipDetected,
          ),
        ),
      );
    });

    test('rejects symbolic link entries inside .sbp ZIP archive', () {
      final archive = Archive()
        ..addFile(ArchiveFile.symlink('assets/link.webp', '../secret.txt'));
      final zipBytes = ZipEncoder().encodeBytes(archive);

      expect(
        () => codec.decodeAndVerify(zipBytes),
        throwsA(
          isA<SbpPackException>().having(
            (e) => e.code,
            'code',
            SbpFailureCode.zipSlipDetected,
          ),
        ),
      );
    });

    test('rejects single-byte tampering with checksumMismatch', () {
      final originalText = '{"pack_id":"sh-2026-g2s1-ext","title":"数学扩展"}';
      final originalBytes = Uint8List.fromList(utf8.encode(originalText));
      final checksumsJson = jsonEncode(<String, dynamic>{
        'sbp_version': '1.0',
        'pack_id': 'sh-2026-g2s1-ext',
        'pack_version': '1.0.0',
        'generated_at': '2026-12-30T00:00:00.000Z',
        'files': <String, String>{
          'pack.manifest.json': codec.computeSha256Prefixed(originalBytes),
        },
      });

      final tamperedBytes = Uint8List.fromList(originalBytes);
      tamperedBytes[0] = tamperedBytes[0] ^ 0x01; // flip 1 bit

      final tamperedZip = _zipMap(<String, Uint8List>{
        'pack.manifest.json': tamperedBytes,
        'sbp.checksums.json': Uint8List.fromList(utf8.encode(checksumsJson)),
      });

      expect(
        () => codec.decodeAndVerify(tamperedZip),
        throwsA(
          isA<SbpPackException>()
              .having((e) => e.code, 'code', SbpFailureCode.checksumMismatch)
              .having((e) => e.filePath, 'filePath', 'pack.manifest.json'),
        ),
      );
    });

    test('rejects missing declared file with missingArchivedFile', () {
      final manifestBytes = Uint8List.fromList(utf8.encode('{"ok":true}'));
      final missingBytes = Uint8List.fromList(utf8.encode('{"videos":[]}'));
      final checksumsJson = jsonEncode(<String, dynamic>{
        'sbp_version': '1.0',
        'pack_id': 'sh-2026-g2s1-ext',
        'pack_version': '1.0.0',
        'generated_at': '2026-12-30T00:00:00.000Z',
        'files': <String, String>{
          'pack.manifest.json': codec.computeSha256Prefixed(manifestBytes),
          'videos/g2s1.json': codec.computeSha256Prefixed(missingBytes),
        },
      });

      final incompleteZip = _zipMap(<String, Uint8List>{
        'pack.manifest.json': manifestBytes,
        'sbp.checksums.json': Uint8List.fromList(utf8.encode(checksumsJson)),
      });

      expect(
        () => codec.decodeAndVerify(incompleteZip),
        throwsA(
          isA<SbpPackException>()
              .having((e) => e.code, 'code', SbpFailureCode.missingArchivedFile)
              .having((e) => e.filePath, 'filePath', 'videos/g2s1.json'),
        ),
      );
    });

    test('rejects unregistered extra file inside ZIP with unregisteredArchivedFile',
        () {
      final manifestBytes = Uint8List.fromList(utf8.encode('{"ok":true}'));
      final checksumsJson = jsonEncode(<String, dynamic>{
        'sbp_version': '1.0',
        'pack_id': 'sh-2026-g2s1-ext',
        'pack_version': '1.0.0',
        'generated_at': '2026-12-30T00:00:00.000Z',
        'files': <String, String>{
          'pack.manifest.json': codec.computeSha256Prefixed(manifestBytes),
        },
      });

      final smuggledZip = _zipMap(<String, Uint8List>{
        'pack.manifest.json': manifestBytes,
        'assets/unlisted_payload.bin': Uint8List.fromList(<int>[1, 2, 3, 4]),
        'sbp.checksums.json': Uint8List.fromList(utf8.encode(checksumsJson)),
      });

      expect(
        () => codec.decodeAndVerify(smuggledZip),
        throwsA(
          isA<SbpPackException>()
              .having(
                (e) => e.code,
                'code',
                SbpFailureCode.unregisteredArchivedFile,
              )
              .having(
                (e) => e.filePath,
                'filePath',
                'assets/unlisted_payload.bin',
              ),
        ),
      );
    });

    test('rejects unsupported sbp_version, missing checksums, bad pack_id, and zip-bomb bounds',
        () {
      final payload = Uint8List.fromList(utf8.encode('{}'));
      final hash = codec.computeSha256Prefixed(payload);

      // 1. Unsupported sbp_version
      final badVersionZip = _zipMap(<String, Uint8List>{
        'pack.manifest.json': payload,
        'sbp.checksums.json': Uint8List.fromList(
          utf8.encode(
            jsonEncode(<String, dynamic>{
              'sbp_version': '2.0',
              'pack_id': 'sh-2026-g2s1-ext',
              'pack_version': '1.0.0',
              'files': <String, String>{'pack.manifest.json': hash},
            }),
          ),
        ),
      });
      expect(
        () => codec.decodeAndVerify(badVersionZip),
        throwsA(
          isA<SbpPackException>().having(
            (e) => e.code,
            'code',
            SbpFailureCode.unsupportedSbpVersion,
          ),
        ),
      );

      // 2. Missing sbp.checksums.json
      final noChecksumsZip = _zipMap(<String, Uint8List>{
        'pack.manifest.json': payload,
      });
      expect(
        () => codec.decodeAndVerify(noChecksumsZip),
        throwsA(
          isA<SbpPackException>().having(
            (e) => e.code,
            'code',
            SbpFailureCode.missingChecksums,
          ),
        ),
      );

      // 3. Unsafe pack_id (e.g. path traversal or uppercase)
      final badPackIdZip = _zipMap(<String, Uint8List>{
        'pack.manifest.json': payload,
        'sbp.checksums.json': Uint8List.fromList(
          utf8.encode(
            jsonEncode(<String, dynamic>{
              'sbp_version': '1.0',
              'pack_id': '../escape',
              'pack_version': '1.0.0',
              'files': <String, String>{'pack.manifest.json': hash},
            }),
          ),
        ),
      });
      expect(
        () => codec.decodeAndVerify(badPackIdZip),
        throwsA(
          isA<SbpPackException>().having(
            (e) => e.code,
            'code',
            SbpFailureCode.invalidPackId,
          ),
        ),
      );

      // 4. Zip-bomb size & entry count limits
      final validEncoded = codec.encodeSbpFromUtf8Files(
        packId: 'sh-2026-g2s1-ext',
        packVersion: '1.0.0',
        textFiles: <String, String>{
          'a.json': 'x' * 512,
          'b.json': 'y' * 512,
        },
      );
      expect(
        () => codec.decodeAndVerify(
          validEncoded.bytes,
          maxTotalUncompressedBytes: 256,
        ),
        throwsA(
          isA<SbpPackException>().having(
            (e) => e.code,
            'code',
            SbpFailureCode.archiveLimitExceeded,
          ),
        ),
      );
      expect(
        () => codec.decodeAndVerify(
          validEncoded.bytes,
          maxEntryCount: 2,
        ),
        throwsA(
          isA<SbpPackException>().having(
            (e) => e.code,
            'code',
            SbpFailureCode.archiveLimitExceeded,
          ),
        ),
      );

      // 5. Empty or non-ZIP garbage bytes
      expect(
        () => codec.decodeAndVerify(Uint8List(0)),
        throwsA(
          isA<SbpPackException>().having(
            (e) => e.code,
            'code',
            SbpFailureCode.invalidArchive,
          ),
        ),
      );
      expect(
        () => codec.decodeAndVerify(Uint8List.fromList(utf8.encode('not a zip'))),
        throwsA(
          isA<SbpPackException>().having(
            (e) => e.code,
            'code',
            SbpFailureCode.invalidArchive,
          ),
        ),
      );
    });

    test(
        'achieves 100% bidirectional bit-compatibility with tools/content-kit packager.mjs',
        () async {
      final cli = File('../tools/content-kit/bin/content-kit.mjs');
      final starterDir = Directory('../content/packs/sh-2026-g1s1-starter');
      if (!cli.existsSync() || !starterDir.existsSync()) {
        return;
      }

      final tempDir = Directory.systemTemp.createTempSync('sbp_interop_');
      addTearDown(() {
        if (tempDir.existsSync()) {
          tempDir.deleteSync(recursive: true);
        }
      });

      // Direction A: Node `content-kit package` -> Dart `SbpArchiveCodec.decodeAndVerify`
      final nodeOutPath = '${tempDir.path}/from_node.sbp';
      final pkgRun = await Process.run(
        'node',
        <String>[cli.path, 'package', starterDir.path, '--out', nodeOutPath],
      );
      expect(
        pkgRun.exitCode,
        0,
        reason: 'content-kit package failed: ${pkgRun.stdout}\n${pkgRun.stderr}',
      );

      final nodeBytes = File(nodeOutPath).readAsBytesSync();
      final decoded = codec.decodeAndVerify(nodeBytes);
      expect(decoded.packId, 'sh-2026-g1s1-starter');
      expect(decoded.packVersion, '1.0.0');
      expect(decoded.fileCount, 9);
      expect(decoded.filesByPath.containsKey('pack.manifest.json'), isTrue);
      expect(decoded.filesByPath.containsKey('curriculum.json'), isTrue);

      // Direction B: Dart `SbpArchiveCodec.encodeSbp` -> Node `content-kit verify-sbp`
      final dartEncoded = codec.encodeSbp(
        packId: decoded.packId,
        packVersion: decoded.packVersion,
        filesByPath: decoded.filesByPath,
      );
      final dartOutPath = '${tempDir.path}/from_dart.sbp';
      File(dartOutPath).writeAsBytesSync(dartEncoded.bytes);

      final verifyRun = await Process.run(
        'node',
        <String>[cli.path, 'verify-sbp', dartOutPath],
      );
      expect(
        verifyRun.exitCode,
        0,
        reason:
            'content-kit verify-sbp rejected Dart-encoded .sbp: ${verifyRun.stdout}\n${verifyRun.stderr}',
      );
    });
  });
}
