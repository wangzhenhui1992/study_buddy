import 'package:material_ui/material_ui.dart';

import 'study_buddy_theme.dart';

/// Displays child-friendly Chinese text with optional Grade 1-2 pinyin line above.
class PinyinTextDisplay extends StatelessWidget {
  const PinyinTextDisplay({
    super.key,
    required this.text,
    this.pinyinText,
    this.showPinyin = true,
    this.textStyle,
    this.pinyinStyle,
    this.textAlign = TextAlign.start,
  });

  final String text;
  final String? pinyinText;
  final bool showPinyin;
  final TextStyle? textStyle;
  final TextStyle? pinyinStyle;
  final TextAlign textAlign;

  @override
  Widget build(BuildContext context) {
    final hasPinyin =
        showPinyin && pinyinText != null && pinyinText!.trim().isNotEmpty;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: textAlign == TextAlign.center
          ? CrossAxisAlignment.center
          : CrossAxisAlignment.start,
      children: <Widget>[
        if (hasPinyin) ...<Widget>[
          Text(
            pinyinText!,
            textAlign: textAlign,
            style: pinyinStyle ??
                const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: StudyBuddyColors.forestEmerald,
                  height: 1.35,
                  letterSpacing: 0.4,
                ),
          ),
          const SizedBox(height: 4),
        ],
        Text(
          text,
          textAlign: textAlign,
          style: textStyle ??
              const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: StudyBuddyColors.inkPrimary,
                height: 1.35,
              ),
        ),
      ],
    );
  }
}
