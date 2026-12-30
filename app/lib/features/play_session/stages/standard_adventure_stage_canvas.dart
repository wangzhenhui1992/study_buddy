import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../domain/pack_models/common_models.dart';
import '../../shared/art/art.dart';
import '../../shared/theme/study_buddy_theme.dart';

/// Standard v1.0 fallback stage for dungeons omitting `game_mode` as well as
/// cross-subject all-type Mistake Station clearing runs (`/mistake-session`).
class StandardAdventureStageCanvas extends StatelessWidget {
  const StandardAdventureStageCanvas({
    super.key,
    required this.totalSteps,
    required this.completedSteps,
    required this.companionId,
    required this.companionExpression,
    this.evolutionStage = 1,
    this.sparkleNonce = 0,
    this.titleBadge = '星光闯关',
  });

  final int totalSteps;
  final int completedSteps;
  final String companionId;
  final CompanionExpression companionExpression;
  final int evolutionStage;
  final int sparkleNonce;
  final String titleBadge;

  @override
  Widget build(BuildContext context) {
    final safeTotal = totalSteps <= 0 ? 1 : totalSteps;
    final clampedDone = completedSteps.clamp(0, safeTotal);
    final double targetX = clampedDone == 0
        ? 0.14
        : 0.16 + 0.68 * (clampedDone / safeTotal);

    return ClipRRect(
      key: const ValueKey<String>('stage_standard_adventure'),
      borderRadius: BorderRadius.circular(24),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final w = constraints.maxWidth;
          final h = constraints.maxHeight;
          final companionSize = math.min(h * 0.58, 106.0).clamp(62.0, 106.0);

          return Stack(
            fit: StackFit.expand,
            children: <Widget>[
              CustomPaint(
                painter: _StandardAdventurePainter(
                  totalStars: safeTotal,
                  litStars: clampedDone,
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
                    bottom: 8,
                    child: child!,
                  );
                },
                child: CompanionIllustration(
                  key: const ValueKey<String>('standard_stage_companion'),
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
                      color: StudyBuddyColors.forestLeaf,
                      width: 2,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      const Icon(
                        Icons.auto_awesome_rounded,
                        color: StudyBuddyColors.starlightDeep,
                        size: 20,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '$titleBadge $clampedDone/$safeTotal',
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
              StarlightBurstOverlay(burstNonce: sparkleNonce),
            ],
          );
        },
      ),
    );
  }
}

class _StandardAdventurePainter extends CustomPainter {
  const _StandardAdventurePainter({
    required this.totalStars,
    required this.litStars,
  });

  final int totalStars;
  final int litStars;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[Color(0xFFE2F5FF), Color(0xFFFFF8E8)],
        ).createShader(Offset.zero & size),
    );

    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.5, h * 0.92),
        width: w * 1.1,
        height: h * 0.50,
      ),
      Paint()..color = const Color(0xFFBFE3A2),
    );

    // Stepping stone path
    final startX = w * 0.16;
    final endX = w * 0.86;
    final pathY = h * 0.64;
    canvas.drawLine(
      Offset(startX, pathY),
      Offset(endX, pathY),
      Paint()
        ..color = StudyBuddyColors.outlineWarm
        ..strokeWidth = 8
        ..strokeCap = StrokeCap.round,
    );

    for (var i = 0; i < totalStars; i++) {
      final frac = totalStars <= 1 ? 0.5 : i / (totalStars - 1);
      final sx = startX + (endX - startX) * frac;
      final isLit = i < litStars;
      canvas.drawCircle(
        Offset(sx, pathY),
        isLit ? 15 : 11,
        Paint()
          ..color = isLit
              ? StudyBuddyColors.starlightGold
              : StudyBuddyColors.warmPaper,
      );
      canvas.drawCircle(
        Offset(sx, pathY),
        isLit ? 15 : 11,
        Paint()
          ..color = isLit
              ? StudyBuddyColors.starlightDeep
              : StudyBuddyColors.outlineWarm
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _StandardAdventurePainter oldDelegate) {
    return oldDelegate.totalStars != totalStars ||
        oldDelegate.litStars != litStars;
  }
}
