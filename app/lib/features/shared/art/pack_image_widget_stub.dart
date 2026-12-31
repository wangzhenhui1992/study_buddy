import 'package:material_ui/material_ui.dart';

import '../../../content_engine/pack_asset_source.dart';

/// Web stub for local-directory pack images (zero `dart:io` imports).
/// External packs on Web use [PackLocationKind.inMemoryBytes] rendered via
/// `Image.memory`, and missing assets gracefully fall back to [fallback].
Widget buildLocalFilePackImage({
  required String filePath,
  required PackLocation packLocation,
  required Widget fallback,
  double? width,
  double? height,
  BoxFit fit = BoxFit.cover,
  String? semanticLabel,
}) {
  return fallback;
}
