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

ImageProvider? resolvePackFile(String path, PackLocation location) {
  final file = File(path);
  return file.existsSync() ? _PackFileImage(file, location) : null;
}
