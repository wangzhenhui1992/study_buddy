import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../domain/pack_models/common_models.dart';
import '../../shared/art/art.dart';
import '../../shared/theme/study_buddy_theme.dart';

/// Interactive "Bubble Sorting (`bubble_sorting`)" picture-book stage.
/// Renders a sunny green eco-island riverbank with floating glowing pastel
/// bubbles that pop into starlight sparkles and fill colorful sorting baskets
/// as the child solves each challenge.
class BubbleSortingStageCanvas extends StatelessWidget {
  const BubbleSortingStageCanvas({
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

    return ClipRRect(
      key: const ValueKey<String>('stage_bubble_sorting'),
      borderRadius: BorderRadius.circular(24),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final w = constraints.maxWidth;
          final h = constraints.maxHeight;
          final companionSize = math.min(h * 0.60, 108.0).clamp(64.0, 108.0);

          return Stack(
            fit: StackFit.expand,
            children: <Widget>[
              CustomPaint(
                painter: _BubbleSortingPainter(
                  totalBubbles: safeTotal,
                  poppedBubbles: clampedDone,
                ),
              ),
              Positioned(
                left: (w * 0.14 - companionSize * 0.5)
                    .clamp(10.0, math.max(10.0, w - companionSize - 10.0))
                    .toDouble(),
                bottom: 8,
                child: CompanionIllustration(
                  key: const ValueKey<String>('bubble_stage_companion'),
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
                        Icons.bubble_chart_rounded,
                        color: StudyBuddyColors.skyDeep,
                        size: 20,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '泡泡入篮 $clampedDone/$safeTotal',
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

class _BubbleSortingPainter extends CustomPainter {
  const _BubbleSortingPainter({
    required this.totalBubbles,
    required this.poppedBubbles,
  });

  final int totalBubbles;
  final int poppedBubbles;

  static const List<Color> _bubbleColors = <Color>[
    Color(0xFF72C8FF),
    Color(0xFF70D69A),
    Color(0xFFFFD166),
    Color(0xFFFF9E7D),
    Color(0xFFB59CF2),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Sunny sky & eco riverbank
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[Color(0xFFD8F3FF), Color(0xFFEFFBE8)],
        ).createShader(Offset.zero & size),
    );

    // Gentle green hills
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.25, h * 0.85),
        width: w * 0.72,
        height: h * 0.56,
      ),
      Paint()..color = const Color(0xFFB6E39F),
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.80, h * 0.86),
        width: w * 0.65,
        height: h * 0.54,
      ),
      Paint()..color = const Color(0xFF9DD889),
    );

    // Sparkling stream ribbon
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.22, h * 0.72, w * 0.68, h * 0.22),
        const Radius.circular(24),
      ),
      Paint()..color = const Color(0xFF83D0FA).withAlpha(185),
    );

    // Floating pastel bubbles across upper stage
    final startX = w * 0.28;
    final spanW = w * 0.48;
    for (var i = 0; i < totalBubbles; i++) {
      final frac = totalBubbles <= 1 ? 0.5 : i / (totalBubbles - 1);
      final cx = startX + spanW * frac;
      final cy = h * (i.isEven ? 0.34 : 0.44);
      final color = _bubbleColors[i % _bubbleColors.length];
      final isPopped = i < poppedBubbles;

      if (isPopped) {
        // Popped bubble star-burst ring
        canvas.drawCircle(
          Offset(cx, cy),
          18,
          Paint()
            ..color = StudyBuddyColors.starlightGold.withAlpha(160)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.5,
        );
        canvas.drawCircle(
          Offset(cx, cy),
          7,
          Paint()..color = StudyBuddyColors.starlightGold,
        );
      } else {
        canvas.drawCircle(
          Offset(cx, cy),
          21,
          Paint()..color = color.withAlpha(135),
        );
        canvas.drawCircle(
          Offset(cx, cy),
          21,
          Paint()
            ..color = Colors.white.withAlpha(220)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.2,
        );
        canvas.drawCircle(
          Offset(cx - 7, cy - 7),
          5,
          Paint()..color = Colors.white.withAlpha(210),
        );
      }
    }

    // Two cheerful eco sorting baskets on the right bank
    _drawBasket(
      canvas,
      center: Offset(w * 0.78, h * 0.70),
      color: StudyBuddyColors.barkBrown,
      badgeColor: StudyBuddyColors.starlightSoft,
      filled: poppedBubbles > 0,
    );
    _drawBasket(
      canvas,
      center: Offset(w * 0.89, h * 0.70),
      color: StudyBuddyColors.skyDeep,
      badgeColor: StudyBuddyColors.starlightGold,
      filled: poppedBubbles >= totalBubbles,
    );
  }

  void _drawBasket(
    Canvas canvas, {
    required Offset center,
    required Color color,
    required Color badgeColor,
    required bool filled,
  }) {
    final rect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: center, width: 42, height: 34),
      const Radius.circular(9),
    );
    canvas.drawRRect(rect, Paint()..color = color);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: center - const Offset(0, 18),
          width: 48,
          height: 10,
        ),
        const Radius.circular(5),
      ),
      Paint()..color = color.withAlpha(220),
    );
    canvas.drawCircle(
      center,
      filled ? 8 : 5,
      Paint()..color = badgeColor,
    );
  }

  @override
  bool shouldRepaint(covariant _BubbleSortingPainter oldDelegate) {
    return oldDelegate.totalBubbles != totalBubbles ||
        oldDelegate.poppedBubbles != poppedBubbles;
  }
}
