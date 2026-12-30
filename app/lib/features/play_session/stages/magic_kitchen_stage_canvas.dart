import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../domain/pack_models/common_models.dart';
import '../../shared/art/art.dart';
import '../../shared/theme/study_buddy_theme.dart';

/// Interactive "Magic Kitchen (`magic_kitchen`)" picture-book stage.
/// Solving each question drops a glowing ingredient into the bubbling cauldron,
/// swirls rainbow mist-clearing jam, and gently dissipates fog clouds to reveal
/// a pastel rainbow arch.
class MagicKitchenStageCanvas extends StatelessWidget {
  const MagicKitchenStageCanvas({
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
    final progress = clampedDone / safeTotal;

    return ClipRRect(
      key: const ValueKey<String>('stage_magic_kitchen'),
      borderRadius: BorderRadius.circular(24),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final w = constraints.maxWidth;
          final h = constraints.maxHeight;
          final companionSize = math.min(h * 0.62, 110.0).clamp(64.0, 110.0);

          return Stack(
            fit: StackFit.expand,
            children: <Widget>[
              TweenAnimationBuilder<double>(
                tween: Tween<double>(end: progress),
                duration: const Duration(milliseconds: 420),
                curve: Curves.easeOutCubic,
                builder: (context, animatedProgress, _) {
                  return CustomPaint(
                    painter: _MagicKitchenPainter(
                      totalSteps: safeTotal,
                      completedSteps: clampedDone,
                      progress: animatedProgress,
                    ),
                  );
                },
              ),
              // Companion stirring next to the cauldron
              Positioned(
                left: (w * 0.22 - companionSize * 0.5)
                    .clamp(12.0, math.max(12.0, w - companionSize - 12.0))
                    .toDouble(),
                bottom: 8,
                child: CompanionIllustration(
                  key: const ValueKey<String>('kitchen_stage_companion'),
                  companionId: companionId,
                  expression: companionExpression,
                  evolutionStage: evolutionStage,
                  size: companionSize,
                ),
              ),
              // Top-right warm jam progress badge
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
                      color: StudyBuddyColors.lavenderSoft,
                      width: 2,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      const Icon(
                        Icons.soup_kitchen_rounded,
                        color: StudyBuddyColors.warmCoral,
                        size: 20,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '驱雾彩虹果酱 $clampedDone/$safeTotal 勺',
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
                includeHearts: true,
              ),
            ],
          );
        },
      ),
    );
  }
}

class _MagicKitchenPainter extends CustomPainter {
  const _MagicKitchenPainter({
    required this.totalSteps,
    required this.completedSteps,
    required this.progress,
  });

  final int totalSteps;
  final int completedSteps;
  final double progress;

  static const List<Color> _rainbowColors = <Color>[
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

    // Warm cozy treehouse kitchen wall
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            Color(0xFFFFF4DC),
            Color(0xFFF6E7CE),
          ],
        ).createShader(Offset.zero & size),
    );

    // Pastel rainbow arch appearing as mist clears
    if (progress > 0.02) {
      final rainbowAlpha = (progress * 175).round().clamp(0, 175);
      final center = Offset(w * 0.56, h * 0.84);
      final baseRadius = math.min(w * 0.34, h * 0.72);
      for (var i = 0; i < _rainbowColors.length; i++) {
        final r = baseRadius - i * 8.0;
        if (r <= 16) {
          continue;
        }
        canvas.drawArc(
          Rect.fromCircle(center: center, radius: r),
          math.pi,
          math.pi,
          false,
          Paint()
            ..color = _rainbowColors[i].withAlpha(rainbowAlpha)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 7.0
            ..strokeCap = StrokeCap.round,
        );
      }
    }

    // Wooden kitchen counter
    canvas.drawRect(
      Rect.fromLTWH(0, h * 0.74, w, h * 0.26),
      Paint()..color = StudyBuddyColors.barkSoft,
    );
    canvas.drawLine(
      Offset(0, h * 0.74),
      Offset(w, h * 0.74),
      Paint()
        ..color = StudyBuddyColors.barkBrown
        ..strokeWidth = 3,
    );

    // Cozy spice shelf on right
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.74, h * 0.36, w * 0.19, 10),
        const Radius.circular(5),
      ),
      Paint()..color = StudyBuddyColors.barkBrown,
    );
    for (var i = 0; i < 3; i++) {
      final jx = w * 0.77 + i * (w * 0.052);
      final jarColor = _rainbowColors[(i * 2) % _rainbowColors.length];
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(jx, h * 0.21, 18, h * 0.15),
          const Radius.circular(6),
        ),
        Paint()..color = jarColor.withAlpha(200),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(jx + 2, h * 0.18, 14, 6),
          const Radius.circular(3),
        ),
        Paint()..color = StudyBuddyColors.barkBrown,
      );
    }

    // Center magic cauldron
    final potCx = w * 0.54;
    final potCy = h * 0.65;
    final potW = math.min(w * 0.22, 168.0);
    final potH = math.min(h * 0.44, 92.0);

    // Warm hearth glow underneath pot
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(potCx, potCy + potH * 0.46),
        width: potW * 0.9,
        height: 20,
      ),
      Paint()..color = StudyBuddyColors.starlightGold.withAlpha(110),
    );

    // Cauldron body
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(potCx, potCy),
        width: potW,
        height: potH,
      ),
      Paint()..color = const Color(0xFF5D536B),
    );
    // Cauldron rim
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(potCx, potCy - potH * 0.34),
          width: potW * 0.96,
          height: 16,
        ),
        const Radius.circular(8),
      ),
      Paint()..color = const Color(0xFF7B6E8D),
    );
    // Glowing swirling rainbow jam inside rim
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(potCx, potCy - potH * 0.36),
        width: potW * 0.80,
        height: 14,
      ),
      Paint()
        ..color = Color.lerp(
          StudyBuddyColors.lavenderSoft,
          StudyBuddyColors.starlightGold,
          progress,
        )!,
    );

    // Rising magic bubbles & ingredient star orbs
    for (var i = 0; i < totalSteps; i++) {
      final isFilled = i < completedSteps;
      final spread = totalSteps <= 1 ? 0.0 : (i / (totalSteps - 1) - 0.5);
      final bx = potCx + spread * potW * 0.95;
      final by = h * (0.28 + (i.isEven ? 0.0 : 0.08));
      final color = _rainbowColors[i % _rainbowColors.length];
      if (isFilled) {
        canvas.drawCircle(
          Offset(bx, by),
          14,
          Paint()..color = color.withAlpha(90),
        );
        canvas.drawCircle(
          Offset(bx, by),
          9,
          Paint()..color = color,
        );
        canvas.drawCircle(
          Offset(bx - 3, by - 3),
          2.6,
          Paint()..color = Colors.white.withAlpha(210),
        );
      } else {
        canvas.drawCircle(
          Offset(bx, by),
          8,
          Paint()
            ..color = StudyBuddyColors.outlineWarm
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2,
        );
      }
    }

    // Soft remaining mistake mist clouds that dissipate as progress approaches 1.0
    final mistStrength = (1.0 - progress).clamp(0.0, 1.0);
    if (mistStrength > 0.05) {
      final mistAlpha = (mistStrength * 145).round();
      final mistPaint = Paint()..color = const Color(0xFFE6DFF2).withAlpha(mistAlpha);
      canvas.drawCircle(Offset(w * 0.08, h * 0.22), 36, mistPaint);
      canvas.drawCircle(Offset(w * 0.14, h * 0.16), 28, mistPaint);
      canvas.drawCircle(Offset(w * 0.90, h * 0.20), 34, mistPaint);
      canvas.drawCircle(Offset(w * 0.84, h * 0.14), 26, mistPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _MagicKitchenPainter oldDelegate) {
    return oldDelegate.totalSteps != totalSteps ||
        oldDelegate.completedSteps != completedSteps ||
        oldDelegate.progress != progress;
  }
}
