import 'package:flutter/services.dart';

/// Built-in starter content pack root path inside Flutter bundled assets.
const String kBuiltinStarterPackRoot = 'assets/packs/sh-2026-g1s1-starter';

/// Abstract read-only asset source decoupling [PackRepository] from Flutter's
/// [AssetBundle] so tests can inject in-memory or fixture content packs.
abstract class PackAssetSource {
  String get rootPath;

  String resolveAssetKey(String packRelativePath);

  Future<String> readString(String packRelativePath);

  Future<bool> assetExists(String packRelativePath);
}

class FlutterPackAssetSource implements PackAssetSource {
  FlutterPackAssetSource({
    AssetBundle? bundle,
    this.rootPath = kBuiltinStarterPackRoot,
  }) : _bundle = bundle ?? rootBundle;

  final AssetBundle _bundle;

  @override
  final String rootPath;

  @override
  String resolveAssetKey(String packRelativePath) {
    final normalized = _normalizeRelativePath(packRelativePath);
    return '$rootPath/$normalized';
  }

  @override
  Future<String> readString(String packRelativePath) {
    return _bundle.loadString(resolveAssetKey(packRelativePath));
  }

  @override
  Future<bool> assetExists(String packRelativePath) async {
    try {
      await _bundle.load(resolveAssetKey(packRelativePath));
      return true;
    } catch (_) {
      return false;
    }
  }
}

class MemoryPackAssetSource implements PackAssetSource {
  MemoryPackAssetSource(
    Map<String, String> files, {
    this.rootPath = kBuiltinStarterPackRoot,
  }) : _files = Map<String, String>.unmodifiable(files);

  final Map<String, String> _files;

  @override
  final String rootPath;

  @override
  String resolveAssetKey(String packRelativePath) {
    final normalized = _normalizeRelativePath(packRelativePath);
    return '$rootPath/$normalized';
  }

  @override
  Future<String> readString(String packRelativePath) async {
    final normalized = _normalizeRelativePath(packRelativePath);
    final content = _files[normalized];
    if (content == null) {
      throw StateError('Asset not found in MemoryPackAssetSource: $normalized');
    }
    return content;
  }

  @override
  Future<bool> assetExists(String packRelativePath) async {
    final normalized = _normalizeRelativePath(packRelativePath);
    return _files.containsKey(normalized);
  }
}

String _normalizeRelativePath(String path) {
  final trimmed = path.trim();
  if (trimmed.isEmpty) {
    throw ArgumentError.value(path, 'packRelativePath', 'Path cannot be empty');
  }
  return trimmed.startsWith('/') ? trimmed.substring(1) : trimmed;
}
