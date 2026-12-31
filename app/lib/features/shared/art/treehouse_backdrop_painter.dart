import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/study_buddy_theme.dart';

/// Cozy timber Secret Treehouse interior backdrop with dynamic 4-slot decor
/// layers keyed by `treehouse_slot`:
/// - `wall_lantern`: hanging forest starlight lantern with warm radial glow
/// - `desk_prop`: wooden desk with miniature acorn-wood Starlight Globe
/// - `window_view`: dreamy starlight night / rainbow vista through round window
/// - `floor_rug`: soft woven moss-green oval rug embroidered with forest daisies
class TreehouseBackdropPainter extends CustomPainter {
  const TreehouseBackdropPainter({
    this.equippedDecorBySlot = const <String, String>{},
  });

  /// Active placed `room_decor` reward IDs keyed by `treehouse_slot`.
  final Map<String, String> equippedDecorBySlot;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final wallLanternId = equippedDecorBySlot['wall_lantern'];
    final deskPropId = equippedDecorBySlot['desk_prop'];
    final windowViewId = equippedDecorBySlot['window_view'];
    final floorRugId = equippedDecorBySlot['floor_rug'];

    // 1. Warm honey-wood cabin walls (slightly warmer glow when lantern is hung)
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: wallLanternId != null
              ? const <Color>[Color(0xFFFFF1D4), Color(0xFFF5DFB5)]
              : const <Color>[Color(0xFFF9EBD2), Color(0xFFF2DCB8)],
        ).createShader(Offset.zero & size),
    );

    // Subtle vertical wood plank seams
    final seamPaint = Paint()
      ..color = StudyBuddyColors.barkSoft.withAlpha(55)
      ..strokeWidth = 1.5;
    for (var x = w * 0.12; x < w; x += w * 0.12) {
      canvas.drawLine(Offset(x, 0), Offset(x, h * 0.72), seamPaint);
    }

    // 2. Wooden floor deck
    canvas.drawRect(
      Rect.fromLTWH(0, h * 0.70, w, h * 0.30),
      Paint()..color = const Color(0xFFD7A876),
    );
    // Horizontal floor plank detail
    canvas.drawLine(
      Offset(0, h * 0.80),
      Offset(w, h * 0.80),
      Paint()
        ..color = StudyBuddyColors.barkBrown.withAlpha(38)
        ..strokeWidth = 1.5,
    );
    canvas.drawLine(
      Offset(0, h * 0.90),
      Offset(w, h * 0.90),
      Paint()
        ..color = StudyBuddyColors.barkBrown.withAlpha(38)
        ..strokeWidth = 1.5,
    );
    canvas.drawLine(
      Offset(0, h * 0.70),
      Offset(w, h * 0.70),
      Paint()
        ..color = StudyBuddyColors.barkBrown
        ..strokeWidth = 4,
    );

    // 3. Round treehouse window (`window_view` slot changes sky & scenery)
    _paintRoundWindow(canvas, size, windowViewId: windowViewId);

    // 4. Upper-left hanging hook / `wall_lantern` slot
    _paintWallLanternSlot(canvas, size, wallLanternId: wallLanternId);

    // 5. Right-side mini bookshelf & study desk (`desk_prop` slot)
    _paintShelfAndDeskSlot(canvas, size, deskPropId: deskPropId);

    // 6. Floor area (`floor_rug` slot)
    _paintFloorRugSlot(canvas, size, floorRugId: floorRugId);

    // 7. Timber arch beam framing top edge
    canvas.drawRect(
      Rect.fromLTWH(0, 0, w, 12),
      Paint()..color = StudyBuddyColors.barkBrown,
    );
  }

  void _paintRoundWindow(
    Canvas canvas,
    Size size, {
    String? windowViewId,
  }) {
    final w = size.width;
    final h = size.height;
    final winCenter = Offset(w * 0.48, h * 0.34);
    final winRadius = math.min(w, h) * 0.21;
    final winRect = Rect.fromCircle(center: winCenter, radius: winRadius);

    canvas.save();
    canvas.clipPath(Path()..addOval(winRect));

    if (windowViewId != null) {
      final lower = windowViewId.toLowerCase();
      if (lower.contains('rainbow') || lower.contains('sunrise')) {
        canvas.drawRect(
          winRect,
          Paint()
            ..shader = const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: <Color>[Color(0xFFCDEEFF), Color(0xFFFFE5B8)],
            ).createShader(winRect),
        );
        // Gentle rainbow arch
        const rainbowColors = <Color>[
          StudyBuddyColors.warmCoral,
          StudyBuddyColors.starlightGold,
          StudyBuddyColors.forestLeaf,
          StudyBuddyColors.skyBlue,
        ];
        for (var i = 0; i < rainbowColors.length; i++) {
          canvas.drawArc(
            Rect.fromCircle(
              center: winCenter + Offset(0, winRadius * 0.35),
              radius: winRadius * (0.95 - i * 0.13),
            ),
            math.pi,
            math.pi,
            false,
            Paint()
              ..color = rainbowColors[i].withAlpha(200)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 5,
          );
        }
      } else {
        // Cozy starlight night sky with crescent moon & twinkling stars
        canvas.drawRect(
          winRect,
          Paint()
            ..shader = const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: <Color>[Color(0xFF334373), Color(0xFF596FA8)],
            ).createShader(winRect),
        );
        final moonCenter = winCenter + Offset(-winRadius * 0.24, -winRadius * 0.26);
        final moonR = winRadius * 0.24;
        canvas.drawCircle(
          moonCenter,
          moonR,
          Paint()..color = StudyBuddyColors.starlightSoft,
        );
        canvas.drawCircle(
          moonCenter + Offset(moonR * 0.45, -moonR * 0.14),
          moonR * 0.85,
          Paint()..color = const Color(0xFF3C4E84),
        );
        _drawMiniStar(
          canvas,
          winCenter + Offset(winRadius * 0.34, -winRadius * 0.32),
          winRadius * 0.13,
          StudyBuddyColors.starlightGold,
        );
        _drawMiniStar(
          canvas,
          winCenter + Offset(winRadius * 0.14, -winRadius * 0.02),
          winRadius * 0.09,
          StudyBuddyColors.starlightSoft,
        );
        _drawMiniStar(
          canvas,
          winCenter + Offset(-winRadius * 0.42, winRadius * 0.06),
          winRadius * 0.08,
          Colors.white.withAlpha(230),
        );
      }
      // Deep silhouette forest canopy
      canvas.drawCircle(
        winCenter + Offset(-winRadius * 0.45, winRadius * 0.62),
        winRadius * 0.62,
        Paint()..color = const Color(0xFF285943),
      );
      canvas.drawCircle(
        winCenter + Offset(winRadius * 0.48, winRadius * 0.66),
        winRadius * 0.58,
        Paint()..color = const Color(0xFF1F4938),
      );
    } else {
      // Default sunlit daytime sky & green canopy
      canvas.drawRect(
        winRect,
        Paint()..color = const Color(0xFFCDEEFF),
      );
      canvas.drawCircle(
        winCenter + Offset(-winRadius * 0.45, winRadius * 0.55),
        winRadius * 0.65,
        Paint()..color = StudyBuddyColors.forestLeaf,
      );
      canvas.drawCircle(
        winCenter + Offset(winRadius * 0.48, winRadius * 0.62),
        winRadius * 0.60,
        Paint()..color = StudyBuddyColors.forestEmerald,
      );
      canvas.drawOval(
        Rect.fromCenter(
          center: winCenter + Offset(winRadius * 0.22, -winRadius * 0.26),
          width: winRadius * 0.65,
          height: winRadius * 0.28,
        ),
        Paint()..color = Colors.white.withAlpha(220),
      );
    }
    canvas.restore();

    // Round timber window frame & crossbars
    canvas.drawCircle(
      winCenter,
      winRadius,
      Paint()
        ..color = StudyBuddyColors.barkBrown
        ..style = PaintingStyle.stroke
        ..strokeWidth = 7,
    );
    final crossbarPaint = Paint()
      ..color = StudyBuddyColors.barkBrown
      ..strokeWidth = 3.5;
    canvas.drawLine(
      Offset(winCenter.dx, winCenter.dy - winRadius),
      Offset(winCenter.dx, winCenter.dy + winRadius),
      crossbarPaint,
    );
    canvas.drawLine(
      Offset(winCenter.dx - winRadius, winCenter.dy),
      Offset(winCenter.dx + winRadius, winCenter.dy),
      crossbarPaint,
    );
  }

  void _paintWallLanternSlot(
    Canvas canvas,
    Size size, {
    String? wallLanternId,
  }) {
    final w = size.width;
    final h = size.height;
    final lanternPos = Offset(w * 0.16, h * 0.28);

    // Hanging wooden bracket / cord from top beam
    canvas.drawLine(
      Offset(lanternPos.dx, 8),
      Offset(lanternPos.dx, lanternPos.dy - 16),
      Paint()
        ..color = StudyBuddyColors.barkBrown
        ..strokeWidth = 3,
    );

    if (wallLanternId == null) {
      // Subtle empty brass ring hook inviting decoration
      canvas.drawCircle(
        Offset(lanternPos.dx, lanternPos.dy - 12),
        5,
        Paint()
          ..color = StudyBuddyColors.barkSoft
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5,
      );
      return;
    }

    // Radiant forest starlight lantern with warm layered halo & star cutout
    canvas.drawCircle(
      lanternPos,
      44,
      Paint()..color = StudyBuddyColors.starlightSoft.withAlpha(90),
    );
    canvas.drawCircle(
      lanternPos,
      29,
      Paint()..color = StudyBuddyColors.starlightGold.withAlpha(95),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: lanternPos, width: 28, height: 34),
        const Radius.circular(11),
      ),
      Paint()..color = StudyBuddyColors.starlightGold,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: lanternPos, width: 20, height: 24),
        const Radius.circular(7),
      ),
      Paint()..color = const Color(0xFFFFF8D6),
    );
    _drawMiniStar(
      canvas,
      lanternPos,
      7.5,
      StudyBuddyColors.starlightDeep,
    );
    // Acorn-wood cap & tiny forest leaf accent
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: lanternPos - const Offset(0, 17),
          width: 32,
          height: 8,
        ),
        const Radius.circular(4),
      ),
      Paint()..color = StudyBuddyColors.barkBrown,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: lanternPos + const Offset(0, 17),
          width: 24,
          height: 6,
        ),
        const Radius.circular(3),
      ),
      Paint()..color = StudyBuddyColors.barkBrown,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: lanternPos + const Offset(13, -19),
        width: 12,
        height: 7,
      ),
      Paint()..color = StudyBuddyColors.forestLeaf,
    );
    // Twinkling warm star motes around the lantern
    _drawMiniStar(
      canvas,
      lanternPos + const Offset(-26, -12),
      4.5,
      StudyBuddyColors.starlightGold,
    );
    _drawMiniStar(
      canvas,
      lanternPos + const Offset(27, 10),
      4.0,
      StudyBuddyColors.starlightGold,
    );
  }

  void _paintShelfAndDeskSlot(
    Canvas canvas,
    Size size, {
    String? deskPropId,
  }) {
    final w = size.width;
    final h = size.height;

    // Mini wooden bookshelf on upper-right wall
    final shelfRect = Rect.fromLTWH(w * 0.76, h * 0.36, w * 0.19, 8);
    canvas.drawRRect(
      RRect.fromRectAndRadius(shelfRect, const Radius.circular(4)),
      Paint()..color = StudyBuddyColors.barkBrown,
    );
    const bookColors = <Color>[
      StudyBuddyColors.warmCoral,
      StudyBuddyColors.forestLeaf,
      StudyBuddyColors.skyBlue,
      StudyBuddyColors.starlightGold,
    ];
    for (var i = 0; i < bookColors.length; i++) {
      final bh = 20.0 + (i.isEven ? 6.0 : 0.0);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            w * 0.775 + i * (w * 0.038),
            h * 0.36 - bh,
            w * 0.03,
            bh,
          ),
          const Radius.circular(3),
        ),
        Paint()..color = bookColors[i],
      );
    }

    // Cozy small timber study desk on lower-right side
    final deskTopY = h * 0.61;
    final deskLeft = w * 0.73;
    final deskWidth = w * 0.23;
    // Desk legs
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(deskLeft + 6, deskTopY + 6, 8, h * 0.73 - deskTopY),
        const Radius.circular(3),
      ),
      Paint()..color = StudyBuddyColors.barkDeep,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          deskLeft + deskWidth - 14,
          deskTopY + 6,
          8,
          h * 0.73 - deskTopY,
        ),
        const Radius.circular(3),
      ),
      Paint()..color = StudyBuddyColors.barkDeep,
    );
    // Desk tabletop
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(deskLeft, deskTopY, deskWidth, 10),
        const Radius.circular(5),
      ),
      Paint()..color = StudyBuddyColors.barkBrown,
    );

    if (deskPropId == null) {
      return;
    }

    // `desk_prop`: Acorn Starlight Desk Globe (`rew.room_decor.acorn_desk_globe`)
    final globeCenter = Offset(deskLeft + deskWidth * 0.50, deskTopY - 22);
    final globeR = math.min(w * 0.055, 19.0).clamp(13.0, 19.0);

    // Soft starlight glow behind globe
    canvas.drawCircle(
      globeCenter,
      globeR * 1.45,
      Paint()..color = StudyBuddyColors.skySoft.withAlpha(140),
    );
    // Acorn wood pedestal stand
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(globeCenter.dx, deskTopY - 2.5),
          width: globeR * 1.4,
          height: 6,
        ),
        const Radius.circular(3),
      ),
      Paint()..color = StudyBuddyColors.barkDeep,
    );
    canvas.drawLine(
      Offset(globeCenter.dx, deskTopY - 4),
      Offset(globeCenter.dx, globeCenter.dy + globeR * 0.9),
      Paint()
        ..color = StudyBuddyColors.starlightDeep
        ..strokeWidth = 3,
    );
    // Golden meridian C-arc cradling the globe
    canvas.drawArc(
      Rect.fromCircle(center: globeCenter, radius: globeR + 3.5),
      -math.pi * 0.45,
      math.pi * 1.15,
      false,
      Paint()
        ..color = StudyBuddyColors.starlightGold
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );
    // Sky-blue ocean sphere
    canvas.drawCircle(
      globeCenter,
      globeR,
      Paint()..color = StudyBuddyColors.skyBlue,
    );
    // Tiny forest-green islands inside globe
    canvas.save();
    canvas.clipPath(
      Path()..addOval(Rect.fromCircle(center: globeCenter, radius: globeR)),
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: globeCenter + Offset(-globeR * 0.30, -globeR * 0.20),
        width: globeR * 0.85,
        height: globeR * 0.55,
      ),
      Paint()..color = StudyBuddyColors.forestLeaf,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: globeCenter + Offset(globeR * 0.32, globeR * 0.25),
        width: globeR * 0.72,
        height: globeR * 0.48,
      ),
      Paint()..color = StudyBuddyColors.forestEmerald,
    );
    canvas.restore();
    // Tiny sparkling star on globe top
    _drawMiniStar(
      canvas,
      globeCenter + Offset(globeR * 0.72, -globeR * 0.78),
      5.0,
      StudyBuddyColors.starlightGold,
    );
  }

  void _paintFloorRugSlot(
    Canvas canvas,
    Size size, {
    String? floorRugId,
  }) {
    final w = size.width;
    final h = size.height;
    final rugCenter = Offset(w * 0.48, h * 0.85);

    if (floorRugId == null) {
      // Soft sunlit floor glow when no rug is placed
      canvas.drawOval(
        Rect.fromCenter(
          center: rugCenter,
          width: w * 0.56,
          height: h * 0.14,
        ),
        Paint()..color = StudyBuddyColors.starlightSoft.withAlpha(85),
      );
      return;
    }

    // Lush woven moss-green oval rug (`rew.room_decor.moss_rug`) with daisies!
    canvas.drawOval(
      Rect.fromCenter(
        center: rugCenter,
        width: w * 0.68,
        height: h * 0.20,
      ),
      Paint()..color = StudyBuddyColors.forestEmerald,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: rugCenter,
        width: w * 0.62,
        height: h * 0.165,
      ),
      Paint()..color = StudyBuddyColors.forestLeaf,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: rugCenter,
        width: w * 0.52,
        height: h * 0.12,
      ),
      Paint()
        ..color = StudyBuddyColors.starlightSoft.withAlpha(205)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.8,
    );

    // Embroidered tiny forest daisies around the rug rim
    for (final offset in <Offset>[
      Offset(-w * 0.25, -h * 0.01),
      Offset(w * 0.25, -h * 0.01),
      Offset(-w * 0.16, h * 0.055),
      Offset(w * 0.16, h * 0.055),
    ]) {
      final flowerCenter = rugCenter + offset;
      canvas.drawCircle(
        flowerCenter,
        4.5,
        Paint()..color = Colors.white.withAlpha(230),
      );
      canvas.drawCircle(
        flowerCenter,
        2.1,
        Paint()..color = StudyBuddyColors.starlightGold,
      );
    }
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
  bool shouldRepaint(covariant TreehouseBackdropPainter oldDelegate) =>
      !_mapEquals(oldDelegate.equippedDecorBySlot, equippedDecorBySlot);
}

bool _mapEquals(Map<String, String> a, Map<String, String> b) {
  if (a.length != b.length) {
    return false;
  }
  for (final entry in a.entries) {
    if (b[entry.key] != entry.value) {
      return false;
    }
  }
  return true;
}
