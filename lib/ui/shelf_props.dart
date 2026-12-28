part of 'shelf_decor.dart';

const _brass = Color(0xFFCB9A48);
const _brassDark = Color(0xFF7A531F);
const _cream = Color(0xFFFBF1DD);
const _leaf = Color(0xFF6F9152);
const _leafDark = Color(0xFF4E7040);
const _leafLine = Color(0xFF314A2A);
const _shine = Color(0x8CFFFFFF);

/// A shape turned on a lathe: [side] lists half widths from top to bottom.
Path _turned(double cx, List<(double, double)> side) {
  final path = Path()..moveTo(cx + side.first.$1, side.first.$2);
  void run(List<Offset> points) {
    for (var i = 1; i < points.length - 1; i++) {
      final mid = i == points.length - 2
          ? points[i + 1]
          : Offset.lerp(points[i], points[i + 1], 0.5)!;
      path.quadraticBezierTo(points[i].dx, points[i].dy, mid.dx, mid.dy);
    }
  }

  run([for (final (w, y) in side) Offset(cx + w, y)]);
  path.lineTo(cx - side.last.$1, side.last.$2);
  run([for (final (w, y) in side.reversed) Offset(cx - w, y)]);
  return path..close();
}

Path _curve(double x1, double y1, double cx, double cy, double x2, double y2) =>
    Path()
      ..moveTo(x1, y1)
      ..quadraticBezierTo(cx, cy, x2, y2);

/// A pointed leaf from its stem at [x], [y] towards [angle].
void _leafAt(
  _Pen pen,
  double x,
  double y,
  double angle,
  double length, {
  double wide = 0.34,
  Color color = _leaf,
  Color line = _leafLine,
}) {
  pen.canvas
    ..save()
    ..translate(x, y)
    ..rotate(angle);
  final w = length * wide;
  pen
    ..shape(
      Path()
        ..moveTo(0, 0)
        ..cubicTo(length * 0.25, -w, length * 0.7, -w, length, 0)
        ..cubicTo(length * 0.7, w, length * 0.25, w, 0, 0)
        ..close(),
      color,
      line: line,
      width: 0.8,
    )
    ..line(
      Path()
        ..moveTo(0, 0)
        ..lineTo(length * 0.86, 0),
      color: line.withValues(alpha: 0.6),
      width: 0.6,
    );
  pen.canvas.restore();
}

/// A full round bloom of ruffled petals.
void _bloom(_Pen pen, double x, double y, double r, Color color) {
  final line = Color.lerp(color, const Color(0xFF5A1E1C), 0.6)!;
  for (final (ring, count) in [(0.62, 8), (0.36, 6)]) {
    for (var i = 0; i < count; i++) {
      final a = i * 2 * math.pi / count + ring;
      pen.oval(
        Rect.fromCircle(
          center: Offset(
            x + r * ring * math.cos(a),
            y + r * ring * math.sin(a),
          ),
          radius: r * 0.42,
        ),
        Color.lerp(color, i.isEven ? Colors.white : line, 0.13)!,
        line: line,
        width: 0.7,
      );
    }
  }
  final swirl = Path()..moveTo(x, y);
  for (var i = 1; i < 16; i++) {
    final a = i * 0.75;
    swirl.lineTo(
      x + r * 0.026 * i * math.cos(a),
      y + r * 0.026 * i * math.sin(a),
    );
  }
  pen
    ..oval(
      Rect.fromCircle(center: Offset(x, y), radius: r * 0.4),
      Color.lerp(color, line, 0.2)!,
      line: line,
      width: 0.7,
    )
    ..line(swirl, color: line, width: 0.8);
}

/// A sprig with a leaf pair at each step, used on frames, china and paper.
void _sprig(
  _Pen pen,
  double x,
  double y,
  double angle,
  double length, {
  Color color = _leafDark,
}) {
  pen.canvas
    ..save()
    ..translate(x, y)
    ..rotate(angle);
  pen.line(
    Path()
      ..moveTo(0, 0)
      ..lineTo(length, 0),
    color: color,
    width: 0.9,
  );
  for (var at = length * 0.2; at < length; at += 4) {
    for (final side in [-1.0, 1.0]) {
      pen.flat(
        Path()
          ..moveTo(at, 0)
          ..quadraticBezierTo(at + 1, side * 3.4, at + 5, side * 3.2)
          ..quadraticBezierTo(at + 4, side * 0.6, at, 0),
        color,
      );
    }
  }
  pen.canvas.restore();
}

/// Light running down glass or glaze.
void _gleam(_Pen pen, double x, double top, double bottom, {double w = 3}) =>
    pen
      ..line(
        Path()
          ..moveTo(x, top)
          ..lineTo(x, bottom),
        color: _shine,
        width: w,
      )
      ..line(
        Path()
          ..moveTo(x + w * 1.7, top + 2)
          ..lineTo(x + w * 1.7, top + (bottom - top) * 0.45),
        color: _shine,
        width: w * 0.4,
      );

void _steam(_Pen pen, double x, double bottom) {
  for (final (dx, h) in [(-8.0, 26.0), (3.0, 36.0), (13.0, 24.0)]) {
    pen.line(
      Path()
        ..moveTo(x + dx, bottom)
        ..cubicTo(
          x + dx - 9,
          bottom - h * 0.35,
          x + dx + 9,
          bottom - h * 0.6,
          x + dx,
          bottom - h,
        ),
      color: const Color(0xB3FFF8EA),
      width: 3,
    );
  }
}

void _pot(_Pen pen, double cx, double top, double bottom) {
  pen
    ..shape(
      Path()
        ..moveTo(cx - 20, top + 6)
        ..lineTo(cx + 20, top + 6)
        ..lineTo(cx + 14, bottom)
        ..lineTo(cx - 14, bottom)
        ..close(),
      const Color(0xFFC8744A),
    )
    ..box(
      Rect.fromLTRB(cx - 23, top, cx + 23, top + 10),
      const Color(0xFFD98A5E),
    )
    ..line(
      _curve(cx - 18, top + 13.5, cx, top + 16, cx + 18, top + 13.5),
      color: const Color(0x66602A14),
      width: 2,
    )
    ..hatch(
      Offset(cx - 12, bottom - 14),
      Offset(cx + 10, bottom - 7),
      5,
      const Offset(4, 0.6),
      const Color(0x59803C1E),
    );
  _gleam(pen, cx - 13, top + 18, bottom - 10, w: 2.2);
}

void _fern(_Pen pen) {
  const cx = 46.0, base = 86.0;
  const line = Color(0xFF34502A);
  final light = Path(), dark = Path(), stems = Path();
  for (final (tipX, tipY, bend) in [
    (4.0, 62.0, -26.0),
    (88.0, 62.0, 26.0),
    (12.0, 26.0, -20.0),
    (80.0, 24.0, 20.0),
    (30.0, 6.0, -8.0),
    (62.0, 4.0, 8.0),
    (46.0, 16.0, 0.0),
  ]) {
    final stem = Path()
      ..moveTo(cx, base)
      ..quadraticBezierTo(cx + bend * 0.7, tipY + 8, tipX, tipY);
    for (final metric in stem.computeMetrics()) {
      for (var i = 2; i <= 11; i++) {
        final t = metric.getTangentForOffset(metric.length * i / 11);
        if (t == null) continue;
        final size = 11 * math.sin(math.pi * (0.2 + 0.72 * i / 11)) + 1.5;
        for (final side in [-1, 1]) {
          final angle = t.vector.direction + side * 1.05;
          final end =
              t.position + Offset(math.cos(angle), math.sin(angle)) * size;
          final mid = Offset.lerp(t.position, end, 0.5)!;
          final wide = Offset(-math.sin(angle), math.cos(angle)) * 2.2;
          (i.isEven ? light : dark)
            ..moveTo(t.position.dx, t.position.dy)
            ..quadraticBezierTo(
              mid.dx + wide.dx,
              mid.dy + wide.dy,
              end.dx,
              end.dy,
            )
            ..quadraticBezierTo(
              mid.dx - wide.dx,
              mid.dy - wide.dy,
              t.position.dx,
              t.position.dy,
            );
        }
      }
    }
    stems.addPath(stem, Offset.zero);
  }
  pen
    ..shape(light, const Color(0xFF6E9450), line: line, width: 0.6)
    ..shape(dark, const Color(0xFF557A3E), line: line, width: 0.6)
    ..line(stems, color: line, width: 1.2);
  _pot(pen, cx, 84, 127);
}

void _pearls(_Pen pen) {
  _pot(pen, 42, 52, 103);
  const green = Color(0xFF8FAE6A);
  for (final (x, length) in [
    (14.0, 46.0),
    (22.0, 30.0),
    (31.0, 42.0),
    (41.0, 24.0),
    (52.0, 38.0),
    (61.0, 28.0),
    (70.0, 48.0),
  ]) {
    pen.line(
      Path()
        ..moveTo(42 + (x - 42) * 0.6, 48)
        ..quadraticBezierTo(x, 50, x, 52 + length),
      color: const Color(0xFF55743F),
      width: 1,
    );
    for (var y = 0.0; y <= length; y += 6.5) {
      final at = Offset(x + ((y ~/ 6.5).isEven ? 1.2 : -1.2), 52 + y);
      pen.oval(
        Rect.fromCircle(center: at, radius: 3.3),
        green,
        line: const Color(0xFF41592F),
        width: 0.8,
      );
      pen.dot(at.dx - 1.1, at.dy - 1.1, 0.9, _shine);
    }
  }
  for (var i = 0; i < 26; i++) {
    final angle = i * 2.4;
    final r = 4.4 * math.sqrt(i);
    final at = Offset(
      42 + r * 1.2 * math.cos(angle),
      44 + r * 0.5 * math.sin(angle),
    );
    pen.oval(
      Rect.fromCircle(center: at, radius: 4),
      i % 3 == 0 ? const Color(0xFFA7C382) : green,
      line: const Color(0xFF41592F),
      width: 0.8,
    );
    pen.dot(at.dx - 1.3, at.dy - 1.3, 1.1, _shine);
  }
}

void _flame(_Pen pen, double x, double y) {
  pen
    ..glow(x, y - 6, 42, const Color(0x99FFE08A))
    ..line(
      Path()
        ..moveTo(x, y + 5)
        ..lineTo(x, y),
    )
    ..shape(
      Path()
        ..moveTo(x, y - 17)
        ..cubicTo(x + 8, y - 6, x + 5, y + 1, x, y + 1)
        ..cubicTo(x - 5, y + 1, x - 8, y - 6, x, y - 17)
        ..close(),
      const Color(0xFFFFC34D),
      line: const Color(0xFFB9651B),
      width: 1,
    )
    ..dot(x, y - 4, 2.4, const Color(0xFFFFF6CF));
}

Path _heart(double x, double y, double r) => Path()
  ..moveTo(x, y + r)
  ..cubicTo(x - r * 2, y - r * 0.3, x - r * 0.8, y - r * 1.5, x, y - r * 0.4)
  ..cubicTo(x + r * 0.8, y - r * 1.5, x + r * 2, y - r * 0.3, x, y + r)
  ..close();

void _mug(_Pen pen) {
  const glaze = Color(0xFF6F9CC4), white = Color(0xFFF7FAFB);
  _steam(pen, 44, 40);
  final handle = Path()
    ..moveTo(20, 56)
    ..cubicTo(-4, 50, -2, 92, 24, 88);
  final cup = Path()
    ..moveTo(16, 46)
    ..lineTo(72, 46)
    ..cubicTo(72, 74, 70, 92, 62, 103)
    ..lineTo(26, 103)
    ..cubicTo(18, 92, 16, 74, 16, 46)
    ..close();
  pen
    ..line(handle, width: 9.5)
    ..line(handle, color: glaze, width: 6.6)
    ..line(handle.shift(const Offset(-1, -1)), color: _shine, width: 1.4)
    ..shape(cup, glaze)
    ..clip(cup, () {
      for (final (x, y, s) in [
        (31.0, 67.0, 1.0),
        (57.0, 81.0, 1.1),
        (31.0, 93.0, 0.8),
        (66.0, 60.0, 0.7),
      ]) {
        final cloud = Path()
          ..moveTo(x - 10 * s, y)
          ..cubicTo(
            x - 15 * s,
            y - 6 * s,
            x - 8 * s,
            y - 9 * s,
            x - 5 * s,
            y - 6 * s,
          )
          ..cubicTo(
            x - 4 * s,
            y - 13 * s,
            x + 5 * s,
            y - 12 * s,
            x + 5 * s,
            y - 6 * s,
          )
          ..cubicTo(x + 11 * s, y - 9 * s, x + 14 * s, y - 2 * s, x + 9 * s, y)
          ..close();
        pen
          ..flat(cloud, white)
          ..line(cloud, color: const Color(0xFF3F6488), width: 0.8)
          ..line(
            _curve(x - 5 * s, y - 3 * s, x, y - 0.8 * s, x + 5 * s, y - 3 * s),
            color: const Color(0xFFB6CBDC),
            width: 1,
          );
      }
      for (final (x, y) in [
        (46.0, 62.0),
        (43.0, 74.0),
        (26.0, 80.0),
        (47.0, 94.0),
        (66.0, 92.0),
        (60.0, 68.0),
      ]) {
        pen.line(
          Path()
            ..moveTo(x, y - 2.4)
            ..lineTo(x - 1, y + 1.6),
          color: const Color(0xFFD3E4F0),
          width: 1.6,
        );
      }
    })
    ..line(cup)
    ..oval(const Rect.fromLTWH(16, 40, 56, 12), const Color(0xFFDCE9F2))
    ..oval(
      const Rect.fromLTWH(20.5, 42.3, 47, 8),
      const Color(0xFF7B4B2C),
      width: 0.8,
    )
    ..line(
      _curve(27, 46.6, 38, 43.6, 50, 45),
      color: const Color(0xFFC99A6C),
      width: 1.4,
    )
    ..line(
      _curve(36, 48.6, 46, 49.4, 56, 46.8),
      color: const Color(0xFFC99A6C),
      width: 1,
    );
  _gleam(pen, 21, 54, 78, w: 2.6);
}

void _candle(_Pen pen) {
  const glass = Color(0xFFB9702E);
  _flame(pen, 26, 26);
  final jar = Path()
    ..moveTo(9, 33)
    ..lineTo(43, 33)
    ..cubicTo(43, 38, 50, 38, 50, 45)
    ..lineTo(49, 78)
    ..quadraticBezierTo(48, 83, 43, 83)
    ..lineTo(9, 83)
    ..quadraticBezierTo(4, 83, 3, 78)
    ..lineTo(2, 45)
    ..cubicTo(2, 38, 9, 38, 9, 33)
    ..close();
  pen
    ..shape(jar, glass)
    ..clip(jar, () {
      pen
        ..glow(26, 40, 30, const Color(0xE6FFDC8C))
        ..flat(
          Path()..addRect(const Rect.fromLTWH(0, 78, 54, 7)),
          const Color(0x59401C08),
        );
    })
    ..line(jar)
    ..box(
      const Rect.fromLTWH(7, 27, 38, 7),
      const Color(0xFFE3B873),
      radius: 2.5,
    )
    ..oval(
      const Rect.fromLTWH(10, 27.4, 32, 4.6),
      const Color(0xFFFFF0CC),
      line: const Color(0xFFA8692D),
      width: 0.8,
    )
    ..line(
      Path()
        ..moveTo(26, 30)
        ..lineTo(26, 24.5),
      width: 1.5,
    )
    ..box(
      const Rect.fromLTWH(8, 48, 36, 27),
      const Color(0xFFF9EFD9),
      width: 1.1,
    )
    ..line(
      Path()..addRect(const Rect.fromLTWH(10.4, 50.4, 31.2, 22.2)),
      color: const Color(0x99A8692D),
      width: 0.7,
    )
    ..write('warm', 26, 56.6, 9)
    ..write('pages', 26, 64.4, 9)
    ..shape(_heart(26, 70, 1.6), const Color(0xFFC9705A), width: 0.4);
  _gleam(pen, 5.4, 48, 72, w: 2);
}

void _lamp(_Pen pen) {
  const shade = Color(0xFFFFE3A0), pleat = Color(0xFFB57F35);
  pen
    ..glow(41, 44, 76, const Color(0x99FFE39A))
    ..shape(
      _turned(41, [
        (4, 60),
        (4, 72),
        (9, 75),
        (4, 79),
        (7, 84),
        (17, 92),
        (16, 106),
        (6, 114),
        (5, 118),
        (11, 121),
        (12, 125),
      ]),
      const Color(0xFFB27C48),
    );
  for (final (w, y) in [
    (8.0, 75.5),
    (15.0, 90.0),
    (15.6, 104.0),
    (9.0, 121.5),
  ]) {
    pen.line(
      _curve(41 - w, y, 41, y + 3, 41 + w, y),
      color: const Color(0xFF6B4320),
      width: 1,
    );
  }
  _gleam(pen, 31, 91, 104, w: 2.6);
  pen
    ..shape(
      _turned(41, [(12, 124), (22, 127), (25, 131), (25, 137)]),
      const Color(0xFF8D5F39),
    )
    ..line(
      _curve(18, 131.5, 41, 134, 64, 131.5),
      color: const Color(0xFF5C3518),
      width: 0.9,
    );
  final cone = Path()
    ..moveTo(23, 6)
    ..quadraticBezierTo(41, 9, 59, 6)
    ..lineTo(79, 62)
    ..quadraticBezierTo(41, 70, 3, 62)
    ..close();
  pen
    ..shape(cone, shade)
    ..clip(cone, () {
      pen.glow(41, 48, 40, const Color(0xCCFFF9DE));
      for (var i = 1; i < 15; i++) {
        final t = i / 15;
        pen.line(
          Path()
            ..moveTo(23 + 36 * t, 6)
            ..lineTo(3 + 76 * t, 68),
          color: pleat.withValues(alpha: i.isEven ? 0.5 : 0.25),
          width: i.isEven ? 1 : 0.7,
        );
      }
      pen
        ..line(_curve(21, 10.5, 41, 13.5, 61, 10.5), color: pleat, width: 1)
        ..line(_curve(4, 57.6, 41, 65.6, 78, 57.6), color: pleat, width: 1);
    })
    ..line(cone);
  for (var i = 0; i <= 12; i++) {
    final t = i / 12, y = 64 + 8 * 2 * t * (1 - t);
    pen
      ..line(
        Path()
          ..moveTo(4 + 74 * t, y)
          ..lineTo(4 + 74 * t, y + 3),
        color: pleat,
        width: 1,
      )
      ..dot(4 + 74 * t, y + 4, 1.6, const Color(0xFFD9A24E));
  }
  final chain = Path()
    ..moveTo(52, 68)
    ..lineTo(52, 82);
  pen
    ..line(chain, color: _brassDark, width: 1)
    ..oval(
      Rect.fromCircle(center: const Offset(52, 84), radius: 2.3),
      _brass,
      line: _brassDark,
      width: 0.8,
    );
}

void _picture(
  _Pen pen,
  void Function(_Pen, Rect) scene, {
  Color frame = const Color(0xFFAD7745),
}) {
  const inner = Rect.fromLTWH(11, 11, 62, 84);
  _frame(pen, const Rect.fromLTWH(1, 1, 82, 104), 9, frame);
  pen.shape(
    Path()..addRect(const Rect.fromLTWH(9, 9, 66, 88)),
    const Color(0xFFFFF6E3),
    width: 1,
  );
  pen
    ..clip(Path()..addRect(inner), () => scene(pen, inner))
    ..line(Path()..addRect(inner), width: 1)
    ..flat(
      Path()
        ..moveTo(52, 11)
        ..lineTo(64, 11)
        ..lineTo(28, 95)
        ..lineTo(16, 95)
        ..close(),
      const Color(0x1FFFFFFF),
    );
}

void _hill(_Pen pen, Rect r, double left, double peak, double right, Color c) =>
    pen.shape(
      Path()
        ..moveTo(r.left - 2, r.top + left)
        ..quadraticBezierTo(
          r.center.dx,
          r.top + peak,
          r.right + 2,
          r.top + right,
        )
        ..lineTo(r.right + 2, r.bottom + 2)
        ..lineTo(r.left - 2, r.bottom + 2)
        ..close(),
      c,
      width: 0.9,
    );

void _tree(_Pen pen, double x, double y, double s, Color color) {
  pen.box(
    Rect.fromLTWH(x - 1.2 * s, y - 5 * s, 2.4 * s, 6 * s),
    const Color(0xFF7C4E30),
    width: 0.7,
  );
  for (final (dx, dy, r) in [
    (-3.4, -8.0, 4.2),
    (3.4, -8.0, 4.2),
    (0.0, -12.0, 4.8),
  ]) {
    pen.oval(
      Rect.fromCircle(center: Offset(x + dx * s, y + dy * s), radius: r * s),
      color,
      line: _leafLine,
      width: 0.7,
    );
  }
}

void _cottageScene(_Pen pen, Rect r) {
  pen
    ..flat(Path()..addRect(r), const Color(0xFFCFE2E3))
    ..flat(
      Path()
        ..addOval(const Rect.fromLTWH(13, 20, 20, 6))
        ..addOval(const Rect.fromLTWH(18, 17, 11, 7)),
      const Color(0xE6FFFFFF),
    );
  _hill(pen, r, 44, 24, 50, const Color(0xFF9DBB85));
  _tree(pen, 20, 60, 1.1, const Color(0xFF7FA266));
  _tree(pen, 66, 62, 1.3, const Color(0xFF6B9155));
  pen
    ..line(
      Path()
        ..moveTo(54, 36)
        ..cubicTo(48, 31, 60, 28, 54, 22)
        ..cubicTo(50, 18, 58, 16, 57, 13),
      color: const Color(0xCCFFFFFF),
      width: 2.4,
    )
    ..box(
      const Rect.fromLTWH(51, 37, 5, 12),
      const Color(0xFFB98A6A),
      width: 0.9,
    )
    ..box(
      const Rect.fromLTWH(28, 52, 30, 22),
      const Color(0xFFF4DDB5),
      width: 1.1,
    )
    ..shape(
      Path()
        ..moveTo(23, 54)
        ..lineTo(33, 38)
        ..lineTo(53, 38)
        ..lineTo(63, 54)
        ..close(),
      const Color(0xFFB25D42),
      width: 1.1,
    );
  for (final (y, from, to) in [(43.0, 31.0, 55.0), (48.5, 27.5, 58.5)]) {
    for (var x = from; x < to; x += 4) {
      pen.line(
        _curve(x, y, x + 2, y + 2.6, x + 4, y),
        color: const Color(0xFF7A3524),
        width: 0.7,
      );
    }
  }
  for (final x in [31.0, 49.0]) {
    pen
      ..box(Rect.fromLTWH(x, 58, 6.5, 7), const Color(0xFFFFD983), width: 0.8)
      ..line(
        Path()
          ..moveTo(x + 3.25, 58)
          ..lineTo(x + 3.25, 65)
          ..moveTo(x, 61.5)
          ..lineTo(x + 6.5, 61.5),
        width: 0.6,
      );
  }
  pen
    ..box(
      const Rect.fromLTWH(40, 60, 7, 14),
      const Color(0xFF7C4E30),
      width: 0.9,
    )
    ..dot(45.4, 67.5, 0.7, const Color(0xFFFFD983));
  _hill(pen, r, 66, 58, 64, const Color(0xFF78995E));
  pen
    ..shape(
      Path()
        ..moveTo(40, 73)
        ..cubicTo(38, 80, 24, 82, 28, 97)
        ..lineTo(48, 97)
        ..cubicTo(38, 86, 50, 80, 47, 73)
        ..close(),
      const Color(0xFFE6CB98),
      line: const Color(0xFF9A7A4A),
      width: 0.7,
    )
    ..hatch(
      const Offset(14, 86),
      const Offset(27, 82),
      6,
      const Offset(1, -3.4),
      _leafLine,
    )
    ..hatch(
      const Offset(50, 92),
      const Offset(70, 88),
      8,
      const Offset(1, -3.4),
      _leafLine,
    );
  for (final (x, y, c) in [
    (16.0, 80.0, const Color(0xFFF0B9A6)),
    (22.0, 89.0, const Color(0xFFFFF3D6)),
    (55.0, 84.0, const Color(0xFFF0B9A6)),
    (66.0, 81.0, const Color(0xFFFFF3D6)),
    (60.0, 91.0, const Color(0xFFD9786E)),
    (15.0, 92.0, const Color(0xFFD9786E)),
  ]) {
    pen
      ..dot(x, y, 2, c)
      ..dot(x, y, 0.7, const Color(0xFFE0A030));
  }
}

void _sunriseScene(_Pen pen, Rect r) {
  pen.canvas.drawRect(
    r,
    Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFF7CFB4), Color(0xFFFDEEC6)],
      ).createShader(r),
  );
  for (var i = 0; i < 17; i++) {
    final a = math.pi + i * math.pi / 16, long = i.isEven;
    pen.line(
      Path()
        ..moveTo(42 + 18 * math.cos(a), 62 + 18 * math.sin(a))
        ..lineTo(
          42 + (long ? 40 : 28) * math.cos(a),
          62 + (long ? 40 : 28) * math.sin(a),
        ),
      color: long ? const Color(0xFFE7A23C) : const Color(0xFFF0BE68),
      width: long ? 1.8 : 1.2,
    );
  }
  pen
    ..glow(42, 62, 30, const Color(0x80FFF3C0))
    ..oval(
      Rect.fromCircle(center: const Offset(42, 62), radius: 14),
      const Color(0xFFF6B94A),
    );
  for (final (x, y) in [(20.0, 26.0), (27.0, 22.0), (62.0, 24.0)]) {
    pen.line(
      Path()
        ..moveTo(x - 3.4, y - 1.4)
        ..quadraticBezierTo(x - 1, y - 2.4, x, y)
        ..quadraticBezierTo(x + 1, y - 2.4, x + 3.4, y - 1.4),
      width: 0.9,
    );
  }
  _hill(pen, r, 50, 44, 56, const Color(0xFFC2D3AE));
  _hill(pen, r, 60, 48, 62, const Color(0xFFA9C39A));
  _tree(pen, 19, 76, 0.8, const Color(0xFF7FA266));
  _tree(pen, 26, 74, 0.6, const Color(0xFF7FA266));
  _hill(pen, r, 74, 56, 64, const Color(0xFF86AB86));
  for (var i = 0; i < 5; i++) {
    pen.line(
      _curve(24 + i * 11, 97, 32 + i * 8, 82, 44 + i * 5, 76 + i * 0.6),
      color: const Color(0x806A8F6A),
      width: 0.9,
    );
  }
}

void _starScene(_Pen pen, Rect r) {
  pen
    ..flat(Path()..addRect(r), const Color(0xFF27335C))
    ..line(
      Path()
        ..addOval(Rect.fromCircle(center: const Offset(42, 51), radius: 28)),
      color: const Color(0xCCE6D9A8),
      width: 0.9,
    )
    ..line(
      Path()
        ..addOval(Rect.fromCircle(center: const Offset(42, 51), radius: 26)),
      color: const Color(0x66E6D9A8),
      width: 0.6,
    );
  for (var i = 0; i < 36; i++) {
    final a = i * math.pi / 18, d = Offset(math.cos(a), math.sin(a));
    final from = const Offset(42, 51) + d * 26,
        to = const Offset(42, 51) + d * 28;
    pen.line(
      Path()
        ..moveTo(from.dx, from.dy)
        ..lineTo(to.dx, to.dy),
      color: const Color(0x99E6D9A8),
      width: 0.6,
    );
  }
  for (final (w, h) in [(18.0, 52.0), (52.0, 18.0)]) {
    pen.line(
      Path()..addOval(
        Rect.fromCenter(center: const Offset(42, 51), width: w, height: h),
      ),
      color: const Color(0x40DCE1F5),
      width: 0.6,
    );
  }
  const bear = [
    Offset(23, 45),
    Offset(30, 41),
    Offset(36, 44),
    Offset(42, 48),
    Offset(44, 56),
    Offset(54, 57),
    Offset(56, 48),
    Offset(42, 48),
  ];
  const queen = [
    Offset(28, 66),
    Offset(33, 60),
    Offset(38, 67),
    Offset(45, 64),
    Offset(49, 70),
  ];
  for (final points in [bear, queen]) {
    pen.line(
      Path()..addPolygon(points, false),
      color: const Color(0xB3DCE1F5),
      width: 0.8,
    );
    for (final p in points) {
      pen
        ..dot(p.dx, p.dy, 2.6, const Color(0x40F9EFC9))
        ..dot(p.dx, p.dy, 1.4, const Color(0xFFF9EFC9));
    }
  }
  for (var i = 0; i < 26; i++) {
    pen.dot(
      13 + (i * 41) % 58,
      13 + (i * 67) % 80,
      i % 4 == 0 ? 0.9 : 0.5,
      const Color(0xCCFFF9E6),
    );
  }
  pen
    ..flat(
      Path.combine(
        PathOperation.difference,
        Path()..addOval(const Rect.fromLTWH(38, 27, 11, 11)),
        Path()..addOval(const Rect.fromLTWH(41.6, 25.4, 10.4, 10.4)),
      ),
      const Color(0xFFF6DE9A),
    )
    ..write('night sky', 42, 88, 9, color: const Color(0xFFE6D9A8));
}

void _teacups(_Pen pen) {
  pen
    ..oval(const Rect.fromLTWH(1, 100, 78, 11), const Color(0xFFF8EEDC))
    ..line(
      Path()..addOval(const Rect.fromLTWH(6, 101.6, 68, 7)),
      color: const Color(0xFFB8724C),
      width: 1,
    );
  for (final (i, (x, y, w, fill, trim)) in [
    (9.0, 72.0, 56.0, const Color(0xFFFBF2E1), const Color(0xFFA7613C)),
    (12.0, 42.0, 50.0, const Color(0xFFE9B98C), const Color(0xFFFBF2E1)),
    (15.0, 14.0, 44.0, const Color(0xFFFBF2E1), const Color(0xFF6B8C78)),
  ].indexed) {
    final handle = Path()
      ..moveTo(x + w - 3, y + 8)
      ..cubicTo(x + w + 16, y + 4, x + w + 10, y + 25, x + w - 8, y + 22);
    final cup = Path()
      ..moveTo(x, y + 3)
      ..lineTo(x + w, y + 3)
      ..cubicTo(x + w, y + 20, x + w - 10, y + 30, x + w - 16, y + 33)
      ..lineTo(x + 16, y + 33)
      ..cubicTo(x + 10, y + 30, x, y + 20, x, y + 3)
      ..close();
    pen
      ..line(handle, width: 5.6)
      ..line(handle, color: fill, width: 3)
      ..shape(cup, fill)
      ..clip(cup, () {
        if (i == 1) {
          for (var s = 0; s < 9; s++) {
            final t = (s + 0.5) / 9;
            pen.line(
              _curve(
                x + w * t,
                y,
                x + w * (0.5 + (t - 0.5) * 0.95),
                y + 18,
                x + w * (0.5 + (t - 0.5) * 0.4),
                y + 34,
              ),
              color: trim,
              width: 2.2,
            );
          }
        } else {
          for (var s = 0; s < 5; s++) {
            final cx = x + w * (s + 0.5) / 5;
            if (i == 0) {
              // coffee beans
              pen.canvas
                ..save()
                ..translate(cx, y + 17)
                ..rotate(s.isEven ? 0.6 : -0.6);
              pen
                ..oval(
                  Rect.fromCenter(center: Offset.zero, width: 5.4, height: 8),
                  trim,
                  width: 0.7,
                )
                ..line(
                  _curve(0, -3.4, 1.4, 0, 0, 3.4),
                  color: fill,
                  width: 0.8,
                );
              pen.canvas.restore();
            } else {
              _sprig(pen, cx - 3, y + 21, -0.9, 10, color: trim);
              pen.dot(cx + 3.4, y + 12, 1.5, const Color(0xFFD9786E));
            }
          }
          pen
            ..line(
              _curve(x, y + 8.4, x + w / 2, y + 11, x + w, y + 8.4),
              color: trim,
              width: 1.1,
            )
            ..line(
              _curve(x + 6, y + 25, x + w / 2, y + 28, x + w - 6, y + 25),
              color: trim,
              width: 1.1,
            );
        }
      })
      ..line(cup)
      ..oval(Rect.fromLTWH(x, y - 2, w, 9), const Color(0xFFFFF8EA))
      ..oval(
        Rect.fromLTWH(x + 4, y, w - 8, 5.6),
        const Color(0xFFE3D3B8),
        line: const Color(0xFFA08A66),
        width: 0.6,
      )
      ..line(
        _curve(x + 4, y + 9, x + 5, y + 17, x + 9, y + 23),
        color: _shine,
        width: 2,
      );
  }
}

void _press(_Pen pen) {
  const steel = Color(0xFFB4AFA5), dark = Color(0xFF4D4037);
  final handle = Path()
    ..moveTo(18, 48)
    ..cubicTo(4, 46, 5, 50, 5, 58)
    ..lineTo(5, 96)
    ..cubicTo(5, 105, 6, 105, 18, 104);
  pen
    ..line(handle, width: 8.6)
    ..line(handle, color: dark, width: 5.8)
    ..line(
      handle.shift(const Offset(-1.4, 0)),
      color: const Color(0x66FFFFFF),
      width: 1,
    )
    ..line(
      Path()
        ..moveTo(44, 10)
        ..lineTo(44, 60),
      width: 3.4,
    )
    ..line(
      Path()
        ..moveTo(44, 10)
        ..lineTo(44, 60),
      color: steel,
      width: 1.5,
    )
    ..oval(const Rect.fromLTWH(37, 1, 14, 13), dark)
    ..line(_curve(40, 6, 41.5, 3.8, 44, 3.6), color: _shine, width: 1.6)
    ..shape(
      Path()
        ..moveTo(68, 38)
        ..lineTo(76, 34)
        ..lineTo(72, 46)
        ..close(),
      steel,
    )
    ..shape(
      Path()
        ..moveTo(16, 36)
        ..cubicTo(20, 18, 68, 18, 72, 36)
        ..close(),
      steel,
    )
    ..line(_curve(23, 31, 30, 24.6, 41, 24), color: _shine, width: 2.4)
    ..line(
      _curve(18, 33.6, 44, 36.4, 70, 33.6),
      color: const Color(0xFF6E675C),
      width: 0.8,
    );
  final glass = Path()..addRect(const Rect.fromLTWH(17, 40, 54, 84));
  pen
    ..flat(glass, const Color(0xB3EAE8DE))
    ..clip(glass, () {
      pen
        ..flat(
          Path()..addRect(const Rect.fromLTWH(17, 72, 54, 50)),
          const Color(0xFF5E341C),
        )
        ..flat(
          Path()..addRect(const Rect.fromLTWH(17, 72, 20, 50)),
          const Color(0x33C98A50),
        )
        ..flat(
          Path()..addRect(const Rect.fromLTWH(17, 67, 54, 7)),
          const Color(0xFFD3A871),
        );
      for (var i = 0; i < 17; i++) {
        pen.oval(
          Rect.fromCircle(
            center: Offset(19 + i * 3.2, 69 + (i * 5) % 4 * 0.9),
            radius: 1.3 + (i % 3) * 0.4,
          ),
          const Color(0xFFEBD0A2),
          line: const Color(0xFF9A6B3F),
          width: 0.5,
        );
      }
      pen
        ..box(const Rect.fromLTWH(19, 59, 50, 5), steel, width: 1)
        ..hatch(
          const Offset(22, 60),
          const Offset(66, 60),
          16,
          const Offset(1.4, 3),
          const Color(0xFF6E675C),
          width: 0.6,
        );
      for (final (x, y) in [
        (30.0, 86.0),
        (52.0, 94.0),
        (40.0, 108.0),
        (61.0, 84.0),
      ]) {
        pen.line(
          Path()..addOval(Rect.fromCircle(center: Offset(x, y), radius: 1.3)),
          color: const Color(0x80E0B27E),
          width: 0.7,
        );
      }
    })
    ..line(glass);
  for (final x in [24.0, 64.0]) {
    pen
      ..line(
        Path()
          ..moveTo(x, 42)
          ..lineTo(x, 122),
        width: 3.4,
      )
      ..line(
        Path()
          ..moveTo(x, 42)
          ..lineTo(x, 122),
        color: const Color(0xFFD0CBC0),
        width: 1.8,
      );
  }
  for (final y in [36.0, 98.0, 120.0]) {
    pen
      ..box(Rect.fromLTWH(15, y, 58, 7), steel)
      ..line(
        Path()
          ..moveTo(19, y + 2.2)
          ..lineTo(50, y + 2.2),
        color: _shine,
        width: 1.3,
      );
  }
  _gleam(pen, 31, 48, 92, w: 3);
  for (final x in [19.0, 69.0]) {
    pen.oval(
      Rect.fromCenter(center: Offset(x, 129), width: 7, height: 5),
      dark,
      width: 1,
    );
  }
}

void _dog(_Pen pen) {
  const white = Color(0xFFFBF1DF), brown = Color(0xFFB6723E);
  const dark = Color(0xFF5B4032), fur = Color(0x8C6B4A30);
  final tail = Path()
    ..moveTo(62, 100)
    ..cubicTo(80, 98, 78, 82, 73, 74);
  final body = Path()
    ..moveTo(26, 50)
    ..cubicTo(18, 74, 17, 96, 21, 111)
    ..lineTo(66, 111)
    ..cubicTo(76, 92, 62, 66, 53, 50)
    ..close();
  pen
    ..line(tail, width: 7.4)
    ..line(tail, color: brown, width: 4.8)
    ..dot(73, 74.4, 2.2, white)
    ..shape(body, white)
    ..clip(body, () {
      pen
        ..shape(
          Path()
            ..moveTo(46, 50)
            ..cubicTo(56, 66, 50, 82, 58, 90)
            ..cubicTo(64, 96, 70, 100, 80, 98)
            ..lineTo(78, 50)
            ..close(),
          dark,
          width: 0.8,
        )
        ..shape(
          Path()
            ..moveTo(14, 58)
            ..cubicTo(28, 62, 26, 76, 16, 86)
            ..close(),
          brown,
          width: 0.8,
        )
        ..hatch(
          const Offset(34, 62),
          const Offset(41, 80),
          6,
          const Offset(0.6, 5),
          const Color(0x80B9A58C),
        )
        ..hatch(
          const Offset(41, 64),
          const Offset(35, 78),
          5,
          const Offset(-0.6, 5),
          const Color(0x80B9A58C),
        )
        ..hatch(
          const Offset(57, 64),
          const Offset(66, 88),
          7,
          const Offset(2, 5),
          const Color(0x66C49A78),
        );
    })
    ..line(body)
    ..line(_curve(50, 110, 48, 86, 64, 86), width: 1.2);
  for (final x in [22.0, 37.0]) {
    pen
      ..box(Rect.fromLTWH(x, 78, 13, 33), white, radius: 6)
      ..line(
        Path()
          ..moveTo(x + 4.4, 106)
          ..lineTo(x + 4.4, 110)
          ..moveTo(x + 8.6, 106)
          ..lineTo(x + 8.6, 110),
        width: 0.9,
      );
  }
  pen
    ..oval(const Rect.fromLTWH(48, 101, 24, 10), white)
    ..line(
      Path()
        ..moveTo(54, 106)
        ..lineTo(53, 110)
        ..moveTo(59, 107)
        ..lineTo(58, 110.6),
      width: 0.9,
    );
  final collar = _curve(23, 57, 39, 66, 55, 57);
  pen
    ..line(collar, width: 6)
    ..line(collar, color: const Color(0xFF4F7C8C), width: 3.8)
    ..oval(
      Rect.fromCircle(center: const Offset(39, 65.6), radius: 3.8),
      _brass,
      line: _brassDark,
      width: 1,
    );
  final head = Path()
    ..moveTo(15, 30)
    ..cubicTo(14, 13, 24, 7, 38, 7)
    ..cubicTo(52, 7, 62, 13, 61, 30)
    ..cubicTo(61, 44, 52, 57, 38, 57)
    ..cubicTo(24, 57, 15, 44, 15, 30)
    ..close();
  pen
    ..shape(head, brown)
    ..clip(head, () {
      pen
        ..flat(
          Path()
            ..moveTo(35, 5)
            ..cubicTo(33, 24, 20, 34, 23, 50)
            ..cubicTo(30, 62, 46, 62, 53, 50)
            ..cubicTo(56, 34, 43, 24, 41, 5)
            ..close(),
          white,
        )
        ..hatch(
          const Offset(26, 12),
          const Offset(20, 26),
          6,
          const Offset(-2, 4),
          fur,
        )
        ..hatch(
          const Offset(50, 12),
          const Offset(56, 26),
          6,
          const Offset(2, 4),
          fur,
        );
    })
    ..line(head);
  for (final side in [-1.0, 1.0]) {
    double at(double x) => 38 + side * x;
    pen
      ..shape(
        Path()
          ..moveTo(at(17), 12)
          ..cubicTo(at(36), 13, at(37), 44, at(28), 51)
          ..cubicTo(at(18), 52, at(21), 31, at(13), 19)
          ..close(),
        const Color(0xFF8A5530),
      )
      ..hatch(Offset(at(23), 22), Offset(at(28), 40), 6, Offset(side, 5), fur)
      ..oval(
        Rect.fromCenter(center: Offset(at(10), 31), width: 7.4, height: 8),
        const Color(0xFF3A2416),
        width: 0.8,
      )
      ..dot(at(10) - 1.2, 29.2, 1.4, Colors.white)
      ..dot(at(10) + 1.3, 32.6, 0.7, _shine)
      ..line(
        _curve(at(6), 24.4, at(10), 21.6, at(14), 24.6),
        color: const Color(0xFF6B4020),
        width: 1.3,
      );
    for (final (x, y) in [(7.0, 46.0), (9.6, 44.0), (9.0, 48.4)]) {
      pen.dot(at(x), y, 0.6, const Color(0xFF8A6A50));
    }
  }
  pen
    ..shape(
      Path()
        ..moveTo(32, 38.6)
        ..quadraticBezierTo(38, 35, 44, 38.6)
        ..quadraticBezierTo(43, 44.6, 38, 45)
        ..quadraticBezierTo(33, 44.6, 32, 38.6)
        ..close(),
      const Color(0xFF3A2416),
      width: 0.8,
    )
    ..line(_curve(34.6, 39.4, 37, 37.8, 39.4, 38.6), color: _shine, width: 1.2)
    ..shape(
      Path()
        ..moveTo(35, 50.6)
        ..cubicTo(35, 57, 41, 57, 41, 50.6)
        ..close(),
      const Color(0xFFE08A80),
      width: 0.8,
    )
    ..line(
      Path()
        ..moveTo(29.6, 48.6)
        ..quadraticBezierTo(34.6, 53, 38, 48.6)
        ..quadraticBezierTo(41.4, 53, 46.4, 48.6)
        ..moveTo(38, 45)
        ..lineTo(38, 48.6),
    );
}

void _house(_Pen pen) {
  const wall = Color(0xFFFBF0DC);
  pen
    ..box(const Rect.fromLTWH(38, 8, 8, 20), const Color(0xFFB98A6A))
    ..box(
      const Rect.fromLTWH(36.6, 6, 10.8, 4),
      const Color(0xFF9C6A4D),
      width: 1,
    );
  for (final y in [14.0, 18.0]) {
    pen.line(
      Path()
        ..moveTo(38, y)
        ..lineTo(46, y),
      color: const Color(0xFF7C5236),
      width: 0.6,
    );
  }
  pen
    ..shape(
      Path()
        ..moveTo(8, 81)
        ..lineTo(8, 36)
        ..lineTo(28, 10)
        ..lineTo(48, 36)
        ..lineTo(48, 81)
        ..close(),
      wall,
    )
    ..hatch(
      const Offset(10, 58),
      const Offset(10, 76),
      4,
      const Offset(5, 0),
      const Color(0x80B9A07C),
    )
    ..hatch(
      const Offset(41, 40),
      const Offset(41, 58),
      4,
      const Offset(5, 0),
      const Color(0x80B9A07C),
    );
  final roof = Path()
    ..moveTo(28, 3)
    ..lineTo(56, 38)
    ..lineTo(50, 42)
    ..lineTo(28, 14)
    ..lineTo(6, 42)
    ..lineTo(0, 38)
    ..close();
  pen.shape(roof, const Color(0xFF9C5A40));
  for (var i = 1; i < 7; i++) {
    for (final side in [-1.0, 1.0]) {
      final x = 28 + side * i * 4, y = 6.6 + i * 5;
      pen.line(
        Path()
          ..moveTo(x, y)
          ..lineTo(x - side * 1.6, y + 6.4),
        color: const Color(0xFF5E2F1E),
        width: 0.8,
      );
    }
  }
  pen
    ..oval(
      Rect.fromCircle(center: const Offset(28, 29), radius: 4.6),
      const Color(0xFFFFD983),
      width: 1.1,
    )
    ..line(
      Path()
        ..moveTo(28, 24.6)
        ..lineTo(28, 33.4)
        ..moveTo(23.6, 29)
        ..lineTo(32.4, 29),
      width: 0.7,
    );
  for (final (x, y) in [(13.0, 42.0), (32.0, 42.0), (13.0, 61.0)]) {
    pen
      ..glow(x + 5, y + 5, 12, const Color(0x59FFE08A))
      ..box(Rect.fromLTWH(x, y, 10, 11), const Color(0xFFFFD983), width: 1.1)
      ..line(
        Path()
          ..moveTo(x + 5, y)
          ..lineTo(x + 5, y + 11)
          ..moveTo(x, y + 5.5)
          ..lineTo(x + 10, y + 5.5),
        width: 0.8,
      )
      ..box(
        Rect.fromLTWH(x - 1.6, y + 11, 13.2, 3),
        const Color(0xFFB98A6A),
        radius: 1,
        width: 0.8,
      );
    for (var i = 0; i < 4; i++) {
      pen
        ..dot(x + 0.6 + i * 3, y + 10.4, 1.8, _leafDark)
        ..dot(x + 0.8 + i * 3, y + 9.8, 0.9, const Color(0xFFD9786E));
    }
  }
  pen
    ..shape(
      Path()
        ..moveTo(31, 81)
        ..lineTo(31, 66)
        ..quadraticBezierTo(37, 57, 43, 66)
        ..lineTo(43, 81)
        ..close(),
      const Color(0xFF4F7C74),
      width: 1.2,
    )
    ..line(
      Path()
        ..moveTo(35, 65)
        ..lineTo(35, 80)
        ..moveTo(39, 65)
        ..lineTo(39, 80),
      color: const Color(0x80203C38),
      width: 0.7,
    )
    ..dot(41, 73, 1.1, const Color(0xFFFFD983))
    ..shape(_heart(37, 68, 1.7), const Color(0xFFD9786E), width: 0.5);
}

void _cat(
  _Pen pen,
  Color fur, {
  required Color muzzle,
  Color? stripes,
  List<Color> patches = const [],
  Color line = _ink,
  Color face = _ink,
}) {
  final soft = (stripes ?? Color.lerp(fur, line, 0.55)!).withValues(alpha: 0.6);
  final body = Path()
    ..moveTo(22, 56)
    ..cubicTo(18, 26, 48, 2, 78, 5)
    ..cubicTo(106, 8, 120, 34, 112, 50)
    ..cubicTo(108, 57, 98, 57, 88, 57)
    ..lineTo(28, 57)
    ..close();
  pen
    ..shape(body, fur, line: line)
    ..clip(body, () {
      for (final (i, color) in patches.indexed) {
        pen.flat(
          Path()
            ..addOval(Rect.fromLTWH(48 + i * 34, -8 + i * 9, 36, 30))
            ..addOval(Rect.fromLTWH(60 + i * 26, 4 + i * 14, 22, 20)),
          color,
        );
      }
      if (stripes != null) {
        for (final (x, y, l) in [
          (50.0, 7.0, 15.0),
          (59.0, 3.0, 20.0),
          (69.0, 1.0, 22.0),
          (79.0, 1.0, 22.0),
          (89.0, 3.0, 22.0),
          (99.0, 8.0, 21.0),
          (107.0, 16.0, 18.0),
        ]) {
          // tapered, like a brush mark
          pen.flat(
            Path()
              ..moveTo(x - 2.4, y)
              ..quadraticBezierTo(x + 7, y + l * 0.5, x + 1, y + l)
              ..quadraticBezierTo(x + 2, y + l * 0.5, x + 2.6, y)
              ..close(),
            stripes,
          );
        }
      }
      for (var i = 0; i < 34; i++) {
        final x = 46.0 + (i * 29) % 64, y = 12.0 + (i * 17) % 36;
        pen.line(
          _curve(x, y, x + 2.4, y + 1.4, x + 3.4, y + 4.4),
          color: soft,
          width: 0.8,
        );
      }
    })
    ..line(body, color: line, width: 1.4)
    ..line(
      _curve(78, 50, 78, 30, 100, 32),
      color: line.withValues(alpha: 0.7),
      width: 1.1,
    );

  final tail = Path()
    ..moveTo(108, 47)
    ..cubicTo(94, 58, 70, 54, 56, 50);
  final tailFur = patches.lastOrNull ?? fur;
  pen
    ..line(tail, color: line, width: 11)
    ..line(tail, color: tailFur, width: 8.2)
    ..line(
      tail.shift(const Offset(0, -2)),
      color: Color.lerp(tailFur, Colors.white, 0.28)!,
      width: 1.6,
    );
  if (stripes != null) {
    for (final (x, y) in [
      (66.0, 48.6),
      (75.0, 49.6),
      (84.0, 50.0),
      (93.0, 49.2),
    ]) {
      pen.line(
        _curve(x, y, x + 2.6, y + 3, x + 1, y + 6.4),
        color: stripes,
        width: 2.4,
      );
    }
  }

  for (final (tip, from, to) in [
    (const Offset(9, 15), const Offset(8, 34), const Offset(23, 24)),
    (const Offset(45, 15), const Offset(31, 24), const Offset(47, 34)),
  ]) {
    final middle = (tip + from + to) / 3;
    Offset inside(Offset p) => Offset.lerp(p, middle, 0.36)!;
    pen
      ..shape(
        Path()
          ..moveTo(from.dx, from.dy)
          ..lineTo(tip.dx, tip.dy)
          ..lineTo(to.dx, to.dy)
          ..close(),
        patches.firstOrNull ?? fur,
        line: line,
      )
      ..flat(
        Path()..addPolygon([inside(from), inside(tip), inside(to)], true),
        const Color(0xCCDFA096),
      );
  }
  final head = Path()..addOval(const Rect.fromLTWH(5, 21, 45, 35));
  pen
    ..shape(head, fur, line: line)
    ..clip(head, () {
      if (patches.isNotEmpty) {
        pen.flat(
          Path()..addOval(const Rect.fromLTWH(30, 14, 24, 22)),
          patches.first,
        );
      }
      if (stripes != null) {
        for (final (x, l) in [(20.6, 6.0), (27.5, 8.6), (34.4, 6.0)]) {
          pen.line(
            Path()
              ..moveTo(x, 21)
              ..lineTo(27.5 + (x - 27.5) * 0.8, 22 + l),
            color: stripes,
            width: 2.4,
          );
        }
        for (final (x, d) in [(5.0, 1.0), (50.0, -1.0)]) {
          for (final y in [37.0, 42.0]) {
            pen.line(
              _curve(x, y, x + d * 3, y + 1.4, x + d * 6, y + 1),
              color: stripes,
              width: 1.8,
            );
          }
        }
      }
      pen
        ..hatch(
          const Offset(13, 29),
          const Offset(19, 26),
          3,
          const Offset(-1.6, 3.4),
          soft,
        )
        ..hatch(
          const Offset(37, 26),
          const Offset(43, 29),
          3,
          const Offset(1.6, 3.4),
          soft,
        );
    })
    ..line(head, color: line)
    ..flat(
      Path()
        ..addOval(const Rect.fromLTWH(16, 40, 13, 12.5))
        ..addOval(const Rect.fromLTWH(26, 40, 13, 12.5)),
      muzzle,
    );
  for (final x in [12.0, 33.0]) {
    pen
      ..line(
        _curve(x, 36.4, x + 4.5, 41.6, x + 9, 36.4),
        color: face,
        width: 1.7,
      )
      ..line(
        Path()
          ..moveTo(x + (x < 20 ? 0 : 9), 36.4)
          ..lineTo(x + (x < 20 ? -1.8 : 10.8), 35.4),
        color: face,
        width: 1.1,
      );
  }
  pen
    ..shape(
      Path()
        ..moveTo(24.6, 41.6)
        ..quadraticBezierTo(27.5, 40.4, 30.4, 41.6)
        ..lineTo(27.5, 45)
        ..close(),
      const Color(0xFFD98880),
      line: line,
      width: 0.6,
    )
    ..line(
      Path()
        ..moveTo(23, 47.6)
        ..quadraticBezierTo(26, 50.4, 27.5, 45.6)
        ..quadraticBezierTo(29, 50.4, 32, 47.6),
      color: face,
      width: 1.1,
    );
  for (final (x, d) in [(18.0, -1.0), (37.0, 1.0)]) {
    for (final (y, drop) in [(45.0, -1.4), (47.4, 1.2)]) {
      pen.line(
        _curve(x, y, x + d * 8, y + drop * 0.2, x + d * 15, y + drop),
        color: face.withValues(alpha: 0.6),
        width: 0.7,
      );
    }
  }
  pen
    ..shape(
      Path()..addRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(43, 50, 17, 7.6),
          const Radius.circular(3.8),
        ),
      ),
      patches.isEmpty ? muzzle : fur,
      line: line,
      width: 1.1,
    )
    ..line(
      Path()
        ..moveTo(47, 53.4)
        ..lineTo(46.4, 56.6)
        ..moveTo(50.4, 53.4)
        ..lineTo(50, 56.8),
      color: line,
      width: 0.8,
    );
}

void _bust(_Pen pen) {
  const stone = Color(0xFFF1EADC), vein = Color(0xFFA9998A);
  const line = Color(0xFF5E5046);
  pen
    ..box(const Rect.fromLTWH(13, 115, 40, 8), stone)
    ..shape(
      _turned(33, [
        (13, 98),
        (15, 101),
        (7, 104),
        (8, 110),
        (15, 113),
        (16, 116),
      ]),
      stone,
      line: line,
    )
    ..shape(
      Path()
        ..moveTo(25, 54)
        ..cubicTo(26, 66, 20, 68, 11, 72)
        ..cubicTo(3, 76, 4, 88, 9, 93)
        ..cubicTo(17, 101, 49, 101, 57, 93)
        ..cubicTo(62, 88, 63, 76, 55, 72)
        ..cubicTo(46, 68, 41, 66, 42, 54)
        ..close(),
      stone,
      line: line,
    );
  for (final (x1, y1, cx, cy, x2, y2) in [
    (13.0, 74.0, 24.0, 94.0, 50.0, 94.0),
    (9.0, 80.0, 18.0, 96.0, 38.0, 97.0),
    (20.0, 71.0, 32.0, 87.0, 56.0, 86.0),
    (30.0, 71.0, 40.0, 80.0, 58.0, 79.0),
    (29.0, 58.0, 30.0, 66.0, 27.0, 70.0),
  ]) {
    pen.line(_curve(x1, y1, cx, cy, x2, y2), color: vein, width: 1);
  }
  // hair behind, face, then curls over the brow
  for (var i = 0; i < 9; i++) {
    final a = math.pi * (0.86 + i * 0.16);
    pen.oval(
      Rect.fromCircle(
        center: Offset(33 + 17 * math.cos(a), 28 + 19 * math.sin(a)),
        radius: 7,
      ),
      stone,
      line: line,
      width: 1,
    );
  }
  pen
    ..shape(
      Path()
        ..moveTo(20, 22)
        ..cubicTo(18, 40, 21, 52, 31, 58)
        ..quadraticBezierTo(34, 60, 37, 58)
        ..cubicTo(46, 51, 48, 38, 46, 22)
        ..close(),
      stone,
      line: line,
    )
    ..flat(
      Path()
        ..moveTo(46, 26)
        ..cubicTo(48, 40, 45, 51, 37, 58)
        ..cubicTo(41, 46, 41, 36, 40, 26)
        ..close(),
      const Color(0x40A08C78),
    );
  for (final x in [23.5, 36.0]) {
    pen
      ..line(_curve(x, 32, x + 3.5, 29.5, x + 7.5, 32), color: line, width: 1)
      ..line(_curve(x + 1, 37, x + 4, 34.5, x + 7, 37), color: line, width: 0.9)
      ..line(
        _curve(x + 1, 37, x + 4, 39.5, x + 7, 37),
        color: vein,
        width: 0.8,
      );
  }
  pen
    ..line(
      Path()
        ..moveTo(34, 33)
        ..lineTo(35.5, 44)
        ..quadraticBezierTo(33, 46, 30.5, 44.5),
      color: line,
      width: 0.9,
    )
    ..line(
      Path()
        ..moveTo(28.5, 50)
        ..quadraticBezierTo(31, 48.8, 33, 49.8)
        ..quadraticBezierTo(35, 48.8, 37.5, 50),
      color: line,
      width: 0.9,
    )
    ..line(_curve(29, 50.4, 33, 52.8, 37, 50.4), color: line, width: 0.9);
  for (final (x, y, r) in [
    (20.0, 20.0, 5.5),
    (26.0, 14.0, 6.0),
    (34.0, 12.0, 6.2),
    (42.0, 16.0, 5.8),
    (47.0, 23.0, 5.2),
    (18.0, 28.0, 4.6),
    (30.0, 20.0, 4.6),
    (38.0, 20.0, 4.6),
  ]) {
    pen
      ..oval(
        Rect.fromCircle(center: Offset(x, y), radius: r),
        stone,
        line: line,
        width: 0.9,
      )
      ..line(
        Path()..addArc(
          Rect.fromCircle(center: Offset(x + 0.6, y + 0.6), radius: r * 0.5),
          0.4,
          4.2,
        ),
        color: vein,
        width: 0.9,
      );
  }
}

void _globe(_Pen pen) {
  const c = Offset(42, 48);
  const land = Color(0xFFD8B878), landLine = Color(0xFF8A6A38);
  pen
    ..box(const Rect.fromLTWH(20, 110, 44, 7), const Color(0xFF8A5530))
    ..shape(
      _turned(42, [
        (4, 86),
        (5, 90),
        (9, 92),
        (3, 96),
        (4, 102),
        (14, 106),
        (19, 111),
      ]),
      _brass,
      line: _brassDark,
    );
  final ring = Path()
    ..addArc(Rect.fromCircle(center: c, radius: 39), -1.15, 3.9);
  pen
    ..line(ring, width: 6)
    ..line(ring, color: _brass, width: 3.8)
    ..line(ring, color: const Color(0x99FFF0C4), width: 0.9);
  final ball = Path()..addOval(Rect.fromCircle(center: c, radius: 33));
  pen
    ..shape(ball, const Color(0xFF8DB5AE))
    ..clip(ball, () {
      pen.canvas
        ..save()
        ..translate(c.dx, c.dy)
        ..rotate(0.36);
      for (final w in [14.0, 38.0, 58.0]) {
        pen.line(
          Path()..addOval(
            Rect.fromCenter(center: Offset.zero, width: w, height: 66),
          ),
          color: const Color(0x66476E6C),
          width: 0.7,
        );
      }
      for (final y in [-20.0, 0.0, 20.0]) {
        pen.line(
          _curve(-34, y, 0, y + 7, 34, y),
          color: const Color(0x66476E6C),
          width: 0.7,
        );
      }
      for (final shape in [
        [
          (-28.0, -18.0),
          (-20.0, -27.0),
          (-7.0, -26.0),
          (-3.0, -18.0),
          (-10.0, -12.0),
          (-11.0, -5.0),
          (-16.0, -3.0),
          (-19.0, -10.0),
        ],
        [
          (-13.0, 0.0),
          (-5.0, 1.0),
          (0.0, 7.0),
          (-4.0, 15.0),
          (-8.0, 26.0),
          (-12.0, 18.0),
          (-15.0, 8.0),
        ],
        [
          (6.0, -20.0),
          (16.0, -27.0),
          (30.0, -20.0),
          (33.0, -8.0),
          (22.0, -7.0),
          (18.0, -12.0),
          (9.0, -12.0),
        ],
        [
          (8.0, -7.0),
          (17.0, -7.0),
          (24.0, 1.0),
          (19.0, 7.0),
          (17.0, 17.0),
          (12.0, 16.0),
          (11.0, 5.0),
          (6.0, 0.0),
        ],
      ]) {
        final path = Path();
        for (final (i, p) in shape.indexed) {
          final to = shape[(i + 1) % shape.length];
          final mid = ((p.$1 + to.$1) / 2, (p.$2 + to.$2) / 2);
          if (i == 0) {
            final last = shape.last;
            path.moveTo((p.$1 + last.$1) / 2, (p.$2 + last.$2) / 2);
          }
          path.quadraticBezierTo(p.$1, p.$2, mid.$1, mid.$2);
        }
        pen.shape(path..close(), land, line: landLine, width: 0.9);
      }
      pen
        ..hatch(
          const Offset(-24, -20),
          const Offset(-10, -20),
          6,
          const Offset(2, 5),
          landLine,
        )
        ..hatch(
          const Offset(13, -20),
          const Offset(28, -16),
          6,
          const Offset(2, 5),
          landLine,
        );
      pen.canvas.restore();
      pen
        ..flat(
          Path.combine(
            PathOperation.difference,
            ball,
            Path()..addOval(
              Rect.fromCircle(center: c - const Offset(7, 6), radius: 35),
            ),
          ),
          const Color(0x4D2A1B10),
        )
        ..line(
          Path()..addArc(Rect.fromCircle(center: c, radius: 27), 3.5, 0.8),
          color: _shine,
          width: 3,
        );
    })
    ..line(ball);
  for (final a in [-1.18, 1.96]) {
    pen.oval(
      Rect.fromCircle(
        center: c + Offset(math.cos(a), math.sin(a)) * 38,
        radius: 4,
      ),
      _brass,
      line: _brassDark,
      width: 1,
    );
  }
}

void _clock(_Pen pen) {
  const c = Offset(36, 58), navy = Color(0xFF30465A);
  for (final side in [-1.0, 1.0]) {
    pen
      ..line(
        Path()
          ..moveTo(36 + side * 18, 82)
          ..lineTo(36 + side * 25, 94),
        width: 6,
      )
      ..line(
        Path()
          ..moveTo(36 + side * 18, 82)
          ..lineTo(36 + side * 25, 93.6),
        color: _brass,
        width: 3.4,
      );
    pen.canvas
      ..save()
      ..translate(36 + side * 17, 24)
      ..rotate(side * 0.55);
    pen
      ..line(
        Path()
          ..moveTo(0, 2)
          ..lineTo(0, 9),
        width: 3.4,
      )
      ..shape(
        Path()
          ..moveTo(-13, 4)
          ..cubicTo(-12, -13, 12, -13, 13, 4)
          ..close(),
        _brass,
        line: _brassDark,
      )
      ..line(_curve(-8, 0, -7, -7, -1, -7.5), color: _shine, width: 1.8)
      ..dot(0, -10, 2.2, _brassDark);
    pen.canvas.restore();
  }
  final handle = Path()
    ..moveTo(25, 16)
    ..cubicTo(25, -1, 47, -1, 47, 16);
  pen
    ..line(handle, width: 4.6)
    ..line(handle, color: _brass, width: 2.4)
    ..line(
      Path()
        ..moveTo(36, 30)
        ..lineTo(36, 19),
      width: 2.2,
    )
    ..box(const Rect.fromLTWH(31.5, 14, 9, 6), _brass, width: 1)
    ..oval(Rect.fromCircle(center: c, radius: 31), navy)
    ..oval(
      Rect.fromCircle(center: c, radius: 25.5),
      _brass,
      line: _brassDark,
      width: 1,
    )
    ..oval(Rect.fromCircle(center: c, radius: 23), _cream, width: 1);
  for (var i = 0; i < 60; i++) {
    final a = i * math.pi / 30, d = Offset(math.cos(a), math.sin(a));
    final from = c + d * 21.4, to = c + d * (i % 5 == 0 ? 18.4 : 20.3);
    pen.line(
      Path()
        ..moveTo(from.dx, from.dy)
        ..lineTo(to.dx, to.dy),
      width: i % 5 == 0 ? 1.2 : 0.5,
    );
  }
  for (final (text, x, y) in [
    ('12', 36.0, 45.0),
    ('3', 49.5, 58.0),
    ('6', 36.0, 71.5),
    ('9', 22.5, 58.0),
  ]) {
    pen.write(text, x, y, 9);
  }
  pen
    ..line(
      Path()
        ..moveTo(36, 58)
        ..lineTo(27.5, 52),
      width: 2.2,
    )
    ..line(
      Path()
        ..moveTo(36, 58)
        ..lineTo(44.5, 46.5),
      width: 1.5,
    )
    ..line(
      Path()
        ..moveTo(36, 58)
        ..lineTo(38, 74),
      color: const Color(0xFFB4502F),
      width: 0.8,
    )
    ..dot(36, 58, 2.3, _brassDark)
    ..line(
      Path()..addArc(Rect.fromCircle(center: c, radius: 28.3), 3.4, 1),
      color: _shine,
      width: 1.8,
    );
}

/// A picture frame with a raised inner edge and carved corners.
void _frame(_Pen pen, Rect outer, double border, Color color) {
  final inner = outer.deflate(border);
  final dark = Color.lerp(color, _ink, 0.55)!;
  pen.box(outer, color, radius: 3);
  for (final (from, to) in [
    (outer.topLeft, inner.topLeft),
    (outer.topRight, inner.topRight),
    (outer.bottomLeft, inner.bottomLeft),
    (outer.bottomRight, inner.bottomRight),
  ]) {
    pen.line(
      Path()
        ..moveTo(from.dx, from.dy)
        ..lineTo(to.dx, to.dy),
      color: dark,
      width: 0.9,
    );
  }
  pen
    ..line(
      Path()..addRect(outer.deflate(border * 0.38)),
      color: dark.withValues(alpha: 0.55),
      width: 0.8,
    )
    ..line(
      Path()..addRect(outer.deflate(border * 0.55)),
      color: const Color(0x80FFF3D0),
      width: 0.9,
    );
}

void _quote(_Pen pen) {
  _frame(pen, const Rect.fromLTWH(1, 1, 88, 116), 10, _brass);
  const paper = Rect.fromLTWH(11, 11, 68, 96);
  for (final (x, y) in [(6.0, 6.0), (84.0, 6.0), (6.0, 112.0), (84.0, 112.0)]) {
    pen
      ..oval(
        Rect.fromCircle(center: Offset(x, y), radius: 4),
        const Color(0xFFE0B667),
        line: _brassDark,
        width: 0.9,
      )
      ..dot(x, y, 1.3, _brassDark);
  }
  pen
    ..shape(Path()..addRect(paper), _cream, line: _brassDark)
    ..line(
      Path()..addRect(paper.deflate(4)),
      color: const Color(0x99B08A4C),
      width: 0.7,
    )
    ..write('just one', 45, 31, 15)
    ..write('more', 45, 47, 19, color: const Color(0xFFA24A33))
    ..write('chapter', 45, 64, 16)
    ..shape(_heart(45, 80, 3.4), const Color(0xFFC9705A), width: 0.7);
  _sprig(pen, 40, 92, math.pi + 0.18, 20);
  _sprig(pen, 50, 92, -0.18, 20);
  pen.flat(
    Path()
      ..moveTo(56, 11)
      ..lineTo(70, 11)
      ..lineTo(30, 107)
      ..lineTo(16, 107)
      ..close(),
    const Color(0x24FFFFFF),
  );
}

void _flowers(_Pen pen) {
  final vase = _turned(46, [
    (15, 74),
    (12, 80),
    (10, 86),
    (22, 98),
    (23, 112),
    (12, 122),
    (15, 129),
  ]);
  for (final (x, y) in [
    (20.0, 40.0),
    (34.0, 22.0),
    (56.0, 20.0),
    (72.0, 40.0),
    (46.0, 46.0),
  ]) {
    pen.line(
      Path()
        ..moveTo(x, y)
        ..quadraticBezierTo(46, 70, 46 - (x - 46) * 0.4, 118),
      color: _leafDark,
      width: 2,
    );
  }
  for (final (x, y, a, l) in [
    (30.0, 62.0, 2.7, 26.0),
    (62.0, 62.0, 0.4, 27.0),
    (26.0, 50.0, 3.5, 25.0),
    (66.0, 48.0, -0.4, 25.0),
    (45.0, 24.0, -1.7, 23.0),
    (38.0, 68.0, 2.1, 20.0),
    (56.0, 70.0, 0.9, 19.0),
    (26.0, 28.0, 3.9, 20.0),
    (66.0, 26.0, -0.8, 20.0),
  ]) {
    _leafAt(pen, x, y, a, l, color: x < 46 ? _leaf : _leafDark);
  }
  for (final (x, y, r, color) in [
    (32.0, 24.0, 12.0, const Color(0xFFE9A79B)),
    (59.0, 22.0, 13.0, const Color(0xFFD9786E)),
    (20.0, 44.0, 12.0, const Color(0xFFD9786E)),
    (73.0, 43.0, 12.5, const Color(0xFFEFBDB0)),
    (46.0, 46.0, 15.0, const Color(0xFFE59084)),
    (32.0, 61.0, 9.0, const Color(0xFFF3CFC2)),
    (62.0, 60.0, 9.5, const Color(0xFFDD8379)),
  ]) {
    _bloom(pen, x, y, r, color);
  }
  for (final (x, y) in [
    (47.0, 8.0),
    (12.0, 28.0),
    (82.0, 25.0),
    (8.0, 58.0),
    (84.0, 60.0),
  ]) {
    for (final (dx, dy) in [(0.0, 0.0), (3.6, 2.4), (-3.0, 3.0), (0.8, 5.4)]) {
      pen.oval(
        Rect.fromCircle(center: Offset(x + dx, y + dy), radius: 2.1),
        const Color(0xFFFFF7E8),
        line: const Color(0xFF9A8A70),
        width: 0.6,
      );
    }
  }
  pen
    ..flat(vase, const Color(0x99DDE9E4))
    ..clip(vase, () {
      pen
        ..flat(
          Path()..addRect(const Rect.fromLTWH(20, 95, 52, 40)),
          const Color(0x66A8C8C4),
        )
        ..line(
          _curve(22, 95, 46, 99, 70, 95),
          color: const Color(0xAAFFFFFF),
          width: 1.2,
        );
      for (var x = 28.0; x < 70; x += 6) {
        pen.line(
          _curve(x, 90, 46 + (x - 46) * 1.4, 108, x, 128),
          color: const Color(0x557F9C98),
          width: 0.8,
        );
      }
    })
    ..line(vase, width: 1.4);
  _gleam(pen, 30, 100, 114);
  pen
    ..line(
      _curve(33, 83, 46, 88, 59, 83),
      color: const Color(0xFFC9705A),
      width: 2.6,
    )
    ..shape(
      Path()
        ..moveTo(46, 86)
        ..cubicTo(36, 80, 36, 92, 46, 86)
        ..cubicTo(56, 80, 56, 92, 46, 86)
        ..close(),
      const Color(0xFFD9786E),
      width: 0.8,
    );
}

void _openBook(_Pen pen) {
  const edge = Color(0xFFD9C49C);
  Path page(double s, double lift) => Path()
    ..moveTo(63, 24 + lift)
    ..cubicTo(
      63 + s * 12,
      12 + lift,
      63 + s * 34,
      12 + lift,
      63 + s * 48,
      17 + lift,
    )
    ..lineTo(63 + s * 60, 39 + lift)
    ..cubicTo(63 + s * 42, 33 + lift, 63 + s * 16, 33 + lift, 63, 42 + lift)
    ..close();
  pen.shape(
    Path()
      ..moveTo(12, 19)
      ..lineTo(114, 19)
      ..lineTo(125, 43)
      ..quadraticBezierTo(63, 48, 1, 43)
      ..close(),
    const Color(0xFF7C3A34),
  );
  for (final s in [-1.0, 1.0]) {
    for (final lift in [2.4, 1.2]) {
      pen.shape(page(s, lift), edge, width: 0.8);
    }
    pen.shape(page(s, 0), const Color(0xFFFFF8E8), width: 1.1);
    for (var i = 0; i < 6; i++) {
      final y = 18.6 + i * 3, out = 42 + i * 1.8;
      pen.line(
        Path()
          ..moveTo(63 + s * 7, y + 2.6)
          ..cubicTo(
            63 + s * 17,
            y - 2,
            63 + s * 32,
            y - 2,
            63 + s * (i == 5 ? out - 16 : out),
            y + 0.2,
          ),
        color: const Color(0x997A6450),
        width: 0.8,
      );
    }
  }
  pen
    ..flat(
      Path()
        ..moveTo(63, 24)
        ..quadraticBezierTo(70, 17, 77, 16)
        ..lineTo(80, 34)
        ..quadraticBezierTo(70, 36, 63, 42)
        ..close(),
      const Color(0x26432A16),
    )
    ..shape(
      Path()
        ..moveTo(60, 40)
        ..lineTo(66, 40)
        ..lineTo(67, 46)
        ..lineTo(63, 43)
        ..lineTo(59, 46)
        ..close(),
      const Color(0xFFB4502F),
      width: 0.8,
    );
  // reading glasses resting across the fold
  for (final x in [46.0, 74.0]) {
    final lens = Rect.fromCenter(center: Offset(x, 16), width: 23, height: 17);
    pen
      ..flat(Path()..addOval(lens), const Color(0x59E4F0F2))
      ..line(Path()..addOval(lens), width: 3)
      ..line(Path()..addOval(lens), color: _brass, width: 1.5)
      ..line(
        Path()..addArc(lens.deflate(3.4), 3.5, 0.9),
        color: const Color(0xCCFFFFFF),
        width: 1.4,
      );
  }
  for (final path in [
    _curve(57.5, 15, 60, 11, 62.5, 15),
    _curve(34.6, 14, 28, 4, 43, 3),
    _curve(85.4, 14, 92, 4, 77, 3),
  ]) {
    pen
      ..line(path, width: 2.8)
      ..line(path, color: _brass, width: 1.3);
  }
}

void _bookmarks(_Pen pen) {
  for (final (x, top, angle, color, motif) in [
    (22.0, 26.0, -0.2, const Color(0xFFF3E4C6), 0),
    (54.0, 24.0, 0.22, const Color(0xFFE9B7A8), 1),
    (30.0, 12.0, -0.07, const Color(0xFFB9CDA8), 2),
    (46.0, 15.0, 0.09, const Color(0xFFFBF1DD), 0),
  ]) {
    pen.canvas
      ..save()
      ..translate(x, 108)
      ..rotate(angle);
    final h = 108 - top;
    pen
      ..box(Rect.fromLTWH(-8, -h, 16, h), color, width: 1.1)
      ..line(
        Path()..addRect(Rect.fromLTWH(-5.8, -h + 7, 11.6, h - 10)),
        color: const Color(0x99B08A4C),
        width: 0.7,
      )
      ..dot(0, -h + 4, 1.5, _ink)
      ..line(
        _curve(0, -h + 4, 5, -h - 10, 10, -h - 3),
        color: const Color(0xFF9A3F33),
        width: 1.2,
      )
      ..hatch(
        Offset(8.6, -h - 3),
        Offset(11.8, -h - 3),
        4,
        const Offset(0.6, 8),
        const Color(0xFF9A3F33),
        width: 1.1,
      );
    if (motif == 2) {
      pen
        ..dot(0, -h + 18, 3.6, const Color(0xFFF6E3A8))
        ..write('read', 0, -h + 31, 8)
        ..shape(_heart(0, -h + 41, 2.6), const Color(0xFFC9705A), width: 0.6);
    } else {
      _sprig(pen, 0, -h + 52, -math.pi / 2, 32);
      for (final (dx, dy) in [(-3.0, 16.0), (3.0, 24.0), (-2.6, 33.0)]) {
        pen
          ..dot(
            dx,
            -h + dy,
            2.7,
            motif == 1 ? const Color(0xFFFFF3E2) : const Color(0xFFD9786E),
          )
          ..dot(dx, -h + dy, 1, const Color(0xFFF0C060));
      }
    }
    pen.canvas.restore();
  }
  final jar = Path()
    ..moveTo(14, 62)
    ..lineTo(62, 62)
    ..cubicTo(61, 68, 70, 70, 70, 80)
    ..lineTo(68, 110)
    ..quadraticBezierTo(67, 117, 58, 117)
    ..lineTo(18, 117)
    ..quadraticBezierTo(9, 117, 8, 110)
    ..lineTo(6, 80)
    ..cubicTo(6, 70, 15, 68, 14, 62)
    ..close();
  pen
    ..flat(jar, const Color(0x73D5E4E2))
    ..clip(jar, () {
      pen.flat(
        Path()..addRect(const Rect.fromLTWH(4, 109, 70, 10)),
        const Color(0x808FAEB0),
      );
    })
    ..line(jar)
    ..box(
      const Rect.fromLTWH(12, 58, 52, 6),
      const Color(0xB3E6EFEC),
      radius: 3,
    );
  _gleam(pen, 13, 80, 104, w: 3.4);
  final twine = _curve(14, 68, 38, 73, 62, 68);
  pen
    ..line(twine, width: 3.4)
    ..line(twine, color: const Color(0xFFD9B27A), width: 2)
    ..box(
      const Rect.fromLTWH(30, 76, 26, 17),
      const Color(0xFFF3E4C6),
      width: 1,
    )
    ..line(
      Path()
        ..moveTo(38, 70)
        ..lineTo(43, 78),
      color: const Color(0xFF9A7A4A),
      width: 1,
    )
    ..write('read me', 43, 86, 8);
}

void _brassHand(_Pen pen) {
  // the bookmark it holds
  pen.canvas
    ..save()
    ..translate(34, 58)
    ..rotate(0.12);
  pen
    ..box(const Rect.fromLTWH(-13, -56, 26, 66), _cream, width: 1.2)
    ..line(
      Path()..addRect(const Rect.fromLTWH(-10, -53, 20, 60)),
      color: const Color(0x99B08A4C),
      width: 0.7,
    );
  _sprig(pen, 0, -4, -math.pi / 2, 40);
  for (final (x, y, r) in [
    (-3.0, -44.0, 4.6),
    (4.0, -35.0, 4.2),
    (-4.0, -26.0, 3.8),
  ]) {
    _bloom(pen, x, y, r, const Color(0xFFD9786E));
  }
  pen.canvas.restore();

  void finger(double x, double y, double angle, double length, double w) {
    pen.canvas
      ..save()
      ..translate(x, y)
      ..rotate(angle);
    pen
      ..box(
        Rect.fromLTWH(-w / 2, -length, w, length + 5),
        _brass,
        radius: w / 2,
        width: 1.2,
      )
      ..line(
        _curve(
          -w * 0.24,
          -length + 3.4,
          0,
          -length + 1.4,
          w * 0.24,
          -length + 3.4,
        ),
        color: _brassDark,
        width: 0.7,
      )
      ..line(
        _curve(
          -w / 2 + 1,
          -length * 0.5,
          0,
          -length * 0.5 + 1.6,
          w / 2 - 1,
          -length * 0.5,
        ),
        color: _brassDark,
        width: 0.7,
      );
    pen.canvas.restore();
  }

  finger(17, 72, -0.2, 24, 7.6);
  finger(24.5, 69, -0.07, 30, 8);
  finger(32.5, 69, 0.05, 32, 8.2);
  finger(40, 72, 0.18, 27, 7.8);
  pen.shape(
    Path()
      ..moveTo(13, 72)
      ..cubicTo(20, 66, 38, 65, 44, 72)
      ..cubicTo(47, 82, 40, 90, 38, 98)
      ..lineTo(20, 98)
      ..cubicTo(19, 88, 12, 84, 13, 72)
      ..close(),
    _brass,
    line: _brassDark,
  );
  finger(41, 90, 0.75, 21, 8.4);
  pen
    ..line(_curve(18, 78, 28, 74, 38, 79), color: _brassDark, width: 0.9)
    ..line(_curve(34, 95, 28, 88, 31, 78), color: _brassDark, width: 0.9)
    ..line(_curve(17, 75, 16, 82, 21, 88), color: _shine, width: 2)
    ..shape(
      _turned(29, [
        (10, 95),
        (12, 98),
        (9, 101),
        (10, 105),
        (19, 108),
        (20, 117),
      ]),
      _brass,
      line: _brassDark,
    )
    ..line(_curve(17, 99, 29, 103, 41, 99), color: _brassDark, width: 0.9)
    ..line(_curve(10, 111, 29, 115, 48, 111), color: _brassDark, width: 0.9);
}

void _yarnBall(_Pen pen, double x, double y, double r, Color color) {
  final ball = Path()
    ..addOval(Rect.fromCircle(center: Offset(x, y), radius: r));
  final dark = Color.lerp(color, _ink, 0.45)!;
  pen
    ..shape(ball, color)
    ..clip(ball, () {
      for (final (angle, offset) in [(-0.7, 0.0), (0.5, 0.35), (1.6, -0.45)]) {
        pen.canvas
          ..save()
          ..translate(x, y)
          ..rotate(angle);
        for (var i = 0; i < 6; i++) {
          final d = r * offset + (i - 2.5) * 3.2;
          pen.line(
            _curve(-r * 0.8, d, 0, d - r * 0.45, r * 0.8, d),
            color: i.isEven ? dark : Color.lerp(color, Colors.white, 0.35)!,
            width: 0.9,
          );
        }
        pen.canvas.restore();
      }
    })
    ..line(ball);
}

void _yarnBasket(_Pen pen) {
  for (final (x1, y1, x2, y2) in [
    (74.0, 58.0, 104.0, 6.0),
    (62.0, 58.0, 113.0, 18.0),
  ]) {
    final needle = Path()
      ..moveTo(x1, y1)
      ..lineTo(x2, y2);
    pen
      ..line(needle, width: 4.4)
      ..line(needle, color: const Color(0xFFE3BE86), width: 2.4)
      ..oval(
        Rect.fromCircle(center: Offset(x2, y2), radius: 4.4),
        const Color(0xFFB4502F),
        width: 1.1,
      );
  }
  _yarnBall(pen, 33, 38, 20, const Color(0xFFD98C7C));
  _yarnBall(pen, 89, 42, 18, const Color(0xFF8FAE9A));
  _yarnBall(pen, 61, 32, 22, const Color(0xFFEBCF94));
  final basket = Path()
    ..moveTo(6, 52)
    ..lineTo(118, 52)
    ..cubicTo(117, 74, 112, 92, 106, 105)
    ..lineTo(18, 105)
    ..cubicTo(12, 92, 7, 74, 6, 52)
    ..close();
  const cane = Color(0xFFC08A4E), caneDark = Color(0xFF7A4C22);
  pen
    ..shape(basket, cane)
    ..clip(basket, () {
      for (var row = 0; row < 7; row++) {
        for (var i = -1; i < 11; i++) {
          final x = i * 12.0 + (row.isEven ? 0 : 6), y = 56 + row * 7.4;
          pen
            ..shape(
              Path()
                ..moveTo(x, y + 4)
                ..quadraticBezierTo(x + 6, y - 3, x + 12, y + 3)
                ..quadraticBezierTo(x + 6, y + 9, x, y + 4)
                ..close(),
              (i + row).isEven ? const Color(0xFFD3A063) : cane,
              line: caneDark,
              width: 0.7,
            )
            ..line(
              _curve(x + 2, y + 3, x + 6, y - 0.4, x + 10, y + 2.6),
              color: const Color(0x73FFE9BE),
              width: 0.8,
            );
        }
      }
      pen.flat(
        Path()..addRect(const Rect.fromLTWH(86, 50, 40, 60)),
        const Color(0x1F2A1408),
      );
    })
    ..line(basket);
  pen.box(
    const Rect.fromLTWH(2, 48, 120, 10),
    const Color(0xFFD3A063),
    radius: 5,
  );
  for (var x = 7.0; x < 118; x += 7) {
    pen.line(_curve(x, 57, x + 1, 51, x + 6, 49), color: caneDark, width: 0.9);
  }
  // loose end of wool over the rim
  final wool = Path()
    ..moveTo(26, 50)
    ..cubicTo(14, 60, 34, 70, 22, 80)
    ..cubicTo(14, 87, 22, 94, 28, 90);
  pen
    ..line(wool, width: 3.2)
    ..line(wool, color: const Color(0xFFD98C7C), width: 1.9)
    ..box(
      const Rect.fromLTWH(43, 66, 42, 25),
      const Color(0xFF2F3440),
      width: 1.3,
    )
    ..line(
      Path()..addRect(const Rect.fromLTWH(45.5, 68.5, 37, 20)),
      color: const Color(0x99E0B667),
      width: 0.7,
    )
    ..write('cozy', 64, 75.5, 11, color: _cream)
    ..shape(_heart(64, 84.6, 2.4), const Color(0xFFD98C7C), width: 0.5);
}

void _roseCandle(_Pen pen) {
  const rose = Color(0xFFDDA09A);
  _flame(pen, 27, 26);
  final glass = Path()
    ..addRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(4, 30, 46, 49),
        const Radius.circular(6),
      ),
    );
  pen
    ..shape(glass, rose)
    ..clip(glass, () {
      for (var x = 4.0; x < 50; x += 5.8) {
        pen
          ..flat(
            Path()..addRect(Rect.fromLTWH(x + 3.4, 30, 2.4, 50)),
            const Color(0x40803A3A),
          )
          ..flat(
            Path()..addRect(Rect.fromLTWH(x + 0.8, 30, 1.2, 50)),
            const Color(0x73FFF1EA),
          );
      }
      pen
        ..glow(27, 38, 27, const Color(0xB3FFE0A0))
        ..flat(
          Path()..addRect(const Rect.fromLTWH(4, 73, 46, 8)),
          const Color(0x40803A3A),
        );
    })
    ..line(glass)
    ..oval(const Rect.fromLTWH(4, 26, 46, 9), const Color(0xFFF3D3CB))
    ..oval(
      const Rect.fromLTWH(9, 28, 36, 5.5),
      const Color(0xFFFFF0D2),
      line: const Color(0xFFB9776A),
      width: 0.8,
    )
    ..line(
      Path()
        ..moveTo(27, 31)
        ..lineTo(27, 25),
      width: 1.5,
    );
}

void _brassStar(_Pen pen) {
  Offset at(int i) {
    final a = -math.pi / 2 + i * math.pi / 5, r = i.isEven ? 26.0 : 11.5;
    return Offset(26 + r * math.cos(a), 28 + r * math.sin(a));
  }

  const c = Offset(26, 28);
  for (var i = 0; i < 10; i++) {
    final a = at(i), b = at((i + 1) % 10);
    pen.shape(
      Path()..addPolygon([c, a, b], true),
      i.isEven ? const Color(0xFFB07C31) : const Color(0xFFE9C479),
      line: _brassDark,
      width: 0.7,
    );
  }
  final outline = Path()
    ..addPolygon([for (var i = 0; i < 10; i++) at(i)], true);
  pen
    ..line(outline, width: 1.6)
    ..line(
      Path()
        ..moveTo(26, 7)
        ..lineTo(26, 24),
      color: const Color(0xB3FFF6D8),
      width: 1.1,
    );
  for (final (x, y) in [
    (20.0, 23.0),
    (33.0, 33.0),
    (25.0, 36.0),
    (14.0, 21.0),
  ]) {
    pen.dot(x, y, 0.8, const Color(0x997A531F));
  }
}

void _checklist(_Pen pen) {
  pen
    ..box(
      const Rect.fromLTWH(2, 9, 74, 102),
      const Color(0xFFA9713F),
      radius: 5,
    )
    ..hatch(
      const Offset(4, 18),
      const Offset(4, 106),
      14,
      const Offset(4, 0.6),
      const Color(0x995C3518),
    )
    ..shape(
      Path()
        ..moveTo(8, 17)
        ..lineTo(70, 17)
        ..lineTo(70, 95)
        ..lineTo(59, 106)
        ..lineTo(8, 106)
        ..close(),
      const Color(0xFFFFF6E3),
      width: 1.1,
    )
    ..shape(
      Path()
        ..moveTo(59, 106)
        ..lineTo(60, 96)
        ..lineTo(70, 95)
        ..close(),
      const Color(0xFFE3CFA6),
      width: 0.9,
    )
    ..write('to do', 39, 31, 14, color: const Color(0xFFA24A33))
    ..line(
      _curve(22, 38.5, 39, 41, 56, 38),
      color: const Color(0xFFC9705A),
      width: 1.1,
    );
  for (final (i, text) in ['sip tea', 'read', 'read more', 'nap'].indexed) {
    final y = 49.0 + i * 12;
    pen.box(Rect.fromLTWH(13, y - 4, 8, 8), _cream, radius: 1.5, width: 1);
    if (i < 3) {
      pen.line(
        Path()
          ..moveTo(14.5, y - 0.5)
          ..lineTo(17, y + 2.4)
          ..lineTo(22.5, y - 5.5),
        color: const Color(0xFF4E7040),
        width: 1.8,
      );
    }
    pen.write(text, 26, y, 10, left: true);
  }
  _sprig(pen, 14, 102, -0.12, 24);
  pen
    ..shape(
      Path()
        ..moveTo(23, 19)
        ..lineTo(26, 9)
        ..cubicTo(32, 9, 32, 2, 39, 2)
        ..cubicTo(46, 2, 46, 9, 52, 9)
        ..lineTo(55, 19)
        ..close(),
      _brass,
      line: _brassDark,
    )
    ..oval(
      const Rect.fromLTWH(35.5, 5, 7, 6),
      const Color(0xFF6B4320),
      line: _brassDark,
      width: 0.9,
    )
    ..line(_curve(27, 15.5, 39, 14, 51, 15.5), color: _shine, width: 1.6);
}

void _breakfast(_Pen pen) {
  pen
    ..oval(const Rect.fromLTWH(1, 29, 106, 18), const Color(0xFFF7F0E2))
    ..line(
      Path()..addOval(const Rect.fromLTWH(7, 31, 94, 12.5)),
      color: const Color(0xFF6E8FB0),
      width: 1.1,
    )
    ..flat(
      Path()..addOval(const Rect.fromLTWH(14, 33, 80, 9)),
      const Color(0x1A432A16),
    );
  const crust = Color(0xFFD9964A), crustLine = Color(0xFF7A431A);
  // rolled layers, tips first so that the middle lies on top
  for (final (x, y, w, h, a) in [
    (20.0, 33.0, 17.0, 13.0, 0.5),
    (74.0, 33.0, 17.0, 13.0, -0.5),
    (28.0, 25.0, 19.0, 20.0, 0.42),
    (66.0, 25.0, 19.0, 20.0, -0.42),
    (37.0, 20.0, 19.0, 26.0, 0.2),
    (57.0, 20.0, 19.0, 26.0, -0.2),
    (47.0, 18.0, 19.0, 29.0, 0.0),
  ]) {
    pen.canvas
      ..save()
      ..translate(x, y)
      ..rotate(a);
    final roll = Rect.fromCenter(center: Offset.zero, width: w, height: h);
    pen
      ..oval(roll, crust, line: crustLine, width: 1.2)
      ..line(
        _curve(-w * 0.22, -h * 0.34, -w * 0.4, 0, -w * 0.2, h * 0.3),
        color: const Color(0xB3FFE0A3),
        width: 2,
      )
      ..line(
        _curve(w * 0.12, -h * 0.4, w * 0.26, 0, w * 0.1, h * 0.36),
        color: const Color(0x80964F1B),
        width: 1,
      )
      ..line(
        _curve(w * 0.28, -h * 0.3, w * 0.38, 0, w * 0.26, h * 0.26),
        color: const Color(0x80964F1B),
        width: 0.8,
      );
    pen.canvas.restore();
  }
  _leafAt(pen, 84, 34, -0.7, 13);
  _leafAt(pen, 84, 34, -0.05, 12, color: _leafDark);
  // a strawberry and blueberries
  pen.shape(
    Path()
      ..moveTo(82, 41)
      ..cubicTo(73, 36, 74, 28, 81, 29)
      ..cubicTo(88, 28, 90, 36, 82, 41)
      ..close(),
    const Color(0xFFC9402F),
    width: 1,
  );
  for (final (x, y) in [
    (79.0, 33.0),
    (83.5, 32.5),
    (81.5, 36.5),
    (85.0, 35.5),
  ]) {
    pen.dot(x, y, 0.7, const Color(0xFFF6DE9A));
  }
  _sprig(pen, 79, 29, 0, 6);
  for (final (x, y) in [(91.0, 39.0), (96.5, 37.0), (90.0, 33.5)]) {
    pen
      ..oval(
        Rect.fromCircle(center: Offset(x, y), radius: 3.7),
        const Color(0xFF4A5C8C),
        width: 0.9,
      )
      ..dot(x - 1.2, y - 1.2, 0.9, _shine)
      ..dot(x + 0.6, y - 0.4, 1, const Color(0xFF2A345A));
  }
  for (final (x, y) in [
    (14.0, 41.0),
    (40.0, 41.0),
    (52.0, 42.5),
    (68.0, 41.0),
  ]) {
    pen.dot(x, y, 0.9, crust);
  }
}

void _journal(_Pen pen) {
  const cover = Color(0xFFD9918A);
  pen
    ..shape(
      Path()
        ..moveTo(6, 34)
        ..lineTo(80, 36)
        ..lineTo(110, 14)
        ..lineTo(110, 21)
        ..lineTo(81, 43)
        ..lineTo(5, 41)
        ..close(),
      const Color(0xFFFFF6E3),
    )
    ..hatch(
      const Offset(10, 36.6),
      const Offset(10, 40),
      3,
      const Offset(69, 1.8),
      const Color(0x99A08A66),
      width: 0.6,
    );
  final top = Path()
    ..moveTo(5, 33)
    ..lineTo(36, 10)
    ..lineTo(110, 12)
    ..lineTo(80, 36)
    ..close();
  pen
    ..shape(top, cover)
    ..line(
      Path()..addPolygon(const [
        Offset(17, 30.6),
        Offset(39, 13.6),
        Offset(102, 15.2),
        Offset(78, 32.6),
      ], true),
      color: const Color(0x99FFF1E0),
      width: 0.9,
    );
  for (var i = 0; i < 8; i++) {
    final x = 8.0 + i * 3.8, y = 31.5 - i * 2.8;
    pen.line(
      Path()
        ..addArc(Rect.fromCircle(center: Offset(x, y), radius: 2.7), 0.6, 4.6),
      color: const Color(0xFF8A6A48),
      width: 1.3,
    );
  }
  pen.canvas
    ..save()
    ..transform(
      (Matrix4.identity()
            ..setEntry(0, 1, -1.1)
            ..setEntry(1, 0, 0.03)
            ..setEntry(1, 1, 0.8)
            ..setEntry(0, 3, 50)
            ..setEntry(1, 3, 27.4))
          .storage,
    );
  pen.write('journal', 0, 0, 14, color: const Color(0xFF5E2A26));
  pen.canvas.restore();
  // ribbon and fountain pen
  final ribbon = Path()
    ..moveTo(88, 34)
    ..quadraticBezierTo(94, 38, 90, 43);
  pen
    ..line(ribbon, width: 3.6)
    ..line(ribbon, color: const Color(0xFF9A3F33), width: 2.2);
  pen.canvas
    ..save()
    ..translate(72, 13)
    ..rotate(-0.14);
  pen
    ..flat(
      Path()..addRect(const Rect.fromLTWH(-20, 3.4, 54, 3)),
      const Color(0x40301A0C),
    )
    ..shape(
      Path()
        ..moveTo(-22, 0)
        ..lineTo(-12, -2.6)
        ..lineTo(-12, 2.6)
        ..close(),
      const Color(0xFFE9C479),
      width: 0.9,
    )
    ..box(
      const Rect.fromLTWH(-12, -3.4, 26, 6.8),
      const Color(0xFF30465A),
      width: 1.1,
    )
    ..box(
      const Rect.fromLTWH(12, -4, 24, 8),
      const Color(0xFF30465A),
      radius: 3,
      width: 1.1,
    )
    ..box(const Rect.fromLTWH(10, -4.2, 3.6, 8.4), _brass, width: 0.8)
    ..line(
      Path()
        ..moveTo(15, -4.6)
        ..lineTo(30, -4.6),
      color: _brass,
      width: 2,
    )
    ..line(
      Path()
        ..moveTo(-10, -1.4)
        ..lineTo(8, -1.4),
      color: _shine,
      width: 1.1,
    );
  pen.canvas.restore();
}

void _puppy(_Pen pen) {
  const white = Color(0xFFFBF3E4), tan = Color(0xFFC58A55);
  const curl = Color(0xFFB9A58C);
  final tail = _curve(108, 44, 122, 40, 116, 28);
  pen
    ..line(tail, width: 9.5)
    ..line(tail, color: white, width: 6.8);
  final body = Path()
    ..moveTo(34, 56)
    ..cubicTo(34, 26, 58, 12, 84, 15)
    ..cubicTo(108, 18, 118, 38, 112, 57)
    ..close();
  pen
    ..shape(body, white)
    ..clip(body, () {
      for (final (x, y, w, h) in [
        (66.0, 10.0, 24.0, 17.0),
        (92.0, 26.0, 26.0, 19.0),
        (60.0, 38.0, 13.0, 10.0),
      ]) {
        pen.flat(Path()..addOval(Rect.fromLTWH(x, y, w, h)), tan);
      }
      for (var i = 0; i < 26; i++) {
        final x = 48 + (i * 37) % 60, y = 20 + (i * 23) % 32;
        pen.line(
          _curve(x + 0.0, y + 0.0, x + 2.6, y - 2.6, x + 5, y + 0.4),
          color: curl.withValues(alpha: 0.75),
          width: 0.9,
        );
      }
    })
    ..line(body)
    ..line(_curve(84, 57, 82, 38, 100, 37), width: 1.2)
    ..box(const Rect.fromLTWH(78, 48, 30, 9.5), white, radius: 5)
    ..box(const Rect.fromLTWH(30, 48.5, 32, 9), white, radius: 4.5);
  for (final x in [34.0, 38.5, 82.0, 86.5]) {
    pen.line(_curve(x, 51, x - 1.6, 53, x, 55.5), width: 0.9);
  }
  final head = Path()
    ..moveTo(10, 40)
    ..cubicTo(6, 18, 22, 10, 34, 11)
    ..cubicTo(50, 12, 58, 26, 53, 40)
    ..cubicTo(50, 53, 16, 54, 10, 40)
    ..close();
  pen
    ..shape(head, white)
    ..clip(head, () {
      pen.flat(Path()..addOval(const Rect.fromLTWH(34, 12, 24, 27)), tan);
      for (final (x, y) in [
        (24.0, 16.0),
        (29.0, 14.0),
        (27.0, 20.0),
        (32.0, 18.0),
      ]) {
        pen.line(
          _curve(x, y, x + 2.6, y - 2.6, x + 5, y + 0.4),
          color: curl,
          width: 0.9,
        );
      }
    })
    ..line(head)
    ..oval(
      const Rect.fromLTWH(17, 33, 25, 17),
      const Color(0xFFFFFBF2),
      width: 0.9,
    );
  for (final (ear, color) in [
    (
      Path()
        ..moveTo(15, 17)
        ..cubicTo(1, 18, -1, 38, 5, 45)
        ..cubicTo(13, 47, 14, 32, 19, 23)
        ..close(),
      tan,
    ),
    (
      Path()
        ..moveTo(46, 15)
        ..cubicTo(62, 18, 66, 38, 59, 46)
        ..cubicTo(50, 47, 50, 32, 42, 22)
        ..close(),
      const Color(0xFFA86E3E),
    ),
  ]) {
    pen.shape(ear, color);
  }
  pen
    ..hatch(
      const Offset(6, 28),
      const Offset(8, 40),
      4,
      const Offset(1, 5),
      const Color(0x996B4020),
    )
    ..hatch(
      const Offset(55, 26),
      const Offset(58, 38),
      4,
      const Offset(1, 5),
      const Color(0x996B4020),
    )
    ..line(_curve(16, 31, 20, 34.5, 24, 31), width: 1.6)
    ..line(_curve(35, 31, 39, 34.5, 43, 31), width: 1.6)
    ..flat(Path()..addOval(const Rect.fromLTWH(25, 35, 9, 6)), _ink)
    ..dot(27.6, 36.8, 1, _shine)
    ..line(
      Path()
        ..moveTo(24, 45)
        ..quadraticBezierTo(28, 47.4, 29.5, 41.5)
        ..quadraticBezierTo(31, 47.4, 35, 45),
      width: 1.1,
    )
    ..flat(
      Path()..addOval(const Rect.fromLTWH(12, 36, 6, 3.6)),
      const Color(0x66E59084),
    )
    ..flat(
      Path()..addOval(const Rect.fromLTWH(43, 36, 6, 3.6)),
      const Color(0x66E59084),
    );
}

void _blueChina(_Pen pen) {
  for (final (x, y, a, l, c) in [
    (42.0, 76.0, -2.75, 40.0, _leafDark),
    (42.0, 76.0, -0.4, 40.0, _leafDark),
    (42.0, 74.0, -2.35, 50.0, _leaf),
    (42.0, 74.0, -0.8, 50.0, _leaf),
    (42.0, 72.0, -1.95, 58.0, _leafDark),
    (42.0, 72.0, -1.2, 60.0, _leafDark),
    (42.0, 76.0, -3.05, 30.0, _leaf),
    (42.0, 76.0, -0.1, 30.0, _leaf),
    (42.0, 74.0, -1.57, 66.0, _leaf),
    (42.0, 76.0, -2.1, 36.0, _leaf),
    (42.0, 76.0, -1.0, 36.0, _leaf),
  ]) {
    _leafAt(pen, x, y, a, l, color: c, wide: 0.24);
    pen.canvas
      ..save()
      ..translate(x, y)
      ..rotate(a);
    for (var d = l * 0.3; d < l * 0.85; d += 5) {
      final w = l * 0.13 * math.sin(math.pi * d / l);
      pen.line(
        Path()
          ..moveTo(d + 3, -w)
          ..lineTo(d, 0)
          ..lineTo(d + 3, w),
        color: const Color(0x80314A2A),
        width: 0.6,
      );
    }
    pen.canvas.restore();
  }
  const china = Color(0xFFF3F4EE), blue = Color(0xFF3F64A0);
  final pot = _turned(42, [
    (22, 74),
    (23, 78),
    (19, 82),
    (30, 90),
    (28, 106),
    (16, 112),
    (17, 117),
  ]);
  pen
    ..shape(pot, china)
    ..clip(pot, () {
      for (final y in [84.0, 111.0]) {
        pen
          ..line(_curve(8, y, 42, y + 4, 76, y), color: blue, width: 1.8)
          ..line(
            _curve(8, y + 2.8, 42, y + 6.8, 76, y + 2.8),
            color: blue,
            width: 0.7,
          );
      }
      for (final (x, y) in [(42.0, 99.0), (21.0, 97.0), (63.0, 97.0)]) {
        for (var i = 0; i < 6; i++) {
          final a = i * math.pi / 3;
          pen.flat(
            Path()..addOval(
              Rect.fromCircle(
                center: Offset(x + 3.4 * math.cos(a), y + 3.4 * math.sin(a)),
                radius: 2.1,
              ),
            ),
            blue,
          );
        }
        pen.dot(x, y, 1.6, china);
      }
      _sprig(pen, 36.5, 102, math.pi + 0.3, 9, color: blue);
      _sprig(pen, 47.5, 102, -0.3, 9, color: blue);
      _sprig(pen, 36.5, 95, math.pi - 0.4, 8, color: blue);
      _sprig(pen, 47.5, 95, 0.4, 8, color: blue);
    })
    ..line(pot)
    ..oval(const Rect.fromLTWH(19, 71, 46, 7), china)
    ..oval(
      const Rect.fromLTWH(23, 72.4, 38, 4),
      const Color(0xFF5C3E28),
      width: 0.7,
    );
  _gleam(pen, 18, 93, 103, w: 2.6);
}

void _moonLamp(_Pen pen) {
  const c = Offset(36, 40);
  pen.glow(36, 40, 66, const Color(0x99FFE7A8));
  for (final (x1, x2) in [(24.0, 12.0), (48.0, 60.0), (36.0, 36.0)]) {
    final leg = Path()
      ..moveTo(x1, 70)
      ..lineTo(x2, 94);
    pen
      ..line(leg, width: 6)
      ..line(leg, color: const Color(0xFFB07A48), width: 3.6)
      ..line(
        leg.shift(const Offset(-0.9, 0)),
        color: const Color(0x80FFE1B0),
        width: 0.8,
      );
  }
  final ball = Path()..addOval(Rect.fromCircle(center: c, radius: 33));
  pen
    ..flat(ball, const Color(0xFFFFEFC2))
    ..clip(ball, () {
      for (final (x, y, w, h) in [
        (20.0, 20.0, 19.0, 15.0),
        (31.0, 26.0, 17.0, 12.0),
        (42.0, 33.0, 13.0, 15.0),
        (14.0, 31.0, 16.0, 17.0),
        (26.0, 40.0, 13.0, 10.0),
      ]) {
        for (final grow in [3.0, 0.0]) {
          pen.flat(
            Path()..addOval(Rect.fromLTWH(x, y, w, h).inflate(grow)),
            const Color(0x3BC99C58),
          );
        }
      }
      for (final (x, y, r) in [
        (24.0, 56.0, 3.6),
        (45.0, 60.0, 2.6),
        (54.0, 34.0, 3.0),
        (15.0, 42.0, 2.4),
        (37.0, 15.0, 2.6),
        (50.0, 52.0, 2.0),
        (33.0, 64.0, 1.8),
        (59.0, 44.0, 1.8),
      ]) {
        final crater = Rect.fromCircle(center: Offset(x, y), radius: r);
        pen
          ..flat(Path()..addOval(crater), const Color(0x59D6A85C))
          ..line(
            Path()..addArc(crater, 2.6, 2.6),
            color: const Color(0x99A87A38),
            width: 1,
          )
          ..line(
            Path()..addArc(crater, -0.4, 2.2),
            color: const Color(0xB3FFFBEA),
            width: 1,
          );
      }
      pen.flat(
        Path.combine(
          PathOperation.difference,
          ball,
          Path()..addOval(
            Rect.fromCircle(center: c - const Offset(8, 6), radius: 34),
          ),
        ),
        const Color(0x40B57F35),
      );
    })
    ..line(ball)
    ..shape(
      Path()
        ..moveTo(14, 67)
        ..quadraticBezierTo(36, 82, 58, 67)
        ..lineTo(55, 74)
        ..quadraticBezierTo(36, 86, 17, 74)
        ..close(),
      const Color(0xFFB07A48),
    )
    ..dot(36, 77.6, 1.8, const Color(0xFFFFE7A8));
}

void _teapot(_Pen pen) {
  const glaze = Color(0xFFF7E9D8), line = Color(0xFF9A6A5A);
  final handle = Path()
    ..moveTo(84, 36)
    ..cubicTo(116, 22, 116, 70, 82, 68);
  pen
    ..line(handle, width: 9)
    ..line(handle, color: glaze, width: 6.2)
    ..line(
      handle.shift(const Offset(-0.8, -1)),
      color: const Color(0xFFD98C7C),
      width: 1.2,
    )
    ..shape(
      Path()
        ..moveTo(30, 66)
        ..cubicTo(14, 62, 16, 40, 3, 30)
        ..lineTo(12, 25)
        ..cubicTo(24, 34, 24, 42, 34, 44)
        ..close(),
      glaze,
    )
    ..oval(
      const Rect.fromLTWH(2, 24, 11, 7),
      const Color(0xFF6B4A38),
      width: 1,
    );
  final pot = _turned(56, [
    (17, 26),
    (30, 30),
    (37, 50),
    (33, 74),
    (18, 80),
    (20, 87),
  ]);
  pen
    ..shape(pot, glaze)
    ..clip(pot, () {
      pen
        ..line(
          _curve(16, 36, 56, 44, 96, 36),
          color: const Color(0xFFD98C7C),
          width: 1.6,
        )
        ..line(
          _curve(16, 74, 56, 82, 96, 74),
          color: const Color(0xFFD98C7C),
          width: 1.6,
        );
      for (final (x, y, a, l) in [
        (50.0, 60.0, 3.4, 16.0),
        (62.0, 60.0, -0.3, 16.0),
        (54.0, 66.0, 2.2, 11.0),
        (60.0, 66.0, 0.8, 11.0),
        (56.0, 48.0, -1.8, 10.0),
        (34.0, 58.0, 2.4, 9.0),
        (79.0, 58.0, 0.6, 9.0),
      ]) {
        _leafAt(pen, x, y, a, l);
      }
    })
    ..line(pot);
  _bloom(pen, 56, 58, 10.5, const Color(0xFFDD8379));
  _bloom(pen, 38, 54, 6, const Color(0xFFEFBDB0));
  _bloom(pen, 74, 54, 6, const Color(0xFFEFBDB0));
  _gleam(pen, 27, 42, 58, w: 3.2);
  pen
    ..shape(
      Path()
        ..moveTo(35, 28)
        ..cubicTo(38, 14, 74, 14, 77, 28)
        ..quadraticBezierTo(56, 34, 35, 28)
        ..close(),
      glaze,
    )
    ..line(
      _curve(37, 25, 56, 31, 75, 25),
      color: const Color(0xFFD98C7C),
      width: 1.3,
    )
    ..line(_curve(43, 21, 48, 17, 54, 17), color: _shine, width: 2)
    ..oval(const Rect.fromLTWH(50, 6, 12, 11), const Color(0xFFD98C7C))
    ..dot(54, 9.6, 1.5, _shine)
    ..line(_curve(38, 84, 56, 87, 74, 84), color: line, width: 0.9);
}

void _lantern(_Pen pen) {
  const iron = Color(0xFF4A4038);
  final ring = Path()..addOval(const Rect.fromLTWH(20, 2, 22, 21));
  pen
    ..glow(31, 78, 60, const Color(0x80FFDF94))
    ..line(ring, width: 4.4)
    ..line(ring, color: _brass, width: 2.2)
    ..box(const Rect.fromLTWH(24, 19, 14, 7), iron, width: 1.1)
    ..shape(
      Path()
        ..moveTo(24, 25)
        ..lineTo(38, 25)
        ..cubicTo(42, 36, 52, 38, 59, 45)
        ..lineTo(3, 45)
        ..cubicTo(10, 38, 20, 36, 24, 25)
        ..close(),
      iron,
    );
  for (final x in [21.0, 31.0, 41.0]) {
    pen.oval(
      Rect.fromCenter(center: Offset(x, 39), width: 4, height: 5),
      const Color(0xFFFFD983),
      width: 0.7,
    );
  }
  const glass = Rect.fromLTWH(8, 49, 46, 59);
  pen
    ..flat(Path()..addRect(glass), const Color(0xD9F9E3B0))
    ..glow(31, 78, 30, const Color(0xCCFFD67A))
    ..box(
      const Rect.fromLTWH(20, 82, 22, 26),
      const Color(0xFFFFF3DA),
      radius: 3,
    )
    ..line(
      Path()
        ..moveTo(25, 83)
        ..quadraticBezierTo(24, 90, 26, 93)
        ..moveTo(37, 83)
        ..lineTo(37, 88),
      color: const Color(0xFFD9BE8C),
      width: 1.6,
    );
  _flame(pen, 31, 78);
  pen.flat(
    Path()
      ..moveTo(12, 49)
      ..lineTo(22, 49)
      ..lineTo(10, 90)
      ..lineTo(9, 60)
      ..close(),
    const Color(0x66FFFFFF),
  );
  for (final x in [7.0, 51.0]) {
    pen.box(Rect.fromLTWH(x, 46, 4, 64), iron, radius: 1, width: 1);
  }
  final cross = Path()
    ..moveTo(31, 49)
    ..lineTo(31, 60)
    ..moveTo(11, 60)
    ..lineTo(51, 60);
  pen
    ..line(cross, width: 2.6)
    ..line(cross, color: const Color(0xFF6B5D50), width: 1)
    ..box(const Rect.fromLTWH(4, 43, 54, 6), iron, width: 1.1)
    ..box(const Rect.fromLTWH(4, 107, 54, 8), iron, width: 1.1)
    ..line(
      Path()
        ..moveTo(7, 109.4)
        ..lineTo(54, 109.4)
        ..moveTo(7, 45)
        ..lineTo(54, 45),
      color: _brass,
      width: 1.1,
    );
  for (final x in [9.0, 53.0]) {
    pen.oval(
      Rect.fromCircle(center: Offset(x, 118), radius: 3.4),
      _brass,
      line: _brassDark,
      width: 1,
    );
  }
}

void _lavender(_Pen pen) {
  const stalk = Color(0xFF7D9460), purple = Color(0xFF8D74B8);
  for (final (y, bend) in [
    (4.0, -10.0),
    (10.0, -6.0),
    (16.0, -2.0),
    (22.0, 2.0),
    (28.0, 5.0),
    (7.0, -3.0),
    (25.0, 0.0),
  ]) {
    final stem = Path()
      ..moveTo(4, 34 - y * 0.55)
      ..quadraticBezierTo(44, 22 + bend * 0.2, 108, y);
    pen
      ..line(stem, color: _leafLine, width: 2)
      ..line(stem, color: stalk, width: 1.1);
    for (final metric in stem.computeMetrics()) {
      for (var i = 0; i < 9; i++) {
        final t = metric.getTangentForOffset(
          metric.length * (0.6 + (y % 5) * 0.012 + i * 0.043),
        );
        if (t == null) continue;
        final r = 3.3 - i * 0.2;
        for (final side in [-1.0, 1.0]) {
          pen.oval(
            Rect.fromCenter(
              center: t.position + Offset(0, side * r * 0.65),
              width: r * 1.7,
              height: r * 1.4,
            ),
            i.isEven ? purple : const Color(0xFFAE97D2),
            line: const Color(0xFF4F3D78),
            width: 0.6,
          );
        }
      }
    }
  }
  _leafAt(pen, 34, 22, -0.75, 17, wide: 0.16, color: stalk);
  _leafAt(pen, 40, 28, 0.2, 19, wide: 0.16, color: stalk);
  // ribbon around the stalks
  const ribbon = Color(0xFFE3C08C);
  pen
    ..box(const Rect.fromLTWH(24, 15, 8, 18), ribbon, width: 1.1)
    ..shape(
      Path()
        ..moveTo(28, 24)
        ..cubicTo(12, 10, 8, 26, 28, 24)
        ..cubicTo(44, 8, 50, 24, 28, 24)
        ..close(),
      ribbon,
      width: 1.1,
    )
    ..shape(
      Path()
        ..moveTo(27, 25)
        ..lineTo(18, 35)
        ..lineTo(24, 34)
        ..lineTo(28, 27)
        ..lineTo(36, 35)
        ..lineTo(40, 32)
        ..lineTo(30, 24)
        ..close(),
      ribbon,
      width: 1,
    )
    ..dot(28, 24, 2.4, const Color(0xFFB98A50));
}
