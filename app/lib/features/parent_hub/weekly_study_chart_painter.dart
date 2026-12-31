import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../domain/parent/learning_report_aggregator.dart';
import '../shared/theme/theme.dart';

/// Pure Flutter [CustomPainter] rendering trailing 7-day study minutes as warm
/// rounded vertical bars overlaid with an average accuracy percentage curve.
///
/// Zero third-party chart packages, 100% offline, deterministic layout.
class WeeklyStudyChartPainter extends CustomPainter {
  const WeeklyStudyChartPainter({
    required this.days,
  });

  final List<DailyStudyMetric> days;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0 || days.isEmpty) {
      return;
    }

    const leftPadding = 40.0;
    const rightPadding = 40.0;
    const topPadding = 24.0;
    const bottomPadding = 30.0;

    final chartRect = Rect.fromLTRB(
      leftPadding,
      topPadding,
      math.max(leftPadding + 20, size.width - rightPadding),
      math.max(topPadding + 20, size.height - bottomPadding),
    );

    final maxObservedMinutes = days.fold<int>(
      0,
      (prev, item) => math.max(prev, item.displayMinutes),
    );
    final maxMinutesScale = math.max(
      20,
      ((maxObservedMinutes + 9) ~/ 10) * 10,
    );

    // 1. Horizontal gridlines & left (minutes) / right (accuracy %) axis ticks
    final gridPaint = Paint()
      ..color = StudyBuddyColors.outlineWarm.withAlpha(140)
      ..strokeWidth = 1.0;

    const tickSteps = 4;
    for (var i = 0; i <= tickSteps; i++) {
      final t = i / tickSteps;
      final y = chartRect.bottom - chartRect.height * t;
      canvas.drawLine(
        Offset(chartRect.left, y),
        Offset(chartRect.right, y),
        gridPaint,
      );

      final minVal = (maxMinutesScale * t).round();
      _paintText(
        canvas,
        text: '${minVal}m',
        offset: Offset(4, y - 7),
        maxWidth: leftPadding - 8,
        align: TextAlign.right,
        style: const TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          color: StudyBuddyColors.inkSecondary,
        ),
      );

      final pctVal = (100 * t).round();
      _paintText(
        canvas,
        text: '$pctVal%',
        offset: Offset(chartRect.right + 4, y - 7),
        maxWidth: rightPadding - 6,
        align: TextAlign.left,
        style: const TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          color: StudyBuddyColors.starlightDeep,
        ),
      );
    }

    // 2. Vertical bars (daily study minutes) & X-axis date labels
    final slotWidth = chartRect.width / days.length;
    final barWidth = math.min(34.0, math.max(12.0, slotWidth * 0.44));
    final activeCurvePoints = <Offset>[];

    for (var i = 0; i < days.length; i++) {
      final day = days[i];
      final centerX = chartRect.left + slotWidth * (i + 0.5);

      // Subtle background bar track
      final trackRect = RRect.fromRectAndCorners(
        Rect.fromLTRB(
          centerX - barWidth / 2,
          chartRect.top,
          centerX + barWidth / 2,
          chartRect.bottom,
        ),
        topLeft: const Radius.circular(8),
        topRight: const Radius.circular(8),
      );
      canvas.drawRRect(
        trackRect,
        Paint()..color = StudyBuddyColors.softParchment.withAlpha(115),
      );

      if (day.displayMinutes > 0) {
        final ratio = (day.displayMinutes / maxMinutesScale).clamp(0.0, 1.0);
        final barHeight = math.max(6.0, chartRect.height * ratio);
        final barTop = chartRect.bottom - barHeight;
        final barRect = RRect.fromRectAndCorners(
          Rect.fromLTRB(
            centerX - barWidth / 2,
            barTop,
            centerX + barWidth / 2,
            chartRect.bottom,
          ),
          topLeft: const Radius.circular(8),
          topRight: const Radius.circular(8),
        );
        canvas.drawRRect(
          barRect,
          Paint()
            ..shader = const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: <Color>[
                StudyBuddyColors.forestLeaf,
                StudyBuddyColors.forestEmerald,
              ],
            ).createShader(barRect.outerRect),
        );

        _paintText(
          canvas,
          text: '${day.displayMinutes}分',
          offset: Offset(centerX - slotWidth / 2, math.max(2, barTop - 16)),
          maxWidth: slotWidth,
          align: TextAlign.center,
          style: const TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w800,
            color: StudyBuddyColors.forestDeep,
          ),
        );
      }

      if (day.hasActivity) {
        final rate = day.averageCorrectRate.clamp(0.0, 1.0);
        final pointY = chartRect.bottom - chartRect.height * rate;
        activeCurvePoints.add(Offset(centerX, pointY));
      }

      // X-axis label (`MM-DD`)
      final shortDate = day.dateKey.length >= 10
          ? day.dateKey.substring(5)
          : day.dateKey;
      _paintText(
        canvas,
        text: shortDate,
        offset: Offset(centerX - slotWidth / 2, chartRect.bottom + 8),
        maxWidth: slotWidth,
        align: TextAlign.center,
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: StudyBuddyColors.inkSecondary,
        ),
      );
    }

    // 3. Smooth accuracy curve + golden markers for days with study sessions
    if (activeCurvePoints.length >= 2) {
      final path = Path()
        ..moveTo(activeCurvePoints.first.dx, activeCurvePoints.first.dy);
      for (var i = 1; i < activeCurvePoints.length; i++) {
        final prev = activeCurvePoints[i - 1];
        final curr = activeCurvePoints[i];
        final midX = (prev.dx + curr.dx) / 2;
        path.cubicTo(midX, prev.dy, midX, curr.dy, curr.dx, curr.dy);
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = StudyBuddyColors.starlightGold
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.0
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }

    for (final pt in activeCurvePoints) {
      canvas.drawCircle(
        pt,
        6.2,
        Paint()..color = StudyBuddyColors.warmPaper,
      );
      canvas.drawCircle(
        pt,
        4.4,
        Paint()..color = StudyBuddyColors.warmCoral,
      );
    }
  }

  void _paintText(
    Canvas canvas, {
    required String text,
    required Offset offset,
    required double maxWidth,
    required TextAlign align,
    required TextStyle style,
  }) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textAlign: align,
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout(minWidth: maxWidth, maxWidth: maxWidth);
    painter.paint(canvas, offset);
  }

  @override
  bool shouldRepaint(covariant WeeklyStudyChartPainter oldDelegate) {
    if (oldDelegate.days.length != days.length) {
      return true;
    }
    for (var i = 0; i < days.length; i++) {
      final a = oldDelegate.days[i];
      final b = days[i];
      if (a.dateKey != b.dateKey ||
          a.displayMinutes != b.displayMinutes ||
          a.averageCorrectRate != b.averageCorrectRate ||
          a.sessionCount != b.sessionCount) {
        return true;
      }
    }
    return false;
  }
}
