import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../domain/pack_models/common_models.dart';
import '../theme/study_buddy_theme.dart';

/// Custom picture-book vector companion character supporting:
/// - `cmp.mili_fox`: 小狐狸米粒 (ginger-orange fox, fluffy white-tipped tail, green leaf scarf)
/// - `cmp.momo_owl`: 小猫头鹰墨墨 (starry indigo plumage, round golden glasses, cozy wings)
/// - `cmp.paopao_dolphin`: 小海豚泡泡 (sky-blue dolphin, floating star bubble, cheerful fins)
/// - `npc.pinecone_king`: 顽皮松果大王 (friendly round pinecone with tiny oak-leaf crown)
///
/// Renders all 7 [CompanionExpression] states distinctly and reflects evolution
/// stages (1-3) with warm picture-book flourishes.
class CompanionIllustration extends StatelessWidget {
  const CompanionIllustration({
    super.key,
    required this.companionId,
    this.expression = CompanionExpression.idle,
    this.evolutionStage = 1,
    this.equippedPetGearId,
    this.size = 140,
  });

  final String companionId;
  final CompanionExpression expression;
  final int evolutionStage;

  /// Active equipped `pet_gear` reward ID (e.g. `rew.equip.mili_leaf_scarf`),
  /// rendered around the companion's neck in real time.
  final String? equippedPetGearId;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _CompanionPainter(
          companionId: companionId,
          expression: expression,
          evolutionStage: evolutionStage.clamp(1, 3),
          equippedPetGearId: equippedPetGearId,
        ),
      ),
    );
  }
}

class _CompanionPainter extends CustomPainter {
  const _CompanionPainter({
    required this.companionId,
    required this.expression,
    required this.evolutionStage,
    this.equippedPetGearId,
  });

  final String companionId;
  final CompanionExpression expression;
  final int evolutionStage;
  final String? equippedPetGearId;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cx = w * 0.5;
    final cy = h * 0.54;

    // Soft grounding shadow
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx, h * 0.91),
        width: w * 0.56,
        height: h * 0.10,
      ),
      Paint()..color = StudyBuddyColors.barkBrown.withAlpha(32),
    );

    // Stage 2 subtle warm inner glow; Stage 3 radiant dual-ring starlight aura + pastel cape
    if (evolutionStage == 2) {
      canvas.drawCircle(
        Offset(cx, cy),
        w * 0.39,
        Paint()..color = StudyBuddyColors.forestSoft.withAlpha(110),
      );
    } else if (evolutionStage >= 3) {
      canvas.drawCircle(
        Offset(cx, cy),
        w * 0.47,
        Paint()..color = StudyBuddyColors.starlightSoft.withAlpha(125),
      );
      canvas.drawCircle(
        Offset(cx, cy),
        w * 0.45,
        Paint()
          ..color = StudyBuddyColors.starlightGold.withAlpha(140)
          ..style = PaintingStyle.stroke
          ..strokeWidth = w * 0.02,
      );
      // Starlight awakened pastel cape behind shoulders
      final cape = Path()
        ..moveTo(cx - w * 0.20, h * 0.55)
        ..quadraticBezierTo(cx - w * 0.39, h * 0.72, cx - w * 0.32, h * 0.87)
        ..quadraticBezierTo(cx, h * 0.92, cx + w * 0.32, h * 0.87)
        ..quadraticBezierTo(cx + w * 0.39, h * 0.72, cx + w * 0.20, h * 0.55)
        ..close();
      canvas.drawPath(cape, Paint()..color = StudyBuddyColors.lavenderSoft.withAlpha(170));
      _drawStar(
        canvas,
        Offset(cx - w * 0.37, h * 0.34),
        w * 0.042,
        StudyBuddyColors.starlightGold,
      );
      _drawStar(
        canvas,
        Offset(cx + w * 0.37, h * 0.34),
        w * 0.042,
        StudyBuddyColors.starlightGold,
      );
    }

    if (companionId.contains('momo') || companionId.contains('owl')) {
      _paintMomoOwl(canvas, size);
    } else if (companionId.contains('paopao') ||
        companionId.contains('dolphin')) {
      _paintPaopaoDolphin(canvas, size);
    } else if (companionId.contains('pinecone')) {
      _paintPineconeKing(canvas, size);
    } else {
      _paintMiliFox(canvas, size);
    }

    // Stage 3 awakened star crown floating gently above companion head
    if (evolutionStage >= 3 && !companionId.contains('pinecone')) {
      _paintStage3StarCrown(canvas, size);
    }

    _paintExpressionAccents(canvas, size);
  }

  void _paintStage3StarCrown(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cx = w * 0.5;
    final crown = Path()
      ..moveTo(cx - w * 0.13, h * 0.18)
      ..lineTo(cx - w * 0.09, h * 0.08)
      ..lineTo(cx - w * 0.03, h * 0.13)
      ..lineTo(cx, h * 0.05)
      ..lineTo(cx + w * 0.03, h * 0.13)
      ..lineTo(cx + w * 0.09, h * 0.08)
      ..lineTo(cx + w * 0.13, h * 0.18)
      ..close();
    canvas.drawPath(crown, Paint()..color = StudyBuddyColors.starlightGold);
    canvas.drawPath(
      crown,
      Paint()
        ..color = StudyBuddyColors.starlightDeep
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.014,
    );
    _drawStar(canvas, Offset(cx, h * 0.13), w * 0.028, Colors.white);
  }

  void _paintEquippedPetGearScarf(
    Canvas canvas,
    Size size, {
    required double neckY,
    required double widthFactor,
  }) {
    final gearId = equippedPetGearId;
    if (gearId == null || gearId.isEmpty) {
      return;
    }
    final w = size.width;
    final h = size.height;
    final cx = w * 0.5;
    final lower = gearId.toLowerCase();
    final primaryColor = lower.contains('star') && !lower.contains('leaf')
        ? StudyBuddyColors.starlightGold
        : StudyBuddyColors.forestLeaf;
    final accentColor = lower.contains('star') && !lower.contains('leaf')
        ? StudyBuddyColors.starlightDeep
        : StudyBuddyColors.forestEmerald;

    // Cozy neck scarf collar
    final scarfRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(cx, neckY),
        width: w * widthFactor,
        height: h * 0.098,
      ),
      Radius.circular(w * 0.05),
    );
    canvas.drawRRect(scarfRect, Paint()..color = primaryColor);
    canvas.drawRRect(
      scarfRect,
      Paint()
        ..color = accentColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.016,
    );
    // Fluttering leaf-shaped scarf tail ribbon
    final ribbon = Path()
      ..moveTo(cx + w * 0.07, neckY + h * 0.02)
      ..quadraticBezierTo(
        cx + w * 0.18,
        neckY + h * 0.12,
        cx + w * 0.12,
        neckY + h * 0.19,
      )
      ..quadraticBezierTo(
        cx + w * 0.02,
        neckY + h * 0.12,
        cx + w * 0.02,
        neckY + h * 0.02,
      )
      ..close();
    canvas.drawPath(ribbon, Paint()..color = accentColor);
    // Golden star charm stitched at scarf center
    _drawStar(
      canvas,
      Offset(cx, neckY),
      w * 0.044,
      StudyBuddyColors.starlightGold,
    );
  }

  void _paintMiliFox(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cx = w * 0.5;

    final orangePaint = Paint()..color = const Color(0xFFF28B3C);
    final orangeDarkPaint = Paint()..color = const Color(0xFFD66A20);
    final creamPaint = Paint()..color = const Color(0xFFFFF5E4);
    final innerEarPaint = Paint()..color = const Color(0xFFFFC599);

    // Fluffy curved fox tail on right side
    final tailPath = Path()
      ..moveTo(cx + w * 0.16, h * 0.72)
      ..cubicTo(
        cx + w * 0.47,
        h * 0.76,
        cx + w * 0.49,
        h * 0.46,
        cx + w * 0.34,
        h * 0.42,
      )
      ..cubicTo(
        cx + w * 0.24,
        h * 0.40,
        cx + w * 0.24,
        h * 0.58,
        cx + w * 0.14,
        h * 0.62,
      )
      ..close();
    canvas.drawPath(tailPath, orangePaint);

    // Fluffy cream tail tip
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx + w * 0.35, h * 0.46),
        width: w * 0.16,
        height: h * 0.13,
      ),
      creamPaint,
    );

    // Chubby pear body
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx, h * 0.71),
        width: w * 0.44,
        height: h * 0.36,
      ),
      orangePaint,
    );
    // Cream tummy
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx, h * 0.74),
        width: w * 0.25,
        height: h * 0.24,
      ),
      creamPaint,
    );

    // Pet gear scarf when equipped, or soft mini ribbon when unadorned
    if (equippedPetGearId != null && equippedPetGearId!.isNotEmpty) {
      _paintEquippedPetGearScarf(
        canvas,
        size,
        neckY: h * 0.58,
        widthFactor: 0.39,
      );
    } else {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(cx, h * 0.58),
            width: w * 0.28,
            height: h * 0.055,
          ),
          Radius.circular(w * 0.03),
        ),
        Paint()..color = StudyBuddyColors.starlightSoft,
      );
    }

    // Little paws (raised when celebrating or encouraging)
    final pawY = (expression == CompanionExpression.celebrate ||
            expression == CompanionExpression.encourage)
        ? h * 0.61
        : h * 0.72;
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx - w * 0.20, pawY),
        width: w * 0.11,
        height: h * 0.12,
      ),
      orangeDarkPaint,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx + w * 0.20, pawY),
        width: w * 0.11,
        height: h * 0.12,
      ),
      orangeDarkPaint,
    );

    // Big fox ears
    void drawEar(double dir) {
      final ear = Path()
        ..moveTo(cx + dir * w * 0.07, h * 0.27)
        ..lineTo(cx + dir * w * 0.26, h * 0.11)
        ..quadraticBezierTo(
          cx + dir * w * 0.30,
          h * 0.28,
          cx + dir * w * 0.20,
          h * 0.38,
        )
        ..close();
      canvas.drawPath(ear, orangePaint);

      final inner = Path()
        ..moveTo(cx + dir * w * 0.11, h * 0.28)
        ..lineTo(cx + dir * w * 0.23, h * 0.16)
        ..lineTo(cx + dir * w * 0.20, h * 0.33)
        ..close();
      canvas.drawPath(inner, innerEarPaint);
    }

    drawEar(-1);
    drawEar(1);

    // Cute rounded head
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx, h * 0.41),
        width: w * 0.52,
        height: h * 0.40,
      ),
      orangePaint,
    );

    // Cream cheek fur puffs
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx - w * 0.12, h * 0.47),
        width: w * 0.28,
        height: h * 0.20,
      ),
      creamPaint,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx + w * 0.12, h * 0.47),
        width: w * 0.28,
        height: h * 0.20,
      ),
      creamPaint,
    );

    // Sprout on head (Stage 1+) or golden star badge (Stage 2+)
    final stemPaint = Paint()
      ..color = StudyBuddyColors.forestEmerald
      ..strokeWidth = w * 0.022
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(cx, h * 0.22),
      Offset(cx, h * 0.14),
      stemPaint,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx + w * 0.055, h * 0.14),
        width: w * 0.11,
        height: h * 0.06,
      ),
      Paint()..color = StudyBuddyColors.forestLeaf,
    );
    if (evolutionStage >= 2) {
      // Stage 2+: Double leaf sprout + Forest Detective mini magnifying glass
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(cx - w * 0.055, h * 0.15),
          width: w * 0.10,
          height: h * 0.055,
        ),
        Paint()..color = StudyBuddyColors.forestEmerald,
      );
      final glassCenter = Offset(cx - w * 0.24, h * 0.67);
      canvas.drawLine(
        glassCenter + Offset(w * 0.04, h * 0.04),
        glassCenter + Offset(w * 0.09, h * 0.10),
        Paint()
          ..color = StudyBuddyColors.barkBrown
          ..strokeWidth = w * 0.028
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawCircle(
        glassCenter,
        w * 0.065,
        Paint()..color = StudyBuddyColors.skySoft.withAlpha(220),
      );
      canvas.drawCircle(
        glassCenter,
        w * 0.065,
        Paint()
          ..color = StudyBuddyColors.starlightGold
          ..style = PaintingStyle.stroke
          ..strokeWidth = w * 0.022,
      );
    }
    if (evolutionStage >= 3) {
      // Stage 3: Glowing starlight tail sparkles!
      _drawStar(
        canvas,
        Offset(cx + w * 0.36, h * 0.45),
        w * 0.042,
        StudyBuddyColors.starlightGold,
      );
      _drawStar(
        canvas,
        Offset(cx + w * 0.42, h * 0.56),
        w * 0.032,
        Colors.white,
      );
    }

    // Little button nose
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx, h * 0.455),
        width: w * 0.065,
        height: h * 0.045,
      ),
      Paint()..color = StudyBuddyColors.barkDeep,
    );

    _paintFaceEyesAndMouth(
      canvas,
      size,
      eyeY: h * 0.39,
      eyeSpread: w * 0.115,
      mouthY: h * 0.495,
    );
  }

  void _paintMomoOwl(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cx = w * 0.5;

    final bodyPaint = Paint()..color = const Color(0xFF5A659B);
    final wingPaint = Paint()..color = const Color(0xFF444E80);
    final bellyPaint = Paint()..color = const Color(0xFFF9EFE0);
    final beakPaint = Paint()..color = StudyBuddyColors.starlightGold;

    // Cozy wings on sides
    final wingAngleOffset =
        expression == CompanionExpression.celebrate ? -h * 0.06 : 0.0;
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx - w * 0.27, h * 0.62 + wingAngleOffset),
        width: w * 0.20,
        height: h * 0.30,
      ),
      wingPaint,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx + w * 0.27, h * 0.62 + wingAngleOffset),
        width: w * 0.20,
        height: h * 0.30,
      ),
      wingPaint,
    );

    // Little owl feet
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx - w * 0.10, h * 0.87),
        width: w * 0.12,
        height: h * 0.065,
      ),
      beakPaint,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx + w * 0.10, h * 0.87),
        width: w * 0.12,
        height: h * 0.065,
      ),
      beakPaint,
    );

    // Plump oval owl body
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx, h * 0.57),
        width: w * 0.56,
        height: h * 0.62,
      ),
      bodyPaint,
    );

    // Ear feather tufts
    void drawTuft(double dir) {
      final tuft = Path()
        ..moveTo(cx + dir * w * 0.10, h * 0.28)
        ..lineTo(cx + dir * w * 0.25, h * 0.15)
        ..lineTo(cx + dir * w * 0.24, h * 0.33)
        ..close();
      canvas.drawPath(tuft, wingPaint);
    }

    drawTuft(-1);
    drawTuft(1);

    // Soft cream feathered belly with tiny V scallops
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx, h * 0.69),
        width: w * 0.36,
        height: h * 0.32,
      ),
      bellyPaint,
    );
    final featherPaint = Paint()
      ..color = const Color(0xFF9EA6CC)
      ..strokeWidth = w * 0.016
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    for (final offset in <Offset>[
      Offset(cx - w * 0.06, h * 0.66),
      Offset(cx + w * 0.06, h * 0.66),
      Offset(cx, h * 0.74),
    ]) {
      canvas.drawArc(
        Rect.fromCenter(center: offset, width: w * 0.08, height: h * 0.05),
        0.2,
        math.pi - 0.4,
        false,
        featherPaint,
      );
    }

    // Creamy eye-mask discs
    canvas.drawCircle(Offset(cx - w * 0.115, h * 0.42), w * 0.125, bellyPaint);
    canvas.drawCircle(Offset(cx + w * 0.115, h * 0.42), w * 0.125, bellyPaint);

    // Signature round golden glasses
    final glassesPaint = Paint()
      ..color = StudyBuddyColors.starlightGold
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.026;
    canvas.drawCircle(Offset(cx - w * 0.115, h * 0.42), w * 0.105, glassesPaint);
    canvas.drawCircle(Offset(cx + w * 0.115, h * 0.42), w * 0.105, glassesPaint);
    canvas.drawLine(
      Offset(cx - w * 0.01, h * 0.42),
      Offset(cx + w * 0.01, h * 0.42),
      glassesPaint,
    );

    // Stage 2+ mini scholar hat with golden tassel
    if (evolutionStage >= 2) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(cx, h * 0.24),
            width: w * 0.32,
            height: h * 0.055,
          ),
          const Radius.circular(6),
        ),
        Paint()..color = StudyBuddyColors.barkBrown,
      );
      canvas.drawLine(
        Offset(cx + w * 0.14, h * 0.24),
        Offset(cx + w * 0.16, h * 0.32),
        Paint()
          ..color = StudyBuddyColors.starlightGold
          ..strokeWidth = w * 0.02
          ..strokeCap = StrokeCap.round,
      );
    }

    // Equipped pet_gear scarf on Momo Owl's neck
    _paintEquippedPetGearScarf(
      canvas,
      size,
      neckY: h * 0.56,
      widthFactor: 0.40,
    );

    // Cute diamond beak
    final beak = Path()
      ..moveTo(cx, h * 0.45)
      ..lineTo(cx + w * 0.05, h * 0.49)
      ..lineTo(cx, h * 0.53)
      ..lineTo(cx - w * 0.05, h * 0.49)
      ..close();
    canvas.drawPath(beak, beakPaint);

    _paintFaceEyesAndMouth(
      canvas,
      size,
      eyeY: h * 0.42,
      eyeSpread: w * 0.115,
      mouthY: h * 0.555,
      drawMouth: expression == CompanionExpression.celebrate ||
          expression == CompanionExpression.happy,
    );
  }

  void _paintPaopaoDolphin(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cx = w * 0.5;

    final skyPaint = Paint()..color = const Color(0xFF56B7F5);
    final skyDeep = Paint()..color = const Color(0xFF338FCC);
    final bellyPaint = Paint()..color = const Color(0xFFF3FBFF);

    // Floating iridescent star bubble balanced above head
    final bubbleCenter = Offset(cx + w * 0.10, h * 0.16);
    canvas.drawCircle(
      bubbleCenter,
      w * 0.11,
      Paint()..color = StudyBuddyColors.skyBlue.withAlpha(80),
    );
    canvas.drawCircle(
      bubbleCenter,
      w * 0.11,
      Paint()
        ..color = Colors.white.withAlpha(200)
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.018,
    );
    _drawStar(
      canvas,
      bubbleCenter,
      w * 0.055,
      StudyBuddyColors.starlightGold,
    );

    // Curved dolphin tail on right
    final tail = Path()
      ..moveTo(cx + w * 0.18, h * 0.72)
      ..quadraticBezierTo(cx + w * 0.40, h * 0.72, cx + w * 0.42, h * 0.56)
      ..quadraticBezierTo(cx + w * 0.34, h * 0.62, cx + w * 0.28, h * 0.62)
      ..quadraticBezierTo(cx + w * 0.36, h * 0.76, cx + w * 0.44, h * 0.80)
      ..quadraticBezierTo(cx + w * 0.28, h * 0.82, cx + w * 0.15, h * 0.78)
      ..close();
    canvas.drawPath(tail, skyDeep);

    // Dorsal fin on top-left
    final dorsal = Path()
      ..moveTo(cx - w * 0.10, h * 0.30)
      ..quadraticBezierTo(cx - w * 0.25, h * 0.17, cx - w * 0.22, h * 0.35)
      ..close();
    canvas.drawPath(dorsal, skyDeep);

    // Chubby joyful dolphin body
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx, h * 0.58),
        width: w * 0.56,
        height: h * 0.54,
      ),
      skyPaint,
    );

    // Pearl white belly
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx, h * 0.66),
        width: w * 0.36,
        height: h * 0.32,
      ),
      bellyPaint,
    );

    // Cheerful side flippers
    final flipperY =
        expression == CompanionExpression.celebrate ? h * 0.56 : h * 0.66;
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx - w * 0.27, flipperY),
        width: w * 0.16,
        height: h * 0.10,
      ),
      skyDeep,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx + w * 0.25, flipperY),
        width: w * 0.16,
        height: h * 0.10,
      ),
      skyDeep,
    );

    // Cute rounded snout bump
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx, h * 0.54),
        width: w * 0.22,
        height: h * 0.11,
      ),
      bellyPaint,
    );

    // Small water sparkle bubble
    canvas.drawCircle(
      Offset(cx - w * 0.26, h * 0.28),
      w * 0.045,
      Paint()..color = StudyBuddyColors.skySoft,
    );

    // Stage 2+: Seashell sonic headphones on Paopao Dolphin
    if (evolutionStage >= 2) {
      canvas.drawArc(
        Rect.fromCenter(
          center: Offset(cx, h * 0.42),
          width: w * 0.48,
          height: h * 0.36,
        ),
        math.pi + 0.1,
        math.pi - 0.2,
        false,
        Paint()
          ..color = StudyBuddyColors.starlightGold
          ..style = PaintingStyle.stroke
          ..strokeWidth = w * 0.026,
      );
      canvas.drawCircle(
        Offset(cx - w * 0.25, h * 0.46),
        w * 0.06,
        Paint()..color = StudyBuddyColors.warmCoral,
      );
      canvas.drawCircle(
        Offset(cx + w * 0.25, h * 0.46),
        w * 0.06,
        Paint()..color = StudyBuddyColors.warmCoral,
      );
    }

    // Equipped pet_gear scarf on Paopao Dolphin
    _paintEquippedPetGearScarf(
      canvas,
      size,
      neckY: h * 0.62,
      widthFactor: 0.42,
    );

    _paintFaceEyesAndMouth(
      canvas,
      size,
      eyeY: h * 0.46,
      eyeSpread: w * 0.125,
      mouthY: h * 0.545,
    );
  }

  void _paintPineconeKing(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cx = w * 0.5;

    final conePaint = Paint()..color = const Color(0xFF9C6644);
    final scalePaint = Paint()..color = const Color(0xFF7F4F24);

    // Round cheerful pinecone body
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx, h * 0.58),
        width: w * 0.58,
        height: h * 0.60,
      ),
      conePaint,
    );

    // Layered pinecone scales
    for (final y in <double>[0.66, 0.76]) {
      for (final dx in <double>[-0.14, 0.0, 0.14]) {
        canvas.drawArc(
          Rect.fromCenter(
            center: Offset(cx + w * dx, h * y),
            width: w * 0.16,
            height: h * 0.10,
          ),
          0,
          math.pi,
          false,
          Paint()
            ..color = scalePaint.color
            ..style = PaintingStyle.stroke
            ..strokeWidth = w * 0.025,
        );
      }
    }

    // Tiny oak-leaf golden crown
    final crown = Path()
      ..moveTo(cx - w * 0.16, h * 0.30)
      ..lineTo(cx - w * 0.12, h * 0.16)
      ..lineTo(cx - w * 0.04, h * 0.24)
      ..lineTo(cx, h * 0.13)
      ..lineTo(cx + w * 0.04, h * 0.24)
      ..lineTo(cx + w * 0.12, h * 0.16)
      ..lineTo(cx + w * 0.16, h * 0.30)
      ..close();
    canvas.drawPath(crown, Paint()..color = StudyBuddyColors.starlightGold);

    // Little oak leaf tucked on crown
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx + w * 0.16, h * 0.23),
        width: w * 0.12,
        height: h * 0.07,
      ),
      Paint()..color = StudyBuddyColors.forestLeaf,
    );

    _paintFaceEyesAndMouth(
      canvas,
      size,
      eyeY: h * 0.48,
      eyeSpread: w * 0.11,
      mouthY: h * 0.57,
    );
  }

  void _paintFaceEyesAndMouth(
    Canvas canvas,
    Size size, {
    required double eyeY,
    required double eyeSpread,
    required double mouthY,
    bool drawMouth = true,
  }) {
    final w = size.width;
    final h = size.height;
    final cx = w * 0.5;

    final inkPaint = Paint()..color = StudyBuddyColors.inkPrimary;
    final strokeInk = Paint()
      ..color = StudyBuddyColors.inkPrimary
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.026
      ..strokeCap = StrokeCap.round;

    // Rosy cheeks
    final cheekPaint = Paint()
      ..color = StudyBuddyColors.warmCoral.withAlpha(95);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx - eyeSpread - w * 0.04, eyeY + h * 0.065),
        width: w * 0.085,
        height: h * 0.048,
      ),
      cheekPaint,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx + eyeSpread + w * 0.04, eyeY + h * 0.065),
        width: w * 0.085,
        height: h * 0.048,
      ),
      cheekPaint,
    );

    final leftEye = Offset(cx - eyeSpread, eyeY);
    final rightEye = Offset(cx + eyeSpread, eyeY);

    switch (expression) {
      case CompanionExpression.happy:
      case CompanionExpression.encourage:
        // Cheerful smiling crescent eyes ^ ^
        for (final eye in <Offset>[leftEye, rightEye]) {
          canvas.drawArc(
            Rect.fromCenter(center: eye, width: w * 0.09, height: h * 0.07),
            math.pi + 0.25,
            math.pi - 0.5,
            false,
            strokeInk,
          );
        }
      case CompanionExpression.celebrate:
        // Sparkling star eyes
        _drawStar(canvas, leftEye, w * 0.052, StudyBuddyColors.starlightDeep);
        _drawStar(canvas, rightEye, w * 0.052, StudyBuddyColors.starlightDeep);
      case CompanionExpression.restStretch:
        // Cozy relaxed downward closed eyes
        for (final eye in <Offset>[leftEye, rightEye]) {
          canvas.drawArc(
            Rect.fromCenter(center: eye, width: w * 0.085, height: h * 0.055),
            0.25,
            math.pi - 0.5,
            false,
            strokeInk,
          );
        }
      case CompanionExpression.thinking:
        // Eyes glancing thoughtfully upward-right
        for (final eye in <Offset>[leftEye, rightEye]) {
          canvas.drawCircle(eye, w * 0.042, inkPaint);
          canvas.drawCircle(
            eye + Offset(w * 0.014, -h * 0.012),
            w * 0.015,
            Paint()..color = Colors.white,
          );
        }
      case CompanionExpression.curious:
      case CompanionExpression.idle:
        // Bright big picture-book eyes with double catchlight
        for (final eye in <Offset>[leftEye, rightEye]) {
          canvas.drawCircle(eye, w * 0.044, inkPaint);
          canvas.drawCircle(
            eye + Offset(-w * 0.013, -h * 0.013),
            w * 0.016,
            Paint()..color = Colors.white,
          );
          canvas.drawCircle(
            eye + Offset(w * 0.013, h * 0.012),
            w * 0.008,
            Paint()..color = Colors.white,
          );
        }
    }

    if (!drawMouth) {
      return;
    }

    switch (expression) {
      case CompanionExpression.curious:
        canvas.drawCircle(
          Offset(cx, mouthY + h * 0.01),
          w * 0.025,
          strokeInk,
        );
      case CompanionExpression.thinking:
        canvas.drawLine(
          Offset(cx - w * 0.03, mouthY + h * 0.01),
          Offset(cx + w * 0.035, mouthY),
          strokeInk,
        );
      case CompanionExpression.celebrate:
        final openSmile = Rect.fromCenter(
          center: Offset(cx, mouthY),
          width: w * 0.12,
          height: h * 0.085,
        );
        canvas.drawArc(
          openSmile,
          0.1,
          math.pi - 0.2,
          true,
          Paint()..color = StudyBuddyColors.warmCoral,
        );
        canvas.drawArc(openSmile, 0.1, math.pi - 0.2, false, strokeInk);
      case CompanionExpression.idle:
      case CompanionExpression.happy:
      case CompanionExpression.encourage:
      case CompanionExpression.restStretch:
        canvas.drawArc(
          Rect.fromCenter(
            center: Offset(cx, mouthY - h * 0.015),
            width: w * 0.10,
            height: h * 0.065,
          ),
          0.25,
          math.pi - 0.5,
          false,
          strokeInk,
        );
    }
  }

  void _paintExpressionAccents(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    switch (expression) {
      case CompanionExpression.celebrate:
        _drawStar(
          canvas,
          Offset(w * 0.16, h * 0.18),
          w * 0.06,
          StudyBuddyColors.starlightGold,
        );
        _drawStar(
          canvas,
          Offset(w * 0.85, h * 0.20),
          w * 0.055,
          StudyBuddyColors.warmCoral,
        );
        _drawStar(
          canvas,
          Offset(w * 0.86, h * 0.42),
          w * 0.04,
          StudyBuddyColors.skyBlue,
        );
      case CompanionExpression.encourage:
        _drawHeart(
          canvas,
          Offset(w * 0.82, h * 0.22),
          w * 0.075,
          StudyBuddyColors.warmCoral,
        );
      case CompanionExpression.thinking:
        final dotPaint = Paint()..color = StudyBuddyColors.starlightGold;
        canvas.drawCircle(Offset(w * 0.78, h * 0.26), w * 0.025, dotPaint);
        canvas.drawCircle(Offset(w * 0.85, h * 0.19), w * 0.04, dotPaint);
      case CompanionExpression.curious:
        _drawStar(
          canvas,
          Offset(w * 0.83, h * 0.22),
          w * 0.045,
          StudyBuddyColors.skyBlue,
        );
      case CompanionExpression.happy:
        _drawStar(
          canvas,
          Offset(w * 0.84, h * 0.24),
          w * 0.045,
          StudyBuddyColors.starlightGold,
        );
      case CompanionExpression.restStretch:
        canvas.drawCircle(
          Offset(w * 0.82, h * 0.22),
          w * 0.055,
          Paint()..color = StudyBuddyColors.starlightSoft,
        );
      case CompanionExpression.idle:
        break;
    }
  }

  void _drawStar(Canvas canvas, Offset center, double radius, Color color) {
    final path = Path();
    const points = 5;
    for (var i = 0; i < points * 2; i++) {
      final r = i.isEven ? radius : radius * 0.48;
      final angle = -math.pi / 2 + (i * math.pi / points);
      final x = center.dx + math.cos(angle) * r;
      final y = center.dy + math.sin(angle) * r;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    path.close();
    canvas.drawPath(path, Paint()..color = color);
  }

  void _drawHeart(Canvas canvas, Offset center, double size, Color color) {
    final path = Path()
      ..moveTo(center.dx, center.dy + size * 0.45)
      ..cubicTo(
        center.dx - size * 0.85,
        center.dy - size * 0.05,
        center.dx - size * 0.55,
        center.dy - size * 0.78,
        center.dx,
        center.dy - size * 0.25,
      )
      ..cubicTo(
        center.dx + size * 0.55,
        center.dy - size * 0.78,
        center.dx + size * 0.85,
        center.dy - size * 0.05,
        center.dx,
        center.dy + size * 0.45,
      )
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _CompanionPainter oldDelegate) {
    return oldDelegate.companionId != companionId ||
        oldDelegate.expression != expression ||
        oldDelegate.evolutionStage != evolutionStage ||
        oldDelegate.equippedPetGearId != equippedPetGearId;
  }
}
