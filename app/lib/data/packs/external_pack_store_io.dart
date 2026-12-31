import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../content_engine/content_engine.dart';
import '../../domain/models/domain_entities.dart';
import '../../domain/repositories/repositories.dart';
import '../../domain/sbp/sbp.dart';
import '../storage/web_local_game_store.dart';
import 'external_pack_store_contract.dart';

export 'external_pack_store_web.dart';

/// Local filesystem [SbpFileGateway] scanning `<appDocDir>/sbp_inbox` (or a
/// custom directory) for `.sbp` files and reading arbitrary local `.sbp` paths.
class LocalDirectorySbpFileGateway implements SbpFileGateway {
  LocalDirectorySbpFileGateway({
    String? inboxDirectoryPath,
  }) : _customInboxPath = inboxDirectoryPath;

  final String? _customInboxPath;

  Future<Directory> _resolveInboxDirectory() async {
    final String dirPath;
    if (_customInboxPath != null && _customInboxPath.isNotEmpty) {
      dirPath = _customInboxPath;
    } else {
      final docDir = await getApplicationDocumentsDirectory();
      dirPath = p.join(docDir.path, 'sbp_inbox');
    }
    final dir = Directory(dirPath);
    if (!dir.existsSync()) {
      dir.createSync(recursive: true);
    }
    return dir;
  }

  @override
  Future<String> getInboxDirectoryPath() async {
    final dir = await _resolveInboxDirectory();
    return dir.path;
  }

  @override
  Future<List<SbpFileEntry>> listSbpFiles() async {
    final dir = await _resolveInboxDirectory();
    if (!dir.existsSync()) {
      return const <SbpFileEntry>[];
    }
    final entries = <SbpFileEntry>[];
    for (final entity in dir.listSync()) {
      if (entity is File && entity.path.toLowerCase().endsWith('.sbp')) {
        final stat = entity.statSync();
        entries.add(
          SbpFileEntry(
            path: entity.path,
            fileName: p.basename(entity.path),
            sizeBytes: stat.size,
            modifiedAtMs: stat.modified.millisecondsSinceEpoch,
          ),
        );
      }
    }
    entries.sort((a, b) => b.modifiedAtMs.compareTo(a.modifiedAtMs));
    return List<SbpFileEntry>.unmodifiable(entries);
  }

  @override
  Future<Uint8List> readSbpFile(String path) async {
    final file = File(path);
    if (!path.toLowerCase().endsWith('.sbp')) {
      throw const SbpPackException(
        code: SbpFailureCode.invalidArchive,
        message: '请选择扩展名为 .sbp 的内容包。',
      );
    }
    if (!file.existsSync()) {
      throw SbpPackException(
        code: SbpFailureCode.packNotFound,
        filePath: path,
        message: '未找到本地 .sbp 内容包文件：$path。',
      );
    }
    if (await file.length() > SbpArchiveCodec.kMaxTotalUncompressedBytes) {
      throw const SbpPackException(
        code: SbpFailureCode.archiveLimitExceeded,
        message: '内容包超过 256 MiB，请选择较小的分包。',
      );
    }
    return file.readAsBytes();
  }

  @override
  Future<String> writeSbpFile({
    required String fileName,
    required Uint8List bytes,
    String? customPath,
  }) async {
    final String targetPath;
    if (customPath != null && customPath.isNotEmpty) {
      targetPath = customPath;
    } else {
      final dir = await _resolveInboxDirectory();
      targetPath = p.join(dir.path, fileName);
    }
    final targetFile = File(targetPath);
    if (!targetFile.parent.existsSync()) {
      targetFile.parent.createSync(recursive: true);
    }
    final tempFile = File(
      '$targetPath.tmp_${DateTime.now().microsecondsSinceEpoch}',
    );
    try {
      await tempFile.writeAsBytes(bytes, flush: true);
      if (targetFile.existsSync()) {
        targetFile.deleteSync();
      }
      tempFile.renameSync(targetPath);
      return targetPath;
    } finally {
      if (tempFile.existsSync()) {
        try {
          tempFile.deleteSync();
        } catch (_) {}
      }
    }
  }
}

/// Android / Linux VM [ExternalPackStore] extracting verified `.sbp` packs to
/// `<appDocDir>/installed_packs/<pack_id>/` using `.staging` + `.rollback`
/// atomic swaps with automatic lossless rollback on any error.
class ExternalPackStoreIo extends BaseExternalPackStore {
  ExternalPackStoreIo({
    String? installedPacksRootPath,
    SbpFileGateway? fileGateway,
    super.codec,
    super.parser,
  })  : _customRootPath = installedPacksRootPath,
        _fileGateway = fileGateway ?? LocalDirectorySbpFileGateway();

  final String? _customRootPath;
  final SbpFileGateway _fileGateway;
  static const _receiptName = '.study-buddy-install.sha256';

  @override
  SbpFileGateway get fileGateway => _fileGateway;

  Future<Directory> _resolvePacksRoot() async {
    final String rootPath;
    if (_customRootPath != null && _customRootPath.isNotEmpty) {
      rootPath = _customRootPath;
    } else {
      final docDir = await getApplicationDocumentsDirectory();
      rootPath = p.join(docDir.path, 'installed_packs');
    }
    final dir = Directory(rootPath);
    if (!dir.existsSync()) {
      dir.createSync(recursive: true);
    }
    if (FileSystemEntity.typeSync(rootPath, followLinks: false) !=
        FileSystemEntityType.directory) {
      throw FileSystemException('无法读取本机课程目录。', rootPath);
    }
    return dir;
  }

  Future<String> _packDirectoryPath(String packId) async {
    codec.validateSafePackId(packId);
    final root = await _resolvePacksRoot();
    final canonicalRoot = p.canonicalize(root.path);
    final candidate = p.canonicalize(p.join(canonicalRoot, packId));
    if (!p.isWithin(canonicalRoot, candidate)) {
      throw SbpPackException(
        code: SbpFailureCode.invalidPackId,
        message: '内容包目录路径不安全：$packId。',
      );
    }
    return candidate;
  }

  @override
  Future<String> getInstalledPacksRootPath() async {
    final root = await _resolvePacksRoot();
    return root.path;
  }

  // existsSync also returns false on access errors. Only an absent directory
  // means there is nothing to replace. A missing manifest is a damaged copy.
  List<FileSystemEntity>? _payloadEntries(String path) {
    final entry = Directory(path)
        .parent
        .listSync(followLinks: false)
        .where((item) => item.path == path)
        .firstOrNull;
    if (entry == null) return null;
    if (entry is! Directory) {
      throw FileSystemException('无法读取本机课程目录。', path);
    }
    return entry.listSync(followLinks: false);
  }

  @override
  Future<bool> hasLocalPackPayload(String packId) async =>
      _payloadEntries(await _packDirectoryPath(packId)) != null;

  @override
  Future<PackAssetSource> openLocalPackSource(
    String packId, {
    required String expectedChecksum,
  }) async => _verifiedSource(
        await _packDirectoryPath(packId),
        expectedChecksum,
        allowLegacy: true,
      );

  Future<PackAssetSource> _verifiedSource(
    String path,
    String expectedChecksum, {
    bool allowLegacy = false,
  }) async {
    final receipt = _payloadEntries(path)
        ?.where((item) => p.basename(item.path) == _receiptName)
        .firstOrNull;
    // Older IO installs only saved the individual file checksums. These
    // cannot recover the archive SHA-256 of the original compressed bytes.
    if (receipt != null || !allowLegacy) {
      const digestBytes = 7 + 64; // sha256: followed by 64 lowercase hex digits.
      if (receipt is! File ||
          receipt.lengthSync() != digestBytes ||
          await receipt.readAsString() != expectedChecksum) {
        throw const FormatException('本机保存的课程与安装记录不符。');
      }
    }
    return DirectoryPackAssetSource(directoryPath: path);
  }

  @override
  Future<LoadedContentPack> persistPackAtomically({
    required Future<LoadedContentPack> Function(PackAssetSource) validate,
    required DecodedSbpArchive decoded,
    required Uint8List archiveBytes,
    required InstalledPackRecord newRecord,
    required InstalledPackRecord? previousRecord,
    required GameStorageBundle storage,
    Future<void> Function()? beforeCommitHook,
    Future<void> Function()? afterDiskSwapBeforeDbHook,
  }) async {
    final root = await _resolvePacksRoot();
    final canonicalRoot = p.canonicalize(root.path);
    final targetPath = await _packDirectoryPath(decoded.packId);
    final nonce = DateTime.now().microsecondsSinceEpoch;
    final stagingDir = Directory(
      p.join(canonicalRoot, '.staging_${decoded.packId}_$nonce'),
    );
    final rollbackDir = Directory(
      p.join(canonicalRoot, '${decoded.packId}.rollback'),
    );

    var movedExistingToRollback = false;
    var swappedStagingToTarget = false;
    var dbUpdated = false;

    try {
      // 1. Write all verified files into clean `.staging` directory.
      stagingDir.createSync(recursive: true);
      final canonicalStaging = p.canonicalize(stagingDir.path);

      for (final entry in decoded.filesByPath.entries) {
        final safeRel = codec.validateSafeEntryPath(entry.key);
        final outPath = p.canonicalize(p.join(canonicalStaging, safeRel));
        if (!p.isWithin(canonicalStaging, outPath)) {
          throw SbpPackException(
            code: SbpFailureCode.zipSlipDetected,
            filePath: safeRel,
            message: '检测到越界写入路径：$safeRel，已中止安装。',
          );
        }
        final outFile = File(outPath);
        if (!outFile.parent.existsSync()) {
          outFile.parent.createSync(recursive: true);
        }
        await outFile.writeAsBytes(entry.value, flush: true);
      }

      // Persist sbp.checksums.json alongside extracted files for auditability.
      final checksumsFile = File(
        p.join(canonicalStaging, SbpArchiveCodec.kChecksumsFileName),
      );
      await checksumsFile.writeAsBytes(decoded.rawChecksumsBytes, flush: true);

      // Never overwrite an archive entry with an app-owned receipt. A
      // collision aborts staging before touching an existing installation.
      final receipt = File(p.join(canonicalStaging, _receiptName));
      await receipt.create(exclusive: true);
      await receipt.writeAsString(decoded.archiveSha256, flush: true);

      // Quick sanity check on staged manifest before touching target directory.
      final stagedManifest = File(p.join(canonicalStaging, 'pack.manifest.json'));
      if (!stagedManifest.existsSync()) {
        throw const SbpPackException(
          code: SbpFailureCode.installFailed,
          message: '临时安装目录缺少 pack.manifest.json，已取消安装。',
        );
      }

      if (beforeCommitHook != null) {
        await beforeCommitHook();
      }

      // 2. Move any existing version to `.rollback` before atomic rename.
      final targetDir = Directory(targetPath);
      final replacing = _payloadEntries(targetPath) != null;
      if (rollbackDir.existsSync()) {
        rollbackDir.deleteSync(recursive: true);
      }
      if (replacing) {
        targetDir.renameSync(rollbackDir.path);
        movedExistingToRollback = true;
      }

      // 3. Atomic swap: rename `.staging` -> `<installed_packs>/<pack_id>`.
      stagingDir.renameSync(targetPath);
      swappedStagingToTarget = true;

      if (afterDiskSwapBeforeDbHook != null) {
        await afterDiskSwapBeforeDbHook();
      }

      // 4. The live directory can fail reads even after a successful rename.
      final verified = await validate(
        await _verifiedSource(targetPath, newRecord.checksum),
      );
      // 5. Commit installed_packs metadata row.
      await storage.profiles.upsertInstalledPack(newRecord);
      dbUpdated = true;

      // 6. Success: remove `.rollback` directory.
      if (movedExistingToRollback && rollbackDir.existsSync()) {
        _safeDeleteDirectory(rollbackDir);
      }

      return verified;
    } catch (error) {
      // Lossless rollback on ANY failure during swap or DB commit.
      if (swappedStagingToTarget) {
        _safeDeleteDirectory(Directory(targetPath));
      }
      if (movedExistingToRollback && rollbackDir.existsSync()) {
        try {
          rollbackDir.renameSync(targetPath);
        } catch (_) {}
      }
      if (dbUpdated) {
        try {
          if (previousRecord != null) {
            await storage.profiles.upsertInstalledPack(previousRecord);
          } else {
            await storage.profiles.deleteInstalledPack(decoded.packId);
          }
        } catch (_) {}
      }

      throw SbpPackException(
        code: SbpFailureCode.installFailed,
        message: '安装或升级内容包时发生异常，已自动无损回滚至原有版本。',
        technicalDetail: '$error',
        rolledBack: true,
      );
    } finally {
      _safeDeleteDirectory(stagingDir);
    }
  }

  @override
  Future<void> deleteLocalPackPayload(String packId) async {
    final dirPath = await _packDirectoryPath(packId);
    final directory = Directory(dirPath);
    if (await directory.exists()) await directory.delete(recursive: true);
  }

  void _safeDeleteDirectory(Directory dir) {
    if (!dir.existsSync()) {
      return;
    }
    try {
      dir.deleteSync(recursive: true);
    } catch (_) {}
  }
}

/// IO platform factory creating the default [LocalDirectorySbpFileGateway].
SbpFileGateway createDefaultSbpFileGateway({
  String? customInboxPath,
}) {
  return LocalDirectorySbpFileGateway(
    inboxDirectoryPath: customInboxPath,
  );
}

/// IO platform factory creating [ExternalPackStoreIo].
ExternalPackStore createExternalPackStore({
  SbpFileGateway? fileGateway,
  String? installedPacksRootPath,
  KeyValueStoreBackend? webKvBackend,
  SbpArchiveCodec? codec,
  PackParser? parser,
}) {
  return ExternalPackStoreIo(
    installedPacksRootPath: installedPacksRootPath,
    fileGateway: fileGateway ?? createDefaultSbpFileGateway(),
    codec: codec,
    parser: parser,
  );
}
