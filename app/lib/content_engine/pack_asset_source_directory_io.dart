import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;

import 'pack_asset_source_contract.dart';

/// IO (Android / Linux VM) read-only [PackAssetSource] backed by an extracted
/// external `.sbp` content pack directory on local device storage
/// (typically `<appDocDir>/installed_packs/<pack_id>/`).
class DirectoryPackAssetSource implements PackAssetSource {
  DirectoryPackAssetSource({
    required String directoryPath,
  }) : _rootPath = p.canonicalize(directoryPath);

  final String _rootPath;

  @override
  String get rootPath => _rootPath;

  @override
  PackLocationKind get locationKind => PackLocationKind.localDirectory;

  @override
  String resolveAssetKey(String packRelativePath) {
    final trimmed = packRelativePath.trim();
    if (trimmed.startsWith('/')) {
      throw ArgumentError.value(
        packRelativePath,
        'packRelativePath',
        'Absolute path is forbidden in DirectoryPackAssetSource',
      );
    }
    final normalized = normalizePackRelativePath(trimmed);
    final joined = p.canonicalize(p.join(_rootPath, normalized));
    if (joined != _rootPath && !p.isWithin(_rootPath, joined)) {
      throw ArgumentError.value(
        packRelativePath,
        'packRelativePath',
        'Resolved path escapes pack root directory',
      );
    }
    return joined;
  }

  @override
  Future<String> readString(String packRelativePath) async {
    final file = File(resolveAssetKey(packRelativePath));
    if (!await file.exists()) {
      throw StateError(
        'Asset not found in DirectoryPackAssetSource: $packRelativePath',
      );
    }
    return file.readAsString();
  }

  @override
  Future<Uint8List> readBytes(String packRelativePath) async {
    final file = File(resolveAssetKey(packRelativePath));
    if (!await file.exists()) {
      throw StateError(
        'Asset not found in DirectoryPackAssetSource: $packRelativePath',
      );
    }
    return file.readAsBytes();
  }

  @override
  Future<bool> exists(String packRelativePath) => assetExists(packRelativePath);

  @override
  Future<bool> assetExists(String packRelativePath) async {
    try {
      final file = File(resolveAssetKey(packRelativePath));
      return await file.exists();
    } catch (_) {
      return false;
    }
  }
}
