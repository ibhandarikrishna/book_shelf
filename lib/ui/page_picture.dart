import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../pdf/open_book.dart';

/// Shows one PDF page, with highlighted areas on top.
class PagePicture extends StatefulWidget {
  const PagePicture({
    super.key,
    required this.book,
    required this.number,
    required this.pixelWidth,
    this.highlights = const [],
  });

  final OpenBook book;
  final int number;
  final int pixelWidth;
  final List<PdfRect> highlights;

  @override
  State<PagePicture> createState() => _PagePictureState();
}

class _PagePictureState extends State<PagePicture> {
  ui.Image? _image;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(PagePicture old) {
    super.didUpdateWidget(old);
    if (old.pixelWidth != widget.pixelWidth || old.number != widget.number) {
      _load();
    }
  }

  Future<void> _load() async {
    final number = widget.number, width = widget.pixelWidth;
    ui.Image? image;
    try {
      image = await widget.book.image(number, width);
    } on Exception {
      image = null;
    }
    if (!mounted || number != widget.number || width != widget.pixelWidth) {
      image?.dispose();
      return;
    }
    setState(() {
      if (image != null) {
        _image?.dispose();
        _image = image;
      }
      _failed = image == null && _image == null;
    });
  }

  @override
  void dispose() {
    _image?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final page = widget.book.pdfPage(widget.number);
    return Center(
      child: AspectRatio(
        aspectRatio: widget.book.aspectRatio(widget.number),
        child: Semantics(
          label: 'Page ${widget.number}',
          image: true,
          child: _failed
              ? const Center(child: Text('This page could not be shown.'))
              : CustomPaint(
                  foregroundPainter: page == null
                      ? null
                      : _Highlights(page, widget.highlights),
                  child: RawImage(
                    image: _image,
                    fit: BoxFit.fill,
                    filterQuality: FilterQuality.medium,
                  ),
                ),
        ),
      ),
    );
  }
}

class _Highlights extends CustomPainter {
  _Highlights(this.page, this.rects);

  final PdfPage page;
  final List<PdfRect> rects;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFFFFE066)
      ..blendMode = BlendMode.multiply;
    for (final r in rects) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          r.toRect(page: page, scaledPageSize: size).inflate(2),
          const Radius.circular(3),
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_Highlights old) => old.rects != rects || old.page != page;
}
