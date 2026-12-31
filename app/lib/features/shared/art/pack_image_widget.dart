import 'package:material_ui/material_ui.dart';

import '../../../content_engine/pack_asset_source.dart';
import 'pack_image_widget_io.dart'
    if (dart.library.js_interop) 'pack_image_widget_stub.dart'
    as platform_file_image;

/// Multi-source offline image renderer resolving pack-relative image paths
/// across bundled Flutter assets, extracted local `.sbp` directories, and
/// in-memory byte stores (Web preview / headless tests).
///
/// Any missing file, unreadable bytes, invalid path, or decode error smoothly
/// returns [fallback] (storybook `CustomPainter` vector artwork).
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
  final cleanPath =
      relativePath.startsWith('/') ? relativePath.substring(1) : relativePath;

  if (packLocation != null) {
    try {
      switch (packLocation.kind) {
        case PackLocationKind.builtinAsset:
          return Image.asset(
            packLocation.resolvePath(cleanPath),
            width: width,
            height: height,
            fit: fit,
            semanticLabel: semanticLabel,
            errorBuilder: (_, _, _) => fallback,
          );
        case PackLocationKind.localDirectory:
          final resolvedFilePath = packLocation.resolvePath(cleanPath);
          return platform_file_image.buildLocalFilePackImage(
            filePath: resolvedFilePath,
            packLocation: packLocation,
            fallback: fallback,
            width: width,
            height: height,
            fit: fit,
            semanticLabel: semanticLabel,
          );
        case PackLocationKind.inMemoryBytes:
          final bytes = packLocation.tryReadBytesSync(cleanPath);
          if (bytes == null || bytes.isEmpty) {
            return fallback;
          }
          return Image.memory(
            bytes,
            width: width,
            height: height,
            fit: fit,
            semanticLabel: semanticLabel,
            errorBuilder: (_, _, _) => fallback,
          );
      }
    } catch (_) {
      return fallback;
    }
  }

  final assetKey = packRootPath == null || packRootPath.isEmpty
      ? cleanPath
      : '$packRootPath/$cleanPath';
  return Image.asset(
    assetKey,
    width: width,
    height: height,
    fit: fit,
    semanticLabel: semanticLabel,
    errorBuilder: (_, _, _) => fallback,
  );
}
