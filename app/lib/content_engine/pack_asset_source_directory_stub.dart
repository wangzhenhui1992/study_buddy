import 'dart:typed_data';

import 'pack_asset_source_contract.dart';

/// Web stub for [DirectoryPackAssetSource] so Flutter Web compiles with zero
/// `dart:io` imports (Web external packs use [MemoryPackAssetSource]).
class DirectoryPackAssetSource implements PackAssetSource {
  DirectoryPackAssetSource({
    required String directoryPath,
  }) : _rootPath = directoryPath;

  final String _rootPath;

  @override
  String get rootPath => _rootPath;

  @override
  PackLocationKind get locationKind => PackLocationKind.localDirectory;

  @override
  String resolveAssetKey(String packRelativePath) {
    final normalized = normalizePackRelativePath(packRelativePath);
    return '$_rootPath/$normalized';
  }

  @override
  Future<String> readString(String packRelativePath) {
    throw UnsupportedError(
      'DirectoryPackAssetSource is not supported on Web platforms',
    );
  }

  @override
  Future<Uint8List> readBytes(String packRelativePath) {
    throw UnsupportedError(
      'DirectoryPackAssetSource is not supported on Web platforms',
    );
  }

  @override
  Future<bool> exists(String packRelativePath) async => false;

  @override
  Future<bool> assetExists(String packRelativePath) async => false;
}
