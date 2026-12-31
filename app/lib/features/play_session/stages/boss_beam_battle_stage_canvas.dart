import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../content_engine/pack_asset_source.dart';
import '../../../domain/dungeon/boss_battle_fsm.dart';
import '../../../domain/pack_models/common_models.dart';
import '../../shared/art/art.dart';
import '../../shared/theme/study_buddy_theme.dart';

/// Humorous, non-scary "Boss Beam Battle (`boss_beam_battle`)" stage:
/// - Left: active companion + warm hearts bar (minimum 1 protected heart) +
///   optional `leaf_shield` badge.
/// - Center: finite 520ms rainbow starlight beam animation fired whenever
///   `bossState.starlightBeamCount` increments.
/// - Right: dynamic unit Boss rendered via [PackArtworkView] from
///   `dungeon.bossConfig.bossVisual` wrapped in `remainingShieldPoints` glowing
///   concentric bubble shields!
class BossBeamBattleStageCanvas extends StatefulWidget {
  const BossBeamBattleStageCanvas({
    super.key,
    required this.bossState,
    required this.companionId,
    required this.companionExpression,
    this.evolutionStage = 1,
    this.equippedPetGearId,
    this.bossVisual,
    this.packRootPath,
    this.packLocation,
    this.sparkleNonce = 0,
  });

  final BossBattleState bossState;
  final String companionId;
  final CompanionExpression companionExpression;
  final int evolutionStage;
  final String? equippedPetGearId;
  final MediaRef? bossVisual;
  final String? packRootPath;
  final PackLocation? packLocation;
  final int sparkleNonce;

  @override
  State<BossBeamBattleStageCanvas> createState() =>
      _BossBeamBattleStageCanvasState();
}

class _BossBeamBattleStageCanvasState extends State<BossBeamBattleStageCanvas>
    with SingleTickerProviderStateMixin {
  late final AnimationController _beamController;

  @override
  void initState() {
    super.initState();
    _beamController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    );
  }

  @override
  void didUpdateWidget(covariant BossBeamBattleStageCanvas oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.bossState.starlightBeamCount >
        oldWidget.bossState.starlightBeamCount) {
      unawaited(_beamController.forward(from: 0));
    }
  }

  @override
  void dispose() {
    _beamController.dispose();
    super.dispose();
  }

  CompanionExpression _mapBossExpression(BossExpression expr) {
    switch (expr) {
      case BossExpression.playful:
        return CompanionExpression.curious;
      case BossExpression.surprised:
        return CompanionExpression.thinking;
      case BossExpression.giggling:
        return CompanionExpression.happy;
      case BossExpression.applauding:
        return CompanionExpression.celebrate;
    }
  }

  String _resolveBossFallbackKey(BossBattleState boss) {
    final visualPath = widget.bossVisual?.path.trim() ?? '';
    if (visualPath.isNotEmpty) {
      return visualPath;
    }
    if (boss.bossName.contains('松果')) {
      return 'boss_pinecone_king';
    }
    return 'boss_generic_guardian';
  }

  @override
  Widget build(BuildContext context) {
    final boss = widget.bossState;

    return ClipRRect(
      key: const ValueKey<String>('stage_boss_beam_battle'),
      borderRadius: BorderRadius.circular(24),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final w = constraints.maxWidth;
          final h = constraints.maxHeight;
          final actorSize = math.min(h * 0.56, 102.0).clamp(62.0, 102.0);

          return Stack(
            fit: StackFit.expand,
            children: <Widget>[
              // Tree-hollow cozy boss arena backdrop + concentric shields + rainbow beam
              AnimatedBuilder(
                animation: _beamController,
                builder: (context, _) {
                  return CustomPaint(
                    painter: _BossArenaPainter(
                      remainingShields: boss.remainingShieldPoints,
                      maxShields: boss.maxShieldPoints,
                      beamProgress: _beamController.value,
                      isDefeated: boss.isDefeated,
                    ),
                  );
                },
              ),
              // Left side: Hero Companion
              Positioned(
                left: (w * 0.16 - actorSize * 0.5)
                    .clamp(10.0, math.max(10.0, w - actorSize - 10.0))
                    .toDouble(),
                bottom: 8,
                child: CompanionIllustration(
                  key: const ValueKey<String>('boss_stage_companion'),
                  companionId: widget.companionId,
                  expression: widget.companionExpression,
                  evolutionStage: widget.evolutionStage,
                  equippedPetGearId: widget.equippedPetGearId,
                  size: actorSize,
                ),
              ),
              // Right side: Dynamic Boss rendered via PackArtworkView from bossVisual
              Positioned(
                right: (w * 0.16 - actorSize * 0.5)
                    .clamp(10.0, math.max(10.0, w - actorSize - 10.0))
                    .toDouble(),
                bottom: 8,
                child: PackArtworkView(
                  key: const ValueKey<String>('boss_stage_artwork'),
                  mediaRef: widget.bossVisual,
                  fallbackKey: _resolveBossFallbackKey(boss),
                  packRootPath: widget.packRootPath,
                  packLocation: widget.packLocation,
                  companionExpression: _mapBossExpression(boss.bossExpression),
                  width: actorSize * 1.04,
                  height: actorSize * 1.04,
                  borderRadius: 20,
                  fit: BoxFit.contain,
                ),
              ),
              // Top-left: Warm player hearts + leaf shield badge
              Positioned(
                top: 8,
                left: 10,
                child: Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    Container(
                      key: const ValueKey<String>('boss_hearts_row'),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: StudyBuddyColors.warmPaper.withAlpha(235),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: StudyBuddyColors.warmCoral,
                          width: 2,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          for (var i = 0; i < boss.maxHearts; i++)
                            Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 1.5),
                              child: Icon(
                                i < boss.remainingHearts
                                    ? Icons.favorite_rounded
                                    : Icons.favorite_border_rounded,
                                size: 20,
                                color: i < boss.remainingHearts
                                    ? StudyBuddyColors.warmCoral
                                    : StudyBuddyColors.outlineWarm,
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (boss.hasActiveLeafShield)
                      Container(
                        key: const ValueKey<String>('boss_leaf_shield_badge'),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: StudyBuddyColors.forestSoft,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: StudyBuddyColors.forestEmerald,
                            width: 2,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            const Icon(
                              Icons.eco_rounded,
                              color: StudyBuddyColors.forestEmerald,
                              size: 18,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '护盾叶子 ×${boss.leafShieldCharges}',
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w900,
                                color: StudyBuddyColors.forestDeep,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              // Top-right: Boss name & shield meter
              Positioned(
                top: 8,
                right: 10,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                  decoration: BoxDecoration(
                    color: StudyBuddyColors.warmPaper.withAlpha(238),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: StudyBuddyColors.starlightGold,
                      width: 2,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        boss.bossName,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w900,
                          color: StudyBuddyColors.inkPrimary,
                        ),
                      ),
                      const SizedBox(width: 8),
                      for (var i = 0; i < boss.maxShieldPoints; i++)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 1.5),
                          child: Icon(
                            i < boss.remainingShieldPoints
                                ? Icons.shield_rounded
                                : Icons.shield_outlined,
                            size: 19,
                            color: i < boss.remainingShieldPoints
                                ? StudyBuddyColors.skyDeep
                                : StudyBuddyColors.outlineWarm,
                          ),
                        ),
                      const SizedBox(width: 6),
                      Text(
                        '护盾 ${boss.remainingShieldPoints}/${boss.maxShieldPoints}',
                        key: const ValueKey<String>('boss_shield_count_text'),
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w900,
                          color: StudyBuddyColors.skyDeep,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              // Center playful status pill
              Positioned(
                bottom: 8,
                left: w * 0.27,
                right: w * 0.27,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                  decoration: BoxDecoration(
                    color: StudyBuddyColors.warmPaper.withAlpha(230),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: StudyBuddyColors.outlineWarm,
                      width: 1.5,
                    ),
                  ),
                  child: Text(
                    boss.statusMessage,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: StudyBuddyColors.inkPrimary,
                    ),
                  ),
                ),
              ),
              StarlightBurstOverlay(
                burstNonce: widget.sparkleNonce,
                includeHearts: boss.isDefeated,
              ),
            ],
          );
        },
      ),
    );
  }
}

class _BossArenaPainter extends CustomPainter {
  const _BossArenaPainter({
    required this.remainingShields,
    required this.maxShields,
    required this.beamProgress,
    required this.isDefeated,
  });

  final int remainingShields;
  final int maxShields;
  final double beamProgress;
  final bool isDefeated;

  static const List<Color> _beamRibbonColors = <Color>[
    Color(0xFFFF8E72),
    Color(0xFFFFD166),
    Color(0xFF70D69A),
    Color(0xFF6EC6FF),
    Color(0xFFB59CF2),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Warm golden woodland hollow backdrop
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[Color(0xFFFFF2CF), Color(0xFFE1F3D6)],
        ).createShader(Offset.zero & size),
    );

    // Cozy arched forest canopy framing
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.5, h * 0.92),
        width: w * 0.96,
        height: h * 0.44,
      ),
      Paint()..color = const Color(0xFFC5E5A8),
    );

    // Concentric protective bubbles around Pinecone King on right
    final bossCenter = Offset(w * 0.84, h * 0.58);
    if (!isDefeated) {
      for (var i = 0; i < remainingShields; i++) {
        final radius = math.min(h * 0.34, 52.0) + i * 9.0;
        canvas.drawCircle(
          bossCenter,
          radius,
          Paint()
            ..color = StudyBuddyColors.skyBlue.withAlpha(45 + i * 16),
        );
        canvas.drawCircle(
          bossCenter,
          radius,
          Paint()
            ..color = StudyBuddyColors.skyDeep.withAlpha(170)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.6,
        );
      }
    } else {
      // Celebratory golden halo when Boss applauds in surrender
      canvas.drawCircle(
        bossCenter,
        math.min(h * 0.40, 66.0),
        Paint()..color = StudyBuddyColors.starlightSoft.withAlpha(185),
      );
    }

    // Active rainbow starlight beam shooting from companion -> boss
    if (beamProgress > 0 && beamProgress < 1) {
      final startX = w * 0.22;
      final endX = startX + (w * 0.60) * Curves.easeOutCubic.transform(beamProgress);
      final beamY = h * 0.52;
      final alpha = ((1.0 - beamProgress * 0.55) * 235).round().clamp(0, 235);

      for (var i = 0; i < _beamRibbonColors.length; i++) {
        final offsetY = (i - 2) * 5.0;
        canvas.drawLine(
          Offset(startX, beamY + offsetY),
          Offset(endX, beamY + offsetY),
          Paint()
            ..color = _beamRibbonColors[i].withAlpha(alpha)
            ..strokeWidth = 5.5
            ..strokeCap = StrokeCap.round,
        );
      }

      // Glowing star tip at beam head
      canvas.drawCircle(
        Offset(endX, beamY),
        14,
        Paint()..color = StudyBuddyColors.starlightGold.withAlpha(alpha),
      );
      canvas.drawCircle(
        Offset(endX, beamY),
        7,
        Paint()..color = Colors.white.withAlpha(alpha),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _BossArenaPainter oldDelegate) {
    return oldDelegate.remainingShields != remainingShields ||
        oldDelegate.beamProgress != beamProgress ||
        oldDelegate.isDefeated != isDefeated;
  }
}
