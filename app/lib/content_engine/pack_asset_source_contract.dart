import 'dart:convert';

import 'package:flutter/services.dart';

/// Built-in starter content pack root path inside Flutter bundled assets.
const String kBuiltinStarterPackRoot = 'assets/packs/sh-2026-g1s1-starter';

// Optional content-pack media is often absent. A failed fetch still produces
// a network request and a browser error, so inspect the bundled index once.
Future<bool> Function(String) bundledAssetLookup(AssetBundle bundle) {
  Future<Set<String>>? entries;
  return (String assetPath) async {
    try {
      entries ??= AssetManifest.loadFromAssetBundle(bundle)
          .then((manifest) => manifest.listAssets().toSet());
      return (await entries!).contains(assetPath);
    } catch (_) {
      entries = null;
      return false;
    }
  };
}

/// Provenance kind of a loaded content pack's underlying asset storage.
enum PackLocationKind {
  /// Bundled read-only Flutter asset inside the APK / Web bundle.
  builtinAsset,

  /// Extracted external `.sbp` directory on local device storage (Android / VM).
  localDirectory,

  /// In-memory pack bytes (Web preview external packs or headless tests).
  inMemoryBytes,
}

/// Immutable descriptor locating a specific loaded content pack so artwork,
/// audio, subtitle, and offline MP4 video loaders can resolve pack-relative
/// paths across bundled assets, local directories, and in-memory byte stores.
class PackLocation {
  const PackLocation({
    required this.packId,
    required this.kind,
    required this.rootPath,
    required this.source,
    required this.assetSource,
  });

  final String packId;
  final PackLocationKind kind;
  final String rootPath;

  /// Storage provenance matching `installed_packs.source`
  /// (`'builtin'` or `'external_sbp'`).
  final String source;

  /// Backing read-only asset source for reading JSON, VTT, or binary bytes.
  final PackAssetSource assetSource;

  bool get isBuiltinAsset => kind == PackLocationKind.builtinAsset;
  bool get isLocalDirectory => kind == PackLocationKind.localDirectory;
  bool get isInMemoryBytes => kind == PackLocationKind.inMemoryBytes;

  /// Resolves a pack-relative asset path (e.g. `assets/images/foo.webp`) to a
  /// Flutter asset key (for [PackLocationKind.builtinAsset]), a local file path
  /// (for [PackLocationKind.localDirectory]), or a logical memory key.
  String resolvePath(String packRelativePath) =>
      assetSource.resolveAssetKey(packRelativePath);

  Future<bool> exists(String packRelativePath) =>
      assetSource.exists(packRelativePath);

  Future<Uint8List> readBytes(String packRelativePath) =>
      assetSource.readBytes(packRelativePath);

  Future<String> readString(String packRelativePath) =>
      assetSource.readString(packRelativePath);

  /// Synchronous byte lookup when backed by [MemoryPackAssetSource] (useful for
  /// `Image.memory` rendering on Web preview and widget tests).
  Uint8List? tryReadBytesSync(String packRelativePath, {int? maxBytes}) {
    final backing = assetSource;
    if (backing is MemoryPackAssetSource) {
      return backing.tryReadBytesSync(packRelativePath, maxBytes: maxBytes);
    }
    return null;
  }
}

/// Abstract read-only asset source decoupling [PackRepository] from Flutter's
/// [AssetBundle] and platform filesystems so packs can load identically from
/// bundled assets, extracted local directories, or in-memory fixtures.
abstract class PackAssetSource {
  String get rootPath;

  PackLocationKind get locationKind;

  String resolveAssetKey(String packRelativePath);

  Future<String> readString(String packRelativePath);

  Future<Uint8List> readBytes(String packRelativePath);

  Future<bool> exists(String packRelativePath);

  /// Backward-compatible alias for [exists].
  Future<bool> assetExists(String packRelativePath);
}

class FlutterPackAssetSource implements PackAssetSource {
  FlutterPackAssetSource({
    AssetBundle? bundle,
    this.rootPath = kBuiltinStarterPackRoot,
  }) : _bundle = bundle ?? rootBundle;

  final AssetBundle _bundle;
  late final _contains = bundledAssetLookup(_bundle);

  @override
  final String rootPath;

  @override
  PackLocationKind get locationKind => PackLocationKind.builtinAsset;

  @override
  String resolveAssetKey(String packRelativePath) {
    final normalized = normalizePackRelativePath(packRelativePath);
    return '$rootPath/$normalized';
  }

  @override
  Future<String> readString(String packRelativePath) {
    return _bundle.loadString(resolveAssetKey(packRelativePath));
  }

  @override
  Future<Uint8List> readBytes(String packRelativePath) async {
    final data = await _bundle.load(resolveAssetKey(packRelativePath));
    return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  }

  @override
  Future<bool> exists(String packRelativePath) => assetExists(packRelativePath);

  @override
  Future<bool> assetExists(String packRelativePath) async {
    try {
      return await _contains(resolveAssetKey(packRelativePath));
    } catch (_) {
      return false;
    }
  }
}

class MemoryPackAssetSource implements PackAssetSource {
  MemoryPackAssetSource(
    Map<String, String> files, {
    Map<String, Uint8List> binaryFiles = const <String, Uint8List>{},
    this.rootPath = kBuiltinStarterPackRoot,
  })  : _textFiles = Map<String, String>.unmodifiable(<String, String>{
          for (final entry in files.entries)
            normalizePackRelativePath(entry.key): entry.value,
        }),
        _binaryFiles = Map<String, Uint8List>.unmodifiable(<String, Uint8List>{
          for (final entry in binaryFiles.entries)
            normalizePackRelativePath(entry.key): Uint8List.fromList(entry.value),
        });

  /// Constructs an in-memory pack source directly from raw verified `.sbp`
  /// file bytes (JSON texts, WebVTT subtitles, images, audio, or video files).
  factory MemoryPackAssetSource.fromBytes(
    Map<String, Uint8List> filesByBytes, {
    String rootPath = 'memory://external_pack',
  }) {
    return MemoryPackAssetSource(
      const <String, String>{},
      binaryFiles: filesByBytes,
      rootPath: rootPath,
    );
  }

  final Map<String, String> _textFiles;
  final Map<String, Uint8List> _binaryFiles;

  @override
  final String rootPath;

  @override
  PackLocationKind get locationKind => PackLocationKind.inMemoryBytes;

  @override
  String resolveAssetKey(String packRelativePath) {
    final normalized = normalizePackRelativePath(packRelativePath);
    return '$rootPath/$normalized';
  }

  @override
  Future<String> readString(String packRelativePath) async {
    final normalized = normalizePackRelativePath(packRelativePath);
    final text = _textFiles[normalized];
    if (text != null) {
      return text;
    }
    final bytes = _binaryFiles[normalized];
    if (bytes != null) {
      return utf8.decode(bytes);
    }
    throw StateError('Asset not found in MemoryPackAssetSource: $normalized');
  }

  @override
  Future<Uint8List> readBytes(String packRelativePath) async {
    final bytes = tryReadBytesSync(packRelativePath);
    if (bytes == null) {
      throw StateError(
        'Asset not found in MemoryPackAssetSource: $packRelativePath',
      );
    }
    return bytes;
  }

  /// Check the optional size limit before copying binary assets for playback.
  Uint8List? tryReadBytesSync(String packRelativePath, {int? maxBytes}) {
    final normalized = normalizePackRelativePath(packRelativePath);
    final binary = _binaryFiles[normalized];
    if (binary != null) {
      if (maxBytes != null && binary.length > maxBytes) return null;
      return Uint8List.fromList(binary);
    }
    final text = _textFiles[normalized];
    if (text != null) {
      if (maxBytes != null && text.length > maxBytes) return null;
      final bytes = utf8.encode(text);
      return maxBytes != null && bytes.length > maxBytes ? null : bytes;
    }
    return null;
  }

  @override
  Future<bool> exists(String packRelativePath) => assetExists(packRelativePath);

  @override
  Future<bool> assetExists(String packRelativePath) async {
    final normalized = normalizePackRelativePath(packRelativePath);
    return _textFiles.containsKey(normalized) ||
        _binaryFiles.containsKey(normalized);
  }
}

final RegExp _kDrivePrefixPattern = RegExp(r'^[a-zA-Z]:');

/// Normalizes and validates a pack-relative POSIX path, preventing empty paths,
/// NUL bytes, backslashes, drive prefixes, and `..`/`.` traversal segments.
String normalizePackRelativePath(String path) {
  final trimmed = path.trim();
  if (trimmed.isEmpty) {
    throw ArgumentError.value(path, 'packRelativePath', 'Path cannot be empty');
  }
  if (trimmed.contains('\u0000') ||
      trimmed.contains(r'\') ||
      _kDrivePrefixPattern.hasMatch(trimmed)) {
    throw ArgumentError.value(
      path,
      'packRelativePath',
      'Unsafe pack relative path',
    );
  }
  final withoutLeadingSlash =
      trimmed.startsWith('/') ? trimmed.substring(1) : trimmed;
  final segments = withoutLeadingSlash.split('/');
  for (final segment in segments) {
    if (segment.isEmpty || segment == '.' || segment == '..') {
      throw ArgumentError.value(
        path,
        'packRelativePath',
        'Path traversal or empty segment is not allowed',
      );
    }
  }
  return segments.join('/');
}
