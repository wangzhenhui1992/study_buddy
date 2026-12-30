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

/// Warm picture-book child explorer portrait rendered via CustomPainter.
class ExplorerAvatarIllustration extends StatelessWidget {
  const ExplorerAvatarIllustration({
    super.key,
    required this.avatarId,
    this.size = 64,
  });

  final String avatarId;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _ExplorerAvatarPainter(avatarId: avatarId),
      ),
    );
  }
}

class _ExplorerAvatarPainter extends CustomPainter {
  const _ExplorerAvatarPainter({required this.avatarId});

  final String avatarId;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cx = w * 0.5;

    final Color bgColor;
    final Color hatColor;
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

    // Circular badge backdrop
    canvas.save();
    final clipPath = Path()
      ..addOval(Rect.fromCircle(center: Offset(cx, h * 0.5), radius: w * 0.48));
    canvas.clipPath(clipPath);
    canvas.drawRect(Offset.zero & size, Paint()..color = bgColor);

    // Shoulders / Explorer tunic
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx, h * 0.96),
        width: w * 0.68,
        height: h * 0.46,
      ),
      Paint()..color = shirtColor,
    );
    // Warm scarf collar
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx, h * 0.78),
        width: w * 0.34,
        height: h * 0.14,
      ),
      Paint()..color = StudyBuddyColors.starlightSoft,
    );

    // Hair back
    canvas.drawCircle(
      Offset(cx, h * 0.48),
      w * 0.28,
      Paint()..color = hairColor,
    );

    // Friendly round face
    canvas.drawCircle(
      Offset(cx, h * 0.52),
      w * 0.24,
      Paint()..color = const Color(0xFFFFDFC4),
    );

    // Bangs
    canvas.drawArc(
      Rect.fromCenter(
        center: Offset(cx, h * 0.46),
        width: w * 0.50,
        height: h * 0.34,
      ),
      math.pi,
      math.pi,
      true,
      Paint()..color = hairColor,
    );

    // Explorer hat / beret
    canvas.drawArc(
      Rect.fromCenter(
        center: Offset(cx, h * 0.36),
        width: w * 0.56,
        height: h * 0.36,
      ),
      math.pi,
      math.pi,
      true,
      Paint()..color = hatColor,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(cx, h * 0.36),
          width: w * 0.60,
          height: h * 0.08,
        ),
        const Radius.circular(8),
      ),
      Paint()..color = hatColor,
    );

    // Hat emblem (leaf / star / cloud / acorn)
    canvas.drawCircle(
      Offset(cx, h * 0.26),
      w * 0.06,
      Paint()..color = StudyBuddyColors.starlightGold,
    );

    // Eyes & rosy cheeks
    final ink = Paint()..color = StudyBuddyColors.inkPrimary;
    canvas.drawCircle(Offset(cx - w * 0.085, h * 0.53), w * 0.028, ink);
    canvas.drawCircle(Offset(cx + w * 0.085, h * 0.53), w * 0.028, ink);

    final blush = Paint()..color = StudyBuddyColors.warmCoral.withAlpha(90);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx - w * 0.14, h * 0.58),
        width: w * 0.08,
        height: h * 0.045,
      ),
      blush,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx + w * 0.14, h * 0.58),
        width: w * 0.08,
        height: h * 0.045,
      ),
      blush,
    );

    // Warm smile
    canvas.drawArc(
      Rect.fromCenter(
        center: Offset(cx, h * 0.58),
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

    canvas.restore();

    // Soft circular outline
    canvas.drawCircle(
      Offset(cx, h * 0.5),
      w * 0.47,
      Paint()
        ..color = StudyBuddyColors.outlineWarm
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );
  }

  @override
  bool shouldRepaint(covariant _ExplorerAvatarPainter oldDelegate) =>
      oldDelegate.avatarId != avatarId;
}
