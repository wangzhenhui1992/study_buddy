import 'package:material_ui/material_ui.dart';

import '../../../content_engine/pack_asset_source.dart';
import 'pack_image_widget_io.dart'
    if (dart.library.js_interop) 'pack_image_widget_stub.dart'
    as platform_file_image;

/// A Web pack returns a defensive byte copy per read. Use the same cache key
/// across playback ticks, but never reuse art after a same-path pack upgrade.
class _PackMemoryImage extends MemoryImage {
  const _PackMemoryImage(super.bytes, this.location, this.path);

  final PackLocation location;
  final String path;

  @override
  bool operator ==(Object other) =>
      other is _PackMemoryImage &&
      identical(location, other.location) &&
      path == other.path;

  @override
  int get hashCode => Object.hash(identityHashCode(location), path);
}

/// A shared resolver keeps prefetches and visible artwork on the same cache
/// key. Never hand a pack-relative filename to a network image provider.
ImageProvider? resolvePackImage({
  required String relativePath,
  PackLocation? packLocation,
  String? packRootPath,
}) {
  final path = relativePath.startsWith('/')
      ? relativePath.substring(1)
      : relativePath;
  if (packLocation == null) {
    return AssetImage(
      packRootPath == null || packRootPath.isEmpty
          ? path
          : '$packRootPath/$path',
    );
  }
  try {
    switch (packLocation.kind) {
      case PackLocationKind.builtinAsset:
        return AssetImage(packLocation.resolvePath(path));
      case PackLocationKind.localDirectory:
        return platform_file_image.resolvePackFile(
          packLocation.resolvePath(path),
          packLocation,
        );
      case PackLocationKind.inMemoryBytes:
        final bytes = packLocation.tryReadBytesSync(path);
        if (bytes == null || bytes.isEmpty) return null;
        return _PackMemoryImage(bytes, packLocation, path);
    }
  } catch (_) {
    return null;
  }
}

/// Show the vector illustration until the actual frame can be painted.
/// Error handling alone leaves a blank rectangle during a slow local decode.
Widget buildPackImageWidget({
  required String relativePath,
  required Widget fallback,
  PackLocation? packLocation,
  String? packRootPath,
  double? width,
  double? height,
  BoxFit fit = BoxFit.cover,
  String? semanticLabel,
}) {
  final image = resolvePackImage(
    relativePath: relativePath,
    packLocation: packLocation,
    packRootPath: packRootPath,
  );
  if (image == null) return fallback;
  return Image(
    image: image,
    width: width,
    height: height,
    fit: fit,
    semanticLabel: semanticLabel,
    frameBuilder: (_, child, frame, _) => frame == null ? fallback : child,
    errorBuilder: (_, _, _) => fallback,
  );
}
