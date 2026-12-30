import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/study_buddy_theme.dart';

/// Versatile warm picture-book illustration painter for story backgrounds,
/// collected storybook pages, math pinecone visuals, English morning/night
/// scenes, and RPG reward/material icons when assets are in `planned` state.
class StorybookScenePainter extends CustomPainter {
  const StorybookScenePainter({required this.sceneKey});

  final String sceneKey;

  @override
  void paint(Canvas canvas, Size size) {
    final key = sceneKey.toLowerCase();
    if (key.contains('night')) {
      _paintNightScene(canvas, size);
    } else if (key.contains('morning')) {
      _paintMorningScene(canvas, size);
    } else if (key.contains('add4plus3') || key.contains('pinecone_math')) {
      _paintPineconeAddition(canvas, size);
    } else if (key.contains('boss') || key.contains('pinecone_friends')) {
      _paintBossTreasureScene(canvas, size);
    } else if (key.contains('treehouse') || key.contains('tea')) {
      _paintTreehouseTeaScene(canvas, size);
    } else if (key.contains('acorn_wood') || key.contains('oak')) {
      _paintWoodMaterialIcon(canvas, size);
    } else if (key.contains('star_ore')) {
      _paintStarOreIcon(canvas, size);
    } else if (key.contains('honey_pinecone') || key.contains('snack')) {
      _paintSnackIcon(canvas, size);
    } else if (key.contains('hat') || key.contains('outfit')) {
      _paintExplorerHatIcon(canvas, size);
    } else if (key.contains('badge') || key.contains('shield')) {
      _paintBadgeIcon(canvas, size);
    } else if (key.contains('lantern')) {
      _paintLanternIcon(canvas, size);
    } else {
      _paintHarborArrivalScene(canvas, size);
    }
  }

  void _paintHarborArrivalScene(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[Color(0xFFFFF4D6), Color(0xFFCDEEFF)],
        ).createShader(Offset.zero & size),
    );
    // Warm sun
    canvas.drawCircle(
      Offset(w * 0.80, h * 0.24),
      math.min(w, h) * 0.14,
      Paint()..color = StudyBuddyColors.starlightGold,
    );
    // Calm bay water
    canvas.drawRect(
      Rect.fromLTWH(0, h * 0.62, w, h * 0.38),
      Paint()..color = const Color(0xFF7CCBF6),
    );
    // Lush green shore
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.22, h * 0.68),
        width: w * 0.72,
        height: h * 0.44,
      ),
      Paint()..color = StudyBuddyColors.forestLeaf,
    );
    // Leaf boat floating on bay
    final boat = Path()
      ..moveTo(w * 0.56, h * 0.72)
      ..quadraticBezierTo(w * 0.72, h * 0.86, w * 0.88, h * 0.70)
      ..quadraticBezierTo(w * 0.72, h * 0.64, w * 0.56, h * 0.72)
      ..close();
    canvas.drawPath(boat, Paint()..color = StudyBuddyColors.forestEmerald);
    // Sail
    final sail = Path()
      ..moveTo(w * 0.72, h * 0.71)
      ..lineTo(w * 0.72, h * 0.46)
      ..lineTo(w * 0.83, h * 0.66)
      ..close();
    canvas.drawPath(sail, Paint()..color = StudyBuddyColors.creamCanvas);
  }

  void _paintBossTreasureScene(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[Color(0xFFFFF0CA), Color(0xFFD9F0CB)],
        ).createShader(Offset.zero & size),
    );
    // Glowing golden treasure chest
    canvas.drawCircle(
      Offset(w * 0.5, h * 0.56),
      math.min(w, h) * 0.30,
      Paint()..color = StudyBuddyColors.starlightSoft.withAlpha(180),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(w * 0.5, h * 0.64),
          width: w * 0.36,
          height: h * 0.28,
        ),
        const Radius.circular(12),
      ),
      Paint()..color = StudyBuddyColors.barkBrown,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(w * 0.5, h * 0.50),
          width: w * 0.38,
          height: h * 0.12,
        ),
        const Radius.circular(8),
      ),
      Paint()..color = StudyBuddyColors.starlightGold,
    );
    // Confetti stars
    _drawMiniStar(canvas, Offset(w * 0.26, h * 0.28), 11, StudyBuddyColors.warmCoral);
    _drawMiniStar(canvas, Offset(w * 0.74, h * 0.26), 12, StudyBuddyColors.starlightGold);
    _drawMiniStar(canvas, Offset(w * 0.50, h * 0.22), 14, StudyBuddyColors.skyBlue);
  }

  void _paintTreehouseTeaScene(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xFFF9EBD2),
    );
    canvas.drawCircle(
      Offset(w * 0.5, h * 0.36),
      math.min(w, h) * 0.22,
      Paint()..color = const Color(0xFF475A8B),
    );
    _drawMiniStar(canvas, Offset(w * 0.46, h * 0.30), 8, StudyBuddyColors.starlightGold);
    _drawMiniStar(canvas, Offset(w * 0.58, h * 0.38), 6, StudyBuddyColors.starlightSoft);
    // Tea table + glowing pinecone
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(w * 0.5, h * 0.78),
          width: w * 0.54,
          height: h * 0.14,
        ),
        const Radius.circular(10),
      ),
      Paint()..color = StudyBuddyColors.barkBrown,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.5, h * 0.66),
        width: w * 0.16,
        height: h * 0.16,
      ),
      Paint()..color = StudyBuddyColors.starlightGold,
    );
  }

  void _paintMorningScene(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[Color(0xFFC2EBFF), Color(0xFFFFF5CC)],
        ).createShader(Offset.zero & size),
    );
    // Rising bright sun
    canvas.drawCircle(
      Offset(w * 0.5, h * 0.54),
      math.min(w, h) * 0.28,
      Paint()..color = StudyBuddyColors.starlightSoft,
    );
    canvas.drawCircle(
      Offset(w * 0.5, h * 0.54),
      math.min(w, h) * 0.20,
      Paint()..color = StudyBuddyColors.starlightGold,
    );
    // Green morning hills
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.5, h * 0.94),
        width: w * 1.2,
        height: h * 0.48,
      ),
      Paint()..color = StudyBuddyColors.forestLeaf,
    );
  }

  void _paintNightScene(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[Color(0xFF394978), Color(0xFF56689E)],
        ).createShader(Offset.zero & size),
    );
    // Soft crescent moon
    final moonCenter = Offset(w * 0.46, h * 0.44);
    final r = math.min(w, h) * 0.22;
    canvas.drawCircle(moonCenter, r, Paint()..color = StudyBuddyColors.starlightSoft);
    canvas.drawCircle(
      moonCenter + Offset(r * 0.42, -r * 0.14),
      r * 0.88,
      Paint()..color = const Color(0xFF435386),
    );
    _drawMiniStar(canvas, Offset(w * 0.72, h * 0.30), 7, StudyBuddyColors.starlightGold);
    _drawMiniStar(canvas, Offset(w * 0.26, h * 0.68), 6, StudyBuddyColors.starlightSoft);
    _drawMiniStar(canvas, Offset(w * 0.76, h * 0.64), 5, Colors.white);
  }

  void _paintPineconeAddition(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = StudyBuddyColors.softParchment,
    );

    void drawPinecone(Offset c, double r) {
      canvas.drawOval(
        Rect.fromCenter(center: c, width: r * 1.4, height: r * 1.8),
        Paint()..color = const Color(0xFF9E653B),
      );
      canvas.drawCircle(
        c - Offset(0, r * 0.65),
        r * 0.32,
        Paint()..color = StudyBuddyColors.forestLeaf,
      );
    }

    final r = math.min(w / 14, h / 4.2);
    // Left group: 4 pinecones
    for (var i = 0; i < 4; i++) {
      drawPinecone(Offset(w * (0.12 + i * 0.095), h * 0.52), r);
    }
    // Warm '+' sign
    final plusPaint = Paint()
      ..color = StudyBuddyColors.forestEmerald
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(w * 0.50, h * 0.40), Offset(w * 0.50, h * 0.64), plusPaint);
    canvas.drawLine(Offset(w * 0.46, h * 0.52), Offset(w * 0.54, h * 0.52), plusPaint);

    // Right group: 3 pinecones
    for (var i = 0; i < 3; i++) {
      drawPinecone(Offset(w * (0.64 + i * 0.105), h * 0.52), r);
    }
  }

  void _paintWoodMaterialIcon(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    canvas.drawRect(Offset.zero & size, Paint()..color = StudyBuddyColors.softParchment);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(w * 0.5, h * 0.52), width: w * 0.64, height: h * 0.38),
        const Radius.circular(10),
      ),
      Paint()..color = const Color(0xFFA97142),
    );
    canvas.drawCircle(
      Offset(w * 0.25, h * 0.52),
      h * 0.16,
      Paint()..color = const Color(0xFFE6C29F),
    );
  }

  void _paintStarOreIcon(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    canvas.drawRect(Offset.zero & size, Paint()..color = StudyBuddyColors.skySoft);
    final crystal = Path()
      ..moveTo(w * 0.5, h * 0.16)
      ..lineTo(w * 0.78, h * 0.44)
      ..lineTo(w * 0.66, h * 0.84)
      ..lineTo(w * 0.34, h * 0.84)
      ..lineTo(w * 0.22, h * 0.44)
      ..close();
    canvas.drawPath(crystal, Paint()..color = StudyBuddyColors.skyBlue);
    _drawMiniStar(canvas, Offset(w * 0.5, h * 0.50), w * 0.14, StudyBuddyColors.starlightGold);
  }

  void _paintSnackIcon(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    canvas.drawRect(Offset.zero & size, Paint()..color = StudyBuddyColors.starlightSoft);
    canvas.drawOval(
      Rect.fromCenter(center: Offset(w * 0.5, h * 0.56), width: w * 0.52, height: h * 0.58),
      Paint()..color = const Color(0xFFD68C3B),
    );
    canvas.drawArc(
      Rect.fromCenter(center: Offset(w * 0.5, h * 0.36), width: w * 0.58, height: h * 0.34),
      math.pi,
      math.pi,
      true,
      Paint()..color = StudyBuddyColors.barkBrown,
    );
  }

  void _paintExplorerHatIcon(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    canvas.drawRect(Offset.zero & size, Paint()..color = StudyBuddyColors.forestSoft);
    canvas.drawArc(
      Rect.fromCenter(center: Offset(w * 0.5, h * 0.58), width: w * 0.58, height: h * 0.48),
      math.pi,
      math.pi,
      true,
      Paint()..color = StudyBuddyColors.forestEmerald,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(w * 0.5, h * 0.62), width: w * 0.78, height: h * 0.14),
        const Radius.circular(8),
      ),
      Paint()..color = StudyBuddyColors.forestLeaf,
    );
    _drawMiniStar(canvas, Offset(w * 0.5, h * 0.46), w * 0.13, StudyBuddyColors.starlightGold);
  }

  void _paintBadgeIcon(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    canvas.drawRect(Offset.zero & size, Paint()..color = StudyBuddyColors.starlightSoft);
    canvas.drawCircle(
      Offset(w * 0.5, h * 0.5),
      math.min(w, h) * 0.34,
      Paint()..color = StudyBuddyColors.starlightGold,
    );
    _drawMiniStar(canvas, Offset(w * 0.5, h * 0.5), math.min(w, h) * 0.20, Colors.white);
  }

  void _paintLanternIcon(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    canvas.drawRect(Offset.zero & size, Paint()..color = StudyBuddyColors.starlightSoft);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(w * 0.5, h * 0.54), width: w * 0.46, height: h * 0.52),
        const Radius.circular(14),
      ),
      Paint()..color = StudyBuddyColors.starlightGold,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(w * 0.5, h * 0.28), width: w * 0.52, height: h * 0.12),
        const Radius.circular(6),
      ),
      Paint()..color = StudyBuddyColors.barkBrown,
    );
  }

  void _drawMiniStar(Canvas canvas, Offset center, double radius, Color color) {
    final path = Path();
    for (var i = 0; i < 10; i++) {
      final r = i.isEven ? radius : radius * 0.48;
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

  @override
  bool shouldRepaint(covariant StorybookScenePainter oldDelegate) =>
      oldDelegate.sceneKey != sceneKey;
}
