import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/study_buddy_theme.dart';

/// Cozy timber Secret Treehouse interior backdrop: sunlit round window looking
/// out onto forest treetops, warm glowing hanging lantern, soft moss rug,
/// wooden beams, and mini picture-book shelf.
class TreehouseBackdropPainter extends CustomPainter {
  const TreehouseBackdropPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // 1. Warm honey-wood cabin walls
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            Color(0xFFF9EBD2),
            Color(0xFFF2DCB8),
          ],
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
    canvas.drawLine(
      Offset(0, h * 0.70),
      Offset(w, h * 0.70),
      Paint()
        ..color = StudyBuddyColors.barkBrown
        ..strokeWidth = 4,
    );

    // 3. Round sunlit treehouse window overlooking sky & canopy
    final winCenter = Offset(w * 0.5, h * 0.34);
    final winRadius = math.min(w, h) * 0.22;
    canvas.save();
    canvas.clipPath(
      Path()..addOval(Rect.fromCircle(center: winCenter, radius: winRadius)),
    );
    canvas.drawRect(
      Rect.fromCircle(center: winCenter, radius: winRadius),
      Paint()..color = const Color(0xFFCDEEFF),
    );
    // Sunlit green tree canopy outside window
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
    // Tiny cloud outside
    canvas.drawOval(
      Rect.fromCenter(
        center: winCenter + Offset(winRadius * 0.22, -winRadius * 0.26),
        width: winRadius * 0.65,
        height: winRadius * 0.28,
      ),
      Paint()..color = Colors.white.withAlpha(220),
    );
    canvas.restore();

    // Round timber window frame & crossbars
    final framePaint = Paint()
      ..color = StudyBuddyColors.barkBrown
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7;
    canvas.drawCircle(winCenter, winRadius, framePaint);
    canvas.drawLine(
      Offset(winCenter.dx, winCenter.dy - winRadius),
      Offset(winCenter.dx, winCenter.dy + winRadius),
      Paint()
        ..color = StudyBuddyColors.barkBrown
        ..strokeWidth = 3.5,
    );
    canvas.drawLine(
      Offset(winCenter.dx - winRadius, winCenter.dy),
      Offset(winCenter.dx + winRadius, winCenter.dy),
      Paint()
        ..color = StudyBuddyColors.barkBrown
        ..strokeWidth = 3.5,
    );

    // 4. Hanging warm starlight lantern on upper-left
    final lanternPos = Offset(w * 0.18, h * 0.24);
    canvas.drawLine(
      Offset(lanternPos.dx, 0),
      Offset(lanternPos.dx, lanternPos.dy - 14),
      Paint()
        ..color = StudyBuddyColors.barkBrown
        ..strokeWidth = 3,
    );
    canvas.drawCircle(
      lanternPos,
      30,
      Paint()..color = StudyBuddyColors.starlightSoft.withAlpha(115),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: lanternPos, width: 24, height: 28),
        const Radius.circular(10),
      ),
      Paint()..color = StudyBuddyColors.starlightGold,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: lanternPos - const Offset(0, 14),
          width: 28,
          height: 8,
        ),
        const Radius.circular(4),
      ),
      Paint()..color = StudyBuddyColors.barkBrown,
    );

    // 5. Mini wooden bookshelf on right wall
    final shelfRect = Rect.fromLTWH(w * 0.76, h * 0.44, w * 0.18, 8);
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
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            w * 0.775 + i * (w * 0.036),
            h * 0.44 - (22 + (i.isEven ? 6 : 0)),
            w * 0.028,
            22 + (i.isEven ? 6 : 0),
          ),
          const Radius.circular(3),
        ),
        Paint()..color = bookColors[i],
      );
    }

    // 6. Soft woven moss-green oval rug on floor
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.5, h * 0.85),
        width: w * 0.64,
        height: h * 0.19,
      ),
      Paint()..color = StudyBuddyColors.forestLeaf,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.5, h * 0.85),
        width: w * 0.54,
        height: h * 0.13,
      ),
      Paint()
        ..color = StudyBuddyColors.starlightSoft.withAlpha(180)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );

    // 7. Curved timber arch framing top corners
    final beamPaint = Paint()..color = StudyBuddyColors.barkBrown;
    canvas.drawRect(Rect.fromLTWH(0, 0, w, 12), beamPaint);
  }

  @override
  bool shouldRepaint(covariant TreehouseBackdropPainter oldDelegate) => false;
}
