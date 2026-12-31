import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart' as raw_sqlite;
import 'package:study_buddy/data/backup/backup_service.dart';
import 'package:study_buddy/data/backup/backup_service_web.dart'
    show WebBackupService;
import 'package:study_buddy/data/db/app_database.dart';
import 'package:study_buddy/data/db/drift_repositories.dart';
import 'package:study_buddy/data/storage/web_local_game_store.dart';
import 'package:study_buddy/domain/backup/backup.dart';
import 'package:study_buddy/domain/models/models.dart';
import 'package:study_buddy/domain/repositories/repositories.dart';

const _original = ChildProfile(
  id: 'original',
  nickname: '原档案',
  avatarId: 'av_sprout',
  grade: 2,
  semester: 's2',
  stardust: 580,
  activeCompanionId: 'cmp.mili_fox',
  createdAt: 1000,
  updatedAt: 1000,
);
final _incoming = _original.copyWith(id: 'other', nickname: '备份', stardust: 50);

MistakeRecord _mistake(int number, {int? id}) => MistakeRecord(
  id: id,
  profileId: _incoming.id,
  questionId: 'q$number',
  kpId: 'kp$number',
  wrongAnswerJson: '"A"',
  nextReviewAt: 1000,
  createdAt: number,
);

SessionLogRecord _log(int number, {int? id}) => SessionLogRecord(
  id: id,
  profileId: _incoming.id,
  dungeonId: 'lesson$number',
  subject: 'math',
  scenarioType: 'preview',
  durationSec: 20,
  correctCount: 1,
  totalCount: 1,
  correctRate: 1,
  hintsUsed: 0,
  starsEarned: 1,
  xpEarned: 1,
  stardustEarned: 1,
  createdAt: number,
);

class _RecordingBackend extends InMemoryKeyValueBackend {
  int writes = 0;
  bool full = false;

  @override
  void write(String key, String value) {
    writes++;
    if (full) throw StateError('quota');
    super.write(key, value);
  }
}

Uint8List _webBackup(
  Map<String, dynamic> snapshot, {
  ChildProfile? summary,
  int version = 2,
}) => const BackupArchiveCodec()
    .encodeBackup(
      payloadBytes: Uint8List.fromList(utf8.encode(jsonEncode(snapshot))),
      format: BackupStorageFormat.jsonSnapshot,
      dbSchemaVersion: version,
      profileSummary: BackupProfileSummary.fromProfile(summary ?? _incoming),
    )
    .bytes;

DriftGameStorageBundle _open(File file) => DriftGameStorageBundle(
  AppDatabase(NativeDatabase(file), databaseFilePath: file.path),
);

void main() {
  group('Web restore safeguards', () {
    late _RecordingBackend backend;
    late WebLocalGameStore store;
    late WebBackupService service;
    late Map<String, dynamic> snapshot;
    setUp(() async {
      backend = _RecordingBackend();
      store = WebLocalGameStore(backend: backend);
      await store.profiles.saveProfile(_original);
      backend.writes = 0;
      service = WebBackupService(store: store);
      final incoming = WebLocalGameStore();
      await incoming.profiles.saveProfile(_incoming);
      snapshot = incoming.exportSnapshotMap();
    });

    test(
      'v1 assigns absent IDs after all existing IDs and resumes both counters',
      () async {
        final legacy = {
          'schema_version': 1,
          'profiles': snapshot['profiles'],
          'mistakes': [
            _mistake(1, id: 4).toJson(),
            _mistake(2).toJson()..remove('id'),
          ],
          'session_logs': [_log(1).toJson(), _log(2, id: 8).toJson()],
        };
        final restored = await service.importBackupBytes(
          _webBackup(legacy, version: 1),
        );
        expect(restored.wasMigrated, isTrue);
        final cold = WebLocalGameStore(backend: backend);
        final q3 = _mistake(3);
        final id = await cold.dungeons.insertMistake(q3);
        expect(id, 6);
        await cold.dungeons.updateMistake(q3.copyWith(id: id, srsStage: 1));
        expect(await cold.sessions.insertSessionLog(_log(3)), 10);
        expect(
          await cold.dungeons.listMistakes(_incoming.id),
          unorderedEquals([
            _mistake(1, id: 4),
            _mistake(2, id: 5),
            q3.copyWith(id: 6, srsStage: 1),
          ]),
        );
        expect(
          await cold.sessions.listSessionLogs(_incoming.id),
          unorderedEquals([_log(1, id: 9), _log(2, id: 8), _log(3, id: 10)]),
        );
        final upgraded = await WebBackupService(store: cold)
            .exportBackupBytes();
        await service.importBackupBytes(upgraded.bytes);
        expect(store.exportSnapshotMap(), equals(cold.exportSnapshotMap()));
      },
    );

    for (final (table, counter, first, second) in [
      (
        'mistakes',
        'next_mistake_id',
        _mistake(1, id: 4).toJson(),
        _mistake(2, id: 2).toJson(),
      ),
      (
        'session_logs',
        'next_session_log_id',
        _log(1, id: 4).toJson(),
        _log(2, id: 2).toJson(),
      ),
    ]) {
      test(
        'v2 rejects invalid $table IDs and stale counters before committing, then retries',
        () async {
          final valid = {
            ...snapshot,
            table: [first, second],
            counter: 7,
          };
          final invalid = [
            {
              ...valid,
              table: [
                first,
                {...second}..remove('id'),
              ],
            },
            for (final id in [null, 0, -2, 2.5, 4])
              {
                ...valid,
                table: [
                  first,
                  {...second, 'id': id},
                ],
              },
            {...valid}..remove(counter),
            for (final next in [1, 4, 4.5]) {...valid, counter: next},
          ];
          for (final malformed in invalid) {
            await expectLater(
              service.importBackupBytes(_webBackup(malformed)),
              throwsA(
                isA<BackupException>().having(
                  (e) => e.code,
                  'code',
                  BackupFailureCode.corruptDatabase,
                ),
              ),
            );
            expect(backend.writes, 0);
            expect(await store.profiles.getPrimaryProfile(), _original);
          }
          await service.importBackupBytes(_webBackup(valid));
          expect(store.exportSnapshotMap(), equals(valid));
          expect(backend.writes, 1);
        },
      );
    }

    test('opening an existing browser snapshot repairs counters before the first write', () async {
      for (final version in [1, 2]) {
        final existing = {
          ...snapshot,
          'schema_version': version,
          'mistakes': [_mistake(1, id: 1).toJson()],
          'session_logs': [_log(1, id: 6).toJson()],
        };
        if (version == 1) {
          existing.remove('next_mistake_id');
          existing.remove('next_session_log_id');
        }
        backend.write(store.storageKey, jsonEncode(existing));
        final cold = WebLocalGameStore(backend: backend);
        expect(await cold.dungeons.insertMistake(_mistake(3)), 2);
        expect(await cold.sessions.insertSessionLog(_log(3)), 7);
        expect(await cold.profiles.getPrimaryProfile(), _incoming);
      }
    });

    test(
      'valid checksums cannot clear a profile with an incomplete v2 snapshot',
      () async {
        final settings = ParentSettingsRecord(
          profileId: _incoming.id,
          updatedAt: 1000,
        );
        final malformed = [
          _webBackup({'schema_version': 2}),
          _webBackup({...snapshot}..remove('parent_settings')),
          _webBackup({...snapshot, 'profiles': []}),
          _webBackup({
            ...snapshot,
            'profiles': [_incoming.toJson(), _incoming.toJson()],
          }),
          _webBackup({
            ...snapshot,
            'profiles': [_incoming.toJson()..remove('grade')],
          }),
          _webBackup({
            ...snapshot,
            'parent_settings': [settings.toJson()..remove('pin_hash')],
          }),
          _webBackup({...snapshot, 'next_mistake_id': 0}),
          _webBackup(snapshot, summary: _original),
          _webBackup(snapshot, version: 1),
        ];
        for (final bytes in malformed) {
          await expectLater(
            service.importBackupBytes(bytes),
            throwsA(
              isA<BackupException>().having(
                (e) => e.code,
                'invalid snapshot',
                BackupFailureCode.corruptDatabase,
              ),
            ),
          );
          expect(await store.profiles.getPrimaryProfile(), _original);
          expect(backend.writes, 0);
        }
      },
    );

    test(
      'reload writes are isolated from live readers until the final gate check',
      () async {
        final checked = Completer<void>();
        final finish = Completer<void>();
        final result = service.importBackupBytes(
          _webBackup(snapshot),
          verifyRestoredBundle: (candidate) async {
            await candidate.saveParentConfigTransaction(
              SaveParentConfigRequest(
                updatedProfile: _incoming.copyWith(stardust: 90),
                settings: ParentSettingsRecord(
                  profileId: _incoming.id,
                  updatedAt: 1001,
                ),
              ),
            );
            checked.complete();
            await finish.future;
          },
          beforeReplaceHook: () async => throw StateError('Gate expired'),
        );
        await checked.future;
        expect(await store.profiles.getPrimaryProfile(), _original);
        expect(backend.writes, 0);
        finish.complete();
        await expectLater(result, throwsA(isA<BackupException>()));
        expect(await store.profiles.getPrimaryProfile(), _original);
        expect(await store.profiles.getParentSettings(_incoming.id), isNull);
        expect(backend.writes, 0);
      },
    );

    test(
      'a rejected commit under a full quota never attempts another write',
      () async {
        backend.full = true;
        await expectLater(
          service.importBackupBytes(_webBackup(snapshot)),
          throwsA(isA<BackupException>()),
        );
        expect(backend.writes, 1);
        expect(await store.profiles.getPrimaryProfile(), _original);
        expect(
          await WebLocalGameStore(backend: backend).profiles
              .getPrimaryProfile(),
          _original,
        );
      },
    );

    test(
      'a rejected app reload discards provisional writes without publishing',
      () async {
        final bytes = _webBackup(snapshot);
        await expectLater(
          service.importBackupBytes(
            bytes,
            verifyRestoredBundle: (candidate) async {
              expect(candidate, same(store));
              expect(await candidate.profiles.getPrimaryProfile(), _incoming);
              await candidate.profiles.saveProfile(
                _incoming.copyWith(stardust: 91),
              );
              expect(backend.writes, 0);
              throw StateError('Cannot load restored progress');
            },
          ),
          throwsA(
            isA<BackupException>().having(
              (e) => e.rolledBack,
              'rolled back',
              true,
            ),
          ),
        );
        expect(await store.profiles.getPrimaryProfile(), _original);
        expect(backend.writes, 0);

        GameStorageBundle? verified;
        final restored = await service.importBackupBytes(
          bytes,
          verifyRestoredBundle: (candidate) async {
            verified = candidate;
            await candidate.profiles.saveProfile(
              _incoming.copyWith(stardust: 75),
            );
          },
        );
        expect(restored.restoredBundle, same(verified));
        expect(backend.writes, 1);
        expect(
          await WebLocalGameStore(backend: backend).profiles
              .getPrimaryProfile(),
          _incoming.copyWith(stardust: 75),
        );
      },
    );
  });

  group('SQLite restore safeguards', () {
    late Directory dir;
    late File file;
    late SqliteBackupService service;
    late BackupExportResult incoming;
    var rejectPublish = false;
    setUp(() async {
      dir = Directory.systemTemp.createTempSync('study_buddy_atomic_');
      file = File('${dir.path}/live.sqlite');
      final source = _open(File('${dir.path}/source.sqlite'));
      await source.profiles.saveProfile(_incoming);
      incoming = await SqliteBackupService(bundle: source).exportBackupBytes();
      await source.close();
      rejectPublish = false;
      service = SqliteBackupService(
        bundle: _open(file),
        onBundleReopened: (bundle) async {
          if (rejectPublish &&
              await bundle.profiles.getPrimaryProfile() == _incoming) {
            throw StateError('Cannot publish database');
          }
        },
      );
      await service.currentBundle.profiles.saveProfile(_original);
    });
    tearDown(() async {
      await service.currentBundle.close();
      dir.deleteSync(recursive: true);
    });

    test('a missing parent-settings column fails in staging before touching live data', () async {
      final file = File('${dir.path}/source.sqlite');
      final source = raw_sqlite.sqlite3.open(file.path);
      try {
        source.execute(
          'ALTER TABLE parent_settings RENAME COLUMN pin_hash TO unknown_field',
        );
      } finally {
        source.dispose();
      }
      final malformed = const BackupArchiveCodec().encodeBackup(
        payloadBytes: file.readAsBytesSync(),
        format: BackupStorageFormat.sqlite,
        dbSchemaVersion: 2,
        profileSummary: incoming.manifest.profileSummary,
      );
      final originalBundle = service.currentBundle;
      await expectLater(
        service.importBackupBytes(malformed.bytes),
        throwsA(isA<BackupException>()),
      );
      expect(service.currentBundle, same(originalBundle));
      expect(await originalBundle.profiles.getPrimaryProfile(), _original);
    });

    test(
      'a failing publish callback still restores the original database',
      () async {
        rejectPublish = true;
        await expectLater(
          service.importBackupBytes(incoming.bytes),
          throwsA(
            isA<BackupException>().having(
              (e) => e.rolledBack,
              'rolled back',
              true,
            ),
          ),
        );
        expect(
          await service.currentBundle.profiles.getPrimaryProfile(),
          _original,
        );
        expect(File('${file.path}.rollback').existsSync(), isFalse);
      },
    );

    test(
      'a mismatched profile summary or DB version is rejected in staging',
      () async {
        const codec = BackupArchiveCodec();
        final payload = codec
            .decodeAndVerifyBackup(incoming.bytes)
            .payloadBytes;
        final originalBundle = service.currentBundle;
        for (final version in [1, 2]) {
          final malformed = codec.encodeBackup(
            payloadBytes: payload,
            format: BackupStorageFormat.sqlite,
            dbSchemaVersion: version,
            profileSummary: version == 1
                ? incoming.manifest.profileSummary
                : BackupProfileSummary.fromProfile(_original),
          );
          await expectLater(
            service.importBackupBytes(malformed.bytes),
            throwsA(isA<BackupException>()),
          );
          expect(service.currentBundle, same(originalBundle));
          expect(await originalBundle.profiles.getPrimaryProfile(), _original);
        }
      },
    );

    test('app reload failure reopens the original and retry publishes the verified handle', () async {
      await expectLater(
        service.importBackupBytes(
          incoming.bytes,
          verifyRestoredBundle: (bundle) async {
            await bundle.profiles.saveProfile(_incoming.copyWith(stardust: 91));
            throw StateError('Cannot load restored progress');
          },
        ),
        throwsA(
          isA<BackupException>().having(
            (e) => e.rolledBack,
            'rolled back',
            true,
          ),
        ),
      );
      expect(
        await service.currentBundle.profiles.getPrimaryProfile(),
        _original,
      );
      GameStorageBundle? verified;
      final restored = await service.importBackupBytes(
        incoming.bytes,
        verifyRestoredBundle: (bundle) async {
          verified = bundle;
          await bundle.profiles.saveProfile(_incoming.copyWith(stardust: 75));
        },
      );
      expect(restored.restoredBundle, same(verified));
      expect(service.currentBundle, same(verified));
      expect(
        await service.currentBundle.profiles.getPrimaryProfile(),
        _incoming.copyWith(stardust: 75),
      );
    });
  });
}
