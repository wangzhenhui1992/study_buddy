import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show Variable, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../domain/backup/backup.dart';
import '../../domain/repositories/repositories.dart';
import '../db/app_database.dart';
import '../db/drift_repositories.dart';
import '../storage/web_local_game_store.dart';
import 'backup_service_contract.dart';
import 'backup_service_web.dart';

/// Local filesystem [BackupFileGateway] writing `.sbk` files atomically via
/// temporary sibling file + rename into `<documents>/backups` or a custom directory.
class LocalDirectoryBackupFileGateway implements BackupFileGateway {
  LocalDirectoryBackupFileGateway({
    String? directoryPath,
  }) : _customDirectoryPath = directoryPath;

  final String? _customDirectoryPath;

  Future<Directory> _resolveDirectory() async {
    final String dirPath;
    if (_customDirectoryPath != null && _customDirectoryPath.isNotEmpty) {
      dirPath = _customDirectoryPath;
    } else {
      final docDir = await getApplicationDocumentsDirectory();
      dirPath = p.join(docDir.path, 'backups');
    }
    final dir = Directory(dirPath);
    if (!dir.existsSync()) {
      dir.createSync(recursive: true);
    }
    return dir;
  }

  @override
  Future<String> getBackupDirectoryPath() async {
    final dir = await _resolveDirectory();
    return dir.path;
  }

  @override
  Future<List<BackupFileEntry>> listBackupFiles() async {
    final dir = await _resolveDirectory();
    if (!dir.existsSync()) {
      return const <BackupFileEntry>[];
    }
    final entries = <BackupFileEntry>[];
    for (final entity in dir.listSync()) {
      if (entity is File && entity.path.toLowerCase().endsWith('.sbk')) {
        final stat = entity.statSync();
        entries.add(
          BackupFileEntry(
            path: entity.path,
            fileName: p.basename(entity.path),
            sizeBytes: stat.size,
            modifiedAtMs: stat.modified.millisecondsSinceEpoch,
          ),
        );
      }
    }
    entries.sort((a, b) => b.modifiedAtMs.compareTo(a.modifiedAtMs));
    return List<BackupFileEntry>.unmodifiable(entries);
  }

  @override
  Future<Uint8List> readBackupFile(String path) async {
    checkBackupDocument(path, 0);
    if (!p.isAbsolute(path) ||
        path.startsWith('//') ||
        path.startsWith(r'\\')) {
      throw const BackupException(
        code: BackupFailureCode.invalidArchive,
        message: '请输入本机文件的完整路径，或使用“从设备恢复”。',
      );
    }
    final file = File(path);
    if (!file.existsSync()) {
      throw BackupException(
        code: BackupFailureCode.storageUnavailable,
        message: '未找到备份文件：$path。',
      );
    }
    checkBackupDocument(path, await file.length());
    return file.readAsBytes();
  }

  @override
  Future<String> writeBackupFile({
    required String fileName,
    required Uint8List bytes,
    String? customPath,
  }) async {
    final String targetPath;
    if (customPath != null && customPath.isNotEmpty) {
      targetPath = customPath;
    } else {
      final dir = await _resolveDirectory();
      targetPath = p.join(dir.path, fileName);
    }

    checkBackupDocument(targetPath, bytes.length);
    final targetFile = File(targetPath);
    if (!targetFile.parent.existsSync()) {
      targetFile.parent.createSync(recursive: true);
    }

    final tempFile = File(
      '$targetPath.tmp_${DateTime.now().microsecondsSinceEpoch}',
    );
    try {
      await tempFile.writeAsBytes(bytes, flush: true);
      final available = unusedBackupPath(
        targetPath,
        (path) => FileSystemEntity.typeSync(path, followLinks: false) !=
            FileSystemEntityType.notFound,
      );
      tempFile.renameSync(available);
      return available;
    } finally {
      if (tempFile.existsSync()) {
        try {
          tempFile.deleteSync();
        } catch (_) {}
      }
    }
  }
}

/// Android / Dart VM `.sbk` backup service backed by Drift SQLite.
///
/// Export uses SQLite `VACUUM INTO` to produce a single-file, transactionally
/// consistent snapshot without `-wal`/`-shm` sidecars.
///
/// Restore executes a strict 6-step atomic pipeline:
/// 1. ZIP decode & Zip-Slip path traversal guard
/// 2. `backup_manifest.json` parsing & SHA-256 verification
/// 3. Backup & DB schema version compatibility check (`1..currentSchemaVersion`)
/// 4. Staging extraction, SQLite magic & header `user_version` check, Drift
///    open (auto-migrating v1 → v2), `PRAGMA integrity_check`, 14-table check,
///    and clean `VACUUM INTO` staging copy
/// 5. Live DB `.rollback` snapshot → close live DB → clear WAL/SHM → atomic
///    replace → reopen & verify readability
/// 6. Cleanup on success OR automatic lossless rollback from `.rollback` on ANY failure
class SqliteBackupService implements BackupService {
  SqliteBackupService({
    required DriftGameStorageBundle bundle,
    BackupArchiveCodec? codec,
    BackupFileGateway? fileGateway,
    this.appVersion = BackupArchiveCodec.kDefaultAppVersion,
    this.onBundleReopened,
  })  : _currentBundle = bundle,
        _codec = codec ?? const BackupArchiveCodec(),
        _fileGateway = fileGateway ?? LocalDirectoryBackupFileGateway();

  DriftGameStorageBundle _currentBundle;
  final BackupArchiveCodec _codec;
  final BackupFileGateway _fileGateway;
  final String appVersion;

  /// Optional callback invoked whenever the SQLite bundle is closed and
  /// reopened (after a successful restore OR after a rollback reopen).
  final Future<void> Function(GameStorageBundle newBundle)? onBundleReopened;

  @override
  DriftGameStorageBundle get currentBundle => _currentBundle;

  @override
  BackupStorageFormat get storageFormat => BackupStorageFormat.sqlite;

  @override
  BackupFileGateway get fileGateway => _fileGateway;

  @override
  Future<BackupExportResult> exportBackupBytes({
    DateTime? exportedAtUtc,
  }) async {
    final profile = await _currentBundle.profiles.getPrimaryProfile();
    final summary = BackupProfileSummary.fromProfile(profile);
    final dbVersion = await _currentBundle.database.readUserVersion();

    final tempDir = Directory.systemTemp.createTempSync('study_buddy_export_');
    try {
      final snapshotPath = p.join(
        tempDir.path,
        BackupStorageFormat.sqlite.payloadFileName,
      );
      await _currentBundle.exportSqliteSnapshotToPath(snapshotPath);
      final snapshotBytes = await File(snapshotPath).readAsBytes();

      final encoded = _codec.encodeBackup(
        payloadBytes: snapshotBytes,
        format: BackupStorageFormat.sqlite,
        dbSchemaVersion: dbVersion > 0
            ? dbVersion
            : AppDatabase.currentSchemaVersion,
        profileSummary: summary,
        appVersion: appVersion,
        exportedAtUtc: exportedAtUtc,
      );

      return BackupExportResult(
        bytes: encoded.bytes,
        manifest: encoded.manifest,
        suggestedFileName: encoded.suggestedFileName,
      );
    } finally {
      _safeDeleteDirectory(tempDir);
    }
  }

  @override
  Future<BackupExportResult> exportBackupToFile({
    String? destinationPath,
    DateTime? exportedAtUtc,
  }) async {
    final exported = await exportBackupBytes(exportedAtUtc: exportedAtUtc);
    final savedPath = await _fileGateway.writeBackupFile(
      fileName: exported.suggestedFileName,
      bytes: exported.bytes,
      customPath: destinationPath,
    );
    return BackupExportResult(
      bytes: exported.bytes,
      manifest: exported.manifest,
      suggestedFileName: exported.suggestedFileName,
      savedFilePath: savedPath,
    );
  }

  @override
  BackupManifest inspectBackupBytes(Uint8List bytes) {
    final verified = _codec.decodeAndVerifyBackup(
      bytes,
      expectedFormat: BackupStorageFormat.sqlite,
      maxSupportedDbSchemaVersion: AppDatabase.currentSchemaVersion,
    );
    return verified.manifest;
  }

  @override
  Future<BackupRestoreResult> importBackupBytes(
    Uint8List bytes, {
    Future<void> Function()? beforeReplaceHook,
    Future<void> Function()? afterReplaceBeforeVerifyHook,
    Future<void> Function(GameStorageBundle bundle)? verifyRestoredBundle,
  }) async {
    // Steps 1–3: Zip-Slip guard, manifest + SHA-256 verification, schema bounds.
    final verified = _codec.decodeAndVerifyBackup(
      bytes,
      expectedFormat: BackupStorageFormat.sqlite,
      maxSupportedDbSchemaVersion: AppDatabase.currentSchemaVersion,
    );

    final livePath = _currentBundle.databaseFilePath;
    if (livePath == null || livePath.isEmpty) {
      throw const BackupException(
        code: BackupFailureCode.storageUnavailable,
        message: '当前内存数据库未绑定本地文件路径，无法执行原子文件替换恢复。',
      );
    }

    // Step 4: Verify SQLite binary header & user_version BEFORE touching Drift,
    // then extract to staging directory, auto-migrate v1 -> v2, and check integrity.
    final headerUserVersion =
        _codec.readSqliteHeaderUserVersion(verified.payloadBytes);
    if (headerUserVersion < BackupArchiveCodec.kMinSupportedDbSchemaVersion ||
        headerUserVersion > AppDatabase.currentSchemaVersion) {
      throw BackupException(
        code: BackupFailureCode.unsupportedDbSchemaVersion,
        message: '备份数据库内部版本（v$headerUserVersion）不在支持范围（v1–v${AppDatabase.currentSchemaVersion}），已安全拦截。',
      );
    }
    if (headerUserVersion != verified.manifest.dbSchemaVersion) {
      throw const BackupException(
        code: BackupFailureCode.corruptDatabase,
        message: '备份清单中的数据版本与数据库不符。',
      );
    }

    final liveDbFile = File(livePath);
    if (!liveDbFile.parent.existsSync()) {
      liveDbFile.parent.createSync(recursive: true);
    }

    final stagingDir = Directory(
      p.join(
        liveDbFile.parent.path,
        '.sbk_staging_${DateTime.now().microsecondsSinceEpoch}',
      ),
    )..createSync(recursive: true);

    final rollbackFile = File('$livePath.rollback');

    try {
      final rawStagedFile = File(
        p.join(stagingDir.path, 'staged_input.sqlite'),
      );
      final cleanStagedFile = File(
        p.join(stagingDir.path, 'staged_migrated_v2.sqlite'),
      );
      await rawStagedFile.writeAsBytes(verified.payloadBytes, flush: true);

      // Open staged DB through Drift AppDatabase: triggers v1 -> v2 migration
      // automatically when headerUserVersion == 1, then validates integrity & tables.
      AppDatabase? stagingDb;
      final previousWarnSetting =
          driftRuntimeOptions.dontWarnAboutMultipleDatabases;
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
      try {
        stagingDb = AppDatabase(
          NativeDatabase(rawStagedFile),
          databaseFilePath: rawStagedFile.path,
        );
        await _verifyOpenDatabaseReadable(stagingDb);
        await verifyBackupProfile(
          DriftGameStorageBundle(stagingDb),
          verified.manifest,
        );
        // Materialize a pristine WAL-free v2 SQLite snapshot for atomic swap.
        await stagingDb.exportSnapshotToPath(cleanStagedFile.path);
      } on BackupException {
        rethrow;
      } catch (error) {
        throw BackupException(
          code: BackupFailureCode.corruptDatabase,
          message: '备份数据库完整性校验失败，原学习数据未受任何影响。',
          technicalDetail: '$error',
        );
      } finally {
        driftRuntimeOptions.dontWarnAboutMultipleDatabases =
            previousWarnSetting;
        if (stagingDb != null) {
          try {
            await stagingDb.close();
          } catch (_) {}
        }
      }

      if (!cleanStagedFile.existsSync() || cleanStagedFile.lengthSync() < 100) {
        throw const BackupException(
          code: BackupFailureCode.corruptDatabase,
          message: '临时校验数据库生成失败，已安全取消恢复。',
        );
      }

      // Step 5: Snapshot current live DB to `.rollback`, close live DB, clear
      // sidecars, atomically replace live DB, reopen, and verify readability.
      _safeDeleteSqliteWithSidecars(rollbackFile.path);

      // Ensure live DB is initialized and snapshot a consistent rollback point.
      await _currentBundle.verifyDatabaseIntegrity();
      await _currentBundle.exportSqliteSnapshotToPath(rollbackFile.path);
      await _currentBundle.close();

      DriftGameStorageBundle? reopenedBundle;
      try {
        _safeDeleteSidecars(livePath);

        if (beforeReplaceHook != null) {
          await beforeReplaceHook();
        }

        // Staging is below the live directory on the same filesystem. Rename
        // directly over the old file without leaving an empty-path window.
        cleanStagedFile.renameSync(livePath);

        if (afterReplaceBeforeVerifyHook != null) {
          await afterReplaceBeforeVerifyHook();
        }

        final reopenedDb = AppDatabase(
          NativeDatabase(liveDbFile),
          databaseFilePath: livePath,
        );
        reopenedBundle = DriftGameStorageBundle(reopenedDb);
        await _verifyOpenDatabaseReadable(reopenedDb);
        await verifyBackupProfile(reopenedBundle, verified.manifest);
        await verifyRestoredBundle?.call(reopenedBundle);

        // Step 6: keep the original until the application accepts the handle.
        _currentBundle = reopenedBundle;
        await onBundleReopened?.call(reopenedBundle);
        _safeDeleteSqliteWithSidecars(rollbackFile.path);

        return BackupRestoreResult(
          manifest: verified.manifest,
          restoredBundle: reopenedBundle,
          migratedFromDbVersion: headerUserVersion,
          currentDbVersion: AppDatabase.currentSchemaVersion,
        );
      } catch (replaceError) {
        // Recovery must work on full storage. Renaming back does not need a
        // second copy or a window where neither database occupies the path.
        if (reopenedBundle != null) {
          try {
            await reopenedBundle.close();
          } catch (_) {}
        }
        _safeDeleteSidecars(livePath);
        rollbackFile.renameSync(livePath);

        final restoredOriginalDb = AppDatabase(
          NativeDatabase(liveDbFile),
          databaseFilePath: livePath,
        );
        final restoredOriginalBundle =
            DriftGameStorageBundle(restoredOriginalDb);
        await _verifyOpenDatabaseReadable(restoredOriginalDb);
        _currentBundle = restoredOriginalBundle;
        Object? notificationError;
        try {
          await onBundleReopened?.call(restoredOriginalBundle);
        } catch (error) {
          // The original is already open again. Do not attempt another swap.
          notificationError = error;
        }

        throw BackupException(
          code: BackupFailureCode.restoreCommitFailed,
          message: '恢复备份时发生异常，已自动无损回滚至原有学习记录。',
          technicalDetail: notificationError == null
              ? '$replaceError'
              : '$replaceError (rollback notification: $notificationError)',
          rolledBack: true,
        );
      }
    } finally {
      _safeDeleteDirectory(stagingDir);
    }
  }

  @override
  Future<BackupRestoreResult> importBackupFromFile(
    String filePath, {
    Future<void> Function()? beforeReplaceHook,
    Future<void> Function()? afterReplaceBeforeVerifyHook,
    Future<void> Function(GameStorageBundle bundle)? verifyRestoredBundle,
  }) async {
    final bytes = await _fileGateway.readBackupFile(filePath);
    return importBackupBytes(
      bytes,
      beforeReplaceHook: beforeReplaceHook,
      afterReplaceBeforeVerifyHook: afterReplaceBeforeVerifyHook,
      verifyRestoredBundle: verifyRestoredBundle,
    );
  }

  @override
  Future<List<BackupFileEntry>> listLocalBackups() =>
      _fileGateway.listBackupFiles();

  Future<void> _verifyOpenDatabaseReadable(AppDatabase db) async {
    final integrityOk = await db.checkIntegrity();
    if (!integrityOk) {
      throw const BackupException(
        code: BackupFailureCode.corruptDatabase,
        message: 'SQLite 完整性校验（PRAGMA integrity_check）未通过。',
      );
    }
    final userVersion = await db.readUserVersion();
    if (userVersion != AppDatabase.currentSchemaVersion) {
      throw BackupException(
        code: BackupFailureCode.corruptDatabase,
        message: '数据库迁移后版本校验失败（期望 v${AppDatabase.currentSchemaVersion}，实际 v$userVersion）。',
      );
    }
    final tableRows = await db
        .customSelect(
          "SELECT name FROM sqlite_master WHERE type = 'table' AND name NOT LIKE 'sqlite_%'",
        )
        .get();
    final tableNames = tableRows.map((r) => r.read<String>('name')).toSet();
    // Names alone do not guarantee that Drift can read and update each
    // table. In particular an empty settings table can hide a missing PIN
    // column until the next write. Use the generated schema as the contract.
    for (final table in db.allTables) {
      final name = table.actualTableName;
      if (!tableNames.contains(name)) {
        throw BackupException(
          code: BackupFailureCode.corruptDatabase,
          message: '备份数据库缺少必要数据表（$name），已取消恢复。',
        );
      }
      final columns = await db.customSelect(
        'SELECT name, pk FROM pragma_table_info(?)',
        variables: [Variable.withString(name)],
      ).get();
      final names = columns.map((r) => r.read<String>('name')).toSet();
      final keys = columns
          .where((r) => r.read<int>('pk') > 0)
          .map((r) => r.read<String>('name'))
          .toSet();
      if (!names.containsAll(table.$columns.map((c) => c.$name)) ||
          keys.length != table.$primaryKey.length ||
          !keys.containsAll(table.$primaryKey.map((c) => c.$name))) {
        throw BackupException(
          code: BackupFailureCode.corruptDatabase,
          message: '备份数据库的数据表（$name）结构不完整，已取消恢复。',
        );
      }
    }
  }

  void _safeDeleteFile(File file) {
    if (file.existsSync()) {
      try {
        file.deleteSync();
      } catch (_) {}
    }
  }

  void _safeDeleteSidecars(String basePath) {
    _safeDeleteFile(File('$basePath-wal'));
    _safeDeleteFile(File('$basePath-shm'));
    _safeDeleteFile(File('$basePath-journal'));
  }

  void _safeDeleteSqliteWithSidecars(String basePath) {
    _safeDeleteFile(File(basePath));
    _safeDeleteSidecars(basePath);
  }

  void _safeDeleteDirectory(Directory dir) {
    if (dir.existsSync()) {
      try {
        dir.deleteSync(recursive: true);
      } catch (_) {}
    }
  }
}

/// IO platform factory for default [BackupFileGateway].
BackupFileGateway createDefaultBackupFileGateway({
  String? customDirectoryPath,
}) {
  return LocalDirectoryBackupFileGateway(directoryPath: customDirectoryPath);
}

/// IO platform factory creating [SqliteBackupService] for Drift bundles or
/// [WebBackupService] when given an in-memory [WebLocalGameStore] in tests.
BackupService createBackupService({
  required GameStorageBundle bundle,
  BackupFileGateway? fileGateway,
  BackupArchiveCodec? codec,
  String appVersion = BackupArchiveCodec.kDefaultAppVersion,
  Future<void> Function(GameStorageBundle newBundle)? onBundleReopened,
}) {
  if (bundle is DriftGameStorageBundle) {
    return SqliteBackupService(
      bundle: bundle,
      codec: codec,
      fileGateway: fileGateway ?? createDefaultBackupFileGateway(),
      appVersion: appVersion,
      onBundleReopened: onBundleReopened,
    );
  }
  if (bundle is WebLocalGameStore) {
    return WebBackupService(
      store: bundle,
      codec: codec,
      fileGateway: fileGateway ?? InMemoryBackupFileGateway(),
      appVersion: appVersion,
    );
  }
  throw BackupException(
    code: BackupFailureCode.storageUnavailable,
    message: '不支持的本地存储类型：${bundle.runtimeType}。',
  );
}
