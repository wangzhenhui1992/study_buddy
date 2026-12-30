import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/study_buddy_theme.dart';

/// Top-down warm children's picture-book canvas of Acorn Forest Island:
/// gentle sea ripples, sandy shore, layered forest hills, winding creek,
/// pine groves, cozy acorn lighthouse, clouds, and dashed node paths.
class IslandMapBackdropPainter extends CustomPainter {
  const IslandMapBackdropPainter({
    this.trailSegments = const <(Offset, Offset)>[],
  });

  /// Normalized (0..1, 0..1) trail connections between map nodes.
  final List<(Offset, Offset)> trailSegments;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // 1. Calm warm sky-turquoise sea backdrop
    final seaPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: <Color>[
          Color(0xFFCDEEFF),
          Color(0xFFA7DCF8),
          Color(0xFF93D2F2),
        ],
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, seaPaint);

    // Gentle wave arcs in the water
    final wavePaint = Paint()
      ..color = Colors.white.withAlpha(110)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;
    for (final pt in <Offset>[
      Offset(w * 0.08, h * 0.18),
      Offset(w * 0.89, h * 0.16),
      Offset(w * 0.07, h * 0.84),
      Offset(w * 0.90, h * 0.86),
      Offset(w * 0.16, h * 0.91),
    ]) {
      canvas.drawArc(
        Rect.fromCenter(center: pt, width: 34, height: 10),
        math.pi + 0.3,
        math.pi - 0.6,
        false,
        wavePaint,
      );
    }

    // 2. Warm sandy island beach outline
    final beachPath = _islandShape(w, h, scale: 1.0);
    canvas.drawPath(beachPath, Paint()..color = const Color(0xFFF6E3B4));

    // 3. Main lush emerald meadow
    final grassPath = _islandShape(w, h, scale: 0.94);
    canvas.drawPath(
      grassPath,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            Color(0xFF9ED582),
            Color(0xFF7EC46B),
            Color(0xFF69B35C),
          ],
        ).createShader(Offset.zero & size),
    );

    // Soft sunny meadow highland
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.56, h * 0.44),
        width: w * 0.52,
        height: h * 0.46,
      ),
      Paint()..color = const Color(0xFFAEE08F).withAlpha(135),
    );

    // 4. Winding sparkling blue stream flowing through the forest
    final streamPath = Path()
      ..moveTo(w * 0.18, h * 0.16)
      ..cubicTo(w * 0.32, h * 0.32, w * 0.22, h * 0.58, w * 0.38, h * 0.72)
      ..cubicTo(w * 0.52, h * 0.84, w * 0.60, h * 0.88, w * 0.64, h * 0.95);
    canvas.drawPath(
      streamPath,
      Paint()
        ..color = const Color(0xFF6CC6F5)
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(16, w * 0.028)
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawPath(
      streamPath,
      Paint()
        ..color = Colors.white.withAlpha(110)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.5
        ..strokeCap = StrokeCap.round,
    );

    // 5. Pine & oak forest trees dotted around edges (keeping node center clean)
    for (final tree in <(double, double, double)>[
      (0.14, 0.40, 1.0),
      (0.19, 0.32, 0.85),
      (0.42, 0.22, 0.95),
      (0.48, 0.25, 0.8),
      (0.82, 0.34, 1.0),
      (0.86, 0.44, 0.85),
      (0.19, 0.74, 0.9),
      (0.32, 0.82, 0.85),
      (0.68, 0.82, 0.9),
    ]) {
      _paintPineTree(
        canvas,
        Offset(w * tree.$1, h * tree.$2),
        math.min(w, h) * 0.042 * tree.$3,
      );
    }

    // 6. Charming Acorn Lighthouse landmark on upper-left hill
    _paintAcornLandmark(canvas, Offset(w * 0.31, h * 0.24), math.min(w, h) * 0.065);

    // 7. Dashed adventure trails between connected map nodes
    for (final segment in trailSegments) {
      final p1 = Offset(segment.$1.dx * w, segment.$1.dy * h);
      final p2 = Offset(segment.$2.dx * w, segment.$2.dy * h);
      _paintDashedTrail(canvas, p1, p2);
    }

    // 8. Soft floating picture-book clouds in corners
    _paintCloud(canvas, Offset(w * 0.10, h * 0.11), 24);
    _paintCloud(canvas, Offset(w * 0.88, h * 0.12), 28);
  }

  Path _islandShape(double w, double h, {required double scale}) {
    final cx = w * 0.5;
    final cy = h * 0.54;
    final rx = w * 0.43 * scale;
    final ry = h * 0.41 * scale;

    return Path()
      ..moveTo(cx - rx * 0.88, cy - ry * 0.12)
      ..cubicTo(
        cx - rx * 0.96,
        cy - ry * 0.76,
        cx - rx * 0.22,
        cy - ry * 1.02,
        cx + rx * 0.24,
        cy - ry * 0.88,
      )
      ..cubicTo(
        cx + rx * 0.84,
        cy - ry * 0.74,
        cx + rx * 1.04,
        cy - ry * 0.10,
        cx + rx * 0.90,
        cy + ry * 0.48,
      )
      ..cubicTo(
        cx + rx * 0.74,
        cy + ry * 0.98,
        cx - rx * 0.08,
        cy + ry * 1.04,
        cx - rx * 0.58,
        cy + ry * 0.84,
      )
      ..cubicTo(
        cx - rx * 0.98,
        cy + ry * 0.68,
        cx - rx * 0.84,
        cy + ry * 0.22,
        cx - rx * 0.88,
        cy - ry * 0.12,
      )
      ..close();
  }

  void _paintPineTree(Canvas canvas, Offset base, double r) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: base + Offset(0, r * 0.42),
          width: r * 0.34,
          height: r * 0.55,
        ),
        const Radius.circular(3),
      ),
      Paint()..color = StudyBuddyColors.barkBrown,
    );
    canvas.drawCircle(
      base + Offset(0, -r * 0.02),
      r * 0.64,
      Paint()..color = StudyBuddyColors.forestEmerald,
    );
    canvas.drawCircle(
      base + Offset(-r * 0.16, -r * 0.24),
      r * 0.44,
      Paint()..color = StudyBuddyColors.forestLeaf,
    );
  }

  void _paintAcornLandmark(Canvas canvas, Offset pos, double r) {
    // Cozy warm acorn tower
    canvas.drawOval(
      Rect.fromCenter(
        center: pos + Offset(0, r * 0.18),
        width: r * 0.92,
        height: r * 1.08,
      ),
      Paint()..color = const Color(0xFFD99F66),
    );
    // Acorn roof cap
    canvas.drawArc(
      Rect.fromCenter(
        center: pos - Offset(0, r * 0.12),
        width: r * 1.15,
        height: r * 0.78,
      ),
      math.pi,
      math.pi,
      true,
      Paint()..color = StudyBuddyColors.barkBrown,
    );
    // Glowing golden window
    canvas.drawCircle(
      pos + Offset(0, r * 0.22),
      r * 0.20,
      Paint()..color = StudyBuddyColors.starlightSoft,
    );
    canvas.drawCircle(
      pos + Offset(0, r * 0.22),
      r * 0.11,
      Paint()..color = StudyBuddyColors.starlightGold,
    );
  }

  void _paintDashedTrail(Canvas canvas, Offset p1, Offset p2) {
    final control = Offset(
      (p1.dx + p2.dx) * 0.5,
      (p1.dy + p2.dy) * 0.5 - 24,
    );
    const steps = 16;
    final dotPaint = Paint()..color = StudyBuddyColors.creamCanvas.withAlpha(220);
    final shadowPaint = Paint()..color = StudyBuddyColors.barkBrown.withAlpha(90);

    for (var i = 1; i < steps; i++) {
      final t = i / steps;
      final inv = 1 - t;
      final x = inv * inv * p1.dx + 2 * inv * t * control.dx + t * t * p2.dx;
      final y = inv * inv * p1.dy + 2 * inv * t * control.dy + t * t * p2.dy;
      canvas.drawCircle(Offset(x, y + 1.5), 4.5, shadowPaint);
      canvas.drawCircle(Offset(x, y), 4.0, dotPaint);
    }
  }

  void _paintCloud(Canvas canvas, Offset center, double r) {
    final paint = Paint()..color = Colors.white.withAlpha(215);
    canvas.drawCircle(center, r * 0.65, paint);
    canvas.drawCircle(center + Offset(-r * 0.55, r * 0.12), r * 0.48, paint);
    canvas.drawCircle(center + Offset(r * 0.58, r * 0.12), r * 0.50, paint);
  }

  @override
  bool shouldRepaint(covariant IslandMapBackdropPainter oldDelegate) {
    return oldDelegate.trailSegments != trailSegments;
  }
}
