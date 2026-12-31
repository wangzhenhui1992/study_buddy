import 'dart:io';

import 'package:material_ui/material_ui.dart';

/// IO (Android / desktop / VM) local-file image builder for extracted external
/// `.sbp` content packs, gracefully falling back to [fallback] if the file is
/// missing or fails to decode.
Widget buildLocalFilePackImage({
  required String filePath,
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
  return Image.file(
    file,
    width: width,
    height: height,
    fit: fit,
    semanticLabel: semanticLabel,
    errorBuilder: (_, _, _) => fallback,
  );
}
