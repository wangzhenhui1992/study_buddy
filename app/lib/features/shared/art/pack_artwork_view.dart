import 'package:material_ui/material_ui.dart';

import '../../../domain/pack_models/common_models.dart';
import 'companion_illustration.dart';
import 'explorer_avatar_illustration.dart';
import 'island_map_backdrop_painter.dart';
import 'npc_illustrations.dart';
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
    this.equippedPetGearId,
    this.equippedHeroSlots = const <String, String>{},
    this.equippedDecorBySlot = const <String, String>{},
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
  final String? equippedPetGearId;
  final Map<String, String> equippedHeroSlots;
  final Map<String, String> equippedDecorBySlot;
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

    if (lower.contains('dingdang')) {
      return Center(
        child: DingdangBearIllustration(
          expression: companionExpression,
          size: width ?? height ?? 120,
        ),
      );
    }

    if (lower.contains('ali_squirrel') || lower.contains('squirrel_ali')) {
      return Center(
        child: SquirrelAliIllustration(
          expression: companionExpression,
          size: width ?? height ?? 120,
        ),
      );
    }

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
          equippedPetGearId: equippedPetGearId,
          size: width ?? height ?? 120,
        ),
      );
    }

    if (lower.contains('boss_')) {
      return Center(
        child: GenericBossIllustration(
          visualKey: effectiveKey,
          expression: companionExpression,
          size: width ?? height ?? 110,
        ),
      );
    }

    if (lower.startsWith('avatar_')) {
      return Center(
        child: ExplorerAvatarIllustration(
          avatarId: effectiveKey,
          equippedSlots: equippedHeroSlots,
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
      return CustomPaint(
        painter: TreehouseBackdropPainter(
          equippedDecorBySlot: equippedDecorBySlot,
        ),
        size: Size.infinite,
      );
    }

    return CustomPaint(
      painter: StorybookScenePainter(sceneKey: effectiveKey),
      size: Size.infinite,
    );
  }
}
