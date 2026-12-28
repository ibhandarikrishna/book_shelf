import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import 'bookcase.dart' show handFont;

part 'shelf_props.dart';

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
  blackCat(118, 58),
  bust(66, 124),
  globe(84, 118),
  clock(72, 96),
  quote(90, 118),
  flowers(92, 130),
  openBook(126, 46),
  bookmarks(76, 118),
  brassHand(58, 118),
  yarnBasket(126, 106),
  roseCandle(54, 80),
  brassStar(52, 52),
  checklist(78, 112),
  breakfast(108, 48),
  journal(112, 44),
  puppy(122, 58),
  blueChina(84, 118),
  moonLamp(72, 96),
  teapot(112, 88),
  lantern(62, 122),
  lavender(112, 36);

  const Decor(this.width, this.height);

  final double width;
  final double height;

  /// Low enough to rest on a stack of books.
  bool get low => height < 60;

  /// Props of one family look alike, so they do not share a shelf.
  Object get _family => switch (this) {
    dog || puppy || gingerCat || calicoCat || blackCat => 'pet',
    candle || roseCandle || lantern => 'flame',
    cottage || sunrise || stars || quote || checklist => 'frame',
    fern || pearls || blueChina || flowers => 'plant',
    mug || teacups || teapot || press => 'drink',
    openBook || journal => 'paper',
    lamp || moonLamp => 'lamp',
    bust || brassHand => 'statue',
    _ => this,
  };

  /// Room around the drawing for its shadow, or for the light it gives.
  double get _margin => switch (this) {
    candle || lamp || roseCandle || moonLamp || lantern => 40,
    _ => 12,
  };
}

/// Changes with every start of the app, so the shelves look new each time but
/// keep still while it is open.
final _launch = math.Random().nextInt(1 << 30);

/// Deals props to all the shelves of one screen in a shuffled order.
///
/// A prop comes back only when every other one that fits has been out.
class PropDeck {
  /// Give each [screen] its own number, so that they look different.
  PropDeck({int screen = 0, int? seed})
    : this._((seed ?? _launch) + screen, [...Decor.values], {}, shuffle: true);

  /// Goes on where [deck] stopped, and leaves that one as it is.
  PropDeck.after(PropDeck deck)
    : this._(deck._seed + 1, [...deck._pile], {...deck._out});

  PropDeck._(this._seed, this._pile, this._out, {bool shuffle = false})
    : random = math.Random(_seed) {
    if (shuffle) _pile.shuffle(random);
  }

  final int _seed;
  final math.Random random;

  /// The prop that was out longest ago comes first.
  final List<Decor> _pile;
  final Set<Decor> _out;

  /// The next prop at most [width] wide that is unlike those [beside] it, or
  /// null when there is none. New props come first, and about half the time one
  /// of those [liked].
  Decor? deal(
    double width, {
    Iterable<Decor> beside = const [],
    List<Decor> liked = const [],
    bool Function(Decor)? where,
  }) {
    final taken = {for (final kind in beside) kind._family};
    final fitting = _pile
        .where(
          (kind) =>
              kind.width <= width &&
              !taken.contains(kind._family) &&
              (where == null || where(kind)),
        )
        .toList();
    if (fitting.isEmpty) return null;
    final fresh = fitting.where((kind) => !_out.contains(kind)).toList();
    final kind =
        (random.nextBool() ? fresh.where(liked.contains).firstOrNull : null) ??
        fresh.firstOrNull ??
        fitting.first;
    _pile
      ..remove(kind)
      ..add(kind);
    _out.add(kind);
    return kind;
  }

  /// Up to [most] props, or four or five, for a shelf or part of one without
  /// books. Each comes with its distance from the left end.
  List<(Decor, double)> dealShelf(
    double width, {
    double room = double.infinity,
    int? most,
  }) {
    const gap = 22.0;
    most ??= 4 + random.nextInt(2);
    final props = <Decor>[];
    var left = width - gap;
    while (props.length < most) {
      final kind = deal(
        left - gap,
        beside: props,
        where: (kind) => kind.height <= room,
      );
      if (kind == null) break;
      props.add(kind);
      left -= kind.width + gap;
    }
    // what is left over is shared unevenly, as if set down by hand
    final shares = [
      for (var i = 0; i <= props.length; i++) random.nextDouble(),
    ];
    final all = shares.fold(0.0, (sum, share) => sum + share);
    var x = 0.0;
    return [
      for (final (i, kind) in props.indexed)
        (
          kind,
          (x +=
              gap + left * shares[i] / all + (i == 0 ? 0 : props[i - 1].width)),
        ),
    ];
  }
}

/// Draws a [shelf] of props that stand on [floor], from [left].
void paintProps(
  Canvas canvas,
  List<(Decor, double)> shelf, {
  required double left,
  required double floor,
  required double pixelRatio,
}) {
  for (final (kind, x) in shelf) {
    canvas
      ..save()
      ..translate(left + x, floor - kind.height);
    _DecorPainter(
      kind,
      pixelRatio,
    ).paint(canvas, Size(kind.width, kind.height));
    canvas.restore();
  }
}

class DecorView extends StatelessWidget {
  const DecorView(this.kind, {super.key, this.scale = 1});

  final Decor kind;
  final double scale;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(
      size: Size(kind.width * scale, kind.height * scale),
      painter: _DecorPainter(kind, MediaQuery.devicePixelRatioOf(context)),
    ),
  );
}

const _ink = Color(0xFF3B2618);

/// Paints a prop from a ready image. The drawings have hundreds of strokes, so
/// each is drawn once per size instead of on every frame of a scroll.
class _DecorPainter extends CustomPainter {
  _DecorPainter(this.kind, this.pixelRatio);

  final Decor kind;
  final double pixelRatio;

  static final _images = <(Decor, double), ui.Image>{};
  static const _mostImages = 48;

  @override
  bool shouldRepaint(_DecorPainter old) =>
      old.kind != kind || old.pixelRatio != pixelRatio;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final scale = size.width / kind.width, margin = kind._margin;
    final image = _image(scale * pixelRatio);
    canvas.drawImageRect(
      image,
      Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
      Rect.fromLTWH(
        -margin * scale,
        -margin * scale,
        image.width / pixelRatio,
        image.height / pixelRatio,
      ),
      Paint()..filterQuality = FilterQuality.low,
    );
  }

  ui.Image _image(double density) {
    final key = (kind, density);
    // the last used image moves to the end, and the first one goes when full
    final image = _images.remove(key) ?? _render(density);
    _images[key] = image;
    if (_images.length > _mostImages) {
      _images.remove(_images.keys.first)!.dispose();
    }
    return image;
  }

  ui.Image _render(double density) {
    final recorder = ui.PictureRecorder();
    final margin = kind._margin;
    _draw(
      Canvas(recorder)
        ..scale(density)
        ..translate(margin, margin),
    );
    final picture = recorder.endRecording();
    final image = picture.toImageSync(
      ((kind.width + 2 * margin) * density).ceil(),
      ((kind.height + 2 * margin) * density).ceil(),
    );
    picture.dispose();
    return image;
  }

  void _draw(Canvas canvas) {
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
      case Decor.bust:
        _bust(pen);
      case Decor.globe:
        _globe(pen);
      case Decor.clock:
        _clock(pen);
      case Decor.quote:
        _quote(pen);
      case Decor.flowers:
        _flowers(pen);
      case Decor.openBook:
        _openBook(pen);
      case Decor.bookmarks:
        _bookmarks(pen);
      case Decor.brassHand:
        _brassHand(pen);
      case Decor.yarnBasket:
        _yarnBasket(pen);
      case Decor.roseCandle:
        _roseCandle(pen);
      case Decor.brassStar:
        _brassStar(pen);
      case Decor.checklist:
        _checklist(pen);
      case Decor.breakfast:
        _breakfast(pen);
      case Decor.journal:
        _journal(pen);
      case Decor.puppy:
        _puppy(pen);
      case Decor.blueChina:
        _blueChina(pen);
      case Decor.moonLamp:
        _moonLamp(pen);
      case Decor.teapot:
        _teapot(pen);
      case Decor.lantern:
        _lantern(pen);
      case Decor.lavender:
        _lavender(pen);
    }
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
    if (box.shortestSide > 13) {
      // colour pools at the edge, and light catches the upper left
      final edge = Color.lerp(fill, const Color(0xFF2A1408), 0.55)!;
      clip(path, () {
        _trace(path, edge.withValues(alpha: 0.13), 9);
        _trace(path, edge.withValues(alpha: 0.16), 4.5);
        _trace(
          path.shift(const Offset(2.2, 2)),
          Colors.white.withValues(alpha: 0.3),
          1.3,
        );
      });
    }
    canvas.drawPath(path, _stroke(line, width));
  }

  void clip(Path path, VoidCallback draw) {
    canvas
      ..save()
      ..clipPath(path);
    draw();
    canvas.restore();
  }

  /// Short strokes along [from] to [to], for fur, wood and cloth.
  void hatch(
    Offset from,
    Offset to,
    int count,
    Offset stroke,
    Color color, {
    double width = 0.8,
  }) {
    final path = Path();
    for (var i = 0; i < count; i++) {
      final at = Offset.lerp(from, to, count == 1 ? 0 : i / (count - 1))!;
      final size = i.isEven ? 1.0 : 0.65;
      path
        ..moveTo(at.dx, at.dy)
        ..lineTo(at.dx + stroke.dx * size, at.dy + stroke.dy * size);
    }
    line(path, color: color, width: width);
  }

  /// Hand lettering centred on [x], [y], or starting there when [left].
  void write(
    String text,
    double x,
    double y,
    double size, {
    Color color = _ink,
    bool left = false,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontFamily: handFont,
          fontSize: size,
          height: 1.05,
          color: color,
        ),
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
    )..layout();
    painter
      ..paint(
        canvas,
        Offset(left ? x : x - painter.width / 2, y - painter.height / 2),
      )
      ..dispose();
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

  void _trace(Path path, Color color, double width) =>
      canvas.drawPath(path, _stroke(color, width));

  Paint _stroke(Color color, double width) => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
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
