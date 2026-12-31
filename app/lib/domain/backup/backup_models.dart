import 'dart:typed_data';

import '../models/domain_entities.dart';

/// Storage payload format packed inside a `.sbk` offline backup archive.
enum BackupStorageFormat {
  sqlite('sqlite', 'study_buddy.sqlite'),
  jsonSnapshot('json_snapshot', 'study_buddy_snapshot.json');

  const BackupStorageFormat(this.wireValue, this.payloadFileName);

  final String wireValue;
  final String payloadFileName;

  static BackupStorageFormat? tryFromWire(String? raw) {
    switch (raw?.trim()) {
      case 'sqlite':
        return BackupStorageFormat.sqlite;
      case 'json_snapshot':
      case 'web_json':
        return BackupStorageFormat.jsonSnapshot;
      default:
        return null;
    }
  }
}

/// Machine-readable error codes for `.sbk` backup export and atomic restore.
enum BackupFailureCode {
  invalidArchive,
  zipSlipDetected,
  missingManifest,
  invalidManifest,
  unsupportedBackupSchemaVersion,
  unsupportedDbSchemaVersion,
  incompatibleStorageFormat,
  missingPayloadFile,
  unexpectedArchiveEntry,
  checksumMismatch,
  corruptDatabase,
  restoreCommitFailed,
  storageUnavailable,
}

/// Typed exception carrying a parent-friendly Chinese message and rollback status.
class BackupException implements Exception {
  const BackupException({
    required this.code,
    required this.message,
    this.technicalDetail,
    this.rolledBack = false,
  });

  final BackupFailureCode code;
  final String message;
  final String? technicalDetail;
  final bool rolledBack;

  @override
  String toString() =>
      'BackupException(${code.name}, rolledBack=$rolledBack): $message'
      '${technicalDetail == null ? '' : ' [$technicalDetail]'}';
}

/// Lightweight profile summary stored inside `backup_manifest.json` so parents
/// can inspect a `.sbk` archive before restoring.
class BackupProfileSummary {
  const BackupProfileSummary({
    required this.profileId,
    required this.nickname,
    required this.grade,
    required this.semester,
    required this.level,
    required this.stardust,
  });

  factory BackupProfileSummary.fromProfile(ChildProfile? profile) {
    if (profile == null) {
      return const BackupProfileSummary(
        profileId: '',
        nickname: '未创建角色',
        grade: 1,
        semester: 's1',
        level: 1,
        stardust: 0,
      );
    }
    return BackupProfileSummary(
      profileId: profile.id,
      nickname: profile.nickname,
      grade: profile.grade,
      semester: profile.semester,
      level: profile.level,
      stardust: profile.stardust,
    );
  }

  factory BackupProfileSummary.fromJson(Map<String, dynamic> json) {
    return BackupProfileSummary(
      profileId: (json['profile_id'] ?? '').toString(),
      nickname: (json['nickname'] ?? '').toString(),
      grade: (json['grade'] as num?)?.toInt() ?? 1,
      semester: (json['semester'] ?? 's1').toString(),
      level: (json['level'] as num?)?.toInt() ?? 1,
      stardust: (json['stardust'] as num?)?.toInt() ?? 0,
    );
  }

  final String profileId;
  final String nickname;
  final int grade;
  final String semester;
  final int level;
  final int stardust;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'profile_id': profileId,
        'nickname': nickname,
        'grade': grade,
        'semester': semester,
        'level': level,
        'stardust': stardust,
      };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BackupProfileSummary &&
          profileId == other.profileId &&
          nickname == other.nickname &&
          grade == other.grade &&
          semester == other.semester &&
          level == other.level &&
          stardust == other.stardust;

  @override
  int get hashCode =>
      Object.hash(profileId, nickname, grade, semester, level, stardust);
}

/// Verified metadata written to `backup_manifest.json` at the root of `.sbk`.
class BackupManifest {
  const BackupManifest({
    required this.backupSchemaVersion,
    required this.dbSchemaVersion,
    required this.appVersion,
    required this.exportedAt,
    required this.format,
    required this.profileSummary,
    required this.filesSha256,
  });

  final int backupSchemaVersion;
  final int dbSchemaVersion;
  final String appVersion;
  final String exportedAt;
  final BackupStorageFormat format;
  final BackupProfileSummary profileSummary;
  final Map<String, String> filesSha256;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'backup_schema_version': backupSchemaVersion,
        'db_schema_version': dbSchemaVersion,
        'app_version': appVersion,
        'exported_at': exportedAt,
        'format': format.wireValue,
        'storage_format': format.wireValue,
        'profile_summary': profileSummary.toJson(),
        'files_sha256': filesSha256,
      };

  factory BackupManifest.fromJson(Map<String, dynamic> json) {
    final backupVer = json['backup_schema_version'];
    final dbVer = json['db_schema_version'];
    final appVer = json['app_version'];
    final exportedAt = json['exported_at'];
    final rawFormat =
        (json['format'] ?? json['storage_format'])?.toString();
    final profileRaw = json['profile_summary'];
    final filesRaw = json['files_sha256'];

    if (backupVer is! int) {
      throw const BackupException(
        code: BackupFailureCode.invalidManifest,
        message: '备份清单缺少有效的 backup_schema_version。',
      );
    }
    if (dbVer is! int) {
      throw const BackupException(
        code: BackupFailureCode.invalidManifest,
        message: '备份清单缺少有效的 db_schema_version。',
      );
    }
    if (appVer is! String || appVer.trim().isEmpty) {
      throw const BackupException(
        code: BackupFailureCode.invalidManifest,
        message: '备份清单缺少有效的应用版本号。',
      );
    }
    if (exportedAt is! String || exportedAt.trim().isEmpty) {
      throw const BackupException(
        code: BackupFailureCode.invalidManifest,
        message: '备份清单缺少有效的导出时间。',
      );
    }
    final format = BackupStorageFormat.tryFromWire(rawFormat);
    if (format == null) {
      throw BackupException(
        code: BackupFailureCode.invalidManifest,
        message: '备份清单包含不支持的存储格式：$rawFormat。',
      );
    }
    if (profileRaw is! Map) {
      throw const BackupException(
        code: BackupFailureCode.invalidManifest,
        message: '备份清单缺少有效的档案摘要。',
      );
    }
    if (filesRaw is! Map || filesRaw.isEmpty) {
      throw const BackupException(
        code: BackupFailureCode.invalidManifest,
        message: '备份清单缺少文件校验和列表（files_sha256）。',
      );
    }

    final checksums = <String, String>{};
    for (final entry in filesRaw.entries) {
      final path = entry.key.toString();
      final hash = entry.value?.toString().toLowerCase() ?? '';
      if (path.isEmpty || hash.length != 64) {
        throw BackupException(
          code: BackupFailureCode.invalidManifest,
          message: '备份清单中的 SHA-256 校验格式无效（$path）。',
        );
      }
      checksums[path] = hash;
    }

    return BackupManifest(
      backupSchemaVersion: backupVer,
      dbSchemaVersion: dbVer,
      appVersion: appVer,
      exportedAt: exportedAt,
      format: format,
      profileSummary: BackupProfileSummary.fromJson(
        Map<String, dynamic>.from(profileRaw),
      ),
      filesSha256: Map<String, String>.unmodifiable(checksums),
    );
  }
}

/// Encoded `.sbk` ZIP archive ready to persist or transfer.
class EncodedBackupArchive {
  const EncodedBackupArchive({
    required this.bytes,
    required this.manifest,
    required this.suggestedFileName,
  });

  final Uint8List bytes;
  final BackupManifest manifest;
  final String suggestedFileName;
}

/// Fully verified `.sbk` archive produced after Zip-Slip, manifest, schema
/// version, and SHA-256 checks succeed.
class VerifiedBackupArchive {
  const VerifiedBackupArchive({
    required this.manifest,
    required this.payloadFileName,
    required this.payloadBytes,
    required this.verifiedFiles,
  });

  final BackupManifest manifest;
  final String payloadFileName;
  final Uint8List payloadBytes;
  final Map<String, Uint8List> verifiedFiles;
}
