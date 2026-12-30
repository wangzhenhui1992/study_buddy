import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/study_buddy_theme.dart';

/// Finite one-shot (650ms) gentle starlight & heart burst overlay.
/// Triggers whenever [burstNonce] increments and settles cleanly with zero
/// infinite loops so tablet performance and `pumpAndSettle()` stay silky smooth.
class StarlightBurstOverlay extends StatefulWidget {
  const StarlightBurstOverlay({
    super.key,
    required this.burstNonce,
    this.includeHearts = false,
  });

  final int burstNonce;
  final bool includeHearts;

  @override
  State<StarlightBurstOverlay> createState() => _StarlightBurstOverlayState();
}

class _StarlightBurstOverlayState extends State<StarlightBurstOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    );
    if (widget.burstNonce > 0) {
      unawaited(_controller.forward(from: 0));
    }
  }

  @override
  void didUpdateWidget(covariant StarlightBurstOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.burstNonce != oldWidget.burstNonce && widget.burstNonce > 0) {
      unawaited(_controller.forward(from: 0));
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          if (_controller.value == 0 || _controller.value == 1) {
            return const SizedBox.shrink();
          }
          return CustomPaint(
            painter: _StarlightParticlesPainter(
              progress: _controller.value,
              includeHearts: widget.includeHearts,
            ),
            size: Size.infinite,
          );
        },
      ),
    );
  }
}

class _StarlightParticlesPainter extends CustomPainter {
  const _StarlightParticlesPainter({
    required this.progress,
    required this.includeHearts,
  });

  final double progress;
  final bool includeHearts;

  static const List<Color> _palette = <Color>[
    StudyBuddyColors.starlightGold,
    StudyBuddyColors.warmCoral,
    StudyBuddyColors.skyBlue,
    StudyBuddyColors.forestLeaf,
    StudyBuddyColors.lavenderSoft,
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width * 0.5;
    final cy = size.height * 0.5;
    final maxRadius = math.min(size.width, size.height) * 0.44;
    final eased = Curves.easeOutCubic.transform(progress);
    final opacity = (1.0 - Curves.easeIn.transform(progress)).clamp(0.0, 1.0);
    final alpha = (opacity * 255).round();

    const count = 12;
    for (var i = 0; i < count; i++) {
      final angle = (i / count) * math.pi * 2 - math.pi / 2;
      final radius = maxRadius * (0.32 + 0.68 * eased) * (i.isEven ? 1.0 : 0.78);
      final x = cx + math.cos(angle) * radius;
      final y = cy + math.sin(angle) * radius - (progress * 18);
      final color = _palette[i % _palette.length].withAlpha(alpha);
      final particleSize = (i.isEven ? 10.0 : 7.5) * (1.0 - 0.35 * progress);

      if (includeHearts && i % 3 == 0) {
        _drawHeart(canvas, Offset(x, y), particleSize, color);
      } else {
        _drawStar(canvas, Offset(x, y), particleSize, color);
      }
    }
  }

  void _drawStar(Canvas canvas, Offset center, double radius, Color color) {
    final path = Path();
    for (var i = 0; i < 10; i++) {
      final r = i.isEven ? radius : radius * 0.46;
      final angle = -math.pi / 2 + i * math.pi / 5;
      final pt = Offset(
        center.dx + math.cos(angle) * r,
        center.dy + math.sin(angle) * r,
      );
      if (i == 0) {
        path.moveTo(pt.dx, pt.dy);
      } else {
        path.lineTo(pt.dx, pt.dy);
      }
    }
    path.close();
    canvas.drawPath(path, Paint()..color = color);
  }

  void _drawHeart(Canvas canvas, Offset center, double s, Color color) {
    final path = Path()
      ..moveTo(center.dx, center.dy + s * 0.5)
      ..cubicTo(
        center.dx - s * 0.9,
        center.dy - s * 0.1,
        center.dx - s * 0.6,
        center.dy - s * 0.8,
        center.dx,
        center.dy - s * 0.25,
      )
      ..cubicTo(
        center.dx + s * 0.6,
        center.dy - s * 0.8,
        center.dx + s * 0.9,
        center.dy - s * 0.1,
        center.dx,
        center.dy + s * 0.5,
      )
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _StarlightParticlesPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.includeHearts != includeHearts;
  }
}
