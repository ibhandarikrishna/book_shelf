import 'dart:io';
import 'dart:ui' as ui;

import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart'
    as ml;
import 'package:pdfrx/pdfrx.dart';

import 'open_book.dart';

/// Reads the words on the picture of a page. Needed for scans, and for Hindi,
/// where the text stored in a PDF is often wrong although the page looks right.
abstract interface class PageReader {
  /// Null when nothing could be read.
  Future<PdfPageRawText?> read(PdfPage page);
}

/// Uses the text recognition that comes with the app. It works offline and
/// knows both Hindi and English letters.
class PhonePageReader implements PageReader {
  ml.TextRecognizer? _recognizer;

  /// Wide enough for small print, small enough to be quick.
  static const _width = 1400;

  @override
  Future<PdfPageRawText?> read(PdfPage page) async {
    // the recogniser knows Hindi only on Android
    if (!Platform.isAndroid) return null;
    final image = await renderPage(page, _width);
    if (image == null) return null;
    final size = ui.Size(image.width.toDouble(), image.height.toDouble());
    final pixels = await image.toByteData();
    image.dispose();
    if (pixels == null) return null;
    final recognizer = _recognizer ??= ml.TextRecognizer(
      script: ml.TextRecognitionScript.devanagiri,
    );
    final found = await recognizer.processImage(
      ml.InputImage.fromBitmap(
        bitmap: pixels.buffer.asUint8List(),
        width: size.width.toInt(),
        height: size.height.toInt(),
      ),
    );
    return rawTextOf([
      for (final block in found.blocks)
        for (final line in block.lines)
          SeenLine(line.boundingBox, [
            for (final word in line.elements)
              (text: word.text, box: word.boundingBox),
          ]),
    ], (box) => box.toPdfRect(page: page, scaledPageSize: size));
  }
}

/// A line of print and where it is on the picture.
class SeenLine {
  const SeenLine(this.box, this.words);

  final ui.Rect box;
  final List<({String text, ui.Rect box})> words;
}

/// Turns recognised lines into the same form as the text of a PDF, so that
/// sentences and highlights work the same way for both.
PdfPageRawText? rawTextOf(
  List<SeenLine> lines,
  PdfRect Function(ui.Rect box) onPage,
) {
  final text = StringBuffer();
  final rects = <PdfRect>[];
  for (final line in inReadingOrder(lines)) {
    if (text.isNotEmpty) {
      text.write('\n');
      rects.add(PdfRect.empty);
    }
    final hindi = line.words.any((word) => _devanagari.hasMatch(word.text));
    for (final (i, word) in line.words.indexed) {
      // the height of the line gives an even highlight
      final rect = onPage(
        ui.Rect.fromLTRB(
          word.box.left,
          line.box.top,
          word.box.right,
          line.box.bottom,
        ),
      );
      final letters = hindi ? _repair(word.text) : word.text;
      final shown = i == 0 ? letters : ' $letters';
      text.write(shown);
      rects.addAll(List.filled(shown.length, rect));
    }
  }
  return text.isEmpty ? null : PdfPageRawText('$text', rects);
}

/// Repairs what is easily mistaken in Hindi: the full stop for a bar, and the
/// moon sign for a similar one.
String _repair(String word) => word
    .replaceAll('ऑँ', 'आँ')
    .replaceAll('ॉँ', 'ाँ')
    .replaceAll('ँं', 'ँ')
    .replaceAll(RegExp(r'\|\||।।|।\||\|।'), '॥')
    .replaceAll('|', '।');

/// Lines from top to bottom, and from left to right where they share a row.
List<SeenLine> inReadingOrder(List<SeenLine> lines) {
  final rest = [...lines]..sort((a, b) => a.box.top.compareTo(b.box.top));
  final result = <SeenLine>[];
  while (rest.isNotEmpty) {
    final first = rest.first;
    final row = rest.where((line) {
      final shared =
          (line.box.bottom < first.box.bottom
              ? line.box.bottom
              : first.box.bottom) -
          line.box.top;
      return shared > line.box.height / 2;
    }).toList()..sort((a, b) => a.box.left.compareTo(b.box.left));
    result.addAll(row);
    rest.removeWhere(row.contains);
  }
  return result;
}

final _devanagari = RegExp(r'[\u0900-\u097F]');

/// How much of the letters in [text] is Hindi, from 0 to 1.
double hindiShare(String text) {
  final letters = RegExp(r'\p{L}', unicode: true).allMatches(text).length;
  if (letters == 0) return 0;
  return RegExp(r'[\u0904-\u0939\u0958-\u0961]').allMatches(text).length /
      letters;
}

/// What the text stored in a PDF page is worth.
enum StoredText {
  good,

  /// Nothing there: a picture of a page, or an empty one.
  missing,

  /// Hindi, which is stored wrongly more often than not.
  hindi,

  /// Neither English nor Hindi. Older Hindi fonts store Latin letters that
  /// only look like Hindi on the page.
  doubtful,
}

StoredText judgeStoredText(String text) {
  if (text.replaceAll(RegExp(r'\s'), '').length < 12) return StoredText.missing;
  if (hindiShare(text) >= 0.2) return StoredText.hindi;
  final words = RegExp(r'[^\s]+').allMatches(text.toLowerCase());
  if (words.length < 30) return StoredText.good;
  final known = words.where((word) => _common.contains(word[0])).length;
  return known / words.length < 0.08 ? StoredText.doubtful : StoredText.good;
}

/// Every page of English prose is full of these.
const _common = {
  'the', 'of', 'and', 'to', 'in', 'a', 'is', 'that', 'it', 'was', 'for', //
  'he', 'with', 'as', 'his', 'on', 'be', 'at', 'by', 'i', 'this', 'had',
  'not', 'are', 'but', 'from', 'or', 'have', 'an', 'they', 'which', 'you',
  'were', 'her', 'she', 'there', 'been', 'one', 'so', 'if', 'my', 'we',
};
