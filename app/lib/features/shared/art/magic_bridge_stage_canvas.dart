import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../domain/pack_models/common_models.dart';
import '../theme/study_buddy_theme.dart';
import 'companion_illustration.dart';
import 'starlight_particles_painter.dart';

/// Interactive "Magic Bridge (`bridge_builder`)" picture-book stage.
/// Renders sunny meadow riverbanks, sparkling creek, wooden bridge piers,
/// rainbow glowing planks that light up as questions are solved, a treasure
/// chest on the far bank, and the active companion hopping across built planks.
class MagicBridgeStageCanvas extends StatelessWidget {
  const MagicBridgeStageCanvas({
    super.key,
    required this.totalPlanks,
    required this.builtPlanks,
    required this.companionId,
    required this.companionExpression,
    this.evolutionStage = 1,
    this.sparkleNonce = 0,
  });

  final int totalPlanks;
  final int builtPlanks;
  final String companionId;
  final CompanionExpression companionExpression;
  final int evolutionStage;
  final int sparkleNonce;

  @override
  Widget build(BuildContext context) {
    final safeTotal = totalPlanks <= 0 ? 1 : totalPlanks;
    final clampedBuilt = builtPlanks.clamp(0, safeTotal);

    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final w = constraints.maxWidth;
          final h = constraints.maxHeight;

          // Compute companion target normalized X position:
          // 0 planks -> left meadow (0.12)
          // k planks -> center of plank k (interpolating 0.24..0.76)
          // all planks -> hops across toward far bank treasure (0.83)
          final double targetFraction;
          if (clampedBuilt == 0) {
            targetFraction = 0.11;
          } else if (clampedBuilt >= safeTotal) {
            targetFraction = 0.80;
          } else {
            final bridgeStart = 0.22;
            final bridgeSpan = 0.56;
            final slotWidth = bridgeSpan / safeTotal;
            targetFraction = bridgeStart + slotWidth * (clampedBuilt - 0.5);
          }

          final companionSize = math.min(h * 0.58, 108.0).clamp(64.0, 108.0);
          final baseTop = (h * 0.62 - companionSize * 0.82).clamp(4.0, h);

          return Stack(
            fit: StackFit.expand,
            children: <Widget>[
              CustomPaint(
                painter: _MagicBridgeBackdropPainter(
                  totalPlanks: safeTotal,
                  builtPlanks: clampedBuilt,
                ),
              ),
              TweenAnimationBuilder<double>(
                tween: Tween<double>(end: targetFraction),
                duration: const Duration(milliseconds: 450),
                curve: Curves.easeOutCubic,
                builder: (context, currentFraction, child) {
                  // Subtle hop arc during horizontal transition
                  final dist = (targetFraction - currentFraction).abs();
                  final hopLift = math.sin(
                    (dist * 10).clamp(0.0, math.pi),
                  ) * 18.0;
                  final left = (w * currentFraction - companionSize * 0.5)
                      .clamp(8.0, math.max(8.0, w - companionSize - 8.0))
                      .toDouble();
                  return Positioned(
                    left: left,
                    top: (baseTop - hopLift).clamp(2.0, h).toDouble(),
                    child: child!,
                  );
                },
                child: CompanionIllustration(
                  key: const ValueKey<String>('bridge_stage_companion'),
                  companionId: companionId,
                  expression: companionExpression,
                  evolutionStage: evolutionStage,
                  size: companionSize,
                ),
              ),
              StarlightBurstOverlay(burstNonce: sparkleNonce),
            ],
          );
        },
      ),
    );
  }
}

class _MagicBridgeBackdropPainter extends CustomPainter {
  const _MagicBridgeBackdropPainter({
    required this.totalPlanks,
    required this.builtPlanks,
  });

  final int totalPlanks;
  final int builtPlanks;

  static const List<Color> _rainbowPlankColors = <Color>[
    Color(0xFFFF9E7D),
    Color(0xFFFFD166),
    Color(0xFF70D69A),
    Color(0xFF72C8FF),
    Color(0xFFB59CF2),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // 1. Morning sky gradient
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            Color(0xFFD9F2FF),
            Color(0xFFFFF8E6),
          ],
        ).createShader(Offset.zero & size),
    );

    // Warm morning sun
    canvas.drawCircle(
      Offset(w * 0.14, h * 0.22),
      math.min(w, h) * 0.16,
      Paint()..color = StudyBuddyColors.starlightSoft.withAlpha(190),
    );
    canvas.drawCircle(
      Offset(w * 0.14, h * 0.22),
      math.min(w, h) * 0.095,
      Paint()..color = StudyBuddyColors.starlightGold,
    );

    // Soft clouds
    _paintCloud(canvas, Offset(w * 0.44, h * 0.20), 20);
    _paintCloud(canvas, Offset(w * 0.74, h * 0.18), 24);

    // Distant rolling hills
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.28, h * 0.76),
        width: w * 0.65,
        height: h * 0.50,
      ),
      Paint()..color = const Color(0xFFBFE3A2),
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.76, h * 0.76),
        width: w * 0.62,
        height: h * 0.52,
      ),
      Paint()..color = const Color(0xFFAFDA94),
    );

    // 2. Sparkling creek channel across center
    final waterRect = Rect.fromLTWH(w * 0.18, h * 0.62, w * 0.64, h * 0.38);
    canvas.drawRect(
      waterRect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            Color(0xFF6EC8F7),
            Color(0xFF49ACE6),
          ],
        ).createShader(waterRect),
    );

    // Water shimmer lines
    final wavePaint = Paint()
      ..color = Colors.white.withAlpha(140)
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 5; i++) {
      final wx = w * (0.25 + i * 0.12);
      final wy = h * (0.76 + (i.isEven ? 0.0 : 0.09));
      canvas.drawLine(Offset(wx, wy), Offset(wx + 24, wy), wavePaint);
    }

    // 3. Left & right grassy riverbanks
    final leftBank = Path()
      ..moveTo(0, h * 0.58)
      ..quadraticBezierTo(w * 0.18, h * 0.54, w * 0.23, h * 0.70)
      ..lineTo(w * 0.20, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(leftBank, Paint()..color = StudyBuddyColors.forestLeaf);

    final rightBank = Path()
      ..moveTo(w, h * 0.58)
      ..quadraticBezierTo(w * 0.82, h * 0.54, w * 0.77, h * 0.70)
      ..lineTo(w * 0.80, h)
      ..lineTo(w, h)
      ..close();
    canvas.drawPath(rightBank, Paint()..color = StudyBuddyColors.forestLeaf);

    // 4. Bridge piers & rainbow planks
    final bridgeLeft = w * 0.22;
    final bridgeWidth = w * 0.56;
    final bridgeY = h * 0.62;
    final pierPaint = Paint()..color = StudyBuddyColors.barkBrown;

    // Support piers at ends and under bridge
    for (var i = 0; i <= totalPlanks; i++) {
      final px = bridgeLeft + (bridgeWidth * i / totalPlanks);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(px - 5, bridgeY + 4, 10, h * 0.26),
          const Radius.circular(4),
        ),
        pierPaint,
      );
      // Lantern post on pier
      canvas.drawLine(
        Offset(px, bridgeY),
        Offset(px, bridgeY - 22),
        Paint()
          ..color = StudyBuddyColors.barkBrown
          ..strokeWidth = 3.5,
      );
      final lanternLit = i <= builtPlanks && builtPlanks > 0;
      canvas.drawCircle(
        Offset(px, bridgeY - 24),
        lanternLit ? 6.5 : 4.5,
        Paint()
          ..color = lanternLit
              ? StudyBuddyColors.starlightGold
              : StudyBuddyColors.warmSand,
      );
    }

    // Bridge handrail rope
    canvas.drawLine(
      Offset(bridgeLeft, bridgeY - 14),
      Offset(bridgeLeft + bridgeWidth, bridgeY - 14),
      Paint()
        ..color = StudyBuddyColors.barkSoft
        ..strokeWidth = 2.5,
    );

    // Individual rainbow planks
    final gap = 6.0;
    final plankWidth =
        (bridgeWidth - gap * (totalPlanks + 1)) / totalPlanks;
    for (var i = 0; i < totalPlanks; i++) {
      final x = bridgeLeft + gap + i * (plankWidth + gap);
      final rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(x, bridgeY - 5, plankWidth, 18),
        const Radius.circular(8),
      );
      final isBuilt = i < builtPlanks;

      if (isBuilt) {
        final color = _rainbowPlankColors[i % _rainbowPlankColors.length];
        // Soft golden glow beneath built plank
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x - 2, bridgeY - 7, plankWidth + 4, 22),
            const Radius.circular(10),
          ),
          Paint()..color = StudyBuddyColors.starlightSoft.withAlpha(150),
        );
        canvas.drawRRect(rect, Paint()..color = color);
        canvas.drawRRect(
          rect,
          Paint()
            ..color = Colors.white.withAlpha(180)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2,
        );
      } else {
        // Dashed / ghostly waiting plank outline
        canvas.drawRRect(
          rect,
          Paint()..color = Colors.white.withAlpha(90),
        );
        canvas.drawRRect(
          rect,
          Paint()
            ..color = StudyBuddyColors.barkSoft.withAlpha(170)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2,
        );
      }
    }

    // 5. Waiting golden treasure chest on the far right meadow
    _paintTreasureChest(
      canvas,
      Offset(w * 0.90, h * 0.56),
      isOpen: builtPlanks >= totalPlanks,
    );
  }

  void _paintTreasureChest(
    Canvas canvas,
    Offset center, {
    required bool isOpen,
  }) {
    if (isOpen) {
      canvas.drawCircle(
        center - const Offset(0, 6),
        28,
        Paint()..color = StudyBuddyColors.starlightSoft.withAlpha(170),
      );
    }
    final boxRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: center, width: 38, height: 26),
      const Radius.circular(6),
    );
    canvas.drawRRect(boxRect, Paint()..color = StudyBuddyColors.barkBrown);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: center - Offset(0, isOpen ? 16 : 9),
          width: 40,
          height: 12,
        ),
        const Radius.circular(6),
      ),
      Paint()..color = const Color(0xFF9C6644),
    );
    // Golden clasp
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: center - const Offset(0, 2), width: 10, height: 10),
        const Radius.circular(3),
      ),
      Paint()..color = StudyBuddyColors.starlightGold,
    );
  }

  void _paintCloud(Canvas canvas, Offset center, double r) {
    final paint = Paint()..color = Colors.white.withAlpha(220);
    canvas.drawCircle(center, r * 0.62, paint);
    canvas.drawCircle(center + Offset(-r * 0.5, r * 0.14), r * 0.45, paint);
    canvas.drawCircle(center + Offset(r * 0.52, r * 0.14), r * 0.48, paint);
  }

  @override
  bool shouldRepaint(covariant _MagicBridgeBackdropPainter oldDelegate) {
    return oldDelegate.totalPlanks != totalPlanks ||
        oldDelegate.builtPlanks != builtPlanks;
  }
}
