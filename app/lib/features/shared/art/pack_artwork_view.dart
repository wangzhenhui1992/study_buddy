import 'package:material_ui/material_ui.dart';

import '../../../domain/pack_models/common_models.dart';
import 'companion_illustration.dart';
import 'explorer_avatar_illustration.dart';
import 'island_map_backdrop_painter.dart';
import 'storybook_scene_painter.dart';
import 'treehouse_backdrop_painter.dart';

/// Unified artwork renderer implementing Design Decision 5:
/// - When `mediaRef.status == 'ready'` and bundled asset exists, renders `Image.asset`.
/// - When `status == 'planned'` or asset is missing, seamlessly renders rich
///   picture-book `CustomPainter` vector artwork keyed by [fallbackKey].
class PackArtworkView extends StatelessWidget {
  const PackArtworkView({
    super.key,
    this.mediaRef,
    required this.fallbackKey,
    this.packRootPath,
    this.companionExpression = CompanionExpression.idle,
    this.evolutionStage = 1,
    this.width,
    this.height,
    this.borderRadius = 18,
    this.fit = BoxFit.cover,
  });

  final MediaRef? mediaRef;
  final String fallbackKey;
  final String? packRootPath;
  final CompanionExpression companionExpression;
  final int evolutionStage;
  final double? width;
  final double? height;
  final double borderRadius;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    final fallback = _buildVectorFallback();
    final ref = mediaRef;

    Widget content = fallback;
    if (ref != null && ref.isReady) {
      final cleanPath =
          ref.path.startsWith('/') ? ref.path.substring(1) : ref.path;
      final assetKey = packRootPath == null || packRootPath!.isEmpty
          ? cleanPath
          : '$packRootPath/$cleanPath';
      content = Image.asset(
        assetKey,
        width: width,
        height: height,
        fit: fit,
        semanticLabel: ref.altText,
        errorBuilder: (_, _, _) => fallback,
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: SizedBox(
        width: width,
        height: height,
        child: content,
      ),
    );
  }

  Widget _buildVectorFallback() {
    final effectiveKey =
        fallbackKey.isNotEmpty ? fallbackKey : (mediaRef?.path ?? '');
    final lower = effectiveKey.toLowerCase();

    if (lower.startsWith('cmp.') ||
        lower.contains('mili_fox') ||
        lower.contains('momo_owl') ||
        lower.contains('paopao_dolphin') ||
        lower.contains('pinecone_king')) {
      return Center(
        child: CompanionIllustration(
          companionId: effectiveKey,
          expression: companionExpression,
          evolutionStage: evolutionStage,
          size: width ?? height ?? 120,
        ),
      );
    }

    if (lower.startsWith('avatar_')) {
      return Center(
        child: ExplorerAvatarIllustration(
          avatarId: effectiveKey,
          size: width ?? height ?? 72,
        ),
      );
    }

    if (lower.contains('island_g1') || lower.contains('acorn_forest')) {
      return const CustomPaint(
        painter: IslandMapBackdropPainter(),
        size: Size.infinite,
      );
    }

    if (lower == 'treehouse_interior') {
      return const CustomPaint(
        painter: TreehouseBackdropPainter(),
        size: Size.infinite,
      );
    }

    return CustomPaint(
      painter: StorybookScenePainter(sceneKey: effectiveKey),
      size: Size.infinite,
    );
  }
}
