import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'bookcase.dart';
import 'shelf_decor.dart';
import 'theme.dart';

/// The bar at the top of every screen behind the shelf: a dark board, with
/// the lights of the bookcase hanging under it when [lit].
class WoodAppBar extends StatelessWidget implements PreferredSizeWidget {
  const WoodAppBar({
    super.key,
    required this.title,
    this.actions = const [],
    this.bottom,
    this.lit = false,
  });

  final String title;
  final List<Widget> actions;
  final PreferredSizeWidget? bottom;
  final bool lit;

  @override
  Size get preferredSize =>
      Size.fromHeight(kToolbarHeight + (bottom?.preferredSize.height ?? 0));

  @override
  Widget build(BuildContext context) => AppBar(
    backgroundColor: Colors.transparent,
    foregroundColor: Wood.cream,
    systemOverlayStyle: SystemUiOverlayStyle.light,
    flexibleSpace: ExcludeSemantics(
      child: CustomPaint(size: Size.infinite, painter: _BarPainter(lit)),
    ),
    title: Text(
      title,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(
        fontFamily: handFont,
        fontSize: 24,
        letterSpacing: 0.4,
        color: Wood.cream,
      ),
    ),
    actions: actions,
    bottom: bottom,
  );
}

class _BarPainter extends CustomPainter {
  const _BarPainter(this.lit);

  final bool lit;

  @override
  bool shouldRepaint(_BarPainter old) => old.lit != lit;

  @override
  void paint(Canvas canvas, Size size) {
    final board = Rect.fromLTWH(-2, -2, size.width + 4, size.height + 2);
    canvas.drawShadow(Path()..addRect(board), Colors.black, 5, false);
    if (lit) {
      final spans = (size.width / 190).round().clamp(2, 8);
      for (var i = 0; i < spans; i++) {
        final from = size.width * i / spans, to = size.width * (i + 1) / spans;
        paintLights(
          canvas,
          Path()
            ..moveTo(from, size.height - 3)
            ..quadraticBezierTo(
              (from + to) / 2,
              size.height + 24,
              to,
              size.height - 3,
            ),
          Wood.walnut,
        );
      }
    }
    paintBoard(canvas, board, Wood.walnut, 41);
  }
}

/// A wall of planks behind paper. Nothing is written on it directly.
class WoodBackdrop extends StatelessWidget {
  const WoodBackdrop({super.key, required this.child, this.wood});

  final Widget child;

  /// The colour of the bookcase when null.
  final Wood? wood;

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      painter: _BackdropPainter(wood ?? Wood.of(context)),
      child: child,
    ),
  );
}

class _BackdropPainter extends CustomPainter {
  const _BackdropPainter(this.wood);

  final Wood wood;

  @override
  bool shouldRepaint(_BackdropPainter old) => old.wood != wood;

  @override
  void paint(Canvas canvas, Size size) {
    final wall = Offset.zero & size;
    canvas
      ..save()
      ..clipRect(wall);
    paintWall(canvas, wall, wood);
    paintGrain(
      canvas,
      wall,
      wood.backDark.withValues(alpha: 0.7),
      77,
      tall: true,
    );
    final planks = (size.width / 110).round().clamp(3, 14);
    for (var i = 1; i < planks; i++) {
      final x = size.width * i / planks;
      canvas.drawLine(
        Offset(x, 0),
        Offset(x, size.height),
        inkLine(wood.dark.withValues(alpha: 0.8), 1.2),
      );
    }
    canvas.restore();
  }
}

/// Paper with rows, buttons or fields on it. Paper is light by day and night,
/// so what lies on it always uses the light colours.
class Paper extends StatelessWidget {
  const Paper({
    super.key,
    required this.child,
    this.padding = EdgeInsets.zero,
    this.radius = 8,
  });

  final Widget child;
  final EdgeInsets padding;
  final double radius;

  static final _theme = bookShelfTheme(Brightness.light);

  @override
  Widget build(BuildContext context) => PaperNote(
    padding: EdgeInsets.zero,
    radius: radius,
    child: Theme(
      data: _theme,
      child: Material(
        type: MaterialType.transparency,
        borderRadius: BorderRadius.circular(radius),
        clipBehavior: Clip.antiAlias,
        textStyle: _theme.textTheme.bodyMedium,
        child: Padding(padding: padding, child: child),
      ),
    ),
  );
}

/// An empty list: something from the shelf resting on a note.
class EmptyNote extends StatelessWidget {
  const EmptyNote({
    super.key,
    required this.decor,
    required this.title,
    required this.text,
  });

  final Decor decor;
  final String title, text;

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(28, 40, 28, 100),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DecorView(decor, scale: 1.2),
            SizedBox(
              width: double.infinity,
              child: Paper(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                child: Column(
                  children: [
                    Text(
                      title,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontFamily: handFont,
                        fontSize: 25,
                        height: 1.15,
                        color: Wood.ink,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      text,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 15,
                        height: 1.4,
                        color: Wood.softInk,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// A tab drawn as one of the labels that hang from the shelves.
class TagIndicator extends Decoration {
  const TagIndicator(this.color);

  final Color color;

  @override
  BoxPainter createBoxPainter([VoidCallback? onChanged]) =>
      _TagIndicatorPainter(color);
}

class _TagIndicatorPainter extends BoxPainter {
  _TagIndicatorPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Offset offset, ImageConfiguration configuration) {
    final box = (offset & configuration.size!).deflate(4);
    final shape = RRect.fromRectAndRadius(box, const Radius.circular(7));
    canvas
      ..drawRRect(shape, Paint()..color = color)
      ..drawRRect(shape, inkLine(Wood.walnut.line, 1.5));
  }
}

/// The silk ribbon that marks a page.
class Ribbon extends StatelessWidget {
  const Ribbon({super.key, this.width = 20, this.height = 44});

  final double width, height;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size(width, height), painter: const _RibbonPainter());
}

class _RibbonPainter extends CustomPainter {
  const _RibbonPainter();

  @override
  bool shouldRepaint(_RibbonPainter old) => false;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final shape = Path()
      ..lineTo(w, 0)
      ..lineTo(w, h)
      ..lineTo(w / 2, h - w * 0.42)
      ..lineTo(0, h)
      ..close();
    canvas
      ..drawShadow(shape, Colors.black, 2.5, false)
      ..drawPath(
        shape,
        Paint()
          ..shader = const LinearGradient(
            colors: [Color(0xFFA33A2C), Color(0xFFC4523F), Color(0xFF93301F)],
            stops: [0, 0.4, 1],
          ).createShader(Offset.zero & size),
      )
      ..drawPath(shape, inkLine(const Color(0xFF4E170E), 1.2));
  }
}

/// The edges of the pages under the open one, and its shadow on the desk.
class PageStackPainter extends CustomPainter {
  const PageStackPainter();

  static const _sheets = 3;

  @override
  bool shouldRepaint(PageStackPainter old) => false;

  @override
  void paint(Canvas canvas, Size size) {
    final page = Offset.zero & size;
    canvas.drawRect(
      page.shift(const Offset(2, 6)).inflate(3),
      Paint()
        ..color = const Color(0xA6000000)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9),
    );
    for (var i = _sheets; i > 0; i--) {
      final sheet = Rect.fromLTRB(
        page.left - i * 1.3,
        page.top + 1,
        page.right + i * 1.3,
        page.bottom + i * 1.6,
      );
      canvas
        ..drawRect(
          sheet,
          Paint()
            ..color = i.isOdd
                ? const Color(0xFFF1E4C8)
                : const Color(0xFFDFCDA8),
        )
        ..drawRect(sheet, inkLine(const Color(0x996B4B2C), 0.6));
    }
  }
}

/// The shelf at the bottom of the screen that carries the reading controls.
class ShelfEdgePainter extends CustomPainter {
  const ShelfEdgePainter();

  @override
  bool shouldRepaint(ShelfEdgePainter old) => false;

  @override
  void paint(Canvas canvas, Size size) =>
      paintBoard(canvas, (Offset.zero & size).inflate(2), Wood.walnut, 43);
}

/// Dots that lead the eye from a chapter to its page number.
class LeaderPainter extends CustomPainter {
  const LeaderPainter(this.color);

  final Color color;

  @override
  bool shouldRepaint(LeaderPainter old) => old.color != color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    for (var x = size.width - 4; x > 2; x -= 7) {
      canvas.drawCircle(Offset(x, size.height - 7), 1.1, paint);
    }
  }
}
