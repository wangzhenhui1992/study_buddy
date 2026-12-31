part of 'island_map_backdrop_painter.dart';

extension _Landscape on _Brush {
  void map(Size size, bool shelf, Color? tint) {
    final w = size.width, h = size.height;
    final u = math.min(w * .62, h);
    final horizon = shelf ? math.min(70.0, h * .25) : .285 * h;
    _sky(w, horizon, .69, 0);
    _sea(size, horizon);
    final bank = switch (scene) {
      IslandLandscape.galaxy => 0xffb59bdb,
      IslandLandscape.academy => 0xffffedf8,
      _ => 0xffffdf9d,
    };
    // A little relief at the bank, sand, then the meadow itself.
    final coast = Path()
      ..moveTo(.07 * w, .55 * h)
      ..cubicTo(.045 * w, .32 * h, .18 * w, .29 * h, .23 * w, .28 * h)
      ..cubicTo(.35 * w, .11 * h, .51 * w, .19 * h, .55 * w, .22 * h)
      ..cubicTo(.68 * w, .25 * h, .83 * w, .18 * h, .86 * w, .4 * h)
      ..cubicTo(.97 * w, .51 * h, .955 * w, .82 * h, .77 * w, .8 * h)
      ..cubicTo(.7 * w, .97 * h, .53 * w, .92 * h, .43 * w, .89 * h)
      ..cubicTo(.31 * w, .94 * h, .23 * w, .9 * h, .19 * w, .8 * h)
      ..cubicTo(.08 * w, .81 * h, .038 * w, .7 * h, .07 * w, .55 * h)
      ..close();
    if (scene == IslandLandscape.academy) {
      for (var i = 0; i < 9; i++) {
        _cloud(
          (.14 + i * .09) * w,
          h * (.81 + .07 * math.sin(i * .43)),
          u * .068,
        );
      }
    }
    stroke(coast, 0x51f1fffa, u * .086);
    stroke(coast, 0x7bfffcf0, u * .056);
    stroke(coast.shift(Offset(0, u * .014)), 0x59294e77, u * .041);
    stroke(coast, bank, u * .042);
    gradient(Rect.fromLTWH(0, .25 * h, w, .64 * h), [
      Color(scene.light),
      Color.lerp(Color(scene.shade), tint ?? Color(scene.shade), .22)!,
    ], path: coast);
    canvas.save();
    canvas.clipPath(coast);
    _landContours(size);
    _road(size);
    canvas.restore();
    // Keep the map centre open for the trail and the actual buttons.
    for (final (x, y, scale) in const [
      (.11, .56, .9),
      (.15, .49, 1.2),
      (.19, .5, .8),
      (.21, .38, .7),
      (.5, .31, .9),
      (.55, .29, .6),
      (.77, .39, 1.1),
      (.8, .37, .7),
      (.83, .44, 1.25),
      (.88, .68, .9),
      (.17, .72, .9),
      (.21, .77, 1.04),
      (.26, .83, .7),
      (.68, .85, .9),
      (.721, .84, 1.15),
      (.74, .83, .77),
    ]) {
      _plant(w * x, h * y, u * .105 * scale);
    }
    if (scene == IslandLandscape.forest) {
      at(w * .357, h * .73, u * .0021, _bridge, .22);
    }
    _visitor(w * .918, h * .34, u * .16);
    _visitor(w * .072, h * .886, u * .10);
    if (shelf) {
      // 80 dp header plus the 12 dp gutter before the first row of cards.
      final scale = math.min(1.0, math.min(w / 900, h / 160));
      final base = 81 * scale;
      final x = w * (w < 1100 && h > 490 ? .795 : .765);
      at(x, base, scale, () {
        oval(0, 7, 122, 11, 0x57fff9df);
        oval(2, 7, 107, 8, bank);
        oval(0, 4, 101, 9, scene.shade);
        oval(-5, 1, 94, 9, scene.light);
        _plant(-52, 1, 37);
        _plant(-67, 4, 22);
        _plant(40, 3, 30);
        _plant(51, 4, 18);
        landmark(-7, 0, 73);
        _visitor(68, scene == IslandLandscape.coast ? -23 : -31, 42);
      });
    } else {
      landmark(w * .395, h * .348, u * .305);
    }
  }

  void _landContours(Size size) {
    final w = size.width, h = size.height;
    if (scene == IslandLandscape.valley) {
      for (var i = 0; i < 7; i++) {
        final end = w * (.04 + i * .165);
        stroke(
          Path()
            ..moveTo(w * .55, h * .27)
            ..quadraticBezierTo(end + .15 * w, h * .52, end, h),
          0x55fff1a4,
          h * .05,
        );
      }
    } else {
      oval(w * .2, h * .43, w * .26, h * .22, 0x25fff9e6);
      oval(w * .72, h * .63, w * .31, h * .18, 0x16fbffb6);
    }
    for (var i = 0; i < 31; i++) {
      final x = (.08 + i * .217) % 1 * w, y = (.32 + i * .139) % .9 * h;
      dot(x, y, 1.9, 0x86ffffde);
      line(x + 4, y - 2, x + 6, y - 6, 0x63ffffcf, 1.6);
      line(x + 8, y - 1, x + 12, y - 3, 0x55ffffdb, 1.6);
    }
  }

  void _road(Size size) {
    final w = size.width, h = size.height;
    final path = Path()
      ..moveTo(w * .385, h * .23)
      ..cubicTo(w * .37, h * .46, w * .185, h * .55, w * .35, h * .72)
      ..cubicTo(w * .48, h * .855, w * .61, h * .735, w * .655, h * .99);
    final ink = switch (scene) {
      IslandLandscape.forest => 0xff65cde6,
      IslandLandscape.valley => 0xffffdc91,
      IslandLandscape.coast => 0xff3ab4c3,
      IslandLandscape.academy => 0xffffdecd,
      IslandLandscape.galaxy => 0xff8477c7,
    };
    stroke(path, 0x4e245677, .069 * h);
    stroke(path, 0xaffff0cb, .058 * h);
    stroke(path, ink, .046 * h);
    stroke(path, 0x86fafffe, 1.8);
  }

  void page(Size size, int page, int variant, bool host) {
    final w = size.width, h = size.height;
    final u = math.min(w * .76, h);
    final left = (page + variant).isEven;
    final pier = page == 2;
    final horizon = h * (pier ? .49 : .59);
    final x = host ? (left ? .165 : .835) : (left ? .34 : .66);
    final dusk = page == 3;
    _sky(w, horizon, left ? .79 : .21, variant + page, dusk: dusk);
    _sea(size, horizon);
    if (pier) {
      // For the worked example, look back at a smaller island from the pier.
      final distant = math.min(u * .305, w * .29);
      final anchor = w * x, ground = horizon + u * .047;
      oval(
        anchor,
        ground + u * .023,
        distant * .77,
        distant * .085,
        0x97ffecd6,
      );
      oval(anchor, ground, distant * .71, distant * .094, scene.light);
      _plant(anchor - distant * .44, ground, u * .128);
      _plant(anchor + distant * .44, ground, u * .124);
      landmark(anchor, ground, distant);
      _pier(w, h);
    } else {
      _headland(size, x, left, host, page == 1);
    }
    final craft = math.min(
      u *
          (pier
              ? .44
              : host
              ? .28
              : .33),
      w * .277,
    );
    final waterline = horizon + u * (pier ? .094 : .043);
    _visitor(
      w * (left ? .85 : .15),
      scene == IslandLandscape.coast
          ? waterline - craft * .3
          : h * (page == 1 ? .37 : .445),
      craft,
    );
    for (final flip in [0, 1]) {
      canvas.save();
      if (flip == 1) {
        canvas.translate(w, 0);
        canvas.scale(-1, 1);
      }
      oval(w * .025, h * 1.051, u * .38, u * .155, scene.shade);
      _plant(w * .077, h * .96, u * (pier ? .265 : .207));
      _plant(w * .011, h * .97, u * .14);
      for (final (at, rise) in const [
        (.145, .923),
        (.168, .962),
        (.183, .94),
      ]) {
        dot(w * at, h * rise, u * .011, _cream);
        dot(w * at, h * rise, u * .005, _gold);
      }
      glint(w * .213, h * .88, u * .02);
      canvas.restore();
    }
    if (dusk) {
      for (var i = 0; i < 7; i++) {
        glint(
          w * (.12 + i * .129),
          h * (.16 + .044 * math.sin(i * 1.49)),
          u * (i.isEven ? .017 : .009),
        );
      }
    }
  }

  void _headland(Size size, double x, bool left, bool host, bool closeUp) {
    final w = size.width, h = size.height, u = math.min(w * .76, h);
    // Vary the camera position through a lesson. Leave a clear stage where
    // the theatre overlays an animated companion and its expression.
    final base = h * (closeUp ? .76 : .697);
    final towerHeight = math.min(
      h * (closeUp ? .655 : .527),
      w * (host ? .31 : .51),
    );
    final shore = Path()
      ..moveTo(0, h * .88)
      ..quadraticBezierTo(w * (x - .18), base - u * .11, w * x, base - u * .04)
      ..quadraticBezierTo(w * (x + .19), base - u * .05, w, h * .85)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    stroke(shore, 0xa0fff7d2, 7);
    gradient(Rect.fromLTWH(0, base - u * .08, w, h - base + u * .08), [
      Color(scene.light),
      Color(scene.shade),
    ], path: shore);
    final way = Path()
      ..moveTo(x * w, base)
      ..cubicTo(
        w * x,
        h * .884,
        w * (left ? .84 : .16),
        h * .79,
        w * (left ? .74 : .26),
        1.07 * h,
      );
    stroke(way, 0x65fff9dd, .108 * u);
    stroke(way, 0xb2ffdc97, .074 * u);
    for (final side in [-1.0, 1.0]) {
      _plant(w * x + towerHeight * side * .5, base, u * .19);
      if (!host) {
        _plant(w * x + towerHeight * side * .66, base + u * .02, u * .118);
      }
    }
    landmark(w * x, base, towerHeight);
  }

  void _sky(double w, double h, double sun, int variant, {bool dusk = false}) {
    final night = scene == IslandLandscape.galaxy || dusk;
    final tone = variant % 4;
    final accent = night
        ? const [0xff252b67, 0xff493078, 0xff066678, 0xff2f447d]
        : const [0xff80d4ff, 0xffffa483, 0xffe995b6, 0xff5fc8cb];
    final sky = dusk
        ? const Color(0xff464783)
        : Color.lerp(
            Color(scene.sky),
            Color(accent[tone]),
            variant == 0 ? 0 : .55,
          )!;
    final horizon = dusk ? const Color(0xffffb47a) : Color(scene.horizon);
    gradient(Rect.fromLTWH(0, 0, w, h + 1), [sky, horizon]);
    final x = w * sun, y = h * (.37 + .05 * tone);
    final unit = math.min(h, w * .48);
    if (night) {
      stroke(
        Path()
          ..moveTo(-10, h * .98)
          ..quadraticBezierTo(w * .41, h * .32, w * 1.04, -h * .14),
        0x1758d7ff,
        unit * .25,
      );
      for (var i = 0; i < 35; i++) {
        final sx = w * ((i * .635 + variant * .061) % 1),
            sy = h * ((.085 + .241 * i) % .86);
        if (i % 6 == 0) {
          glint(sx, sy, unit * .035);
        } else {
          dot(sx, sy, unit * (.005 + .002 * (i % 3)), 0xc2fffbcd);
        }
      }
      at(x, y, unit * .00162, () {
        shape(
          Path()
            ..moveTo(26, -76)
            ..cubicTo(-113, -71, -83, 123, 52, 70)
            ..quadraticBezierTo(81, 54, 82, 24)
            ..cubicTo(12, 66, -27, -28, 26, -76),
          _cream,
        );
        glint(53, -42, 20);
      });
    } else {
      dot(x, y, unit * .215, 0x4dfff6bb);
      dot(x, y, unit * .163, 0xfffff4b4);
      for (final (cx, cy, r) in const [
        (.09, .41, .118),
        (.36, .27, .133),
        (.59, .36, .077),
        (.925, .39, .11),
      ]) {
        _cloud(
          cx * w + unit * .035 * math.sin(variant + cx * 5),
          (cy + .05 * math.cos(variant + cx * 7)) * h,
          unit * r * (variant == 0 ? 1 : .8 + .1 * tone),
        );
      }
    }
    for (var j = 0; j < 2; j++) {
      final base = h * (.81 + .098 * j);
      final hill = Path()
        ..moveTo(0, h + 1)
        ..lineTo(0, base);
      for (var i = 0; i < 5; i++) {
        final crest =
            base - h * (.17 + .11 * math.sin(i * 4.7 + j * 2.9 + variant));
        hill.quadraticBezierTo((i + .48) * w / 5, crest, (i + 1) * w / 5, base);
      }
      final ridge = Color.lerp(horizon, Color(scene.sea), .28 + .23 * j)!;
      shape(
        hill
          ..lineTo(w, h + 1)
          ..close(),
        ridge.toARGB32(),
      );
    }
  }

  void _sea(Size size, double y) {
    final w = size.width, h = size.height;
    gradient(Rect.fromLTRB(0, y, w, h), [
      Color.lerp(Color(scene.sea), const Color(_white), .36)!,
      Color(scene.sea),
    ]);
    final u = math.min(w * .7, h);
    if (scene == IslandLandscape.academy) {
      for (var i = 0; i < 9; i++) {
        _cloud(w * (.023 + i * .127), y + .085 * u * (i % 2), .098 * u);
      }
    }
    for (var i = 0; i < 35; i++) {
      final sx = w * ((i * .43 + .013) % 1),
          sy = y + (h - y) * ((i * .177 + .015) % 1);
      final len = u * (.014 + .008 * (i % 4));
      line(sx, sy, sx + len, sy, 0x76fffdea, u * .005);
      if (i % 4 == 0) glint(sx - 4, sy - 4, u * .014);
    }
  }

  void _cloud(double x, double y, double r) {
    at(x, y, r / 14, () {
      box(-39, -4, 78, 16, 9, 0xffe5f5fb);
      box(-38, -7, 73, 15, 9, _white);
      dot(-20, -5, 10, _white);
      dot(-6, -11, 15, _white);
      dot(14, -7, 12, _white);
    });
  }
}
