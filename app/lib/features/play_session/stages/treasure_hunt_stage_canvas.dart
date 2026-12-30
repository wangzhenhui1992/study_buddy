import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../domain/pack_models/common_models.dart';
import '../../shared/art/art.dart';
import '../../shared/theme/study_buddy_theme.dart';

/// Interactive "Treasure Hunt (`treasure_hunt`)" picture-book stage.
/// Renders a gentle twilight-cream starlight map with stepping-star footprints
/// lighting up one by one as the companion advances toward an opening treasure
/// chest on the right.
class TreasureHuntStageCanvas extends StatelessWidget {
  const TreasureHuntStageCanvas({
    super.key,
    required this.totalSteps,
    required this.completedSteps,
    required this.companionId,
    required this.companionExpression,
    this.evolutionStage = 1,
    this.sparkleNonce = 0,
  });

  final int totalSteps;
  final int completedSteps;
  final String companionId;
  final CompanionExpression companionExpression;
  final int evolutionStage;
  final int sparkleNonce;

  @override
  Widget build(BuildContext context) {
    final safeTotal = totalSteps <= 0 ? 1 : totalSteps;
    final clampedDone = completedSteps.clamp(0, safeTotal);
    final double targetX = clampedDone == 0
        ? 0.12
        : clampedDone >= safeTotal
            ? 0.78
            : 0.18 + 0.56 * (clampedDone / safeTotal);

    return ClipRRect(
      key: const ValueKey<String>('stage_treasure_hunt'),
      borderRadius: BorderRadius.circular(24),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final w = constraints.maxWidth;
          final h = constraints.maxHeight;
          final companionSize = math.min(h * 0.58, 104.0).clamp(62.0, 104.0);

          return Stack(
            fit: StackFit.expand,
            children: <Widget>[
              CustomPaint(
                painter: _TreasureHuntPainter(
                  totalFootprints: safeTotal,
                  litFootprints: clampedDone,
                ),
              ),
              TweenAnimationBuilder<double>(
                tween: Tween<double>(end: targetX),
                duration: const Duration(milliseconds: 420),
                curve: Curves.easeOutCubic,
                builder: (context, currentX, child) {
                  final left = (w * currentX - companionSize * 0.5)
                      .clamp(8.0, math.max(8.0, w - companionSize - 8.0))
                      .toDouble();
                  return Positioned(
                    left: left,
                    bottom: 10,
                    child: child!,
                  );
                },
                child: CompanionIllustration(
                  key: const ValueKey<String>('treasure_stage_companion'),
                  companionId: companionId,
                  expression: companionExpression,
                  evolutionStage: evolutionStage,
                  size: companionSize,
                ),
              ),
              Positioned(
                top: 10,
                right: 12,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: StudyBuddyColors.warmPaper.withAlpha(235),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: StudyBuddyColors.starlightGold,
                      width: 2,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      const Icon(
                        Icons.explore_rounded,
                        color: StudyBuddyColors.starlightDeep,
                        size: 20,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '星空寻宝 $clampedDone/$safeTotal 步',
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w900,
                          color: StudyBuddyColors.inkPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              StarlightBurstOverlay(
                burstNonce: sparkleNonce,
                includeHearts: clampedDone >= safeTotal,
              ),
            ],
          );
        },
      ),
    );
  }
}

class _TreasureHuntPainter extends CustomPainter {
  const _TreasureHuntPainter({
    required this.totalFootprints,
    required this.litFootprints,
  });

  final int totalFootprints;
  final int litFootprints;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Gentle pastel twilight-to-sand treasure map sky (eye-friendly, non-harsh)
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[Color(0xFFE7E3FA), Color(0xFFFFF4DA)],
        ).createShader(Offset.zero & size),
    );

    // Warm crescent moon & soft sky stars
    canvas.drawCircle(
      Offset(w * 0.14, h * 0.24),
      18,
      Paint()..color = StudyBuddyColors.starlightGold,
    );
    canvas.drawCircle(
      Offset(w * 0.155, h * 0.21),
      14,
      Paint()..color = const Color(0xFFEBE7FA),
    );

    // Sandy golden island beach
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.52, h * 0.90),
        width: w * 1.08,
        height: h * 0.52,
      ),
      Paint()..color = StudyBuddyColors.warmSand,
    );

    // Winding treasure map trail
    final trailPath = Path()
      ..moveTo(w * 0.14, h * 0.68)
      ..quadraticBezierTo(w * 0.36, h * 0.44, w * 0.54, h * 0.62)
      ..quadraticBezierTo(w * 0.70, h * 0.76, w * 0.86, h * 0.58);
    canvas.drawPath(
      trailPath,
      Paint()
        ..color = StudyBuddyColors.barkSoft.withAlpha(180)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6
        ..strokeCap = StrokeCap.round,
    );

    // Starlight footprints along the trail
    for (var i = 0; i < totalFootprints; i++) {
      final t = totalFootprints <= 1 ? 0.5 : (i + 0.5) / totalFootprints;
      final fx = w * (0.22 + 0.54 * t);
      final fy = h * (0.60 + math.sin(t * math.pi * 2) * 0.08);
      final isLit = i < litFootprints;

      if (isLit) {
        canvas.drawCircle(
          Offset(fx, fy),
          16,
          Paint()..color = StudyBuddyColors.starlightSoft.withAlpha(190),
        );
        canvas.drawCircle(
          Offset(fx, fy),
          9.5,
          Paint()..color = StudyBuddyColors.starlightGold,
        );
      } else {
        canvas.drawCircle(
          Offset(fx, fy),
          9,
          Paint()..color = StudyBuddyColors.warmPaper.withAlpha(200),
        );
        canvas.drawCircle(
          Offset(fx, fy),
          9,
          Paint()
            ..color = StudyBuddyColors.lavenderSoft
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.2,
        );
      }
    }

    // Treasure chest on far right
    final chestCenter = Offset(w * 0.89, h * 0.58);
    final isOpen = litFootprints >= totalFootprints;
    if (isOpen) {
      canvas.drawCircle(
        chestCenter - const Offset(0, 8),
        34,
        Paint()..color = StudyBuddyColors.starlightSoft.withAlpha(195),
      );
    }
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: chestCenter, width: 44, height: 30),
        const Radius.circular(8),
      ),
      Paint()..color = StudyBuddyColors.barkBrown,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: chestCenter - Offset(0, isOpen ? 18 : 10),
          width: 46,
          height: 14,
        ),
        const Radius.circular(7),
      ),
      Paint()..color = const Color(0xFF9C6644),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: chestCenter - const Offset(0, 2),
          width: 12,
          height: 12,
        ),
        const Radius.circular(3),
      ),
      Paint()..color = StudyBuddyColors.starlightGold,
    );
  }

  @override
  bool shouldRepaint(covariant _TreasureHuntPainter oldDelegate) {
    return oldDelegate.totalFootprints != totalFootprints ||
        oldDelegate.litFootprints != litFootprints;
  }
}
