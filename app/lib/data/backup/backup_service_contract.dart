import 'dart:typed_data';

import '../../domain/backup/backup.dart';
import '../../domain/repositories/repositories.dart';

/// Metadata for a discoverable local `.sbk` backup file.
class BackupFileEntry {
  const BackupFileEntry({
    required this.path,
    required this.fileName,
    required this.sizeBytes,
    required this.modifiedAtMs,
  });

  final String path;
  final String fileName;
  final int sizeBytes;
  final int modifiedAtMs;
}

/// Result returned when exporting a `.sbk` backup.
class BackupExportResult {
  const BackupExportResult({
    required this.bytes,
    required this.manifest,
    required this.suggestedFileName,
    this.savedFilePath,
  });

  final Uint8List bytes;
  final BackupManifest manifest;
  final String suggestedFileName;

  /// Populated when exported to local disk / gateway via `exportBackupToFile`.
  final String? savedFilePath;
}

/// Result returned after a verified atomic `.sbk` restore completes.
class BackupRestoreResult {
  const BackupRestoreResult({
    required this.manifest,
    required this.restoredBundle,
    required this.migratedFromDbVersion,
    required this.currentDbVersion,
  });

  final BackupManifest manifest;

  /// Live, verified [GameStorageBundle] after restore (newly reopened SQLite
  /// bundle on IO, or atomically updated [WebLocalGameStore] on Web).
  final GameStorageBundle restoredBundle;

  /// Original `db_schema_version` of the restored backup (e.g. `1` when an
  /// older v1 backup was automatically migrated to v2).
  final int migratedFromDbVersion;

  /// Current live schema version after restore (`2`).
  final int currentDbVersion;

  bool get wasMigrated => migratedFromDbVersion < currentDbVersion;
}

/// Platform-agnostic file persistence gateway for `.sbk` backup files.
abstract class BackupFileGateway {
  /// Writes [bytes] to [customPath] (if provided) or `<backupDir>/<fileName>`.
  /// Returns the final written file path or logical identifier.
  Future<String> writeBackupFile({
    required String fileName,
    required Uint8List bytes,
    String? customPath,
  });

  /// Reads raw `.sbk` bytes from [path].
  Future<Uint8List> readBackupFile(String path);

  /// Lists available `.sbk` backup files sorted newest first.
  Future<List<BackupFileEntry>> listBackupFiles();

  /// Returns the default local directory/namespace path for backups.
  Future<String> getBackupDirectoryPath();
}

/// Pure-Dart in-memory [BackupFileGateway] used on Web preview and headless tests.
class InMemoryBackupFileGateway implements BackupFileGateway {
  InMemoryBackupFileGateway({
    this.namespace = 'memory://study_buddy/backups',
    int Function()? clockMs,
  }) : _clockMs = clockMs ?? (() => DateTime.now().millisecondsSinceEpoch);

  final String namespace;
  final int Function() _clockMs;
  final Map<String, ({Uint8List bytes, int modifiedAtMs, String fileName})>
      _files =
      <String, ({Uint8List bytes, int modifiedAtMs, String fileName})>{};

  @override
  Future<String> getBackupDirectoryPath() async => namespace;

  @override
  Future<List<BackupFileEntry>> listBackupFiles() async {
    final entries = _files.entries
        .map(
          (e) => BackupFileEntry(
            path: e.key,
            fileName: e.value.fileName,
            sizeBytes: e.value.bytes.length,
            modifiedAtMs: e.value.modifiedAtMs,
          ),
        )
        .toList()
      ..sort((a, b) => b.modifiedAtMs.compareTo(a.modifiedAtMs));
    return List<BackupFileEntry>.unmodifiable(entries);
  }

  @override
  Future<Uint8List> readBackupFile(String path) async {
    final record = _files[path];
    if (record == null) {
      throw BackupException(
        code: BackupFailureCode.storageUnavailable,
        message: '未找到指定的备份文件：$path。',
      );
    }
    return Uint8List.fromList(record.bytes);
  }

  @override
  Future<String> writeBackupFile({
    required String fileName,
    required Uint8List bytes,
    String? customPath,
  }) async {
    final path = customPath ?? '$namespace/$fileName';
    _files[path] = (
      bytes: Uint8List.fromList(bytes),
      modifiedAtMs: _clockMs(),
      fileName: fileName,
    );
    return path;
  }
}

/// Unified offline `.sbk` backup export & 6-step atomic restore service.
abstract class BackupService {
  /// The currently active [GameStorageBundle] managed by this service.
  GameStorageBundle get currentBundle;

  /// Storage format produced/accepted by this platform service (`sqlite` or `json_snapshot`).
  BackupStorageFormat get storageFormat;

  /// File gateway backing local `.sbk` export/listing/import.
  BackupFileGateway get fileGateway;

  /// Exports a consistent snapshot wrapped in a signed `.sbk` ZIP archive in memory.
  Future<BackupExportResult> exportBackupBytes({
    DateTime? exportedAtUtc,
  });

  /// Exports a `.sbk` backup and persists it via [fileGateway] (to [destinationPath]
  /// if provided, or the default local backups directory).
  Future<BackupExportResult> exportBackupToFile({
    String? destinationPath,
    DateTime? exportedAtUtc,
  });

  /// Inspects and verifies `.sbk` bytes without modifying any live database state.
  BackupManifest inspectBackupBytes(Uint8List bytes);

  /// Executes the full verified atomic restore flow from raw `.sbk` bytes.
  ///
  /// On ANY failure (Zip-Slip, SHA-256 mismatch, future schema version, corrupt
  /// database, or replacement error), the original live data is guaranteed
  /// intact with zero corruption.
  Future<BackupRestoreResult> importBackupBytes(
    Uint8List bytes, {
    Future<void> Function()? beforeReplaceHook,
    Future<void> Function()? afterReplaceBeforeVerifyHook,
  });

  /// Reads a `.sbk` file via [fileGateway] and executes [importBackupBytes].
  Future<BackupRestoreResult> importBackupFromFile(
    String filePath, {
    Future<void> Function()? beforeReplaceHook,
    Future<void> Function()? afterReplaceBeforeVerifyHook,
  });

  /// Lists `.sbk` files stored in the default local backup directory.
  Future<List<BackupFileEntry>> listLocalBackups() =>
      fileGateway.listBackupFiles();
}
