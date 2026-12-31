import 'dart:typed_data';

import '../../domain/backup/backup.dart';
import '../../domain/repositories/repositories.dart';

/// Cross-check decoded profile data before allowing an archive to replace a
/// family's records. A valid digest alone cannot establish a usable snapshot.
Future<void> verifyBackupProfile(
  GameStorageBundle bundle,
  BackupManifest manifest,
) async {
  final profile = await bundle.profiles.getPrimaryProfile();
  if (profile == null ||
      profile.id.trim().isEmpty ||
      profile.grade < 1 ||
      profile.grade > 5 ||
      !const {'s1', 's2'}.contains(profile.semester) ||
      BackupProfileSummary.fromProfile(profile) != manifest.profileSummary) {
    throw const BackupException(
      code: BackupFailureCode.corruptDatabase,
      message: '备份缺少有效的孩子档案，或内容与备份摘要不符。',
    );
  }
}

/// Bound compressed documents before allocating a buffer. The codec checks
/// the total uncompressed size again during SHA-256 verification.
void checkBackupDocument(String name, int size) {
  if (!name.toLowerCase().endsWith('.sbk')) {
    throw const BackupException(
      code: BackupFailureCode.invalidArchive,
      message: '请选择扩展名为 .sbk 的本地备份文件。',
    );
  }
  if (size > BackupArchiveCodec.kMaxTotalUncompressedBytes) {
    throw const BackupException(
      code: BackupFailureCode.invalidArchive,
      message: '备份文件超过 256 MiB，无法处理。请选择其他备份。',
    );
  }
}

/// A clock tick can contain multiple exports. Preserve every existing copy.
String unusedBackupPath(String path, bool Function(String) exists) {
  if (!exists(path)) return path;
  final base = path.substring(0, path.length - 4);
  for (var n = 2;; n++) {
    final candidate = '$base ($n).sbk';
    if (!exists(candidate)) return candidate;
  }
}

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
    checkBackupDocument(record.fileName, record.bytes.length);
    return Uint8List.fromList(record.bytes);
  }

  @override
  Future<String> writeBackupFile({
    required String fileName,
    required Uint8List bytes,
    String? customPath,
  }) async {
    final requested = customPath ?? '$namespace/$fileName';
    checkBackupDocument(requested, bytes.length);
    final path = unusedBackupPath(requested, _files.containsKey);
    _files[path] = (
      bytes: Uint8List.fromList(bytes),
      modifiedAtMs: _clockMs(),
      fileName: path.split('/').last,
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

  /// Exports a consistent snapshot in a checksummed `.sbk` ZIP archive.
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
  /// [verifyRestoredBundle] runs on the prospective live bundle before publication.
  /// A failed application-level reload aborts the restore while rollback is possible.
  ///
  /// On ANY failure (Zip-Slip, SHA-256 mismatch, future schema version, corrupt
  /// database, or replacement error), the original live data is guaranteed
  /// intact with zero corruption.
  Future<BackupRestoreResult> importBackupBytes(
    Uint8List bytes, {
    Future<void> Function()? beforeReplaceHook,
    Future<void> Function()? afterReplaceBeforeVerifyHook,
    Future<void> Function(GameStorageBundle bundle)? verifyRestoredBundle,
  });

  /// Reads a `.sbk` file via [fileGateway] and executes [importBackupBytes].
  Future<BackupRestoreResult> importBackupFromFile(
    String filePath, {
    Future<void> Function()? beforeReplaceHook,
    Future<void> Function()? afterReplaceBeforeVerifyHook,
    Future<void> Function(GameStorageBundle bundle)? verifyRestoredBundle,
  });

  /// Lists `.sbk` files stored in the default local backup directory.
  Future<List<BackupFileEntry>> listLocalBackups() =>
      fileGateway.listBackupFiles();
}
