import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';

import 'backup_models.dart';

/// Pure-Dart `.sbk` ZIP codec with strict Zip-Slip traversal protection,
/// manifest schema version validation, and SHA-256 tamper detection.
///
/// Uses only pure-Dart `archive` + `crypto` (zero Flutter/IO/network deps) so
/// it runs identically across Android tablets, Linux VM tests, and Web preview.
class BackupArchiveCodec {
  const BackupArchiveCodec();

  static const int kCurrentBackupSchemaVersion = 1;
  static const int kMinSupportedDbSchemaVersion = 1;
  static const int kMaxSupportedDbSchemaVersion = 2;
  static const String kDefaultAppVersion = '1.3.0+5';
  static const String kManifestFileName = 'backup_manifest.json';

  /// Upper bound on total decompressed payload size (256 MiB) to guard against zip bombs.
  static const int kMaxTotalUncompressedBytes = 256 * 1024 * 1024;

  static final RegExp _drivePrefixPattern = RegExp(r'^[a-zA-Z]:');
  static final RegExp _sha256HexPattern = RegExp(r'^[0-9a-f]{64}$');

  /// Standard 16-byte SQLite 3 database header magic (`SQLite format 3\0`).
  static const List<int> _kSqliteMagicBytes = <int>[
    0x53, 0x51, 0x4c, 0x69, 0x74, 0x65, 0x20, 0x66,
    0x6f, 0x72, 0x6d, 0x61, 0x74, 0x20, 0x33, 0x00,
  ];

  /// Computes lowercase 64-char RFC-6234 SHA-256 hex digest for [bytes].
  String computeSha256Hex(List<int> bytes) =>
      sha256.convert(bytes).toString().toLowerCase();

  /// Builds a deterministic suggested `.sbk` filename from [timestamp].
  String buildSuggestedFileName(DateTime timestamp) {
    final t = timestamp.toUtc();
    final y = t.year.toString().padLeft(4, '0');
    final m = t.month.toString().padLeft(2, '0');
    final d = t.day.toString().padLeft(2, '0');
    final hh = t.hour.toString().padLeft(2, '0');
    final mm = t.minute.toString().padLeft(2, '0');
    final ss = t.second.toString().padLeft(2, '0');
    return 'study_buddy_backup_$y$m${d}_$hh$mm$ss.sbk';
  }

  /// Validates that a ZIP entry path is strictly a safe relative path with zero
  /// traversal (`..`), absolute paths, backslashes, drive letters, or NUL bytes.
  ///
  /// Throws [BackupException] with [BackupFailureCode.zipSlipDetected] on violation.
  void validateSafeEntryPath(String rawPath, {bool allowTrailingSlash = false}) {
    if (rawPath.isEmpty) {
      throw const BackupException(
        code: BackupFailureCode.zipSlipDetected,
        message: '备份包内存在空路径条目，已拦截以保护设备安全。',
      );
    }
    if (rawPath.contains('\u0000')) {
      throw const BackupException(
        code: BackupFailureCode.zipSlipDetected,
        message: '备份包路径包含非法空字符（NUL），已拦截恢复。',
      );
    }
    if (rawPath.contains(r'\')) {
      throw BackupException(
        code: BackupFailureCode.zipSlipDetected,
        message: '备份包路径包含非法反斜杠，已拦截以防路径穿越。',
        technicalDetail: rawPath,
      );
    }
    if (rawPath.startsWith('/') || _drivePrefixPattern.hasMatch(rawPath)) {
      throw BackupException(
        code: BackupFailureCode.zipSlipDetected,
        message: '备份包包含绝对路径条目，已拦截以防路径穿越。',
        technicalDetail: rawPath,
      );
    }

    final normalized = (allowTrailingSlash && rawPath.endsWith('/'))
        ? rawPath.substring(0, rawPath.length - 1)
        : rawPath;
    if (normalized.isEmpty) {
      throw BackupException(
        code: BackupFailureCode.zipSlipDetected,
        message: '备份包包含非法根目录路径，已拦截恢复。',
        technicalDetail: rawPath,
      );
    }

    final segments = normalized.split('/');
    for (final segment in segments) {
      if (segment.isEmpty || segment == '.' || segment == '..') {
        throw BackupException(
          code: BackupFailureCode.zipSlipDetected,
          message: '检测到危险的路径穿越片段（..），已拦截恢复并保护原数据安全。',
          technicalDetail: rawPath,
        );
      }
    }
  }

  /// Validates the 16-byte SQLite header magic and returns the big-endian
  /// `PRAGMA user_version` stored at byte offset `60..63`.
  ///
  /// Throws [BackupException] with [BackupFailureCode.corruptDatabase] if the
  /// payload is not a valid SQLite 3 database header.
  int readSqliteHeaderUserVersion(Uint8List sqliteBytes) {
    if (sqliteBytes.length < 100) {
      throw const BackupException(
        code: BackupFailureCode.corruptDatabase,
        message: '备份中的数据库文件不完整，无法恢复。',
        technicalDetail: 'SQLite payload shorter than 100-byte header',
      );
    }
    for (var i = 0; i < _kSqliteMagicBytes.length; i++) {
      if (sqliteBytes[i] != _kSqliteMagicBytes[i]) {
        throw const BackupException(
          code: BackupFailureCode.corruptDatabase,
          message: '备份中的数据库文件格式损坏，已取消恢复。',
          technicalDetail: 'SQLite magic header mismatch',
        );
      }
    }
    final headerView = ByteData.sublistView(sqliteBytes, 0, 100);
    return headerView.getUint32(60, Endian.big);
  }

  /// Encodes a database snapshot payload + `backup_manifest.json` into a standard
  /// `.sbk` ZIP archive.
  EncodedBackupArchive encodeBackup({
    required Uint8List payloadBytes,
    required BackupStorageFormat format,
    required int dbSchemaVersion,
    required BackupProfileSummary profileSummary,
    String appVersion = kDefaultAppVersion,
    DateTime? exportedAtUtc,
  }) {
    if (dbSchemaVersion < kMinSupportedDbSchemaVersion) {
      throw ArgumentError.value(
        dbSchemaVersion,
        'dbSchemaVersion',
        'Must be >= $kMinSupportedDbSchemaVersion',
      );
    }
    final timestamp = (exportedAtUtc ?? DateTime.now()).toUtc();
    final payloadFileName = format.payloadFileName;
    final payloadSha256 = computeSha256Hex(payloadBytes);

    final manifest = BackupManifest(
      backupSchemaVersion: kCurrentBackupSchemaVersion,
      dbSchemaVersion: dbSchemaVersion,
      appVersion: appVersion,
      exportedAt: timestamp.toIso8601String(),
      format: format,
      profileSummary: profileSummary,
      filesSha256: Map<String, String>.unmodifiable(<String, String>{
        payloadFileName: payloadSha256,
      }),
    );

    final manifestJsonBytes = Uint8List.fromList(
      utf8.encode(
        const JsonEncoder.withIndent('  ').convert(manifest.toJson()),
      ),
    );

    final archive = Archive()
      ..addFile(ArchiveFile.bytes(kManifestFileName, manifestJsonBytes))
      ..addFile(ArchiveFile.bytes(payloadFileName, payloadBytes));

    final zipBytes = ZipEncoder().encodeBytes(
      archive,
      modified: timestamp,
    );

    return EncodedBackupArchive(
      bytes: zipBytes,
      manifest: manifest,
      suggestedFileName: buildSuggestedFileName(timestamp),
    );
  }

  /// Executes Steps 1–3 of the atomic restore pipeline completely in memory:
  /// 1. ZIP decode + strict Zip-Slip / symlink / duplicate-entry / size-bound checks.
  /// 2. Parse `backup_manifest.json` + verify every file's SHA-256 digest.
  /// 3. Verify `backup_schema_version`, `db_schema_version`, and optional [expectedFormat].
  VerifiedBackupArchive decodeAndVerifyBackup(
    Uint8List archiveBytes, {
    BackupStorageFormat? expectedFormat,
    int maxSupportedBackupSchemaVersion = kCurrentBackupSchemaVersion,
    int maxSupportedDbSchemaVersion = kMaxSupportedDbSchemaVersion,
  }) {
    if (archiveBytes.isEmpty) {
      throw const BackupException(
        code: BackupFailureCode.invalidArchive,
        message: '备份文件为空或损坏，无法解析。',
      );
    }

    // Step 1: Decode ZIP with strict verification.
    late final Archive archive;
    try {
      archive = ZipDecoder().decodeBytes(
        archiveBytes,
        verify: true,
        throwOnError: true,
      );
    } catch (error) {
      throw BackupException(
        code: BackupFailureCode.invalidArchive,
        message: '该文件不是有效的 .sbk 备份压缩包或已损坏，原数据未受影响。',
        technicalDetail: '$error',
      );
    }

    final filesByPath = <String, Uint8List>{};
    var totalUncompressed = 0;

    for (final entry in archive.files) {
      if (entry.isSymbolicLink || entry.isHardLink) {
        throw BackupException(
          code: BackupFailureCode.zipSlipDetected,
          message: '备份包包含不允许的链接文件，已拦截恢复。',
          technicalDetail: entry.name,
        );
      }

      validateSafeEntryPath(entry.name, allowTrailingSlash: entry.isDirectory);
      if (entry.isDirectory) {
        continue;
      }

      if (filesByPath.containsKey(entry.name)) {
        throw BackupException(
          code: BackupFailureCode.zipSlipDetected,
          message: '备份包包含重复文件名条目，已拦截以防校验绕过。',
          technicalDetail: entry.name,
        );
      }

      late final Uint8List data;
      try {
        data = entry.readBytes() ?? Uint8List(0);
      } catch (error) {
        throw BackupException(
          code: BackupFailureCode.invalidArchive,
          message: '备份包内容解压校验失败（文件可能被篡改或损坏）。',
          technicalDetail: '$error',
        );
      }

      totalUncompressed += data.length;
      if (totalUncompressed > kMaxTotalUncompressedBytes) {
        throw const BackupException(
          code: BackupFailureCode.invalidArchive,
          message: '备份包体积超出安全上限，已取消恢复。',
        );
      }

      filesByPath[entry.name] = data;
    }

    // Step 2: Parse backup_manifest.json.
    final manifestBytes = filesByPath[kManifestFileName];
    if (manifestBytes == null) {
      throw const BackupException(
        code: BackupFailureCode.missingManifest,
        message: '备份包缺少 backup_manifest.json 清单文件，无法恢复。',
      );
    }

    late final BackupManifest manifest;
    try {
      final decoded = jsonDecode(utf8.decode(manifestBytes));
      if (decoded is! Map<String, dynamic>) {
        throw const BackupException(
          code: BackupFailureCode.invalidManifest,
          message: 'backup_manifest.json 必须是合法的 JSON 对象。',
        );
      }
      manifest = BackupManifest.fromJson(decoded);
    } on BackupException {
      rethrow;
    } catch (error) {
      throw BackupException(
        code: BackupFailureCode.invalidManifest,
        message: 'backup_manifest.json 清单解析失败，文件可能已损坏。',
        technicalDetail: '$error',
      );
    }

    // Step 3: Validate schema versions & storage format compatibility.
    if (manifest.backupSchemaVersion < 1 ||
        manifest.backupSchemaVersion > maxSupportedBackupSchemaVersion) {
      throw BackupException(
        code: BackupFailureCode.unsupportedBackupSchemaVersion,
        message: '该备份版本（v${manifest.backupSchemaVersion}）高于当前应用支持的版本，请先更新应用后再恢复。',
      );
    }
    if (manifest.dbSchemaVersion < kMinSupportedDbSchemaVersion ||
        manifest.dbSchemaVersion > maxSupportedDbSchemaVersion) {
      throw BackupException(
        code: BackupFailureCode.unsupportedDbSchemaVersion,
        message: '该备份的数据结构版本（v${manifest.dbSchemaVersion}）高于当前应用支持范围（v1–v$maxSupportedDbSchemaVersion），已安全取消恢复。',
      );
    }
    if (expectedFormat != null && manifest.format != expectedFormat) {
      throw BackupException(
        code: BackupFailureCode.incompatibleStorageFormat,
        message: '备份格式（${manifest.format.wireValue}）与当前设备存储格式（${expectedFormat.wireValue}）不匹配。',
      );
    }

    // Verify all declared files exist and match SHA-256, and reject unverified extras.
    final verifiedFiles = <String, Uint8List>{};
    for (final entry in manifest.filesSha256.entries) {
      final filePath = entry.key;
      final expectedSha = entry.value.toLowerCase();
      validateSafeEntryPath(filePath);
      if (!_sha256HexPattern.hasMatch(expectedSha)) {
        throw BackupException(
          code: BackupFailureCode.invalidManifest,
          message: '备份清单中的 SHA-256 摘要格式无效（$filePath）。',
        );
      }
      final fileBytes = filesByPath[filePath];
      if (fileBytes == null) {
        throw BackupException(
          code: BackupFailureCode.missingPayloadFile,
          message: '备份包缺少声明的数据文件：$filePath。',
        );
      }
      final actualSha = computeSha256Hex(fileBytes);
      if (actualSha != expectedSha) {
        throw BackupException(
          code: BackupFailureCode.checksumMismatch,
          message: '备份文件校验和（SHA-256）不匹配，文件可能被篡改或损坏，已安全拦截。',
          technicalDetail: '$filePath expected=$expectedSha actual=$actualSha',
        );
      }
      verifiedFiles[filePath] = fileBytes;
    }

    for (final filePath in filesByPath.keys) {
      if (filePath == kManifestFileName) {
        continue;
      }
      if (!manifest.filesSha256.containsKey(filePath)) {
        throw BackupException(
          code: BackupFailureCode.unexpectedArchiveEntry,
          message: '备份包包含未经清单签名的多余文件（$filePath），已拦截恢复。',
        );
      }
    }

    final expectedPayloadName = manifest.format.payloadFileName;
    final payloadBytes = verifiedFiles[expectedPayloadName];
    if (payloadBytes == null) {
      throw BackupException(
        code: BackupFailureCode.missingPayloadFile,
        message: '备份包缺少主数据快照文件（$expectedPayloadName）。',
      );
    }

    return VerifiedBackupArchive(
      manifest: manifest,
      payloadFileName: expectedPayloadName,
      payloadBytes: payloadBytes,
      verifiedFiles: Map<String, Uint8List>.unmodifiable(verifiedFiles),
    );
  }
}
