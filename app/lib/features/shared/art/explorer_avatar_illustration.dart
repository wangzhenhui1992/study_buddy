import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/study_buddy_theme.dart';

/// Metadata for selectable zero-account child explorer portraits.
class ExplorerAvatarOption {
  const ExplorerAvatarOption({
    required this.avatarId,
    required this.label,
    required this.accentColor,
  });

  final String avatarId;
  final String label;
  final Color accentColor;
}

const List<ExplorerAvatarOption> kExplorerAvatarOptions =
    <ExplorerAvatarOption>[
  ExplorerAvatarOption(
    avatarId: 'avatar_leaf',
    label: '森林小芽',
    accentColor: StudyBuddyColors.forestLeaf,
  ),
  ExplorerAvatarOption(
    avatarId: 'avatar_star',
    label: '星光画家',
    accentColor: StudyBuddyColors.starlightGold,
  ),
  ExplorerAvatarOption(
    avatarId: 'avatar_cloud',
    label: '晴空船长',
    accentColor: StudyBuddyColors.skyBlue,
  ),
  ExplorerAvatarOption(
    avatarId: 'avatar_acorn',
    label: '橡果队长',
    accentColor: StudyBuddyColors.warmCoral,
  ),
];

/// Warm picture-book child explorer portrait rendered via CustomPainter with
/// live layered visual overlays for equipped hero slots:
/// - `backpack` (e.g. `rew.equip.pinecone_pack`)
/// - `cloak` (e.g. `rew.equip.leaf_cloak`)
/// - `outfit` (e.g. `rew.outfit.star_explorer_hat`)
/// - `head` (e.g. `rew.equip.star_headband`)
/// - `weapon_tool` (e.g. `rew.equip.star_calc_wand`)
class ExplorerAvatarIllustration extends StatelessWidget {
  const ExplorerAvatarIllustration({
    super.key,
    required this.avatarId,
    this.size = 64,
    this.equippedSlots = const <String, String>{},
  });

  final String avatarId;
  final double size;

  /// Active equipped hero reward IDs keyed by slot (`head`, `cloak`,
  /// `weapon_tool`, `backpack`, `outfit`).
  final Map<String, String> equippedSlots;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _ExplorerAvatarPainter(
          avatarId: avatarId,
          equippedSlots: equippedSlots,
        ),
      ),
    );
  }
}

class _ExplorerAvatarPainter extends CustomPainter {
  const _ExplorerAvatarPainter({
    required this.avatarId,
    required this.equippedSlots,
  });

  final String avatarId;
  final Map<String, String> equippedSlots;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cx = w * 0.5;

    final hasHead = equippedSlots.containsKey('head');
    final hasCloak = equippedSlots.containsKey('cloak');
    final hasWeapon = equippedSlots.containsKey('weapon_tool');
    final hasBackpack = equippedSlots.containsKey('backpack');
    final hasOutfit = equippedSlots.containsKey('outfit');

    final Color bgColor;
    Color hatColor;
    final Color shirtColor;
    final Color hairColor;

    switch (avatarId) {
      case 'avatar_star':
        bgColor = StudyBuddyColors.starlightSoft;
        hatColor = StudyBuddyColors.warmCoral;
        shirtColor = StudyBuddyColors.lavenderSoft;
        hairColor = const Color(0xFF4B382D);
      case 'avatar_cloud':
        bgColor = StudyBuddyColors.skySoft;
        hatColor = StudyBuddyColors.skyDeep;
        shirtColor = StudyBuddyColors.skyBlue;
        hairColor = const Color(0xFF3E3430);
      case 'avatar_acorn':
        bgColor = StudyBuddyColors.coralSoft;
        hatColor = StudyBuddyColors.barkBrown;
        shirtColor = StudyBuddyColors.warmCoral;
        hairColor = const Color(0xFF5A3B28);
      case 'avatar_leaf':
      default:
        bgColor = StudyBuddyColors.forestSoft;
        hatColor = StudyBuddyColors.forestEmerald;
        shirtColor = StudyBuddyColors.forestLeaf;
        hairColor = const Color(0xFF43322A);
    }

    if (hasOutfit) {
      hatColor = StudyBuddyColors.forestEmerald;
    }

    // Circular badge backdrop
    canvas.save();
    final clipPath = Path()
      ..addOval(Rect.fromCircle(center: Offset(cx, h * 0.5), radius: w * 0.48));
    canvas.clipPath(clipPath);
    canvas.drawRect(Offset.zero & size, Paint()..color = bgColor);

    // Layer 1 (Back): Pinecone Explorer Backpack (`backpack`)
    if (hasBackpack) {
      final packPaint = Paint()..color = const Color(0xFFA06438);
      final packRim = Paint()..color = StudyBuddyColors.barkDeep;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(cx - w * 0.25, h * 0.80),
            width: w * 0.24,
            height: h * 0.30,
          ),
          Radius.circular(w * 0.08),
        ),
        packPaint,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(cx + w * 0.25, h * 0.80),
            width: w * 0.24,
            height: h * 0.30,
          ),
          Radius.circular(w * 0.08),
        ),
        packPaint,
      );
      canvas.drawCircle(
        Offset(cx - w * 0.28, h * 0.74),
        w * 0.035,
        packRim,
      );
    }

    // Layer 2: Green Leaf Cloak (`cloak`) behind shoulders
    if (hasCloak) {
      final cloakPath = Path()
        ..moveTo(cx - w * 0.22, h * 0.72)
        ..quadraticBezierTo(cx - w * 0.42, h * 0.86, cx - w * 0.36, h * 1.02)
        ..lineTo(cx + w * 0.36, h * 1.02)
        ..quadraticBezierTo(cx + w * 0.42, h * 0.86, cx + w * 0.22, h * 0.72)
        ..close();
      canvas.drawPath(cloakPath, Paint()..color = StudyBuddyColors.forestEmerald);
      canvas.drawPath(
        cloakPath,
        Paint()
          ..color = StudyBuddyColors.forestLeaf
          ..style = PaintingStyle.stroke
          ..strokeWidth = w * 0.025,
      );
    }

    // Shoulders / Explorer tunic
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx, h * 0.96),
        width: w * 0.66,
        height: h * 0.45,
      ),
      Paint()..color = shirtColor,
    );

    // Backpack shoulder straps on front of tunic
    if (hasBackpack) {
      final strapPaint = Paint()
        ..color = StudyBuddyColors.barkBrown
        ..strokeWidth = w * 0.055
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(
        Offset(cx - w * 0.16, h * 0.76),
        Offset(cx - w * 0.18, h * 0.98),
        strapPaint,
      );
      canvas.drawLine(
        Offset(cx + w * 0.16, h * 0.76),
        Offset(cx + w * 0.18, h * 0.98),
        strapPaint,
      );
    }

    // Warm scarf collar (or leaf cloak collar clasp)
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx, h * 0.78),
        width: w * 0.34,
        height: h * 0.14,
      ),
      Paint()
        ..color =
            hasCloak ? StudyBuddyColors.forestLeaf : StudyBuddyColors.starlightSoft,
    );
    if (hasCloak) {
      _drawStar(
        canvas,
        Offset(cx, h * 0.79),
        w * 0.048,
        StudyBuddyColors.starlightGold,
      );
    }

    // Hair back
    canvas.drawCircle(
      Offset(cx, h * 0.49),
      w * 0.27,
      Paint()..color = hairColor,
    );

    // Friendly round face
    canvas.drawCircle(
      Offset(cx, h * 0.53),
      w * 0.235,
      Paint()..color = const Color(0xFFFFDFC4),
    );

    // Bangs
    canvas.drawArc(
      Rect.fromCenter(
        center: Offset(cx, h * 0.47),
        width: w * 0.48,
        height: h * 0.33,
      ),
      math.pi,
      math.pi,
      true,
      Paint()..color = hairColor,
    );

    // Explorer hat / beret (upgraded to Star Explorer Hat when `outfit` equipped)
    canvas.drawArc(
      Rect.fromCenter(
        center: Offset(cx, h * 0.37),
        width: w * 0.54,
        height: h * 0.34,
      ),
      math.pi,
      math.pi,
      true,
      Paint()..color = hatColor,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(cx, h * 0.37),
          width: w * (hasOutfit ? 0.66 : 0.58),
          height: h * 0.08,
        ),
        const Radius.circular(8),
      ),
      Paint()
        ..color = hasOutfit ? StudyBuddyColors.starlightGold : hatColor,
    );

    // Hat emblem (star crest when outfit equipped, warm gold dot otherwise)
    if (hasOutfit) {
      _drawStar(
        canvas,
        Offset(cx, h * 0.27),
        w * 0.075,
        StudyBuddyColors.starlightGold,
      );
    } else {
      canvas.drawCircle(
        Offset(cx, h * 0.27),
        w * 0.055,
        Paint()..color = StudyBuddyColors.starlightGold,
      );
    }

    // Layer 3: Starlight Headband (`head` slot: twin glowing plush stars!)
    if (hasHead) {
      canvas.drawArc(
        Rect.fromCenter(
          center: Offset(cx, h * 0.36),
          width: w * 0.50,
          height: h * 0.32,
        ),
        math.pi + 0.15,
        math.pi - 0.30,
        false,
        Paint()
          ..color = StudyBuddyColors.starlightGold
          ..style = PaintingStyle.stroke
          ..strokeWidth = w * 0.04,
      );
      // Twin springy star stems
      final stemPaint = Paint()
        ..color = StudyBuddyColors.starlightDeep
        ..strokeWidth = w * 0.025
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(
        Offset(cx - w * 0.15, h * 0.23),
        Offset(cx - w * 0.22, h * 0.13),
        stemPaint,
      );
      canvas.drawLine(
        Offset(cx + w * 0.15, h * 0.23),
        Offset(cx + w * 0.22, h * 0.13),
        stemPaint,
      );
      _drawStar(
        canvas,
        Offset(cx - w * 0.22, h * 0.13),
        w * 0.075,
        StudyBuddyColors.starlightGold,
      );
      _drawStar(
        canvas,
        Offset(cx + w * 0.22, h * 0.13),
        w * 0.075,
        StudyBuddyColors.starlightGold,
      );
    }

    // Eyes & rosy cheeks
    final ink = Paint()..color = StudyBuddyColors.inkPrimary;
    canvas.drawCircle(Offset(cx - w * 0.085, h * 0.54), w * 0.028, ink);
    canvas.drawCircle(Offset(cx + w * 0.085, h * 0.54), w * 0.028, ink);

    final blush = Paint()..color = StudyBuddyColors.warmCoral.withAlpha(90);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx - w * 0.14, h * 0.59),
        width: w * 0.08,
        height: h * 0.045,
      ),
      blush,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx + w * 0.14, h * 0.59),
        width: w * 0.08,
        height: h * 0.045,
      ),
      blush,
    );

    // Warm smile
    canvas.drawArc(
      Rect.fromCenter(
        center: Offset(cx, h * 0.59),
        width: w * 0.13,
        height: h * 0.08,
      ),
      0.2,
      math.pi - 0.4,
      false,
      Paint()
        ..color = StudyBuddyColors.inkPrimary
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.028
        ..strokeCap = StrokeCap.round,
    );

    // Layer 4 (Front): Starlight Calculation Wand (`weapon_tool`)
    if (hasWeapon) {
      final wandStart = Offset(cx + w * 0.24, h * 0.90);
      final wandTip = Offset(cx + w * 0.36, h * 0.46);
      canvas.drawLine(
        wandStart,
        wandTip,
        Paint()
          ..color = StudyBuddyColors.barkBrown
          ..strokeWidth = w * 0.048
          ..strokeCap = StrokeCap.round,
      );
      // Colorful mini counting beads on the wand shaft
      canvas.drawCircle(
        Offset.lerp(wandStart, wandTip, 0.45)!,
        w * 0.032,
        Paint()..color = StudyBuddyColors.warmCoral,
      );
      canvas.drawCircle(
        Offset.lerp(wandStart, wandTip, 0.65)!,
        w * 0.032,
        Paint()..color = StudyBuddyColors.skyBlue,
      );
      // Glowing starlight aura & golden star tip
      canvas.drawCircle(
        wandTip,
        w * 0.11,
        Paint()..color = StudyBuddyColors.starlightSoft.withAlpha(170),
      );
      _drawStar(
        canvas,
        wandTip,
        w * 0.095,
        StudyBuddyColors.starlightGold,
      );
    }

    canvas.restore();

    // Soft circular outline (golden ring when any equipment is worn)
    canvas.drawCircle(
      Offset(cx, h * 0.5),
      w * 0.47,
      Paint()
        ..color = equippedSlots.isNotEmpty
            ? StudyBuddyColors.starlightGold
            : StudyBuddyColors.outlineWarm
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );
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

  @override
  bool shouldRepaint(covariant _ExplorerAvatarPainter oldDelegate) =>
      oldDelegate.avatarId != avatarId ||
      !_equipMapEquals(oldDelegate.equippedSlots, equippedSlots);
}

bool _equipMapEquals(Map<String, String> a, Map<String, String> b) {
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
