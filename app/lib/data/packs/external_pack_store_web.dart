import 'dart:convert';
import 'dart:typed_data';

import '../../content_engine/content_engine.dart';
import '../../domain/models/domain_entities.dart';
import '../../domain/repositories/repositories.dart';
import '../../domain/sbp/sbp.dart';
import '../storage/web_local_game_store.dart';
import 'external_pack_store_contract.dart';

/// Pure-Dart Web & headless-test [ExternalPackStore] persisting external `.sbp`
/// pack payloads inside an isolated [KeyValueStoreBackend] namespace
/// (`study_buddy_external_packs_v1`) so `.sbk` progress snapshots stay lean.
///
/// Contains ZERO `dart:io` and ZERO `dart:js_interop` imports so it runs
/// identically in Flutter Web and Dart VM tests.
class ExternalPackStoreWeb extends BaseExternalPackStore {
  ExternalPackStoreWeb({
    KeyValueStoreBackend? kvBackend,
    SbpFileGateway? fileGateway,
    this.storageKey = kWebExternalPacksNamespace,
    super.codec,
    super.parser,
  })  : _kvBackend = kvBackend ?? InMemoryKeyValueBackend(),
        _fileGateway = fileGateway ?? InMemorySbpFileGateway();

  final KeyValueStoreBackend _kvBackend;
  final SbpFileGateway _fileGateway;
  final String storageKey;

  static const Set<String> _utf8Extensions = <String>{
    '.json',
    '.vtt',
    '.txt',
    '.svg',
  };

  @override
  SbpFileGateway get fileGateway => _fileGateway;

  @override
  Future<String> getInstalledPacksRootPath() async => 'web://$storageKey';

  Map<String, dynamic> _readNamespaceRoot() {
    final raw = _kvBackend.read(storageKey);
    if (raw == null || raw.isEmpty) {
      return <String, dynamic>{};
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return Map<String, dynamic>.from(decoded);
      }
      if (decoded is Map) {
        return Map<String, dynamic>.from(decoded);
      }
    } catch (_) {
      // Fall back to empty map if corrupted external pack namespace.
    }
    return <String, dynamic>{};
  }

  @override
  Future<bool> hasLocalPackPayload(String packId) async {
    final root = _readNamespaceRoot();
    final packMap = root[packId];
    return packMap is Map && packMap.isNotEmpty;
  }

  @override
  Future<PackAssetSource> openLocalPackSource(String packId) async {
    final root = _readNamespaceRoot();
    final packEntry = root[packId];
    if (packEntry is! Map) {
      throw SbpPackException(
        code: SbpFailureCode.packNotFound,
        message: 'Web 本地外部内容包数据不存在：$packId。',
      );
    }

    final textFiles = <String, String>{};
    final binaryFiles = <String, Uint8List>{};
    final rawFiles = packEntry['files'];
    if (rawFiles is Map) {
      for (final entry in rawFiles.entries) {
        final relPath = entry.key.toString();
        final descriptor = entry.value;
        if (descriptor is Map) {
          final encoding = descriptor['encoding']?.toString();
          final data = descriptor['data']?.toString() ?? '';
          if (encoding == 'utf8') {
            textFiles[relPath] = data;
          } else if (encoding == 'base64') {
            binaryFiles[relPath] = base64Decode(data);
          }
        }
      }
    }

    return MemoryPackAssetSource(
      textFiles,
      binaryFiles: binaryFiles,
      rootPath: 'web://$storageKey/$packId',
    );
  }

  @override
  Future<LoadedContentPack> persistPackAtomically({
    required Future<LoadedContentPack> Function(PackAssetSource) validate,
    required DecodedSbpArchive decoded,
    required InstalledPackRecord newRecord,
    required InstalledPackRecord? previousRecord,
    required GameStorageBundle storage,
    Future<void> Function()? beforeCommitHook,
    Future<void> Function()? afterDiskSwapBeforeDbHook,
  }) async {
    final previousRaw = _kvBackend.read(storageKey);
    final root = _readNamespaceRoot();

    final encodedFiles = <String, Map<String, String>>{};
    for (final entry in decoded.filesByPath.entries) {
      final relPath = entry.key;
      final bytes = entry.value;
      if (_isUtf8TextPath(relPath)) {
        try {
          encodedFiles[relPath] = <String, String>{
            'encoding': 'utf8',
            'data': utf8.decode(bytes),
          };
          continue;
        } catch (_) {
          // Fall through to base64 if bytes are not valid UTF-8.
        }
      }
      encodedFiles[relPath] = <String, String>{
        'encoding': 'base64',
        'data': base64Encode(bytes),
      };
    }

    root[decoded.packId] = <String, dynamic>{
      'pack_id': decoded.packId,
      'pack_version': decoded.packVersion,
      'archive_sha256': decoded.archiveSha256,
      'files': encodedFiles,
    };

    var swapped = false;
    var dbUpdated = false;
    try {
      if (beforeCommitHook != null) {
        await beforeCommitHook();
      }
      _kvBackend.write(storageKey, jsonEncode(root));
      swapped = true;

      if (afterDiskSwapBeforeDbHook != null) {
        await afterDiskSwapBeforeDbHook();
      }

      final verified = await validate(await openLocalPackSource(decoded.packId));
      await storage.profiles.upsertInstalledPack(newRecord);
      dbUpdated = true;

      return verified;
    } catch (error) {
      // Lossless rollback of external packs namespace and DB record.
      // Web Storage setItem is atomic on quota errors. Avoid a second failing
      // write when the previous namespace is already intact.
      if (swapped) {
        if (previousRaw == null) {
          _kvBackend.remove(storageKey);
        } else {
          _kvBackend.write(storageKey, previousRaw);
        }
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
        message: '保存外部内容包时发生异常（可能是浏览器本地存储空间不足），已自动无损回滚。',
        technicalDetail: '$error',
        rolledBack: true,
      );
    }
  }

  @override
  Future<void> deleteLocalPackPayload(String packId) async {
    final root = _readNamespaceRoot();
    if (!root.containsKey(packId)) {
      return;
    }
    root.remove(packId);
    if (root.isEmpty) {
      _kvBackend.remove(storageKey);
    } else {
      _kvBackend.write(storageKey, jsonEncode(root));
    }
  }

  bool _isUtf8TextPath(String path) {
    final lower = path.toLowerCase();
    for (final ext in _utf8Extensions) {
      if (lower.endsWith(ext)) {
        return true;
      }
    }
    return false;
  }
}
