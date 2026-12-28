import 'dart:io';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../data/store.dart';
import 'shelf_decor.dart';

const handFont = 'Patrick Hand SC';

/// Width of the wooden posts on each side, and of a shelf board.
const _post = 16.0;
const _board = 20.0;

/// Books stand this far above the front edge, on the top of the board.
const _ledge = 6.0;
const _gap = 8.0;

/// Free space between the posts of a bookcase that is [width] wide.
double shelfSpace(double width) => width - 2 * (_post + 8);

class Wood {
  const Wood._({
    required this.page,
    required this.paper,
    required this.front,
    required this.light,
    required this.dark,
    required this.back,
    required this.backDark,
    required this.line,
    required this.glow,
  });

  static const _day = Wood._(
    page: Color(0xFFFBF5E6),
    paper: Color(0xFFFBF1DA),
    front: Color(0xFFBC8650),
    light: Color(0xFFDBAE78),
    dark: Color(0xFF8E5D34),
    back: Color(0xFFC79D6D),
    backDark: Color(0xFF9C7145),
    line: Color(0xFF3B2618),
    glow: Color(0x99FFE28A),
  );

  static const _night = Wood._(
    page: Color(0xFF1D1712),
    paper: Color(0xFFEBDDBF),
    front: Color(0xFF7D5734),
    light: Color(0xFF9C7146),
    dark: Color(0xFF4E341F),
    back: Color(0xFF634830),
    backDark: Color(0xFF3B2A1C),
    line: Color(0xFF170F09),
    glow: Color(0xCCFFD877),
  );

  /// Dark wood for bars and the reading desk. The same by day and night, so
  /// that cream text on it always has enough contrast.
  static const walnut = Wood._(
    page: Color(0xFF2B1C12),
    paper: Color(0xFFFBF1DA),
    front: Color(0xFF66432A),
    light: Color(0xFF7B5536),
    dark: Color(0xFF442B19),
    back: Color(0xFF50351F),
    backDark: Color(0xFF332114),
    line: Color(0xFF1F130B),
    glow: Color(0x99FFDF85),
  );

  static Wood of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? _night : _day;

  final Color page, paper, front, light, dark, back, backDark, line, glow;

  /// Text and icons on paper, tags and light books.
  static const ink = Color(0xFF2E1D12);

  /// Quieter text on paper.
  static const softInk = Color(0xFF5A4030);

  /// Text and icons on dark wood.
  static const cream = Color(0xFFFFF6E3);

  /// Buttons and progress on paper.
  static const accent = Color(0xFF7C3B14);
}

/// The colours, icon and objects that make one category's shelf its own.
class ShelfLook {
  const ShelfLook(this.tag, this.icon, this.spines, this.decor);

  factory ShelfLook.of(int folderId) {
    final index = folderId - 1;
    final look = _looks[index % _looks.length];
    final round = index ~/ _looks.length;
    if (round == 0) return look;
    Color turn(Color color) {
      final hsl = HSLColor.fromColor(color);
      return hsl.withHue((hsl.hue + round * 47) % 360).toColor();
    }

    return ShelfLook(
      turn(look.tag),
      look.icon,
      look.spines.map(turn).toList(),
      look.decor,
    );
  }

  final Color tag;
  final IconData icon;
  final List<Color> spines;
  final List<Decor> decor;

  static const reading = ShelfLook(
    Color(0xFFF1D58E),
    Icons.auto_stories_rounded,
    [Color(0xFF8C3F34)],
    [],
  );

  static const _looks = [
    ShelfLook(
      Color(0xFFA9C8DA),
      Icons.umbrella_rounded,
      [
        Color(0xFF2F4F70),
        Color(0xFF41618A),
        Color(0xFF2F6460),
        Color(0xFFA9C1CE),
        Color(0xFF3F6848),
        Color(0xFF9DBBA4),
      ],
      [
        Decor.mug,
        Decor.cottage,
        Decor.gingerCat,
        Decor.globe,
        Decor.lantern,
        Decor.journal,
        Decor.fern,
        Decor.quote,
      ],
    ),
    ShelfLook(
      Color(0xFFE3BC8D),
      Icons.coffee_rounded,
      [
        Color(0xFF5C3A29),
        Color(0xFF7A4A2F),
        Color(0xFFE2AE66),
        Color(0xFF8E4B2A),
        Color(0xFFF0CE92),
        Color(0xFF6B3427),
      ],
      [
        Decor.press,
        Decor.dog,
        Decor.breakfast,
        Decor.candle,
        Decor.teacups,
        Decor.clock,
        Decor.checklist,
        Decor.openBook,
      ],
    ),
    ShelfLook(
      Color(0xFFF3DDA6),
      Icons.pets_rounded,
      [
        Color(0xFFE8C46C),
        Color(0xFFEBD9A6),
        Color(0xFF94482E),
        Color(0xFFF0CB84),
        Color(0xFF6D5426),
        Color(0xFFE3A469),
      ],
      [
        Decor.pearls,
        Decor.puppy,
        Decor.yarnBasket,
        Decor.dog,
        Decor.calicoCat,
        Decor.fern,
        Decor.roseCandle,
      ],
    ),
    ShelfLook(
      Color(0xFFF6E29B),
      Icons.wb_sunny_rounded,
      [
        Color(0xFFEFB7B2),
        Color(0xFFF3CFC4),
        Color(0xFFBCD8C2),
        Color(0xFFE6A9A9),
        Color(0xFFF2DD9C),
        Color(0xFFA7CDBB),
      ],
      [
        Decor.sunrise,
        Decor.breakfast,
        Decor.house,
        Decor.flowers,
        Decor.journal,
        Decor.roseCandle,
        Decor.blueChina,
        Decor.lavender,
        Decor.clock,
      ],
    ),
    ShelfLook(
      Color(0xFFC8B6E2),
      Icons.nightlight_round,
      [
        Color(0xFF2B2F4A),
        Color(0xFF3E4A7D),
        Color(0xFF594685),
        Color(0xFFB5B9D6),
        Color(0xFF6B4A86),
        Color(0xFF36406B),
      ],
      [
        Decor.lamp,
        Decor.stars,
        Decor.blackCat,
        Decor.moonLamp,
        Decor.lantern,
        Decor.brassStar,
        Decor.openBook,
        Decor.candle,
      ],
    ),
    ShelfLook(
      Color(0xFFE8B9B4),
      Icons.local_florist_rounded,
      [
        Color(0xFF7C3440),
        Color(0xFF36543B),
        Color(0xFFE7B4B0),
        Color(0xFF22384F),
        Color(0xFFE6D3AC),
        Color(0xFF52612E),
      ],
      [
        Decor.flowers,
        Decor.teapot,
        Decor.lavender,
        Decor.bust,
        Decor.bookmarks,
        Decor.brassHand,
        Decor.roseCandle,
        Decor.calicoCat,
        Decor.quote,
      ],
    ),
  ];
}

/// Dark ink or cream, whichever is easier to read on [color].
Color textOn(Color color) =>
    color.computeLuminance() > 0.24 ? Wood.ink : const Color(0xFFFFF6E3);

// ---------------------------------------------------------------- Arranging

sealed class ShelfPiece {
  const ShelfPiece(this.width);

  final double width;
}

/// A book turned to show its cover.
class FacePiece extends ShelfPiece {
  const FacePiece(this.book, super.width);

  final Book book;
}

class SpinePiece extends ShelfPiece {
  const SpinePiece(this.book, super.width, this.height, {this.lean = 0});

  final Book book;
  final double height;

  /// Extra room, in pixels, that the book takes by leaning on its neighbour.
  final double lean;
}

/// Books lying flat, often with something resting on top.
class StackPiece extends ShelfPiece {
  const StackPiece(this.books, this.top, super.width);

  final List<Book> books;
  final Decor? top;
}

class DecorPiece extends ShelfPiece {
  DecorPiece(this.kind) : super(kind.width);

  final Decor kind;
}

/// One shelf, as groups of pieces with free space between the groups.
typedef ShelfRow = List<List<ShelfPiece>>;

/// Places [books] on as many shelves as they need, keeping their order.
///
/// Every shelf gets one to four props from [deck] where they fit, anywhere
/// among the books. [scale] grows the books with the system text size.
List<ShelfRow> arrangeShelves(
  List<Book> books,
  double width,
  ShelfLook look,
  PropDeck deck, {
  double scale = 1,
}) {
  final tall = 1 + (scale - 1) * 0.6;
  final faceWidth = math.min(118 * scale, width);
  final stackWidth = 152 * scale;
  // room kept free for props: a good part of a wide shelf, one small prop on a
  // phone, and nothing where that would push out the books
  final kept = width > 500 ? width * 0.45 : 70 + _gap;
  final reserve = width - kept < faceWidth ? 0.0 : kept;
  final rows = <ShelfRow>[];
  var next = 0, step = 0;

  SpinePiece spine(Book book) => SpinePiece(
    book,
    (44 + math.min(book.pages, 600) / 600 * 12) * scale,
    (168 + (book.id * 37) % 30) * tall,
  );

  while (next < books.length) {
    final row = <List<ShelfPiece>>[];
    final props = <Decor>[], onStacks = <Decor>[];
    final most = 1 + deck.random.nextInt(4);
    var left = width;

    void addProps(double room) {
      while (props.length + onStacks.length < most) {
        final kind = deck.deal(
          room,
          beside: [...props, ...onStacks],
          liked: look.decor,
        );
        if (kind == null) return;
        props.add(kind);
        room -= kind.width + _gap;
        left -= kind.width + _gap;
      }
    }

    bool addFace() {
      if (faceWidth > left) return false;
      row.add([FacePiece(books[next++], faceWidth)]);
      left -= faceWidth + _gap;
      return true;
    }

    bool addSpines() {
      final group = <ShelfPiece>[];
      var used = 0.0;
      while (next < books.length && group.length < 4) {
        final piece = spine(books[next]);
        if (used + piece.width > left) break;
        group.add(piece);
        used += piece.width;
        next++;
      }
      if (group.isEmpty) return false;
      row.add(group);
      left -= used + _gap;
      return true;
    }

    bool addStack() {
      if (books.length - next < 2) return addSpines();
      if (stackWidth > left) return false;
      // a low prop from this shelf moves up onto the books
      final top = props
          .where((kind) => kind.low && kind.width <= stackWidth)
          .firstOrNull;
      if (top != null) {
        props.remove(top);
        onStacks.add(top);
        left += top.width + _gap;
      }
      row.add([StackPiece(books.sublist(next, next + 2), top, stackWidth)]);
      left -= stackWidth + _gap;
      next += 2;
      return true;
    }

    addProps(reserve - _gap);
    while (next < books.length) {
      final fits = switch (_mix[step % _mix.length]) {
        _Step.face => addFace(),
        _Step.spines => addSpines(),
        _Step.stack => addStack(),
      };
      if (!fits) {
        // a piece that never fits must not block the next shelf
        if (row.isEmpty) step++;
        break;
      }
      step++;
    }
    if (row.isEmpty) {
      // too narrow for even one spine at this text size
      row.add([FacePiece(books[next++], faceWidth)]);
      left -= faceWidth + _gap;
    }
    addProps(left);

    for (final group in row) {
      final last = group.last;
      if (group.length < 3 || last is! SpinePiece || last.book.id.isEven) {
        continue;
      }
      final lean = last.height * math.sin(_leanAngle);
      if (left + _gap >= lean) {
        left -= lean;
        group.last = SpinePiece(
          last.book,
          last.width + lean,
          last.height,
          lean: lean,
        );
      }
    }
    for (final kind in props) {
      row.insert(deck.random.nextInt(row.length + 1), [DecorPiece(kind)]);
    }
    rows.add(row);
  }
  return rows;
}

enum _Step { face, spines, stack }

/// About half the books show their cover.
const _mix = [
  _Step.face,
  _Step.spines,
  _Step.face,
  _Step.face,
  _Step.face,
  _Step.stack,
];

const _leanAngle = 0.1;

// ---------------------------------------------------------------- Woodwork

/// One compartment of the bookcase: the board above it, the back wall and the
/// side posts. Bays stack without gaps to form the whole case.
class ShelfBay extends StatelessWidget {
  const ShelfBay({
    super.key,
    required this.child,
    this.tag,
    this.seed = 0,
    this.minHeight = 0,
    this.board = true,
  });

  final Widget child;
  final Widget? tag;
  final int seed;
  final double minHeight;
  final bool board;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _BayPainter(Wood.of(context), seed, board, tag != null),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (tag case final tag?)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: _post + 12),
            child: Center(child: tag),
          )
        else if (board)
          const SizedBox(height: _board + 14),
        ConstrainedBox(
          constraints: BoxConstraints(minHeight: minHeight),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(_post + 8, 0, _post + 8, _ledge),
            child: Align(alignment: Alignment.bottomCenter, child: child),
          ),
        ),
      ],
    ),
  );
}

/// The end of a scrolling bookcase. Empty shelves fill what is left of the
/// screen, so that the base always stands at the bottom.
class SliverBookcaseEnd extends StatelessWidget {
  const SliverBookcaseEnd({super.key, required this.bottom, this.deck});

  /// Free space below the base.
  final double bottom;

  /// Where the props on the empty shelves come from. Without it they are bare.
  final PropDeck? deck;

  @override
  Widget build(BuildContext context) => SliverFillRemaining(
    hasScrollBody: false,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: ShelfFiller(deck: deck)),
        const BookcaseBase(),
        SizedBox(height: bottom),
      ],
    ),
  );
}

/// Extends the bookcase with styled shelves when its contents are shorter than
/// the screen.
class ShelfFiller extends StatelessWidget {
  const ShelfFiller({super.key, this.deck});

  final PropDeck? deck;

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      painter: _FillerPainter(
        Wood.of(context),
        MediaQuery.devicePixelRatioOf(context),
        deck,
      ),
    ),
  );
}

class _FillerPainter extends CustomPainter {
  _FillerPainter(this.wood, this.pixelRatio, this.deck);

  final Wood wood;
  final double pixelRatio;

  final PropDeck? deck;

  // the shelves above decide which props are left, and rebuild rarely
  @override
  bool shouldRepaint(_FillerPainter old) => true;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final props = deck == null ? null : PropDeck.after(deck!);
    final count = math.max(1, (size.height / 190).round());
    final height = size.height / count;
    for (var i = 0; i < count; i++) {
      canvas.save();
      canvas.translate(0, height * i);
      _BayPainter(
        wood,
        71 + i * 9,
        height >= 80,
        false,
      ).paint(canvas, Size(size.width, height));
      if (props != null) {
        paintProps(
          canvas,
          props.dealShelf(
            shelfSpace(size.width),
            room: height - _board - _ledge - 12,
          ),
          left: _post + 8,
          floor: height - _ledge,
          pixelRatio: pixelRatio,
        );
      }
      canvas.restore();
    }
  }
}

void paintGrain(
  Canvas canvas,
  Rect r,
  Color color,
  int seed, {
  bool tall = false,
}) {
  final random = math.Random(seed);
  final paint = Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = 0.9;
  final lines = Path();
  final along = tall ? r.height : r.width, across = tall ? r.width : r.height;
  for (var i = 0; i < along * across / 900 + 2; i++) {
    final start = random.nextDouble() * along;
    final length = 24 + random.nextDouble() * 70;
    final offset = 2 + random.nextDouble() * (across - 4);
    final end = math.min(start + length, along);
    final bend = random.nextDouble() * 3 - 1.5;
    Offset at(double a, double c) =>
        tall ? Offset(r.left + c, r.top + a) : Offset(r.left + a, r.top + c);
    final from = at(start, offset), to = at(end, offset);
    final mid = at((start + end) / 2, (offset + bend).clamp(1, across - 1));
    lines
      ..moveTo(from.dx, from.dy)
      ..quadraticBezierTo(mid.dx, mid.dy, to.dx, to.dy);
  }
  canvas.drawPath(lines, paint);
}

Paint inkLine(Color color, [double width = 1.5]) => Paint()
  ..color = color
  ..style = PaintingStyle.stroke
  ..strokeWidth = width
  ..strokeJoin = StrokeJoin.round
  ..strokeCap = StrokeCap.round;

void paintBoard(Canvas canvas, Rect r, Wood wood, int seed) {
  canvas.drawRect(
    r,
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [wood.light, wood.front, wood.dark],
        stops: const [0, 0.5, 1],
      ).createShader(r),
  );
  paintGrain(canvas, r, wood.dark.withValues(alpha: 0.55), seed);
  canvas.drawRect(r, inkLine(wood.line));
}

void _paintPost(Canvas canvas, Rect r, Wood wood, int seed) {
  canvas.drawRect(
    r,
    Paint()
      ..shader = LinearGradient(
        colors: [wood.light, wood.front, wood.dark],
        stops: const [0, 0.55, 1],
      ).createShader(r),
  );
  paintGrain(canvas, r, wood.dark.withValues(alpha: 0.6), seed, tall: true);
  final line = inkLine(wood.line);
  canvas
    ..drawLine(r.topLeft, r.bottomLeft, line)
    ..drawLine(r.topRight, r.bottomRight, line);
}

void _bulb(Canvas canvas, Offset at, Wood wood) {
  canvas
    ..drawCircle(
      at,
      13,
      Paint()
        ..shader = RadialGradient(
          colors: [wood.glow, wood.glow.withValues(alpha: 0)],
        ).createShader(Rect.fromCircle(center: at, radius: 13)),
    )
    ..drawOval(
      Rect.fromCenter(center: at, width: 5.4, height: 7),
      Paint()..color = const Color(0xFFFFF0AE),
    )
    ..drawOval(
      Rect.fromCenter(center: at, width: 5.4, height: 7),
      inkLine(const Color(0xFF9A6A22), 0.8),
    );
}

void paintLights(Canvas canvas, Path wire, Wood wood, {double every = 34}) {
  canvas.drawPath(wire, inkLine(wood.line, 1.1));
  for (final metric in wire.computeMetrics()) {
    final count = math.max(1, (metric.length / every).round());
    for (var i = 0; i < count; i++) {
      final tangent = metric.getTangentForOffset(
        metric.length * (i + 0.5) / count,
      );
      if (tangent != null) {
        _bulb(canvas, tangent.position + const Offset(0, 4), wood);
      }
    }
  }
}

void paintWall(Canvas canvas, Rect r, Wood wood) => canvas.drawRect(
  r,
  Paint()
    ..shader = LinearGradient(
      colors: [wood.backDark, wood.back, wood.back, wood.backDark],
      stops: const [0, 0.2, 0.8, 1],
    ).createShader(r),
);

class _BayPainter extends CustomPainter {
  _BayPainter(this.wood, this.seed, this.board, this.tagged);

  final Wood wood;
  final int seed;
  final bool board, tagged;

  @override
  bool shouldRepaint(_BayPainter old) =>
      old.wood != wood ||
      old.seed != seed ||
      old.board != board ||
      old.tagged != tagged;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final w = size.width, h = size.height;
    final wall = Rect.fromLTRB(_post, 0, w - _post, h);
    paintWall(canvas, wall, wood);
    paintGrain(
      canvas,
      wall,
      wood.backDark.withValues(alpha: 0.6),
      seed + 7,
      tall: true,
    );
    final planks = math.max(3, (wall.width / 76).round());
    for (var i = 1; i < planks; i++) {
      final x = wall.left + wall.width * i / planks;
      canvas.drawLine(
        Offset(x, 0),
        Offset(x, h),
        inkLine(wood.dark.withValues(alpha: 0.75), 1.2),
      );
    }

    final top = board ? _board : 0.0;
    if (board) {
      final shade = Rect.fromLTWH(_post, top, wall.width, 34);
      canvas.drawRect(
        shade,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              wood.line.withValues(alpha: 0.5),
              wood.line.withValues(alpha: 0),
            ],
          ).createShader(shade),
      );
    }

    final ledge = Rect.fromLTRB(_post, h - _ledge - 5, w - _post, h);
    canvas
      ..drawRect(ledge, Paint()..color = wood.light)
      ..drawLine(ledge.topLeft, ledge.topRight, inkLine(wood.dark, 1));

    _paintPost(canvas, Rect.fromLTWH(0, 0, _post, h), wood, seed + 1);
    _paintPost(canvas, Rect.fromLTWH(w - _post, 0, _post, h), wood, seed + 2);
    if (board) {
      paintBoard(canvas, Rect.fromLTWH(0, 0, w, _board), wood, seed + 3);
    }

    for (final (x, side) in [(_post / 2, 1.0), (w - _post / 2, -1.0)]) {
      final waves = math.max(1, (h / 120).round());
      final wire = Path()..moveTo(x, 0);
      for (var i = 0; i < waves; i++) {
        final from = h * i / waves, step = h / waves;
        wire.cubicTo(
          x - 13 * side,
          from + step * 0.35,
          x + 13 * side,
          from + step * 0.65,
          x,
          from + step,
        );
      }
      paintLights(canvas, wire, wood, every: 62);
    }
    if (board) {
      final gap = tagged ? math.min(w * 0.18, 90.0) : 0.0;
      for (final (from, to) in [
        (_post, w / 2 - gap),
        (w / 2 + gap, w - _post),
      ]) {
        paintLights(
          canvas,
          Path()
            ..moveTo(from, _board - 4)
            ..quadraticBezierTo((from + to) / 2, _board + 24, to, _board - 4),
          wood,
        );
      }
    }
  }
}

/// The top of the bookcase with the ribbon title.
class BookcaseCrown extends StatelessWidget {
  const BookcaseCrown({super.key, required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    final wood = Wood.of(context);
    return CustomPaint(
      painter: _CrownPainter(wood),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 14),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: CustomPaint(
              painter: _BannerPainter(wood),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(46, 8, 46, 14),
                child: FittedBox(
                  child: Semantics(
                    header: true,
                    child: Text(
                      title,
                      maxLines: 1,
                      textScaler: TextScaler.noScaling,
                      style: const TextStyle(
                        fontFamily: handFont,
                        fontSize: 38,
                        height: 1.2,
                        letterSpacing: 1.2,
                        color: Wood.ink,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CrownPainter extends CustomPainter {
  _CrownPainter(this.wood);

  final Wood wood;

  @override
  bool shouldRepaint(_CrownPainter old) => old.wood != wood;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    const top = 26.0;
    paintWall(canvas, Rect.fromLTRB(_post, top, w - _post, h), wood);
    _paintPost(canvas, Rect.fromLTRB(0, top, _post, h), wood, 21);
    _paintPost(canvas, Rect.fromLTRB(w - _post, top, w, h), wood, 22);
    paintBoard(canvas, Rect.fromLTWH(0, top, w, 24), wood, 23);
  }
}

class _BannerPainter extends CustomPainter {
  _BannerPainter(this.wood);

  final Wood wood;

  @override
  bool shouldRepaint(_BannerPainter old) => old.wood != wood;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final line = inkLine(wood.line, 1.6);
    final tailPaint = Paint()
      ..color = Color.lerp(wood.paper, const Color(0xFFC79A5C), 0.28)!;
    canvas.drawShadow(
      Path()..addRect(Rect.fromLTRB(4, 10, w - 4, h)),
      Colors.black,
      3,
      false,
    );
    for (final flip in [false, true]) {
      canvas.save();
      if (flip) {
        canvas
          ..translate(w, 0)
          ..scale(-1, 1);
      }
      final tail = Path()
        ..moveTo(0, 13)
        ..lineTo(46, 15)
        ..lineTo(46, h)
        ..lineTo(0, h - 1)
        ..lineTo(14, h / 2 + 7)
        ..close();
      final fold = Path()
        ..moveTo(30, h - 8)
        ..lineTo(46, h - 8)
        ..lineTo(46, h)
        ..close();
      canvas
        ..drawPath(tail, tailPaint)
        ..drawPath(tail, line)
        ..drawPath(fold, Paint()..color = const Color(0xFF9C7142))
        ..drawPath(fold, line)
        ..restore();
    }
    final front = Path()
      ..moveTo(30, 3)
      ..quadraticBezierTo(w / 2, -3, w - 30, 3)
      ..lineTo(w - 30, h - 8)
      ..quadraticBezierTo(w / 2, h - 14, 30, h - 8)
      ..close();
    canvas
      ..drawPath(front, Paint()..color = wood.paper)
      ..drawPath(front, line);
  }
}

/// The bottom board and the floor the bookcase stands on.
class BookcaseBase extends StatelessWidget {
  const BookcaseBase({super.key});

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(
      painter: _BasePainter(Wood.of(context)),
      child: const Padding(
        padding: EdgeInsets.fromLTRB(_post + 8, _board + 12, _post + 8, 2),
        child: SizedBox(
          height: 52,
          width: double.infinity,
          child: CustomPaint(painter: FloorDecorPainter()),
        ),
      ),
    ),
  );
}

class _BasePainter extends CustomPainter {
  _BasePainter(this.wood);

  final Wood wood;

  @override
  bool shouldRepaint(_BasePainter old) => old.wood != wood;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final under = Rect.fromLTRB(_post, _board, w - _post, h);
    canvas.drawRect(
      under,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            wood.backDark.withValues(alpha: 0.75),
            wood.backDark.withValues(alpha: 0.12),
          ],
        ).createShader(under),
    );
    for (final (left, seed) in [(0.0, 31), (w - _post, 32)]) {
      final leg = Rect.fromLTWH(left, 0, _post, h);
      _paintPost(canvas, leg, wood, seed);
      canvas.drawLine(leg.bottomLeft, leg.bottomRight, inkLine(wood.line));
    }
    paintBoard(canvas, Rect.fromLTWH(0, 0, w, _board), wood, 33);
  }
}

/// The label that hangs from a shelf board and names a category.
class ShelfTag extends StatelessWidget {
  const ShelfTag({
    super.key,
    required this.label,
    required this.look,
    this.hint,
    this.onTap,
  });

  final String label;
  final ShelfLook look;
  final String? hint;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    header: true,
    button: onTap != null,
    label: hint == null ? label : '$label, $hint',
    onTap: onTap,
    excludeSemantics: true,
    child: CustomPaint(
      painter: _TagPainter(look.tag, Wood.of(context).line),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(8),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(34, 4, 12, 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontFamily: handFont,
                        fontSize: 22,
                        height: 1.1,
                        letterSpacing: 0.8,
                        color: Wood.ink,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(look.icon, size: 20, color: Wood.ink),
                  if (onTap != null)
                    const Icon(
                      Icons.expand_more_rounded,
                      size: 20,
                      color: Wood.ink,
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _TagPainter extends CustomPainter {
  _TagPainter(this.color, this.line);

  final Color color, line;

  @override
  bool shouldRepaint(_TagPainter old) => old.color != color || old.line != line;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height - 2;
    final shape = Path()
      ..moveTo(3, h / 2)
      ..lineTo(18, 3)
      ..lineTo(w - 5, 2)
      ..quadraticBezierTo(w - 1, 2, w - 1, 6)
      ..lineTo(w - 1, h - 5)
      ..quadraticBezierTo(w - 1, h, w - 5, h)
      ..lineTo(18, h - 1)
      ..close();
    canvas
      ..drawShadow(shape, Colors.black, 4, false)
      ..drawPath(shape, Paint()..color = color)
      ..drawPath(shape, inkLine(line))
      ..drawCircle(Offset(19, h / 2), 4, Paint()..color = line)
      ..drawCircle(Offset(19, h / 2), 5, inkLine(const Color(0xFFB98A4A), 1.6));
  }
}

/// A sheet of cream paper with an ink outline.
class PaperNote extends StatelessWidget {
  const PaperNote({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.radius = 6,
  });

  final Widget child;
  final EdgeInsets padding;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: decorationOf(context, radius: radius),
      child: Padding(padding: padding, child: child),
    );
  }

  static BoxDecoration decorationOf(BuildContext context, {double radius = 8}) {
    final wood = Wood.of(context);
    return BoxDecoration(
      color: wood.paper,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: wood.line, width: 1.4),
      boxShadow: const [
        BoxShadow(
          color: Color(0x55000000),
          blurRadius: 5,
          offset: Offset(1, 3),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------- Books

String progressText(Book book) => book.opened == null
    ? '${book.pages} pages'
    : 'Page ${book.lastPage} of ${book.pages}';

typedef OnBook = void Function(Book book);

/// The books and objects standing on one shelf.
class ShelfRowView extends StatelessWidget {
  const ShelfRowView({
    super.key,
    required this.row,
    required this.look,
    required this.coverOf,
    required this.onOpen,
    required this.onMenu,
  });

  final ShelfRow row;
  final ShelfLook look;
  final File Function(Book) coverOf;
  final OnBook onOpen, onMenu;

  Color _color(Book book) => look.spines[book.id % look.spines.length];

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.end,
    children: [
      for (final (i, group) in row.indexed) ...[
        if (i > 0) const SizedBox(width: _gap),
        if (_loose(i)) _air(i),
        Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [for (final piece in group) _piece(piece)],
        ),
        if (_loose(i) && !_loose(i + 1)) _air(i + 1),
      ],
    ],
  );

  /// Whether the group at [i] is a prop at either end of the shelf, with free
  /// space around it. Books and the props between them stand close together.
  bool _loose(int i) {
    bool prop(List<ShelfPiece> group) => group.first is DecorPiece;
    return i < row.length &&
        (row.take(i + 1).every(prop) || row.skip(i).every(prop));
  }

  Widget _air(int i) =>
      Spacer(flex: _unevenly(row[math.min(i, row.length - 1)].first, i));

  static int _unevenly(ShelfPiece piece, int i) => switch (piece) {
    DecorPiece(:final kind) => 1 + (kind.index * 5 + i * 3) % 4,
    _ => 2,
  };

  Widget _piece(ShelfPiece piece) => switch (piece) {
    FacePiece(:final book, :final width) => FaceBook(
      book: book,
      cover: coverOf(book),
      width: width,
      onOpen: onOpen,
      onMenu: onMenu,
    ),
    SpinePiece(:final book, :final width, :final height, :final lean) =>
      SizedBox(
        width: width,
        child: Padding(
          padding: EdgeInsets.only(left: lean),
          child: Transform.rotate(
            angle: lean == 0 ? 0 : -_leanAngle,
            alignment: Alignment.bottomLeft,
            child: _Spine(
              book: book,
              cover: coverOf(book),
              color: _color(book),
              height: height,
              onOpen: onOpen,
              onMenu: onMenu,
            ),
          ),
        ),
      ),
    StackPiece(:final books, :final top, :final width) => SizedBox(
      width: width,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (top != null) DecorView(top),
          for (final (i, book) in books.indexed)
            Padding(
              padding: EdgeInsets.only(left: i.isEven ? 6 : 0),
              child: _FlatBook(
                book: book,
                cover: coverOf(book),
                color: _color(book),
                onOpen: onOpen,
                onMenu: onMenu,
              ),
            ),
        ],
      ),
    ),
    DecorPiece(:final kind) => DecorView(kind),
  };
}

/// The props of a [shelf] as children of a row.
List<Widget> standing(List<(Decor, double)> shelf) => [
  for (final (i, (kind, x)) in shelf.indexed) ...[
    SizedBox(width: i == 0 ? x : x - shelf[i - 1].$2 - shelf[i - 1].$1.width),
    DecorView(kind),
  ],
];

/// Shared tap, long-press, right-click and screen-reader behaviour.
class _BookButton extends StatelessWidget {
  const _BookButton({
    required this.book,
    required this.onOpen,
    required this.onMenu,
    required this.child,
  });

  final Book book;
  final OnBook onOpen, onMenu;
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    label: '${book.title}, ${(book.progress * 100).round()} percent read',
    onTap: () => onOpen(book),
    onLongPress: () => onMenu(book),
    onLongPressHint: 'show book options',
    excludeSemantics: true,
    child: Stack(
      children: [
        child,
        Positioned.fill(
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: () => onOpen(book),
              onLongPress: () => onMenu(book),
              onSecondaryTap: () => onMenu(book),
            ),
          ),
        ),
      ],
    ),
  );
}

class BookCover extends StatelessWidget {
  const BookCover(this.file, {super.key, this.pixels = 480});

  final File file;
  final int pixels;

  @override
  Widget build(BuildContext context) => Image.file(
    file,
    fit: BoxFit.cover,
    alignment: Alignment.topCenter,
    cacheWidth: pixels,
    excludeFromSemantics: true,
    errorBuilder: (_, _, _) => const ColoredBox(
      color: Color(0xFFF3E4C4),
      child: Center(
        child: FittedBox(
          child: Padding(
            padding: EdgeInsets.all(4),
            child: Icon(Icons.menu_book_rounded, color: Color(0xFF7A4A2F)),
          ),
        ),
      ),
    ),
  );
}

class _ProgressLine extends StatelessWidget {
  const _ProgressLine(this.value);

  final double value;

  @override
  Widget build(BuildContext context) => LinearProgressIndicator(
    value: value,
    minHeight: 4,
    borderRadius: BorderRadius.circular(4),
    color: const Color(0xFF9A4F1F),
    backgroundColor: const Color(0x338E5D34),
  );
}

/// A book turned to face the reader, with a paper label.
class FaceBook extends StatelessWidget {
  const FaceBook({
    super.key,
    required this.book,
    required this.cover,
    required this.width,
    required this.onOpen,
    this.onMenu,
    this.label = true,
  });

  final Book book;
  final File cover;
  final double width;
  final OnBook onOpen;
  final OnBook? onMenu;
  final bool label;

  @override
  Widget build(BuildContext context) {
    final line = Wood.of(context).line;
    final picture = Container(
      width: width,
      height: 180 + (width - 118).clamp(0, 100) * 0.8,
      foregroundDecoration: BoxDecoration(
        border: Border.all(color: line, width: 1.6),
        borderRadius: const BorderRadius.horizontal(
          left: Radius.circular(3),
          right: Radius.circular(6),
        ),
        gradient: const LinearGradient(
          colors: [Color(0x66000000), Color(0x00000000), Color(0x33FFFFFF)],
          stops: [0, 0.07, 0.1],
        ),
      ),
      decoration: const BoxDecoration(
        borderRadius: BorderRadius.horizontal(
          left: Radius.circular(3),
          right: Radius.circular(6),
        ),
        boxShadow: [
          BoxShadow(
            color: Color(0x77000000),
            blurRadius: 6,
            offset: Offset(3, 2),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: BookCover(cover),
    );
    if (!label) return picture;
    return Stack(
      children: [
        _BookButton(
          book: book,
          onOpen: onOpen,
          onMenu: onMenu ?? onOpen,
          child: Stack(
            alignment: Alignment.bottomCenter,
            children: [
              picture,
              Padding(
                padding: const EdgeInsets.all(5),
                child: SizedBox(
                  width: width - 10,
                  child: PaperNote(
                    radius: 4,
                    padding: const EdgeInsets.fromLTRB(7, 5, 7, 7),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          book.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: handFont,
                            fontSize: 16,
                            height: 1.05,
                            color: Wood.ink,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          progressText(book),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11,
                            color: Color(0xFF5A4030),
                          ),
                        ),
                        if (book.opened != null) ...[
                          const SizedBox(height: 4),
                          _ProgressLine(book.progress),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        if (onMenu case final onMenu?)
          Positioned(
            top: 0,
            right: 0,
            child: IconButton(
              tooltip: 'Options for ${book.title}',
              onPressed: () => onMenu(book),
              icon: const DecoratedBox(
                decoration: BoxDecoration(
                  color: Color(0xB3281910),
                  shape: BoxShape.circle,
                ),
                child: Padding(
                  padding: EdgeInsets.all(4),
                  child: Icon(
                    Icons.more_horiz_rounded,
                    size: 20,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _Thumb extends StatelessWidget {
  const _Thumb(this.cover, this.width, this.height);

  final File cover;
  final double width, height;

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: height,
    foregroundDecoration: BoxDecoration(
      border: Border.all(color: const Color(0xFFF2DDB0), width: 1.4),
    ),
    child: BookCover(cover, pixels: 120),
  );
}

String _short(Book book) =>
    book.opened == null ? 'New' : '${(book.progress * 100).round()}%';

class _Spine extends StatelessWidget {
  const _Spine({
    required this.book,
    required this.cover,
    required this.color,
    required this.height,
    required this.onOpen,
    required this.onMenu,
  });

  final Book book;
  final File cover;
  final Color color;
  final double height;
  final OnBook onOpen, onMenu;

  @override
  Widget build(BuildContext context) {
    final ink = textOn(color);
    return _BookButton(
      book: book,
      onOpen: onOpen,
      onMenu: onMenu,
      child: CustomPaint(
        painter: _SpinePainter(
          color,
          Wood.of(context).line,
          ink,
          12 + MediaQuery.textScalerOf(context).scale(11) * 1.2,
        ),
        child: SizedBox(
          height: height,
          width: double.infinity,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(4, 20, 4, 9),
            child: Column(
              children: [
                _Thumb(cover, 29, 38),
                const SizedBox(height: 5),
                Expanded(
                  child: RotatedBox(
                    quarterTurns: 1,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        book.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: handFont,
                          fontSize: 16,
                          height: 1.05,
                          color: ink,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 7),
                Text(
                  _short(book),
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 11,
                    height: 1.2,
                    fontWeight: FontWeight.w600,
                    color: ink,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SpinePainter extends CustomPainter {
  _SpinePainter(this.color, this.line, this.ink, this.footer);

  final Color color, line, ink;

  /// Space at the bottom of the spine for the reading progress.
  final double footer;

  @override
  bool shouldRepaint(_SpinePainter old) =>
      old.color != color || old.line != line || old.footer != footer;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    const top = 9.0, depth = 7.0;
    final outline = inkLine(line);
    final side = Path()
      ..moveTo(w, top)
      ..lineTo(w + depth, 0)
      ..lineTo(w + depth, h - 5)
      ..lineTo(w, h)
      ..close();
    final pages = Path()
      ..moveTo(0, top)
      ..lineTo(depth, 0)
      ..lineTo(w + depth, 0)
      ..lineTo(w, top)
      ..close();
    canvas
      ..drawPath(
        side,
        Paint()..color = Color.lerp(color, const Color(0xFF20120A), 0.4)!,
      )
      ..drawPath(side, outline)
      ..drawPath(pages, Paint()..color = const Color(0xFFF6E8C9))
      ..drawPath(pages, outline);
    for (final t in [0.35, 0.68]) {
      canvas.drawLine(
        Offset(depth * t + 2, top * (1 - t)),
        Offset(w + depth * t - 2, top * (1 - t)),
        inkLine(const Color(0x998E6B42), 0.8),
      );
    }

    final spine = RRect.fromLTRBR(0, top, w, h, const Radius.circular(2.5));
    canvas
      ..drawRRect(
        spine,
        Paint()
          ..shader = LinearGradient(
            colors: [
              Color.lerp(color, const Color(0xFF20120A), 0.22)!,
              color,
              Color.lerp(color, Colors.white, 0.09)!,
              color,
              Color.lerp(color, const Color(0xFF20120A), 0.24)!,
            ],
            stops: const [0, 0.14, 0.4, 0.84, 1],
          ).createShader(spine.outerRect),
      )
      ..drawRRect(spine, outline);
    final band = inkLine(ink.withValues(alpha: 0.6), 1.1);
    for (final y in [top + 5, h - footer, h - 5]) {
      canvas.drawLine(Offset(4, y), Offset(w - 4, y), band);
    }
  }
}

class _FlatBook extends StatelessWidget {
  const _FlatBook({
    required this.book,
    required this.cover,
    required this.color,
    required this.onOpen,
    required this.onMenu,
  });

  final Book book;
  final File cover;
  final Color color;
  final OnBook onOpen, onMenu;

  @override
  Widget build(BuildContext context) {
    final ink = textOn(color);
    return _BookButton(
      book: book,
      onOpen: onOpen,
      onMenu: onMenu,
      child: Container(
        constraints: const BoxConstraints(minHeight: 46),
        padding: const EdgeInsets.fromLTRB(7, 4, 7, 4),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              color,
              Color.lerp(color, Colors.white, 0.08)!,
              Color.lerp(color, const Color(0xFF20120A), 0.22)!,
            ],
          ),
          border: Border.all(color: Wood.of(context).line, width: 1.5),
          borderRadius: BorderRadius.circular(3),
        ),
        child: Row(
          children: [
            _Thumb(cover, 25, 33),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                book.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: handFont,
                  fontSize: 15,
                  height: 1.05,
                  color: ink,
                ),
              ),
            ),
            const SizedBox(width: 4),
            Text(
              _short(book),
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: ink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The book being read now, with a note saying where the reader stopped.
class NowReading extends StatelessWidget {
  const NowReading({
    super.key,
    required this.book,
    required this.cover,
    required this.width,
    required this.onOpen,
    this.props = const [],
  });

  /// Width of the book and its note.
  static double widthOn(double shelf) => math.min(shelf, 400);

  final Book book;
  final File cover;
  final double width;
  final List<(Decor, double)> props;
  final OnBook onOpen;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.end,
    children: [
      SizedBox(
        width: widthOn(width),
        child: Semantics(
          container: true,
          button: true,
          label: 'Continue reading ${book.title}, ${progressText(book)}',
          onTap: () => onOpen(book),
          excludeSemantics: true,
          child: GestureDetector(
            onTap: () => onOpen(book),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                FaceBook(
                  book: book,
                  cover: cover,
                  width: 118,
                  onOpen: onOpen,
                  label: false,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: PaperNote(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          book.title,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: handFont,
                            fontSize: 21,
                            height: 1.1,
                            color: Wood.ink,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          progressText(book),
                          style: const TextStyle(
                            fontSize: 13,
                            color: Color(0xFF5A4030),
                          ),
                        ),
                        const SizedBox(height: 8),
                        _ProgressLine(book.progress),
                        const SizedBox(height: 10),
                        const Row(
                          children: [
                            Flexible(
                              child: Text(
                                'Keep reading',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF7C3B14),
                                ),
                              ),
                            ),
                            SizedBox(width: 4),
                            Icon(
                              Icons.arrow_forward_rounded,
                              size: 18,
                              color: Color(0xFF7C3B14),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      ...standing(props),
    ],
  );
}
