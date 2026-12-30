import 'package:material_ui/material_ui.dart';

import 'study_buddy_theme.dart';
import 'tactile_game_button.dart';

/// Kid-safe >= 56dp speaker button for offline voice playback & slow replay.
class VoiceSpeakerButton extends StatelessWidget {
  const VoiceSpeakerButton({
    super.key,
    required this.onPressed,
    this.label,
    this.isActive = false,
    this.size = StudyBuddyColors.minButtonHeight,
    this.backgroundColor = StudyBuddyColors.skyBlue,
    this.shadowColor = StudyBuddyColors.skyDeep,
    this.foregroundColor = Colors.white,
  });

  final VoidCallback onPressed;
  final String? label;
  final bool isActive;
  final double size;
  final Color backgroundColor;
  final Color shadowColor;
  final Color foregroundColor;

  @override
  Widget build(BuildContext context) {
    final bg = isActive ? StudyBuddyColors.starlightGold : backgroundColor;
    final shadow = isActive ? StudyBuddyColors.starlightDeep : shadowColor;
    final fg = isActive ? StudyBuddyColors.inkPrimary : foregroundColor;

    return TactileGameButton(
      onPressed: onPressed,
      backgroundColor: bg,
      shadowColor: shadow,
      foregroundColor: fg,
      minHeight: size,
      minWidth: size,
      borderRadius: label == null ? size / 2 : 20,
      padding: label == null
          ? const EdgeInsets.all(10)
          : const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      semanticLabel: label ?? '朗读语音',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(
            isActive ? Icons.volume_up_rounded : Icons.campaign_rounded,
            size: 26,
          ),
          if (label != null) ...<Widget>[
            const SizedBox(width: 8),
            Text(label!),
          ],
        ],
      ),
    );
  }
}
