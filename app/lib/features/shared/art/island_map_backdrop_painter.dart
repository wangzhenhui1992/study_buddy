import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:material_ui/material_ui.dart';

part 'island_landmarks.dart';
part 'island_scenery.dart';
part 'island_scenery_details.dart';

/// Themes are selected by the pack's illustration key, never by school year,
/// translated title, or the current player. An unknown island keeps its tint.
enum IslandLandscape {
  forest(
    'acorn_forest',
    0xff84d9ea,
    0xfffff1b6,
    0xff47b4c4,
    0xffcce786,
    0xff63b46a,
  ),
  valley(
    'windmill_valley',
    0xff8fd8df,
    0xffffe9bb,
    0xff5dbbc1,
    0xffffde77,
    0xffdf9038,
  ),
  coast(
    'coral_lighthouse',
    0xff6ccfea,
    0xffffeacb,
    0xff278fbc,
    0xffa1e9d1,
    0xff45bbb0,
  ),
  academy(
    'cloud_academy',
    0xff9994e7,
    0xffffd7cb,
    0xff9896de,
    0xffeedcfe,
    0xffa49add,
  ),
  galaxy(
    'star_observatory',
    0xff252b67,
    0xffb885bd,
    0xff414888,
    0xff8799d7,
    0xff4f609b,
  );

  const IslandLandscape(
    this.key,
    this.sky,
    this.horizon,
    this.sea,
    this.light,
    this.shade,
  );

  final String key;
  final int sky;
  final int horizon;
  final int sea;
  final int light;
  final int shade;

  static IslandLandscape? fromKey(String key) {
    final token = key.toLowerCase().split('/').last;
    final stem = token.startsWith('isl.')
        ? token.split('.').last
        : token.split('.').first;
    return values.where((scene) => scene.key == stem).firstOrNull;
  }
}

class IslandMapBackdropPainter extends CustomPainter {
  const IslandMapBackdropPainter({
    this.islandKey = 'acorn_forest',
    this.themeColor,
    this.courseShelf = false,
    this.trailSegments = const <(Offset, Offset)>[],
  });

  final String islandKey;
  final Color? themeColor;

  /// Long course lists cover the middle. The strip above the cards still
  /// has room for a miniature skyline between the filters and parent gate.
  final bool courseShelf;
  final List<(Offset, Offset)> trailSegments;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final scene = IslandLandscape.fromKey(islandKey) ?? IslandLandscape.forest;
    final art = _Brush(canvas, scene);
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    art.map(size, courseShelf, themeColor);
    // Preserve the exact normalized positions of the tappable waypoints.
    for (final (start, end) in trailSegments) {
      final a = start.scale(size.width, size.height);
      final b = end.scale(size.width, size.height);
      final middle = (a + b) * .5 - const Offset(0, 24);
      for (var i = 1; i < 16; ++i) {
        final t = i / 16;
        final v = 1 - t;
        final p = a * (v * v) + middle * (2 * t * v) + b * (t * t);
        art.dot(p.dx, p.dy + 1.5, 4.5, 0x765b382b);
        art.dot(p.dx, p.dy, 4, _cream);
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(IslandMapBackdropPainter oldDelegate) =>
      oldDelegate.islandKey != islandKey ||
      oldDelegate.themeColor != themeColor ||
      oldDelegate.courseShelf != courseShelf ||
      !listEquals(oldDelegate.trailSegments, trailSegments);
}

/// A large landscape for a guide, or a side-stage composition when the host
/// is superimposed. The same authored art key links a slide and its film.
class IslandPagePainter extends CustomPainter {
  const IslandPagePainter._(
    this.landscape,
    this.page,
    this.variant,
    this.withHost,
  );

  final IslandLandscape landscape;
  final int page;
  final int variant;
  final bool withHost;

  static final _asset = RegExp(
    r'^([a-z_]+)_([a-z]+)_s[0-9]+_u[0-9]+_([0-3])\.webp$',
  );

  /// Only match a declared voyage-style filename. In particular, a generic
  /// external question, boss portrait or unrelated custom poster stays intact.
  static IslandPagePainter? fromArtKey(String path, {String? beat}) {
    final name = path.split('/').last;
    final match = _asset.firstMatch(name);
    if (match == null) return null;
    final scene = IslandLandscape.fromKey(match[1]!);
    if (scene == null) return null;
    final index = switch (beat) {
      'hook' => 0,
      'concept_demo' => 1,
      'worked_example' || 'pause_check' => 2,
      'summary_chant' => 3,
      _ => int.parse(match[3]!),
    };
    // Keep framing stable on revisit, while varying neighbouring stories.
    final stem = name.substring(0, name.lastIndexOf('_'));
    final variant = stem.codeUnits.fold(
      0,
      (sum, unit) => (sum * 31 + unit) % 17,
    );
    return IslandPagePainter._(scene, index, variant, beat != null);
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    _Brush(canvas, landscape).page(size, page, variant, withHost);
    canvas.restore();
  }

  @override
  bool shouldRepaint(IslandPagePainter oldDelegate) =>
      oldDelegate.landscape != landscape ||
      oldDelegate.variant != variant ||
      oldDelegate.page != page ||
      oldDelegate.withHost != withHost;
}

const _cream = 0xfffff3d0;
const _ink = 0xff59384a;
const _wood = 0xff965233;
const _gold = 0xffffc555;
const _coral = 0xffe66245;
const _teal = 0xff195869;
const _white = 0xfffffdf4;
const _shadow = 0x3c282953;

/// Geometry in local illustration units. One fill and one stroke paint are
/// shared by the whole frame. No offscreen layers, masks, or frame timers.
final class _Brush {
  _Brush(this.canvas, this.scene);
  final Canvas canvas;
  final IslandLandscape scene;
  final _fill = Paint();
  final _pen = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  void at(
    double x,
    double y,
    double scale,
    void Function() draw, [
    double angle = 0,
  ]) {
    canvas.save();
    canvas.translate(x, y);
    if (angle != 0) canvas.rotate(angle);
    canvas.scale(scale);
    draw();
    canvas.restore();
  }

  Paint pen(int color, double width) => _pen
    ..color = Color(color)
    ..strokeWidth = width;

  void line(
    double x,
    double y,
    double u,
    double v,
    int color, [
    double width = 1.5,
  ]) {
    canvas.drawLine(Offset(x, y), Offset(u, v), pen(color, width));
  }

  void stroke(Path path, int color, [double width = 1.5]) =>
      canvas.drawPath(path, pen(color, width));

  void shape(Path path, int color, [int? edge, double width = 1.8]) {
    canvas.drawPath(path, _fill..color = Color(color));
    if (edge != null) stroke(path, edge, width);
  }

  void dot(double x, double y, double r, int color) {
    canvas.drawCircle(Offset(x, y), r, _fill..color = Color(color));
  }

  void oval(
    double x,
    double y,
    double rx,
    double ry,
    int color, [
    int? edge,
    double width = 1.8,
  ]) {
    final rect = Rect.fromCenter(
      center: Offset(x, y),
      width: rx * 2,
      height: ry * 2,
    );
    canvas.drawOval(rect, _fill..color = Color(color));
    if (edge != null) canvas.drawOval(rect, pen(edge, width));
  }

  void box(
    double x,
    double y,
    double w,
    double h,
    double r,
    int color, [
    int? edge,
    double width = 1.8,
  ]) {
    final rect = RRect.fromRectAndRadius(
      Rect.fromLTWH(x, y, w, h),
      Radius.circular(r),
    );
    canvas.drawRRect(rect, _fill..color = Color(color));
    if (edge != null) canvas.drawRRect(rect, pen(edge, width));
  }

  void polygon(
    List<double> points,
    int color, [
    int? edge,
    double width = 1.8,
  ]) {
    final p = Path()..moveTo(points[0], points[1]);
    for (var i = 2; i < points.length; i += 2) {
      p.lineTo(points[i], points[i + 1]);
    }
    shape(p..close(), color, edge, width);
  }

  void glint(double x, double y, double r, [int color = _cream]) {
    final q = r * .23;
    polygon([
      x,
      y - r,
      x + q,
      y - q,
      x + r * .8,
      y,
      x + q,
      y + q,
      x,
      y + r,
      x - q,
      y + q,
      x - r * .8,
      y,
      x - q,
      y - q,
    ], color);
  }

  void gradient(Rect rect, List<Color> colors, {Path? path}) {
    final ink = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: colors,
      ).createShader(rect);
    if (path == null) {
      canvas.drawRect(rect, ink);
    } else {
      canvas.drawPath(path, ink);
    }
  }
}
