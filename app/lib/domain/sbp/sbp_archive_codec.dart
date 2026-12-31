import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';

import 'sbp_models.dart';

/// Pure-Dart `.sbp` (Study Buddy Pack) ZIP codec and verifier, 100% compatible
/// with `tools/content-kit/src/packager.mjs` (`sbp_version == "1.0"`).
///
/// Uses only pure-Dart `archive` + `crypto` (zero Flutter/Drift/IO imports) so
/// verification runs identically on Android tablets, Linux VM tests, and Web.
class SbpArchiveCodec {
  const SbpArchiveCodec();

  static const String kSupportedSbpVersion =
      SbpChecksumsManifest.kSupportedSbpVersion;
  static const String kChecksumsFileName = 'sbp.checksums.json';

  /// Maximum total decompressed payload bytes allowed per `.sbp` archive (256 MiB).
  static const int kMaxTotalUncompressedBytes = 256 * 1024 * 1024;

  /// Maximum number of ZIP entries allowed per `.sbp` archive to stop zip bombs.
  static const int kMaxEntryCount = 2048;

  static final RegExp _drivePrefixPattern = RegExp(r'^[a-zA-Z]:');

  /// Computes lowercase 64-char SHA-256 hex digest for [bytes].
  String computeSha256Hex(List<int> bytes) =>
      sha256.convert(bytes).toString().toLowerCase();

  /// Computes `sha256:<64-lowercase-hex>` matching `packager.mjs#sha256Prefixed`.
  String computeSha256Prefixed(List<int> bytes) =>
      'sha256:${computeSha256Hex(bytes)}';

  /// Validates that [packId] is a safe single-segment identifier suitable for
  /// local directory naming (`^[a-z0-9][a-z0-9_-]{2,63}$`).
  void validateSafePackId(String packId) {
    if (!SbpChecksumsManifest.kSafePackIdPattern.hasMatch(packId)) {
      throw SbpPackException(
        code: SbpFailureCode.invalidPackId,
        message: '内容包 ID「$packId」不合法，仅允许小写字母、数字、短横线或下划线（3–64 位）。',
        technicalDetail: 'pack_id=$packId',
      );
    }
  }

  /// Validates that [rawPath] is a strictly safe POSIX relative path with zero
  /// traversal (`..`, `.`), empty segments, leading `/`, drive prefixes,
  /// backslashes, or NUL bytes.
  ///
  /// Returns the normalized safe path (stripping trailing `/` when
  /// [allowTrailingSlash] is true). Throws [SbpPackException] with
  /// [SbpFailureCode.zipSlipDetected] on any violation.
  String validateSafeEntryPath(
    String rawPath, {
    bool allowTrailingSlash = false,
  }) {
    if (rawPath.isEmpty) {
      throw const SbpPackException(
        code: SbpFailureCode.zipSlipDetected,
        message: '内容包内存在空路径条目，已拦截导入以保护设备安全。',
      );
    }
    if (rawPath.contains('\u0000')) {
      throw SbpPackException(
        code: SbpFailureCode.zipSlipDetected,
        filePath: rawPath,
        message: '内容包路径包含非法空字符（NUL），已拦截导入。',
      );
    }
    if (rawPath.contains(r'\')) {
      throw SbpPackException(
        code: SbpFailureCode.zipSlipDetected,
        filePath: rawPath,
        message: '内容包路径包含非法反斜杠，已拦截以防路径穿越。',
        technicalDetail: rawPath,
      );
    }
    if (rawPath.startsWith('/') || _drivePrefixPattern.hasMatch(rawPath)) {
      throw SbpPackException(
        code: SbpFailureCode.zipSlipDetected,
        filePath: rawPath,
        message: '内容包包含绝对路径或盘符条目，已拦截以防路径穿越。',
        technicalDetail: rawPath,
      );
    }

    final normalized = (allowTrailingSlash && rawPath.endsWith('/'))
        ? rawPath.substring(0, rawPath.length - 1)
        : rawPath;
    if (normalized.isEmpty) {
      throw SbpPackException(
        code: SbpFailureCode.zipSlipDetected,
        filePath: rawPath,
        message: '内容包包含非法根目录路径，已拦截导入。',
        technicalDetail: rawPath,
      );
    }

    final segments = normalized.split('/');
    for (final segment in segments) {
      if (segment.isEmpty ||
          segment != segment.trim() ||
          segment == '.' ||
          segment == '..') {
        throw SbpPackException(
          code: SbpFailureCode.zipSlipDetected,
          filePath: rawPath,
          message: '路径包含空白边界、空目录名或路径穿越片段，已拦截导入。',
          technicalDetail: rawPath,
        );
      }
    }

    return normalized;
  }

  /// Packs a map of pack-relative file paths -> bytes into a deterministic `.sbp`
  /// ZIP archive with `sbp.checksums.json` v1.0, isomorphic to `packager.mjs`.
  EncodedSbpArchive encodeSbp({
    required String packId,
    required String packVersion,
    required Map<String, Uint8List> filesByPath,
    DateTime? generatedAtUtc,
  }) {
    validateSafePackId(packId);
    final trimmedVersion = packVersion.trim();
    if (trimmedVersion.isEmpty) {
      throw ArgumentError.value(
        packVersion,
        'packVersion',
        'packVersion must not be empty',
      );
    }
    if (filesByPath.isEmpty) {
      throw ArgumentError.value(
        filesByPath,
        'filesByPath',
        'filesByPath must not be empty',
      );
    }

    final timestamp = (generatedAtUtc ?? DateTime.now()).toUtc();
    final sortedPaths = <String>[];
    final normalizedFiles = <String, Uint8List>{};

    for (final entry in filesByPath.entries) {
      final safePath = validateSafeEntryPath(entry.key);
      if (safePath == kChecksumsFileName) {
        throw ArgumentError.value(
          entry.key,
          'filesByPath',
          '$kChecksumsFileName is generated automatically and must not be supplied',
        );
      }
      if (normalizedFiles.containsKey(safePath)) {
        throw SbpPackException(
          code: SbpFailureCode.zipSlipDetected,
          filePath: safePath,
          message: '内容包存在重复文件路径：$safePath。',
        );
      }
      normalizedFiles[safePath] = Uint8List.fromList(entry.value);
      sortedPaths.add(safePath);
    }

    // Deterministic ASCII sort matching `tools/content-kit/src/packager.mjs`.
    sortedPaths.sort((a, b) => a.compareTo(b));

    final fileChecksums = <String, String>{};
    final archive = Archive();
    for (final relPath in sortedPaths) {
      final bytes = normalizedFiles[relPath]!;
      fileChecksums[relPath] = computeSha256Prefixed(bytes);
      archive.addFile(ArchiveFile.bytes(relPath, bytes));
    }

    final checksums = SbpChecksumsManifest(
      sbpVersion: kSupportedSbpVersion,
      packId: packId,
      packVersion: trimmedVersion,
      generatedAt: timestamp.toIso8601String(),
      files: Map<String, String>.unmodifiable(fileChecksums),
    );

    final checksumsJsonText =
        '${const JsonEncoder.withIndent('  ').convert(checksums.toJson())}\n';
    final checksumsBytes = Uint8List.fromList(utf8.encode(checksumsJsonText));
    archive.addFile(ArchiveFile.bytes(kChecksumsFileName, checksumsBytes));

    final zipBytes = ZipEncoder().encodeBytes(
      archive,
      modified: timestamp,
    );

    return EncodedSbpArchive(
      bytes: zipBytes,
      checksums: checksums,
      archiveSha256: computeSha256Prefixed(zipBytes),
      suggestedFileName: '${packId}_v$trimmedVersion.sbp',
    );
  }

  /// Convenience helper encoding UTF-8 text files + optional binary assets
  /// into a valid `.sbp` archive.
  EncodedSbpArchive encodeSbpFromUtf8Files({
    required String packId,
    required String packVersion,
    required Map<String, String> textFiles,
    Map<String, Uint8List> binaryFiles = const <String, Uint8List>{},
    DateTime? generatedAtUtc,
  }) {
    final combined = <String, Uint8List>{
      for (final entry in textFiles.entries)
        entry.key: Uint8List.fromList(utf8.encode(entry.value)),
      for (final entry in binaryFiles.entries)
        entry.key: Uint8List.fromList(entry.value),
    };
    return encodeSbp(
      packId: packId,
      packVersion: packVersion,
      filesByPath: combined,
      generatedAtUtc: generatedAtUtc,
    );
  }

  /// Decodes and cryptographically verifies an `.sbp` ZIP archive entirely in
  /// memory without touching the local filesystem:
  ///
  /// 1. Validates non-empty ZIP structure, entry count limit (`<= 2048`),
  ///    symlink/hardlink rejection, Zip-Slip path safety, duplicate entry
  ///    rejection, and total decompressed size limit (`<= 256 MiB`).
  /// 2. Parses and validates `sbp.checksums.json` (`sbp_version == "1.0"`,
  ///    safe `pack_id`, non-empty `pack_version`, valid `sha256:<64hex>` map).
  /// 3. Performs strict bidirectional file-set & byte-for-byte SHA-256 checks
  ///    (rejecting missing files, tampered bytes, and unregistered extra files).
  DecodedSbpArchive decodeAndVerify(
    Uint8List archiveBytes, {
    int maxTotalUncompressedBytes = kMaxTotalUncompressedBytes,
    int maxEntryCount = kMaxEntryCount,
  }) {
    if (archiveBytes.isEmpty) {
      throw const SbpPackException(
        code: SbpFailureCode.invalidArchive,
        message: '内容包文件为空，无法导入。',
      );
    }

    final decoder = ZipDecoder();
    late final Archive archive;
    try {
      archive = decoder.decodeBytes(
        archiveBytes,
        verify: true,
        throwOnError: true,
      );
    } catch (error) {
      throw SbpPackException(
        code: SbpFailureCode.invalidArchive,
        message: '该文件不是有效的 .sbp 离线内容包压缩文件或已损坏。',
        technicalDetail: '$error',
      );
    }

    final rawHeaders = decoder.directory.fileHeaders;
    if (rawHeaders.length > maxEntryCount ||
        archive.files.length > maxEntryCount) {
      final count = rawHeaders.length > archive.files.length
          ? rawHeaders.length
          : archive.files.length;
      throw SbpPackException(
        code: SbpFailureCode.archiveLimitExceeded,
        message: '内容包内文件数量（$count）超出安全上限（$maxEntryCount），已拦截导入。',
      );
    }

    // Inspect raw Central Directory headers to catch duplicate-entry shadow
    // attacks that `Archive.add` would otherwise silently collapse.
    final seenHeaderPaths = <String>{};
    for (final header in rawHeaders) {
      final rawName = header.filename;
      final isDir = rawName.endsWith('/');
      final safeHeaderPath = validateSafeEntryPath(
        rawName,
        allowTrailingSlash: isDir,
      );
      if (isDir) {
        continue;
      }
      if (!seenHeaderPaths.add(safeHeaderPath)) {
        throw SbpPackException(
          code: SbpFailureCode.zipSlipDetected,
          filePath: safeHeaderPath,
          message: '内容包包含重复路径条目（$safeHeaderPath），已拦截以防校验绕过。',
        );
      }
    }

    final filesByPath = <String, Uint8List>{};
    var totalUncompressedBytes = 0;

    for (final entry in archive.files) {
      if (entry.isSymbolicLink || entry.isHardLink || _isPosixSymlink(entry)) {
        throw SbpPackException(
          code: SbpFailureCode.zipSlipDetected,
          filePath: entry.name,
          message: '内容包包含不允许的符号链接或硬链接条目，已拦截导入。',
          technicalDetail: entry.name,
        );
      }

      final safePath = validateSafeEntryPath(
        entry.name,
        allowTrailingSlash: entry.isDirectory,
      );
      if (entry.isDirectory) {
        continue;
      }

      if (filesByPath.containsKey(safePath)) {
        throw SbpPackException(
          code: SbpFailureCode.zipSlipDetected,
          filePath: safePath,
          message: '内容包包含重复路径条目（$safePath），已拦截以防校验绕过。',
        );
      }

      // Pre-check declared uncompressed header size before allocating bytes.
      if (entry.size > 0 &&
          totalUncompressedBytes + entry.size > maxTotalUncompressedBytes) {
        throw SbpPackException(
          code: SbpFailureCode.archiveLimitExceeded,
          filePath: safePath,
          message: '内容包解压后体积超出安全上限（256 MiB），已拦截导入。',
        );
      }

      late final Uint8List data;
      try {
        data = entry.readBytes() ?? Uint8List(0);
      } catch (error) {
        throw SbpPackException(
          code: SbpFailureCode.invalidArchive,
          filePath: safePath,
          message: '内容包文件解压校验失败（$safePath 可能已损坏或被篡改）。',
          technicalDetail: '$error',
        );
      }

      totalUncompressedBytes += data.length;
      if (totalUncompressedBytes > maxTotalUncompressedBytes) {
        throw SbpPackException(
          code: SbpFailureCode.archiveLimitExceeded,
          filePath: safePath,
          message: '内容包解压后总体积超出安全上限（256 MiB），已拦截导入。',
        );
      }

      filesByPath[safePath] = Uint8List.fromList(data);
    }

    // Step 2: Parse and validate `sbp.checksums.json`.
    final checksumsBytes = filesByPath[kChecksumsFileName];
    if (checksumsBytes == null) {
      throw const SbpPackException(
        code: SbpFailureCode.missingChecksums,
        filePath: kChecksumsFileName,
        message: '内容包缺少必填的 $kChecksumsFileName 校验清单，已拒绝导入。',
      );
    }

    late final SbpChecksumsManifest checksums;
    try {
      final decoded = jsonDecode(utf8.decode(checksumsBytes));
      if (decoded is! Map<String, dynamic>) {
        throw const SbpPackException(
          code: SbpFailureCode.invalidChecksums,
          filePath: kChecksumsFileName,
          message: '$kChecksumsFileName 根节点必须是合法的 JSON 对象。',
        );
      }
      checksums = SbpChecksumsManifest.fromJson(decoded);
    } on SbpPackException {
      rethrow;
    } catch (error) {
      throw SbpPackException(
        code: SbpFailureCode.invalidChecksums,
        filePath: kChecksumsFileName,
        message: '$kChecksumsFileName 清单解析失败，文件可能已损坏。',
        technicalDetail: '$error',
      );
    }

    validateSafePackId(checksums.packId);

    // Step 3: Exact bidirectional file-set & SHA-256 verification.
    final verifiedFiles = <String, Uint8List>{};
    for (final entry in checksums.files.entries) {
      final safeRelPath = validateSafeEntryPath(entry.key);
      if (safeRelPath == kChecksumsFileName) {
        throw const SbpPackException(
          code: SbpFailureCode.invalidChecksums,
          filePath: kChecksumsFileName,
          message: '$kChecksumsFileName 不得在 files 校验表中登记自身。',
        );
      }

      final fileBytes = filesByPath[safeRelPath];
      if (fileBytes == null) {
        throw SbpPackException(
          code: SbpFailureCode.missingArchivedFile,
          filePath: safeRelPath,
          message: '内容包缺少校验清单中声明的文件：$safeRelPath。',
        );
      }

      final actualHash = computeSha256Prefixed(fileBytes);
      if (actualHash != entry.value) {
        throw SbpPackException(
          code: SbpFailureCode.checksumMismatch,
          filePath: safeRelPath,
          message: '文件「$safeRelPath」的 SHA-256 校验和不匹配，内容包可能被篡改或损坏，已安全拦截。',
          technicalDetail: 'expected=${entry.value} actual=$actualHash',
        );
      }

      verifiedFiles[safeRelPath] = fileBytes;
    }

    for (final archivedPath in filesByPath.keys) {
      if (archivedPath == kChecksumsFileName) {
        continue;
      }
      if (!verifiedFiles.containsKey(archivedPath)) {
        throw SbpPackException(
          code: SbpFailureCode.unregisteredArchivedFile,
          filePath: archivedPath,
          message: '内容包夹带了未在 $kChecksumsFileName 登记的多余文件：$archivedPath，已拦截导入。',
        );
      }
    }

    return DecodedSbpArchive(
      checksums: checksums,
      filesByPath: Map<String, Uint8List>.unmodifiable(verifiedFiles),
      rawChecksumsBytes: Uint8List.fromList(checksumsBytes),
      totalUncompressedBytes: totalUncompressedBytes,
      archiveSha256: computeSha256Prefixed(archiveBytes),
    );
  }

  /// Checks POSIX symlink file type bits (`0120000` == `0xA000`) inside ZIP
  /// `unixPermissions` in addition to `ArchiveFile.isSymbolicLink`.
  bool _isPosixSymlink(ArchiveFile entry) {
    final mode = entry.unixPermissions;
    const posixTypeMask = 0xF000;
    const posixSymlinkType = 0xA000;
    return (mode & posixTypeMask) == posixSymlinkType;
  }
}
