import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../domain/pack_models/common_models.dart';
import '../theme/study_buddy_theme.dart';

/// Custom-painted warm picture-book portrait of Dingdang Bear Blacksmith
/// (`叮当熊铁匠`): cozy brown bear wearing a leather craft apron, holding a
/// friendly wooden star-hammer with warm sparks when [isHammering] is active.
class DingdangBearIllustration extends StatelessWidget {
  const DingdangBearIllustration({
    super.key,
    this.size = 140,
    this.isHammering = false,
    this.expression = CompanionExpression.happy,
  });

  final double size;
  final bool isHammering;
  final CompanionExpression expression;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _DingdangBearPainter(
          isHammering: isHammering,
          expression: expression,
        ),
      ),
    );
  }
}

class _DingdangBearPainter extends CustomPainter {
  const _DingdangBearPainter({
    required this.isHammering,
    required this.expression,
  });

  final bool isHammering;
  final CompanionExpression expression;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cx = w * 0.48;

    final bearFur = Paint()..color = const Color(0xFF9C6644);
    final bearDark = Paint()..color = const Color(0xFF7B4D30);
    final muzzleCream = Paint()..color = const Color(0xFFFFECD2);
    final apronLeather = Paint()..color = const Color(0xFF5D4037);
    final apronStrap = Paint()..color = const Color(0xFF452C24);

    // Grounding shadow
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx, h * 0.92),
        width: w * 0.62,
        height: h * 0.10,
      ),
      Paint()..color = StudyBuddyColors.barkBrown.withAlpha(32),
    );

    // Plump bear torso
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx, h * 0.68),
        width: w * 0.56,
        height: h * 0.46,
      ),
      bearFur,
    );

    // Warm red-coral workshop neckerchief
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx, h * 0.52),
        width: w * 0.36,
        height: h * 0.10,
      ),
      Paint()..color = StudyBuddyColors.warmCoral,
    );

    // Leather blacksmith apron with pocket & golden star badge
    final apronRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(cx, h * 0.72),
        width: w * 0.40,
        height: h * 0.34,
      ),
      Radius.circular(w * 0.08),
    );
    canvas.drawRRect(apronRect, apronLeather);
    // Apron shoulder straps
    canvas.drawLine(
      Offset(cx - w * 0.14, h * 0.52),
      Offset(cx - w * 0.14, h * 0.60),
      Paint()
        ..color = apronStrap.color
        ..strokeWidth = w * 0.045
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawLine(
      Offset(cx + w * 0.14, h * 0.52),
      Offset(cx + w * 0.14, h * 0.60),
      Paint()
        ..color = apronStrap.color
        ..strokeWidth = w * 0.045
        ..strokeCap = StrokeCap.round,
    );
    // Front apron pocket + golden star button
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(cx, h * 0.76),
          width: w * 0.24,
          height: h * 0.12,
        ),
        Radius.circular(w * 0.04),
      ),
      Paint()..color = const Color(0xFF795548),
    );
    _drawStar(
      canvas,
      Offset(cx, h * 0.64),
      w * 0.055,
      StudyBuddyColors.starlightGold,
    );

    // Round bear ears
    for (final dir in <double>[-1, 1]) {
      canvas.drawCircle(
        Offset(cx + dir * w * 0.20, h * 0.21),
        w * 0.10,
        bearFur,
      );
      canvas.drawCircle(
        Offset(cx + dir * w * 0.20, h * 0.21),
        w * 0.055,
        muzzleCream,
      );
    }

    // Bear head
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx, h * 0.36),
        width: w * 0.48,
        height: h * 0.38,
      ),
      bearFur,
    );

    // Cozy cream muzzle & shiny nose
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx, h * 0.41),
        width: w * 0.24,
        height: h * 0.17,
      ),
      muzzleCream,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx, h * 0.38),
        width: w * 0.085,
        height: h * 0.055,
      ),
      Paint()..color = StudyBuddyColors.barkDeep,
    );

    // Friendly eyes & warm smile
    final ink = Paint()..color = StudyBuddyColors.inkPrimary;
    final strokeInk = Paint()
      ..color = StudyBuddyColors.inkPrimary
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.026
      ..strokeCap = StrokeCap.round;

    if (expression == CompanionExpression.celebrate) {
      for (final dir in <double>[-1, 1]) {
        canvas.drawArc(
          Rect.fromCenter(
            center: Offset(cx + dir * w * 0.11, h * 0.33),
            width: w * 0.09,
            height: h * 0.06,
          ),
          math.pi + 0.2,
          math.pi - 0.4,
          false,
          strokeInk,
        );
      }
    } else {
      for (final dir in <double>[-1, 1]) {
        final eyeCenter = Offset(cx + dir * w * 0.11, h * 0.33);
        canvas.drawCircle(eyeCenter, w * 0.036, ink);
        canvas.drawCircle(
          eyeCenter + Offset(-w * 0.011, -h * 0.011),
          w * 0.013,
          Paint()..color = Colors.white,
        );
      }
    }

    // Rosy cheeks
    final cheek = Paint()..color = StudyBuddyColors.warmCoral.withAlpha(95);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx - w * 0.16, h * 0.39),
        width: w * 0.08,
        height: h * 0.045,
      ),
      cheek,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx + w * 0.16, h * 0.39),
        width: w * 0.08,
        height: h * 0.045,
      ),
      cheek,
    );

    // Warm bear grin
    canvas.drawArc(
      Rect.fromCenter(
        center: Offset(cx, h * 0.43),
        width: w * 0.12,
        height: h * 0.07,
      ),
      0.2,
      math.pi - 0.4,
      false,
      strokeInk,
    );

    // Left resting paw
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx - w * 0.27, h * 0.68),
        width: w * 0.14,
        height: h * 0.14,
      ),
      bearDark,
    );

    // Right paw holding wooden Starlight Forge Hammer!
    final pawCenter = Offset(
      cx + w * 0.28,
      isHammering ? h * 0.56 : h * 0.64,
    );
    canvas.save();
    canvas.translate(pawCenter.dx, pawCenter.dy);
    canvas.rotate(isHammering ? 0.38 : -0.32);

    // Wooden handle
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(0, -h * 0.13),
          width: w * 0.055,
          height: h * 0.30,
        ),
        const Radius.circular(6),
      ),
      Paint()..color = const Color(0xFFB57C4C),
    );
    // Chunky golden-wood hammer head
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(0, -h * 0.28),
          width: w * 0.22,
          height: h * 0.12,
        ),
        const Radius.circular(8),
      ),
      Paint()..color = StudyBuddyColors.starlightGold,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(0, -h * 0.28),
          width: w * 0.22,
          height: h * 0.12,
        ),
        const Radius.circular(8),
      ),
      Paint()
        ..color = StudyBuddyColors.starlightDeep
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    _drawStar(
      canvas,
      Offset(0, -h * 0.28),
      w * 0.042,
      Colors.white,
    );
    canvas.restore();

    // Right paw gripping handle
    canvas.drawOval(
      Rect.fromCenter(
        center: pawCenter,
        width: w * 0.14,
        height: h * 0.14,
      ),
      bearDark,
    );

    // Warm golden anvil sparkles
    _drawStar(
      canvas,
      Offset(w * 0.86, isHammering ? h * 0.42 : h * 0.24),
      w * (isHammering ? 0.065 : 0.048),
      StudyBuddyColors.starlightGold,
    );
    if (isHammering) {
      _drawStar(
        canvas,
        Offset(w * 0.78, h * 0.28),
        w * 0.045,
        StudyBuddyColors.warmCoral,
      );
      _drawStar(
        canvas,
        Offset(w * 0.90, h * 0.56),
        w * 0.042,
        StudyBuddyColors.skyBlue,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _DingdangBearPainter oldDelegate) =>
      oldDelegate.isHammering != isHammering ||
      oldDelegate.expression != expression;
}

/// Custom-painted warm picture-book portrait of Squirrel Ali Shopkeeper
/// (`松鼠阿栗掌柜`): fluffy curled striped tail, forest-green shopkeeper beret,
/// wooden mini abacus & sparkling pure-stardust pouch, welcoming smile.
class SquirrelAliIllustration extends StatelessWidget {
  const SquirrelAliIllustration({
    super.key,
    this.size = 140,
    this.expression = CompanionExpression.happy,
  });

  final double size;
  final CompanionExpression expression;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _SquirrelAliPainter(expression: expression),
      ),
    );
  }
}

class _SquirrelAliPainter extends CustomPainter {
  const _SquirrelAliPainter({required this.expression});

  final CompanionExpression expression;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cx = w * 0.46;

    final chestnut = Paint()..color = const Color(0xFFD97D38);
    final chestnutDark = Paint()..color = const Color(0xFFB35D22);
    final cream = Paint()..color = const Color(0xFFFFF4E0);

    // Grounding shadow
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx + w * 0.04, h * 0.92),
        width: w * 0.62,
        height: h * 0.10,
      ),
      Paint()..color = StudyBuddyColors.barkBrown.withAlpha(30),
    );

    // Giant fluffy curled squirrel tail behind on the right
    final tailPath = Path()
      ..moveTo(cx + w * 0.12, h * 0.78)
      ..cubicTo(
        cx + w * 0.56,
        h * 0.80,
        cx + w * 0.58,
        h * 0.24,
        cx + w * 0.28,
        h * 0.22,
      )
      ..cubicTo(
        cx + w * 0.14,
        h * 0.22,
        cx + w * 0.14,
        h * 0.44,
        cx + w * 0.28,
        h * 0.46,
      )
      ..cubicTo(
        cx + w * 0.36,
        h * 0.47,
        cx + w * 0.30,
        h * 0.64,
        cx + w * 0.12,
        h * 0.64,
      )
      ..close();
    canvas.drawPath(tailPath, chestnut);
    // Warm cream tail stripe
    canvas.drawArc(
      Rect.fromCenter(
        center: Offset(cx + w * 0.32, h * 0.44),
        width: w * 0.28,
        height: h * 0.34,
      ),
      -math.pi * 0.35,
      math.pi * 0.85,
      false,
      Paint()
        ..color = cream.color
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.055
        ..strokeCap = StrokeCap.round,
    );

    // Cozy squirrel body + cream tummy
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx, h * 0.70),
        width: w * 0.44,
        height: h * 0.38,
      ),
      chestnut,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx, h * 0.73),
        width: w * 0.26,
        height: h * 0.26,
      ),
      cream,
    );

    // Forest-green shopkeeper vest collar
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx, h * 0.56),
        width: w * 0.34,
        height: h * 0.09,
      ),
      Paint()..color = StudyBuddyColors.forestEmerald,
    );

    // Perky squirrel ears
    for (final dir in <double>[-1, 1]) {
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(cx + dir * w * 0.17, h * 0.24),
          width: w * 0.13,
          height: h * 0.17,
        ),
        chestnut,
      );
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(cx + dir * w * 0.17, h * 0.25),
          width: w * 0.07,
          height: h * 0.10,
        ),
        Paint()..color = const Color(0xFFFFCBA4),
      );
    }

    // Round chubby squirrel head & cheeks
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx, h * 0.40),
        width: w * 0.48,
        height: h * 0.38,
      ),
      chestnut,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx - w * 0.11, h * 0.46),
        width: w * 0.24,
        height: h * 0.18,
      ),
      cream,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx + w * 0.11, h * 0.46),
        width: w * 0.24,
        height: h * 0.18,
      ),
      cream,
    );

    // Signature green shopkeeper cap with golden star emblem
    canvas.drawArc(
      Rect.fromCenter(
        center: Offset(cx, h * 0.28),
        width: w * 0.36,
        height: h * 0.22,
      ),
      math.pi,
      math.pi,
      true,
      Paint()..color = StudyBuddyColors.forestEmerald,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(cx, h * 0.28),
          width: w * 0.42,
          height: h * 0.055,
        ),
        const Radius.circular(6),
      ),
      Paint()..color = StudyBuddyColors.forestLeaf,
    );
    _drawStar(
      canvas,
      Offset(cx, h * 0.22),
      w * 0.045,
      StudyBuddyColors.starlightGold,
    );

    // Bright friendly eyes, nose, and smile
    final ink = Paint()..color = StudyBuddyColors.inkPrimary;
    final strokeInk = Paint()
      ..color = StudyBuddyColors.inkPrimary
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.025
      ..strokeCap = StrokeCap.round;

    if (expression == CompanionExpression.celebrate) {
      for (final dir in <double>[-1, 1]) {
        canvas.drawArc(
          Rect.fromCenter(
            center: Offset(cx + dir * w * 0.105, h * 0.38),
            width: w * 0.085,
            height: h * 0.06,
          ),
          math.pi + 0.25,
          math.pi - 0.5,
          false,
          strokeInk,
        );
      }
    } else {
      for (final dir in <double>[-1, 1]) {
        final eye = Offset(cx + dir * w * 0.105, h * 0.38);
        canvas.drawCircle(eye, w * 0.038, ink);
        canvas.drawCircle(
          eye + Offset(-w * 0.012, -h * 0.012),
          w * 0.014,
          Paint()..color = Colors.white,
        );
      }
    }

    // Rosy cheeks & button nose
    final cheek = Paint()..color = StudyBuddyColors.warmCoral.withAlpha(95);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx - w * 0.16, h * 0.44),
        width: w * 0.075,
        height: h * 0.045,
      ),
      cheek,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx + w * 0.16, h * 0.44),
        width: w * 0.075,
        height: h * 0.045,
      ),
      cheek,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx, h * 0.43),
        width: w * 0.055,
        height: h * 0.038,
      ),
      Paint()..color = StudyBuddyColors.barkDeep,
    );
    canvas.drawArc(
      Rect.fromCenter(
        center: Offset(cx, h * 0.47),
        width: w * 0.11,
        height: h * 0.065,
      ),
      0.2,
      math.pi - 0.4,
      false,
      strokeInk,
    );

    // Left waving paw + sparkling StarDust Pouch!
    final pouchCenter = Offset(cx - w * 0.27, h * 0.72);
    canvas.drawOval(
      Rect.fromCenter(
        center: pouchCenter,
        width: w * 0.21,
        height: h * 0.22,
      ),
      Paint()..color = StudyBuddyColors.starlightSoft,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: pouchCenter,
        width: w * 0.21,
        height: h * 0.22,
      ),
      Paint()
        ..color = StudyBuddyColors.starlightDeep
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    _drawStar(
      canvas,
      pouchCenter,
      w * 0.055,
      StudyBuddyColors.starlightGold,
    );

    // Mini wooden abacus held by right paw
    final abacusRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(cx + w * 0.14, h * 0.74),
        width: w * 0.22,
        height: h * 0.16,
      ),
      const Radius.circular(5),
    );
    canvas.drawRRect(abacusRect, Paint()..color = StudyBuddyColors.warmPaper);
    canvas.drawRRect(
      abacusRect,
      Paint()
        ..color = StudyBuddyColors.barkBrown
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );
    for (final rowOffset in <double>[-0.035, 0.035]) {
      final y = h * (0.74 + rowOffset);
      canvas.drawLine(
        Offset(cx + w * 0.05, y),
        Offset(cx + w * 0.23, y),
        Paint()
          ..color = StudyBuddyColors.barkSoft
          ..strokeWidth = 1.6,
      );
      canvas.drawCircle(
        Offset(cx + w * 0.09, y),
        w * 0.022,
        Paint()..color = StudyBuddyColors.warmCoral,
      );
      canvas.drawCircle(
        Offset(cx + w * 0.15, y),
        w * 0.022,
        Paint()..color = StudyBuddyColors.starlightGold,
      );
      canvas.drawCircle(
        Offset(cx + w * 0.20, y),
        w * 0.022,
        Paint()..color = StudyBuddyColors.skyBlue,
      );
    }

    // Little paws
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx - w * 0.20, h * 0.63),
        width: w * 0.10,
        height: h * 0.09,
      ),
      chestnutDark,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx + w * 0.22, h * 0.70),
        width: w * 0.10,
        height: h * 0.09,
      ),
      chestnutDark,
    );

    // Floating welcoming star sparkle
    _drawStar(
      canvas,
      Offset(w * 0.14, h * 0.24),
      w * 0.052,
      StudyBuddyColors.starlightGold,
    );
  }

  @override
  bool shouldRepaint(covariant _SquirrelAliPainter oldDelegate) =>
      oldDelegate.expression != expression;
}

/// Friendly, playful generic picture-book Boss sprite rendered for arbitrary
/// Grade 2–5 Bosses (e.g. `boss_windmill_sprite.webp`, `boss_coral_crab.webp`,
/// `boss_cloud_captain.webp`) when their image asset is `planned` or missing.
class GenericBossIllustration extends StatelessWidget {
  const GenericBossIllustration({
    super.key,
    required this.visualKey,
    this.expression = CompanionExpression.curious,
    this.size = 110,
  });

  final String visualKey;
  final CompanionExpression expression;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _GenericBossPainter(
          visualKey: visualKey,
          expression: expression,
        ),
      ),
    );
  }
}

class _GenericBossPainter extends CustomPainter {
  const _GenericBossPainter({
    required this.visualKey,
    required this.expression,
  });

  final String visualKey;
  final CompanionExpression expression;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cx = w * 0.5;
    final lower = visualKey.toLowerCase();
    final isWindmill = lower.contains('windmill');

    // Ground shadow
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx, h * 0.91),
        width: w * 0.56,
        height: h * 0.10,
      ),
      Paint()..color = StudyBuddyColors.barkBrown.withAlpha(32),
    );

    // Optional playful pinwheel/windmill vanes behind sprite
    if (isWindmill) {
      final hub = Offset(cx, h * 0.34);
      const bladeColors = <Color>[
        StudyBuddyColors.skyBlue,
        StudyBuddyColors.starlightGold,
        StudyBuddyColors.warmCoral,
        StudyBuddyColors.forestLeaf,
      ];
      for (var i = 0; i < 4; i++) {
        canvas.save();
        canvas.translate(hub.dx, hub.dy);
        canvas.rotate(i * math.pi / 2 + math.pi / 4);
        final blade = Path()
          ..moveTo(0, 0)
          ..lineTo(-w * 0.12, -h * 0.28)
          ..lineTo(w * 0.10, -h * 0.26)
          ..close();
        canvas.drawPath(blade, Paint()..color = bladeColors[i]);
        canvas.restore();
      }
    }

    // Playful round sprite body (palette derived gently from visualKey)
    final Color bodyColor = isWindmill
        ? StudyBuddyColors.skyDeep
        : lower.contains('coral') || lower.contains('sea')
            ? StudyBuddyColors.warmCoral
            : StudyBuddyColors.lavenderSoft;

    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx, h * 0.58),
        width: w * 0.56,
        height: h * 0.54,
      ),
      Paint()..color = bodyColor,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx, h * 0.65),
        width: w * 0.36,
        height: h * 0.30,
      ),
      Paint()..color = StudyBuddyColors.warmPaper.withAlpha(220),
    );

    // Playful golden mini crown
    final crown = Path()
      ..moveTo(cx - w * 0.15, h * 0.31)
      ..lineTo(cx - w * 0.11, h * 0.18)
      ..lineTo(cx, h * 0.25)
      ..lineTo(cx + w * 0.11, h * 0.18)
      ..lineTo(cx + w * 0.15, h * 0.31)
      ..close();
    canvas.drawPath(crown, Paint()..color = StudyBuddyColors.starlightGold);

    // Expressive eyes & grin matching BossExpression
    final ink = Paint()..color = StudyBuddyColors.inkPrimary;
    final strokeInk = Paint()
      ..color = StudyBuddyColors.inkPrimary
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.028
      ..strokeCap = StrokeCap.round;

    final leftEye = Offset(cx - w * 0.11, h * 0.49);
    final rightEye = Offset(cx + w * 0.11, h * 0.49);
    if (expression == CompanionExpression.celebrate) {
      _drawStar(canvas, leftEye, w * 0.048, StudyBuddyColors.starlightGold);
      _drawStar(canvas, rightEye, w * 0.048, StudyBuddyColors.starlightGold);
    } else if (expression == CompanionExpression.happy) {
      for (final eye in <Offset>[leftEye, rightEye]) {
        canvas.drawArc(
          Rect.fromCenter(center: eye, width: w * 0.085, height: h * 0.06),
          math.pi + 0.25,
          math.pi - 0.5,
          false,
          strokeInk,
        );
      }
    } else {
      for (final eye in <Offset>[leftEye, rightEye]) {
        canvas.drawCircle(eye, w * 0.042, ink);
        canvas.drawCircle(
          eye + Offset(-w * 0.012, -h * 0.012),
          w * 0.015,
          Paint()..color = Colors.white,
        );
      }
    }

    canvas.drawArc(
      Rect.fromCenter(
        center: Offset(cx, h * 0.58),
        width: w * 0.14,
        height: h * 0.08,
      ),
      0.2,
      math.pi - 0.4,
      false,
      strokeInk,
    );
  }

  @override
  bool shouldRepaint(covariant _GenericBossPainter oldDelegate) =>
      oldDelegate.visualKey != visualKey ||
      oldDelegate.expression != expression;
}

void _drawStar(Canvas canvas, Offset center, double radius, Color color) {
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
