import 'package:material_ui/material_ui.dart';

import '../../../content_engine/pack_asset_source.dart';

/// Web packs use in-memory images and never read the local filesystem.
ImageProvider? resolvePackFile(String path, PackLocation location) => null;
