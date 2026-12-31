import 'package:material_ui/material_ui.dart';

/// Measure the same typeface and text scaling as the visible answer. Only
/// layouts tied to scene coordinates or connecting lines need a fixed extent.
Size interactionLabelSize(
  BuildContext context,
  String label,
  TextStyle style, {
  double maxWidth = double.infinity,
}) {
  final painter = TextPainter(
    text: TextSpan(
      text: label,
      style: DefaultTextStyle.of(context).style.merge(style),
    ),
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
    locale: Localizations.maybeLocaleOf(context),
  );
  try {
    painter.layout(maxWidth: maxWidth);
    return painter.size;
  } finally {
    painter.dispose();
  }
}
