part of 'island_map_backdrop_painter.dart';

/// Buildings are registered to the ground at (0,0), about 100 units tall.
/// A narrow dark edge and sunlit roof read even in the small map header.
extension _Buildings on _Brush {
  void landmark(double x, double ground, double height) {
    at(x, ground, height / 100, () {
      oval(2, 0, 47, 6, _shadow);
      switch (scene) {
        case IslandLandscape.forest:
          _acornHouse();
        case IslandLandscape.valley:
          _windmill();
        case IslandLandscape.coast:
          _lighthouse();
        case IslandLandscape.academy:
          _academy();
        case IslandLandscape.galaxy:
          _observatory();
      }
    });
  }

  void _window(double x, double y, double r, {int edge = _ink}) {
    dot(x, y, r + 1.8, edge);
    dot(x, y, r, _gold);
    dot(x - r * .12, y - r * .18, r * .74, _cream);
    line(x, y - r, x, y + r, edge, 1.4);
    line(x - r, y, x + r, y, edge, 1.4);
  }

  void _door(double x, double y, {int color = _teal}) {
    final door = Path()
      ..moveTo(x - 8, y)
      ..lineTo(x - 8, y - 14)
      ..cubicTo(x - 8, y - 25, x + 8, y - 25, x + 8, y - 14)
      ..lineTo(x + 8, y)
      ..close();
    shape(door, color, _ink, 2);
    line(x - 4, y - 13, x - 4, y - 4, 0x55ffffff, 1.4);
    dot(x + 4, y - 9, 1.55, _gold);
    box(x - 11, y - 1, 22, 3.5, 1.5, _cream, _ink, 1.3);
  }

  void _acornHouse() {
    // A honey-coloured cottage nestled in the cup of an enormous acorn.
    box(-24, -17, 48, 17, 6, 0xffba6636, _wood, 2.5);
    final nut = Path()
      ..moveTo(-32, -53)
      ..cubicTo(-37, -19, -22, -7, 0, -4)
      ..cubicTo(22, -7, 37, -19, 32, -53)
      ..close();
    shape(nut, 0xffef9447, 0xff783c2b, 2.5);
    shape(
      Path()
        ..moveTo(-29, -47)
        ..cubicTo(-34, -16, -19, -11, 6, -10)
        ..quadraticBezierTo(19, -20, 17, -47)
        ..close(),
      0xffffbc67,
    );
    // Copper cap with overlapping scales and a curling green sprout.
    stroke(
      Path()
        ..moveTo(-1, -72)
        ..quadraticBezierTo(-7, -85, 4, -95),
      _wood,
      6,
    );
    shape(
      Path()
        ..moveTo(1, -87)
        ..quadraticBezierTo(8, -101, 26, -94)
        ..quadraticBezierTo(19, -78, 1, -87),
      0xff91cc4b,
      0xff387447,
      2.3,
    );
    line(4, -87, 17, -91, 0xff498143, 1.8);
    final roof = Path()
      ..moveTo(-40, -47)
      ..cubicTo(-39, -91, 39, -91, 40, -47)
      ..quadraticBezierTo(0, -35, -40, -47)
      ..close();
    shape(roof, 0xff934933, 0xff653541, 2.4);
    for (final (x, y) in const [
      (-14.0, -67.0),
      (0.0, -68.5),
      (14.0, -67.0),
      (-27.0, -57.0),
      (-13.5, -56.0),
      (0.0, -55.0),
      (13.5, -56.0),
      (27.0, -57.0),
    ]) {
      stroke(
        Path()
          ..moveTo(x - 5, y)
          ..quadraticBezierTo(x, y + 8, x + 5, y),
        0xffd57b43,
        3,
      );
    }
    final rim = Path()
      ..moveTo(-40, -48)
      ..quadraticBezierTo(0, -38, 40, -48);
    stroke(rim, 0xff71342d, 9);
    stroke(rim, 0xffdf8846, 4.3);
    _window(-19, -30, 6.6, edge: _wood);
    _window(19, -30, 6.6, edge: _wood);
    _door(0, 0);
    shape(
      Path()
        ..moveTo(-12, -19)
        ..quadraticBezierTo(0, -43, 12, -20)
        ..quadraticBezierTo(0, -24, -12, -19),
      0xff52a170,
      0xff235e4c,
      2,
    );
    for (final side in [-1.0, 1.0]) {
      line(side * 38, -44, side * 38, -32, _wood, 1.7);
      oval(side * 38, -29, 5, 6, _gold, _wood);
      glint(side * 38, -29, 4, _white);
      dot(side * 24, -4, 7, 0xff2d7657);
      dot(side * 30, -3, 5, 0xff77af48);
      dot(side * 23, -6, 2, _gold);
    }
  }

  void _windmill() {
    polygon([-28, 0, -17, -62, 17, -62, 28, 0], _cream, _wood, 2.5);
    polygon([5, -60, 16, -60, 26, -1, 11, -1], 0xfff1ba77);
    box(-28, -8, 56, 8, 2, _coral, _wood);
    final roof = Path()
      ..moveTo(-24, -57)
      ..quadraticBezierTo(-18, -72, 0, -80)
      ..quadraticBezierTo(20, -71, 24, -57)
      ..close();
    shape(roof, _coral, _wood, 2);
    line(-10, -70, -2, -75, 0xffffb175, 3);
    box(-23, -58, 46, 4, 2, 0xffb44c36, _wood);
    _window(0, -33, 6);
    _door(0, 0);
    // Matching leading edges on all four sails.
    for (var i = 0; i < 4; i++) {
      at(0, -55, 1, () {
        line(0, 0, 0, -46, _ink, 3.5);
        polygon([1, -14, 1, -46, 14, -46, 10, -14], _white, _wood, 1.9);
        for (final y in [-38.0, -30.0, -22.0]) {
          line(1, y, 12 - (y + 38) * .1, y, 0xffd89853, 1.6);
        }
        line(6, -15, 7, -45, 0xffe7b56c, 1.5);
      }, .57 + math.pi * i / 2);
    }
    dot(0, -55, 8, _ink);
    dot(0, -55, 6, _gold);
    dot(-1, -56, 3, _cream);
  }

  void _lighthouse() {
    // Low-intensity beams sit behind the tower, never above a real image.
    for (final side in [-1.0, 1.0]) {
      polygon([0, -69, 105 * side, -91, 105 * side, -62, 0, -75], 0x75fff6b8);
    }
    oval(0, -2, 37, 6, 0xff63889d, _teal);
    polygon([-23, -3, -12, -64, 12, -64, 23, -3], _white, _teal, 2.5);
    polygon([-21, -13, -18, -28, 18, -28, 21, -13], _coral);
    polygon([-16, -42, -13, -56, 13, -56, 16, -42], _coral);
    polygon([5, -62, 11, -62, 22, -4, 10, -4], 0x30252e55);
    _door(0, -3);
    dot(0, -35, 4.3, _teal);
    dot(-.5, -35.5, 2, 0xff92e2fb);
    line(0, -83, 0, -96, _teal, 2.4);
    dot(0, -97, 2.9, _gold);
    polygon([-20, -80, 0, -93, 20, -80], _coral, _teal, 2.3);
    box(-14, -80, 28, 19, 1, 0xff83eafa, _teal, 2);
    for (final x in [-8.0, 8.0]) {
      line(x, -79, x, -61, _teal, 1.8);
    }
    dot(0, -71, 6, _cream);
    glint(0, -71, 8, _white);
    box(-23, -62, 46, 6, 2, 0xff26858b, _teal, 2);
    line(-22, -68, 22, -68, _teal, 1.6);
    for (final x in [-21.0, -16.5, 16.5, 21.0]) {
      line(x, -68, x, -62, _teal, 1.7);
    }
  }

  void _academy() {
    // Twin turrets, a clock tower and a little flag above the cloud school.
    for (final side in [-1.0, 1.0]) {
      final x = side * 28;
      box(x - 11, -42, 22, 40, 3, _cream, 0xff594979, 2);
      box(x + 4, -39, 5, 35, 2, 0xffedafba);
      polygon([x - 15, -40, x, -69, x + 15, -40], 0xff9366c6, 0xff594979, 2);
      polygon([x - 10, -43, x, -65, x - 2, -45], 0xffdbc0ff);
      dot(x, -69, 3, _gold);
      _window(x, -26, 5, edge: 0xff695585);
    }
    box(-19, -53, 38, 51, 2, 0xfff9ccae, 0xff594979, 2.3);
    box(-14, -52, 25, 49, 2, _cream);
    for (final x in [-14.0, 14.0]) {
      line(x, -27, x, -2, 0xffd5849f, 3);
    }
    line(0, -80, 0, -98, 0xff594979, 1.9);
    polygon([1, -98, 19, -94, 1, -89], 0xffec6872, 0xff994361, 1.4);
    polygon([-23, -52, 0, -85, 23, -52], 0xff704998, 0xff463665, 2.1);
    polygon([-18, -55, 0, -80, -5, -55], 0xffb99de6);
    box(-23, -55, 46, 5, 2, _gold, 0xff674981);
    dot(0, -39, 9, 0xff594979);
    dot(0, -39, 7, _white);
    line(0, -44, 0, -39, 0xff65568a, 1.9);
    line(0, -39, 4, -37, 0xff65568a, 1.9);
    _door(0, -3, color: 0xff83519d);
    box(-44, -6, 88, 6, 3, 0xfffbe1c9, 0xff654779);
    for (final x in [-39.0, -29.0, -16.0, 15.0, 30.0, 40.0]) {
      dot(x, -1, x.abs() > 33 ? 6 : 5, _white);
    }
  }

  void _observatory() {
    const navy = 0xff272958;
    box(-37, -38, 74, 36, 5, 0xffe7cbad, navy, 2.6);
    box(-33, -34, 52, 29, 2, _cream);
    for (final x in [-28.0, -17.0, 17.0, 28.0]) {
      box(x - 3.5, -29, 7, 14, 3.5, _gold, navy, 1.7);
    }
    box(-40, -6, 80, 6, 2, 0xff8f6bb0, navy, 2.1);
    _door(0, -3, color: 0xff565293);
    final dome = Path()
      ..moveTo(-37, -38)
      ..cubicTo(-39, -90, 39, -90, 37, -38)
      ..close();
    shape(dome, 0xff4055a4, navy, 2.5);
    shape(
      Path()
        ..moveTo(-34, -39)
        ..quadraticBezierTo(-35, -75, 1, -75)
        ..quadraticBezierTo(-17, -68, -16, -39),
      0xff7cb6e3,
    );
    stroke(
      Path()
        ..moveTo(0, -76)
        ..quadraticBezierTo(-19, -71, -18, -39),
      _cream,
      1.6,
    );
    box(-41, -42, 82, 7, 3, _gold, navy, 2.4);
    // The telescope and its brass collar are coaxial with the viewing slot.
    at(0, -51, 1, () {
      box(-13, -25, 26, 36, 11, navy);
      box(-8, -50, 16, 47, 3, 0xff8fcde6, navy, 2.3);
      line(-4, -9, -4, -41, 0xffdfecf7, 2.6);
      for (final y in [-48.0, -32.0, -13.0]) {
        box(-11, y, 22, 5, 1, _gold, navy, 1.7);
      }
      box(-13, -56, 26, 10, 2, 0xffc8854f, navy, 2);
      oval(0, -55.5, 12.5, 3.6, 0xff96fffc, navy, 1.8);
      line(-7, -56, 1, -56, _white, 1.5);
    }, .72);
    glint(-24, -53, 5, _white);
  }
}
