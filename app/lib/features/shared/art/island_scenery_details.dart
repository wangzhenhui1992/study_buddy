part of 'island_map_backdrop_painter.dart';

extension _SceneryDetails on _Brush {
  void _pier(double w, double h) {
    polygon(
      [.316 * w, .744 * h, .684 * w, .744 * h, .821 * w, h, .179 * w, h],
      0xffb06a47,
      _wood,
      2,
    );
    final u = math.min(w * .7, h);
    double span(double y) => w * (.184 + (y - .744) * .534);
    final centre = w * .5;
    var y = .744;
    for (final depth in [.032, .039, .052, .065, .083]) {
      final a = span(y), b = span(y + depth);
      polygon(
        [
          centre - a,
          y * h,
          centre + a,
          y * h,
          centre + b,
          (y + depth) * h,
          centre - b,
          (y + depth) * h,
        ],
        0xfff1b976,
        _wood,
        u * .005,
      );
      for (final side in [-1.0, 1.0]) {
        dot(centre + side * a * .88, h * (y + depth * .5), u * .0055, _wood);
      }
      y += depth;
    }
    for (final s in [-1.0, 1.0]) {
      final x1 = centre + span(.74) * s, x2 = centre + span(.94) * s;
      final rope = Path()
        ..moveTo(x1, h * .665)
        ..quadraticBezierTo((x1 + x2) * .5, h * .92, x2, h * .811);
      stroke(rope, _wood, u * .019);
      stroke(rope, _cream, u * .009);
      for (final (x, y, r) in [(x1, .64, .020), (x2, .79, .026)]) {
        box(
          x - u * r,
          h * y,
          u * r * 2,
          u * r * 5.8,
          u * r * .35,
          0xffbd7145,
          _wood,
          u * .005,
        );
        oval(x, h * y, u * r, u * r * .37, 0xffffd395, _wood, u * .005);
        line(
          x - u * r,
          h * y + r * u,
          x + u * r,
          h * y + r * u,
          _cream,
          u * .011,
        );
      }
    }
  }

  void _bridge() {
    for (var i = -3; i <= 3; i++) {
      box(-11, i * 6 - 3, 22, 6, 1, 0xffdfa268, _wood, 1.1);
    }
    for (final x in [-11.0, 11.0]) {
      line(x, -21, x, 21, _wood, 3);
      for (final y in [-20.0, 0.0, 20.0]) {
        dot(x, y, 2.7, _wood);
        dot(x, y - .7, 1.8, _cream);
      }
    }
  }

  void _plant(double x, double base, double height) {
    at(x, base, height / 50, () {
      oval(0, 0, 17, 3.6, _shadow);
      switch (scene) {
        case IslandLandscape.forest:
          const deep = 0xff256650;
          box(-3, -22, 6, 22, 2, _wood);
          for (var i = 0; i < 3; i++) {
            final r = 19 - i * 3.0, y = -9 - i * 11.0;
            shape(
              Path()
                ..moveTo(-r, y)
                ..quadraticBezierTo(0, y - 39, r, y)
                ..quadraticBezierTo(0, y + 7, -r, y),
              const [deep, 0xff409567, 0xff73b94b][i],
            );
          }
          line(-6, -35, -1, -43, 0xffafd967, 3);
        case IslandLandscape.valley:
          for (final i in [-1.0, 0.0, 1.0]) {
            at(i * 6, 0, i == 0 ? 1 : .74, () {
              line(0, -2, 0, -48, 0xff995b34, 2.6);
              for (var j = 0; j < 3; j++) {
                final v = -21.0 - j * 8;
                for (final s in [-1.0, 1.0]) {
                  line(s, v, s * 5, v - 6, 0xffbf6c21, 6);
                  line(s, v - 1, s * 5, v - 7, 0xffffdf75, 4);
                }
              }
              oval(0, -44, 3.2, 6, _gold, _wood, 1.1);
            }, i * .37 + .17);
          }
        case IslandLandscape.coast:
          final coral = Path()
            ..moveTo(0, 0)
            ..quadraticBezierTo(6, -17, -3, -41)
            ..moveTo(1, -12)
            ..quadraticBezierTo(-15, -11, -16, -28)
            ..moveTo(-2, -27)
            ..quadraticBezierTo(14, -26, 14, -42)
            ..moveTo(11, -31)
            ..lineTo(21, -31);
          stroke(coral, 0xffbe4e56, 8);
          stroke(coral.shift(const Offset(-1, -1)), 0xffff8564, 5);
          dot(-15, -39, 3, 0xaafffffc);
          dot(7, -50, 2.5, 0xaafffffc);
          oval(-7, -3, 8, 5, 0xff3b759a);
          oval(5, -4, 9, 6, 0xff499b96);
        case IslandLandscape.academy:
          line(0, 0, 0, -49, 0xff73538f, 2.4);
          polygon(
            [1, -49, 22, -44, 15, -39, 22, -33, 1, -36],
            0xffe16a86,
            0xff844780,
          );
          glint(8, -42, 4);
          dot(-7, -5, 7, 0xffc9c7f1);
          dot(4, -7, 9, 0xfffcf5fe);
          dot(12, -3, 5, 0xfffceafe);
        case IslandLandscape.galaxy:
          for (final s in [-1.0, 1.0, 0.0]) {
            at(s * 7, 0, s == 0 ? 1 : .68, () {
              polygon(
                [-8, -5, -8, -35, 0, -49, 8, -35, 8, -5, 0, 0],
                0xff6367ad,
                0xff404976,
                1.7,
              );
              polygon([-7, -33, 0, -47, 1, -29, -7, -5], 0xffb6d5fa);
              polygon([0, -47, 7, -34, 1, -29], 0xffeae3ff);
            }, s * .37);
          }
          glint(13, -42, 6, _gold);
      }
    });
  }

  void _visitor(double x, double y, double width) {
    at(x, y, width / 100, () {
      switch (scene) {
        case IslandLandscape.forest:
          // A little travelling lantern with a leaf-shaped handle.
          stroke(
            Path()
              ..moveTo(-11, -19)
              ..cubicTo(-17, -48, 17, -48, 11, -19),
            _wood,
            4,
          );
          line(0, 22, 0, 38, _wood, 3);
          dot(0, 38, 5, _coral);
          oval(0, 0, 27, 23, 0xfff49343, _wood, 3);
          oval(0, 0, 17, 22, _gold, 0xffe68832);
          glint(0, 0, 15, _white);
          for (final yy in [-22.0, 21.0]) {
            box(-14, yy - 3, 28, 7, 3, _coral, _wood);
          }
          shape(
            Path()
              ..moveTo(5, -32)
              ..quadraticBezierTo(14, -50, 35, -41)
              ..quadraticBezierTo(24, -25, 5, -32),
            0xff9ccf58,
            0xff437948,
            2,
          );
          glint(-36, 12, 6);
          glint(36, -6, 9);
        case IslandLandscape.valley:
          // Patchwork kite with a curling ribbon.
          stroke(
            Path()
              ..moveTo(-5, 20)
              ..cubicTo(0, 47, -27, 28, -34, 49),
            _wood,
            2,
          );
          polygon([-29, -8, -16, -40, 19, -25, -5, 21], _cream, _wood, 2.6);
          polygon([-27, -9, -16, -38, -8, -16], _coral);
          polygon([-4, 17, 17, -24, -8, -16], _coral);
          polygon([-27, -8, -8, -16, -5, 17], _gold);
          polygon([-26, 25, -18, 34, -29, 37], _teal);
        case IslandLandscape.coast:
          line(-4, -42, -4, 18, _wood, 3);
          polygon([-4, -42, 17, -37, -4, -32], _coral, _wood);
          polygon([0, -27, 28, 10, 0, 10], _gold, _wood);
          shape(
            Path()
              ..moveTo(-8, -34)
              ..quadraticBezierTo(-23, -23, -36, 10)
              ..lineTo(-8, 10)
              ..close(),
            _white,
            _teal,
          );
          polygon([-44, 16, 41, 16, 25, 30, -29, 30], _coral, _teal, 2.5);
          line(-39, 19, 35, 19, _cream, 3);
          line(-47, 31, 40, 31, 0xfffffdf0, 3.5);
          line(-31, 37, 10, 37, 0x94fffafa, 2);
        case IslandLandscape.academy:
          const edge = 0xff51417a;
          line(-20, 6, -12, 22, edge, 2);
          line(14, 6, 8, 22, edge, 2);
          box(-14, 19, 25, 11, 5, _gold, edge, 2);
          polygon([23, -9, 46, -21, 39, -6, 47, 8, 23, 2], 0xffe3788e, edge, 2);
          oval(-6, -7, 39, 23, 0xff8561bb, edge, 2.6);
          oval(-10, -8, 23, 22, 0xffc8a1e7);
          oval(-10, -8, 10, 22, 0xff966ace);
          box(-45, -9, 77, 5, 2, _gold, edge, 1.4);
          glint(-5, -7, 14, _cream);
        case IslandLandscape.galaxy:
          at(0, 0, 1, () {
            oval(0, 0, 47, 12, 0x22fffffb, _gold, 4);
            dot(0, 0, 26, 0xffcc72a0);
            dot(-5, -5, 20, 0xfff7ac86);
            stroke(
              Path()
                ..moveTo(-47, 0)
                ..cubicTo(-46, 17, 46, 17, 47, 0),
              _cream,
              4.5,
            );
            line(-11, -14, 3, -14, _cream, 3);
            glint(36, -21, 7);
          }, -.38);
      }
    });
  }
}
