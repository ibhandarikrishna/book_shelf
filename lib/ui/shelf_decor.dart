import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Small drawings that fill the gaps between books. Sizes are in logical
/// pixels, and every drawing stands on the bottom edge of its box.
enum Decor {
  mug(74, 104),
  fern(92, 128),
  pearls(84, 104),
  candle(52, 84),
  lamp(82, 138),
  cottage(84, 106),
  sunrise(84, 106),
  stars(84, 106),
  teacups(80, 112),
  press(76, 132),
  dog(78, 112),
  house(56, 82),
  gingerCat(118, 58),
  calicoCat(118, 58),
  blackCat(118, 58);

  const Decor(this.width, this.height);

  final double width;
  final double height;
}

class DecorView extends StatelessWidget {
  const DecorView(this.kind, {super.key, this.scale = 1});

  final Decor kind;
  final double scale;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(
      size: Size(kind.width * scale, kind.height * scale),
      painter: _DecorPainter(kind),
    ),
  );
}

const _ink = Color(0xFF3B2618);

class _DecorPainter extends CustomPainter {
  _DecorPainter(this.kind);

  final Decor kind;

  @override
  bool shouldRepaint(_DecorPainter old) => old.kind != kind;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / kind.width, size.height / kind.height);
    final pen = _Pen(canvas);
    pen.shadow(kind.width, kind.height);
    switch (kind) {
      case Decor.mug:
        _mug(pen);
      case Decor.fern:
        _fern(pen);
      case Decor.pearls:
        _pearls(pen);
      case Decor.candle:
        _candle(pen);
      case Decor.lamp:
        _lamp(pen);
      case Decor.cottage:
        _picture(pen, _cottageScene);
      case Decor.sunrise:
        _picture(pen, _sunriseScene);
      case Decor.stars:
        _picture(pen, _starScene, frame: const Color(0xFF4A3A5E));
      case Decor.teacups:
        _teacups(pen);
      case Decor.press:
        _press(pen);
      case Decor.dog:
        _dog(pen);
      case Decor.house:
        _house(pen);
      case Decor.gingerCat:
        _cat(
          pen,
          const Color(0xFFE8A052),
          stripes: const Color(0xFFBE6F2B),
          muzzle: const Color(0xFFFBEBD3),
        );
      case Decor.calicoCat:
        _cat(
          pen,
          const Color(0xFFFAF1E2),
          patches: const [Color(0xFFDD9448), Color(0xFF51423A)],
          muzzle: const Color(0xFFFFFAF0),
        );
      case Decor.blackCat:
        _cat(
          pen,
          const Color(0xFF4B4450),
          muzzle: const Color(0xFF5D5563),
          line: const Color(0xFF1E1922),
          face: const Color(0xFFE9DFEA),
        );
    }
    canvas.restore();
  }
}

/// Fills a shape and outlines it, like ink over watercolour.
class _Pen {
  _Pen(this.canvas);

  final Canvas canvas;

  void shape(Path path, Color fill, {Color line = _ink, double width = 1.4}) {
    final box = path.getBounds();
    canvas.drawPath(
      path,
      Paint()
        ..shader = LinearGradient(
          colors: [
            Color.lerp(fill, Colors.white, 0.14)!,
            fill,
            Color.lerp(fill, const Color(0xFF3A1F10), 0.16)!,
          ],
          stops: const [0, 0.45, 1],
        ).createShader(box.isEmpty ? const Rect.fromLTWH(0, 0, 1, 1) : box),
    );
    canvas.drawPath(path, _stroke(line, width));
  }

  void flat(Path path, Color fill) =>
      canvas.drawPath(path, Paint()..color = fill);

  void line(Path path, {Color color = _ink, double width = 1.3}) =>
      canvas.drawPath(path, _stroke(color, width));

  void dot(double x, double y, double r, Color color) =>
      canvas.drawCircle(Offset(x, y), r, Paint()..color = color);

  void oval(Rect rect, Color fill, {Color line = _ink, double width = 1.4}) =>
      shape(Path()..addOval(rect), fill, line: line, width: width);

  void box(Rect rect, Color fill, {double radius = 2, double width = 1.4}) =>
      shape(
        Path()
          ..addRRect(RRect.fromRectAndRadius(rect, Radius.circular(radius))),
        fill,
        width: width,
      );

  void glow(double x, double y, double r, Color color) => canvas.drawCircle(
    Offset(x, y),
    r,
    Paint()
      ..shader = RadialGradient(colors: [color, color.withValues(alpha: 0)])
          .createShader(Rect.fromCircle(center: Offset(x, y), radius: r)),
  );

  void shadow(double width, double height) => canvas.drawOval(
    Rect.fromLTWH(2, height - 6, width - 2, 9),
    Paint()
      ..color = const Color(0x55301A0C)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
  );

  Paint _stroke(Color color, double width) => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
}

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

void _mug(_Pen pen) {
  _steam(pen, 44, 40);
  final handle = Path()
    ..moveTo(20, 56)
    ..cubicTo(-4, 50, -2, 92, 24, 88);
  pen
    ..line(handle, width: 9.5)
    ..line(handle, color: const Color(0xFF6F9CC4), width: 6.6)
    ..shape(
      Path()
        ..moveTo(16, 46)
        ..lineTo(72, 46)
        ..cubicTo(72, 74, 70, 92, 62, 103)
        ..lineTo(26, 103)
        ..cubicTo(18, 92, 16, 74, 16, 46)
        ..close(),
      const Color(0xFF6F9CC4),
    )
    ..oval(const Rect.fromLTWH(16, 40, 56, 12), const Color(0xFFDCE9F2))
    ..oval(
      const Rect.fromLTWH(21, 42.5, 46, 7.5),
      const Color(0xFF7B4B2C),
      width: 0.8,
    );
  for (final (x, y) in [(34.0, 68.0), (56.0, 84.0)]) {
    pen.flat(
      Path()
        ..addOval(Rect.fromCenter(center: Offset(x, y), width: 18, height: 8))
        ..addOval(
          Rect.fromCenter(center: Offset(x - 2, y - 4), width: 10, height: 9),
        ),
      const Color(0xFFF7FAFB),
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
    );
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
      pen.oval(
        Rect.fromCircle(
          center: Offset(x + ((y ~/ 6.5).isEven ? 1.2 : -1.2), 52 + y),
          radius: 3.3,
        ),
        green,
        line: const Color(0xFF41592F),
        width: 0.8,
      );
    }
  }
  for (var i = 0; i < 26; i++) {
    final angle = i * 2.4;
    final r = 4.4 * math.sqrt(i);
    pen.oval(
      Rect.fromCircle(
        center: Offset(
          42 + r * 1.2 * math.cos(angle),
          44 + r * 0.5 * math.sin(angle),
        ),
        radius: 4,
      ),
      i % 3 == 0 ? const Color(0xFFA7C382) : green,
      line: const Color(0xFF41592F),
      width: 0.8,
    );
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

void _candle(_Pen pen) {
  _flame(pen, 26, 28);
  pen
    ..box(
      const Rect.fromLTWH(3, 32, 46, 51),
      const Color(0xFFD9A05B),
      radius: 7,
    )
    ..box(const Rect.fromLTWH(6, 28, 40, 8), const Color(0xFFF2D7A4), radius: 3)
    ..box(const Rect.fromLTWH(9, 48, 34, 24), const Color(0xFFF9EFD9))
    ..shape(_heart(26, 60, 6), const Color(0xFFC9705A), width: 0.9);
}

Path _heart(double x, double y, double r) => Path()
  ..moveTo(x, y + r)
  ..cubicTo(x - r * 2, y - r * 0.3, x - r * 0.8, y - r * 1.5, x, y - r * 0.4)
  ..cubicTo(x + r * 0.8, y - r * 1.5, x + r * 2, y - r * 0.3, x, y + r)
  ..close();

void _lamp(_Pen pen) {
  pen
    ..glow(41, 44, 74, const Color(0x88FFE39A))
    ..box(const Rect.fromLTWH(37, 60, 8, 20), const Color(0xFF9A6B3F))
    ..oval(const Rect.fromLTWH(20, 74, 42, 52), const Color(0xFFB98A5C))
    ..box(
      const Rect.fromLTWH(18, 124, 46, 13),
      const Color(0xFF8D5F39),
      radius: 4,
    )
    ..shape(
      Path()
        ..moveTo(23, 6)
        ..lineTo(59, 6)
        ..lineTo(79, 62)
        ..quadraticBezierTo(41, 70, 3, 62)
        ..close(),
      const Color(0xFFFFE3A0),
    );
  for (final (top, bottom) in [
    (29.0, 17.0),
    (37.0, 33.0),
    (45.0, 49.0),
    (53.0, 65.0),
  ]) {
    pen.line(
      Path()
        ..moveTo(top, 7)
        ..lineTo(bottom, 64),
      color: const Color(0x66B57F35),
      width: 1,
    );
  }
}

void _picture(
  _Pen pen,
  void Function(_Pen, Rect) scene, {
  Color frame = const Color(0xFFAD7745),
}) {
  const inner = Rect.fromLTWH(11, 11, 62, 84);
  pen.box(const Rect.fromLTWH(1, 1, 82, 104), frame, radius: 3);
  pen.canvas
    ..save()
    ..clipRect(inner);
  scene(pen, inner);
  pen.canvas.restore();
  pen.line(Path()..addRect(inner));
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

void _cottageScene(_Pen pen, Rect r) {
  pen.flat(Path()..addRect(r), const Color(0xFFD6E5DF));
  _hill(pen, r, 44, 24, 50, const Color(0xFF9DBB85));
  pen
    ..box(const Rect.fromLTWH(28, 52, 28, 22), const Color(0xFFF4DDB5))
    ..shape(
      Path()
        ..moveTo(23, 54)
        ..lineTo(42, 36)
        ..lineTo(61, 54)
        ..close(),
      const Color(0xFFB25D42),
    )
    ..box(const Rect.fromLTWH(38, 61, 8, 13), const Color(0xFF7C4E30));
  _hill(pen, r, 66, 58, 64, const Color(0xFF78995E));
  for (final (x, y) in [
    (18.0, 82.0),
    (28.0, 88.0),
    (55.0, 84.0),
    (66.0, 88.0),
  ]) {
    pen.dot(x, y, 2.2, const Color(0xFFF0B9A6));
  }
}

void _sunriseScene(_Pen pen, Rect r) {
  pen.flat(Path()..addRect(r), const Color(0xFFFBE7C0));
  for (var i = 0; i < 11; i++) {
    final angle = math.pi + i * math.pi / 10;
    pen.line(
      Path()
        ..moveTo(42 + 19 * math.cos(angle), 62 + 19 * math.sin(angle))
        ..lineTo(42 + 38 * math.cos(angle), 62 + 38 * math.sin(angle)),
      color: const Color(0xFFE7A23C),
      width: 1.8,
    );
  }
  pen.oval(
    Rect.fromCircle(center: const Offset(42, 62), radius: 14),
    const Color(0xFFF6B94A),
  );
  _hill(pen, r, 56, 46, 60, const Color(0xFFA9C39A));
  _hill(pen, r, 72, 54, 62, const Color(0xFF86AB86));
}

void _starScene(_Pen pen, Rect r) {
  pen.flat(Path()..addRect(r), const Color(0xFF27335C));
  const points = [
    Offset(22, 74),
    Offset(30, 56),
    Offset(44, 60),
    Offset(52, 42),
    Offset(64, 34),
  ];
  pen
    ..line(
      Path()..addPolygon(points, false),
      color: const Color(0xAADCE1F5),
      width: 0.9,
    )
    ..flat(
      Path.combine(
        PathOperation.difference,
        Path()..addOval(const Rect.fromLTWH(20, 19, 20, 20)),
        Path()..addOval(const Rect.fromLTWH(27, 16, 19, 19)),
      ),
      const Color(0xFFF6DE9A),
    );
  for (final p in [
    ...points,
    const Offset(56, 20),
    const Offset(66, 60),
    const Offset(48, 82),
    const Offset(18, 48),
  ]) {
    pen.dot(p.dx, p.dy, 1.9, const Color(0xFFF9EFC9));
  }
}

void _teacups(_Pen pen) {
  pen.oval(const Rect.fromLTWH(1, 100, 78, 11), const Color(0xFFF8EEDC));
  for (final (x, y, w, fill, trim) in [
    (9.0, 72.0, 56.0, const Color(0xFFFBF2E1), const Color(0xFFB8724C)),
    (12.0, 42.0, 50.0, const Color(0xFFE9B98C), const Color(0xFFFBF2E1)),
    (15.0, 14.0, 44.0, const Color(0xFFFBF2E1), const Color(0xFF7C9A86)),
  ]) {
    final handle = Path()
      ..moveTo(x + w - 3, y + 8)
      ..cubicTo(x + w + 16, y + 4, x + w + 10, y + 25, x + w - 8, y + 22);
    pen
      ..line(handle, width: 5.6)
      ..line(handle, color: fill, width: 3)
      ..shape(
        Path()
          ..moveTo(x, y + 3)
          ..lineTo(x + w, y + 3)
          ..cubicTo(x + w, y + 20, x + w - 10, y + 30, x + w - 16, y + 33)
          ..lineTo(x + 16, y + 33)
          ..cubicTo(x + 10, y + 30, x, y + 20, x, y + 3)
          ..close(),
        fill,
      )
      ..oval(Rect.fromLTWH(x, y - 2, w, 9), const Color(0xFFFFF8EA));
    for (var i = 1; i < 6; i++) {
      pen.dot(x + w * i / 6, y + 16, 2.4, trim);
    }
  }
}

void _press(_Pen pen) {
  final handle = Path()
    ..moveTo(18, 48)
    ..lineTo(5, 48)
    ..lineTo(5, 104)
    ..lineTo(18, 104);
  pen
    ..line(handle, width: 8)
    ..line(handle, color: const Color(0xFF55463C), width: 5)
    ..line(
      Path()
        ..moveTo(44, 10)
        ..lineTo(44, 32),
      width: 3,
    )
    ..oval(const Rect.fromLTWH(37, 1, 14, 13), const Color(0xFF55463C))
    ..shape(
      Path()
        ..moveTo(16, 36)
        ..cubicTo(20, 20, 68, 20, 72, 36)
        ..close(),
      const Color(0xFFB9B4AA),
    )
    ..box(
      const Rect.fromLTWH(17, 36, 54, 88),
      const Color(0xCCEFE8DA),
      radius: 3,
    )
    ..box(const Rect.fromLTWH(20, 72, 48, 49), const Color(0xFF6B3F25))
    ..box(const Rect.fromLTWH(20, 66, 48, 7), const Color(0xFFB98B5E));
  for (final y in [36.0, 54.0, 120.0]) {
    pen.box(Rect.fromLTWH(15, y, 58, 7), const Color(0xFFA9A398));
  }
  pen.line(
    Path()
      ..moveTo(62, 78)
      ..lineTo(62, 112),
    color: const Color(0x66FFFFFF),
    width: 3,
  );
}

void _dog(_Pen pen) {
  const white = Color(0xFFFBF1DF), brown = Color(0xFFB6723E);
  const dark = Color(0xFF5B4032);
  final tail = Path()
    ..moveTo(62, 100)
    ..cubicTo(80, 98, 78, 82, 73, 74);
  pen
    ..line(tail, width: 7)
    ..line(tail, color: brown, width: 4.4)
    ..shape(
      Path()
        ..moveTo(26, 54)
        ..cubicTo(18, 76, 18, 96, 22, 111)
        ..lineTo(66, 111)
        ..cubicTo(74, 92, 62, 66, 54, 54)
        ..close(),
      white,
    )
    ..shape(
      Path()
        ..moveTo(50, 56)
        ..cubicTo(64, 70, 74, 90, 66, 111)
        ..cubicTo(56, 104, 48, 92, 50, 56)
        ..close(),
      dark,
    );
  for (final x in [22.0, 38.0]) {
    pen.box(Rect.fromLTWH(x, 82, 13, 29), white, radius: 6);
  }
  pen
    ..oval(const Rect.fromLTWH(46, 100, 24, 11), white)
    ..oval(const Rect.fromLTWH(14, 8, 48, 48), brown)
    ..flat(
      Path()
        ..moveTo(35, 9)
        ..cubicTo(30, 26, 22, 34, 26, 48)
        ..cubicTo(32, 57, 46, 57, 50, 48)
        ..cubicTo(54, 34, 44, 26, 41, 9)
        ..close(),
      white,
    )
    ..shape(
      Path()
        ..moveTo(20, 13)
        ..cubicTo(2, 14, 2, 46, 11, 50)
        ..cubicTo(20, 50, 18, 30, 24, 20)
        ..close(),
      dark,
    )
    ..shape(
      Path()
        ..moveTo(56, 13)
        ..cubicTo(74, 14, 74, 46, 65, 50)
        ..cubicTo(56, 50, 58, 30, 52, 20)
        ..close(),
      dark,
    )
    ..dot(28, 31, 2.7, _ink)
    ..dot(48, 31, 2.7, _ink)
    ..dot(27.2, 30, 0.9, Colors.white)
    ..dot(47.2, 30, 0.9, Colors.white)
    ..flat(Path()..addOval(const Rect.fromLTWH(33, 37, 10, 7)), _ink)
    ..line(
      Path()
        ..moveTo(31, 47)
        ..quadraticBezierTo(35, 51, 38, 45)
        ..quadraticBezierTo(41, 51, 45, 47),
    );
}

void _house(_Pen pen) {
  pen
    ..box(const Rect.fromLTWH(38, 8, 8, 20), const Color(0xFFB98A6A))
    ..box(const Rect.fromLTWH(8, 34, 40, 47), const Color(0xFFFBF0DC))
    ..shape(
      Path()
        ..moveTo(1, 38)
        ..lineTo(28, 5)
        ..lineTo(55, 38)
        ..close(),
      const Color(0xFF9C6A4D),
    );
  for (final (x, y) in [(14.0, 43.0), (33.0, 43.0), (14.0, 62.0)]) {
    pen.box(Rect.fromLTWH(x, y, 9, 11), const Color(0xFFFFD983), width: 1.1);
  }
  pen
    ..box(const Rect.fromLTWH(31, 61, 12, 20), const Color(0xFF7C5236))
    ..dot(40, 72, 1.2, const Color(0xFFFFD983));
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
  final body = Path()
    ..moveTo(22, 56)
    ..cubicTo(18, 26, 48, 2, 78, 5)
    ..cubicTo(106, 8, 120, 34, 112, 50)
    ..cubicTo(108, 57, 98, 57, 88, 57)
    ..lineTo(28, 57)
    ..close();
  pen.shape(body, fur, line: line);
  pen.canvas
    ..save()
    ..clipPath(body);
  if (stripes != null) {
    for (final (x, y) in [
      (58.0, 4.0),
      (70.0, 2.0),
      (82.0, 3.0),
      (94.0, 7.0),
      (105.0, 15.0),
    ]) {
      pen.line(
        Path()
          ..moveTo(x, y)
          ..quadraticBezierTo(x + 6, y + 10, x + 1, y + 20),
        color: stripes,
        width: 3.2,
      );
    }
  }
  for (final (i, color) in patches.indexed) {
    pen.flat(
      Path()..addOval(Rect.fromLTWH(50 + i * 32, -6 + i * 8, 34, 30)),
      color,
    );
  }
  pen.canvas.restore();
  pen.line(body, color: line, width: 1.4);

  final tail = Path()
    ..moveTo(108, 47)
    ..cubicTo(94, 58, 70, 54, 56, 50);
  pen
    ..line(tail, color: line, width: 11)
    ..line(tail, color: patches.lastOrNull ?? fur, width: 8.2);

  for (final (tip, from, to) in [
    (const Offset(9, 15), const Offset(8, 34), const Offset(23, 24)),
    (const Offset(45, 15), const Offset(31, 24), const Offset(47, 34)),
  ]) {
    pen.shape(
      Path()
        ..moveTo(from.dx, from.dy)
        ..lineTo(tip.dx, tip.dy)
        ..lineTo(to.dx, to.dy)
        ..close(),
      patches.firstOrNull ?? fur,
      line: line,
    );
  }
  pen
    ..oval(const Rect.fromLTWH(5, 21, 45, 35), fur, line: line)
    ..flat(Path()..addOval(const Rect.fromLTWH(17, 38, 21, 16)), muzzle);
  if (stripes != null) {
    for (final x in [22.0, 27.0, 32.0]) {
      pen.line(
        Path()
          ..moveTo(x, 23)
          ..lineTo(x, 29),
        color: stripes,
        width: 2,
      );
    }
  }
  for (final x in [12.0, 33.0]) {
    pen.line(
      Path()
        ..moveTo(x, 37)
        ..quadraticBezierTo(x + 4.5, 42, x + 9, 37),
      color: face,
      width: 1.6,
    );
  }
  pen
    ..flat(
      Path()..addPolygon(const [
        Offset(25, 42),
        Offset(30, 42),
        Offset(27.5, 45),
      ], true),
      const Color(0xFFD98880),
    )
    ..line(
      Path()
        ..moveTo(23.5, 47.5)
        ..quadraticBezierTo(26, 50, 27.5, 46)
        ..quadraticBezierTo(29, 50, 31.5, 47.5),
      color: face,
      width: 1.1,
    );
}

/// The rolled blanket and slippers on the floor under the bookcase.
class FloorDecorPainter extends CustomPainter {
  const FloorDecorPainter();

  @override
  bool shouldRepaint(FloorDecorPainter old) => false;

  @override
  void paint(Canvas canvas, Size size) {
    final pen = _Pen(canvas);
    final floor = size.height;
    const wool = Color(0xFFC08A54);
    pen.shape(
      Path()
        ..moveTo(28, floor - 46)
        ..lineTo(118, floor - 42)
        ..quadraticBezierTo(124, floor - 20, 118, floor - 2)
        ..lineTo(28, floor - 2)
        ..close(),
      wool,
    );
    for (var x = 58.0; x < 118; x += 9) {
      pen.line(
        Path()
          ..moveTo(x, floor - 44)
          ..quadraticBezierTo(x + 5, floor - 22, x, floor - 3),
        color: const Color(0x887A4C28),
        width: 1,
      );
    }
    for (var i = 0; i < 7; i++) {
      pen.line(
        Path()
          ..moveTo(119, floor - 38 + i * 6)
          ..lineTo(127, floor - 37 + i * 6),
        color: const Color(0xFF8A5A33),
        width: 1.6,
      );
    }
    pen.oval(Rect.fromLTWH(4, floor - 47, 46, 46), wool);
    final swirl = Path()..moveTo(27, floor - 24);
    for (var i = 1; i < 44; i++) {
      final angle = i * 0.42, r = i * 0.44;
      swirl.lineTo(27 + r * math.cos(angle), floor - 24 + r * math.sin(angle));
    }
    pen.line(swirl, color: const Color(0xFF7A4C28), width: 1.5);

    for (final (dx, dy) in [(0.0, -10.0), (22.0, 0.0)]) {
      final x = size.width - 92 + dx, y = floor + dy;
      pen
        ..shape(
          Path()
            ..moveTo(x + 2, y - 6)
            ..cubicTo(x - 2, y - 20, x + 16, y - 29, x + 36, y - 25)
            ..lineTo(x + 62, y - 13)
            ..quadraticBezierTo(x + 68, y - 10, x + 66, y - 5)
            ..close(),
          const Color(0xFFC98D50),
        )
        ..box(
          Rect.fromLTRB(x, y - 7, x + 68, y - 2),
          const Color(0xFF7A4C28),
          radius: 2.5,
        );
      final fluff = Path();
      for (var i = 0; i < 6; i++) {
        fluff.addOval(
          Rect.fromCircle(
            center: Offset(x + 34 + i * 6, y - 24 + i * 2.3),
            radius: 5.5,
          ),
        );
      }
      pen
        ..line(fluff, width: 2.6)
        ..flat(fluff, const Color(0xFFFBF0DC));
    }
  }
}
