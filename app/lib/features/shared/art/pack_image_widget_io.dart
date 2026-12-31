import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../../content_engine/pack_asset_source.dart';

/// Upgrades replace files in place. Keep normal FileImage caching within a
/// loaded pack, but give a fresh load of the same path a distinct cache key.
class _PackFileImage extends FileImage {
  const _PackFileImage(super.file, this.location);

  final PackLocation location;

  @override
  bool operator ==(Object other) =>
      other is _PackFileImage &&
      identical(location, other.location) &&
      super == other;

  @override
  int get hashCode => Object.hash(super.hashCode, identityHashCode(location));
}

/// IO (Android / desktop / VM) local-file image builder for extracted external
/// `.sbp` content packs, gracefully falling back to [fallback] if the file is
/// missing or fails to decode.
Widget buildLocalFilePackImage({
  required String filePath,
  required PackLocation packLocation,
  required Widget fallback,
  double? width,
  double? height,
  BoxFit fit = BoxFit.cover,
  String? semanticLabel,
}) {
  final file = File(filePath);
  if (!file.existsSync()) {
    return fallback;
  }
  return Image(
    image: _PackFileImage(file, packLocation),
    width: width,
    height: height,
    fit: fit,
    semanticLabel: semanticLabel,
    errorBuilder: (_, _, _) => fallback,
  );
}
