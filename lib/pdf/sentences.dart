import 'package:pdfrx/pdfrx.dart';

import '../audio/spoken_hindi.dart';

/// One piece of text to speak, with the areas to highlight on its page.
class Sentence {
  const Sentence(this.text, this.rects);

  final String text;

  /// One rectangle per printed line, in PDF page coordinates.
  final List<PdfRect> rects;

  /// False when the sentence probably continues on the next page.
  bool get isComplete => _terminal.hasMatch(text);

  static final _terminal = RegExp(r'''[.!?:;…।॥]["'”’)\]]*$''');
}

/// A printed line: [start] and [end] index into the page's text.
class TextLine {
  const TextLine(this.start, this.end, this.text, this.bounds);

  final int start;
  final int end;
  final String text;
  final PdfRect? bounds;
}

/// Marks a word hyphenated at a line end. PDFium puts it in place of the
/// hyphen and leaves out the line break, so it also separates two lines.
const _softBreak = '\u0002';

List<TextLine> linesOf(PdfPageRawText page) {
  final text = page.fullText;
  final lines = <TextLine>[];
  var start = 0;
  for (var i = 0; i <= text.length; i++) {
    final soft = i < text.length && text[i] == _softBreak;
    if (i < text.length && text[i] != '\n' && text[i] != '\r' && !soft) {
      continue;
    }
    final end = soft ? i + 1 : i;
    if (text.substring(start, end).trim().isNotEmpty) {
      lines.add(
        TextLine(
          start,
          end,
          text.substring(start, end),
          _bounds(page, start, i),
        ),
      );
    }
    start = i + 1;
  }
  return lines;
}

PdfRect? _bounds(PdfPageRawText page, int start, int end) {
  PdfRect? result;
  for (var i = start; i < end && i < page.charRects.length; i++) {
    final r = page.charRects[i];
    if (r.isEmpty || page.fullText[i].trim().isEmpty) continue;
    result = result == null ? r : result.merge(r);
  }
  return result;
}

final _pageNumber = RegExp(
  r'^[^\p{L}\p{N}]*(page\s+|पृष्ठ\s+)?([\d०-९]{1,4}|[ivxlc]{1,7})'
  r'(\s+(of|/)\s+\d{1,4})?[^\p{L}\p{N}]*$',
  caseSensitive: false,
  unicode: true,
);

/// The first and last lines of a page, with numbers masked, so that running
/// headers and footers can be recognised across neighbouring pages.
Set<String> edgeLines(PdfPageRawText page) {
  final lines = linesOf(page);
  return {for (final l in _edges(lines)) _mask(l.text)};
}

Iterable<TextLine> _edges(List<TextLine> lines) => lines.length <= 4
    ? lines
    : [...lines.take(2), ...lines.skip(lines.length - 2)];

String _mask(String line) => line
    .toLowerCase()
    .replaceAll(RegExp(r'[\d०-९]+'), '#')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

/// Splits a page into sentences ready to be spoken.
///
/// [neighbourEdges] holds [edgeLines] of nearby pages. Edge lines that repeat
/// there are treated as headers or footers and are not read.
List<Sentence> sentencesOf(
  PdfPageRawText page, {
  Set<String> neighbourEdges = const {},
}) {
  final all = linesOf(page);
  final edges = _edges(all).toSet();
  final lines = [
    for (final l in all)
      if (!edges.contains(l) ||
          !(_pageNumber.hasMatch(l.text) ||
              neighbourEdges.contains(_mask(l.text))))
        l,
  ];

  final result = <Sentence>[];
  final buffer = StringBuffer();
  final source = <int>[]; // page index of each character in the buffer

  void flush() {
    final text = buffer.toString();
    for (final (start, end) in splitSentences(text)) {
      final spoken = text.substring(start, end);
      if (!RegExp(r'[\p{L}\p{N}]', unicode: true).hasMatch(spoken)) continue;
      result.add(Sentence(spoken, _rects(page, lines, source, start, end)));
    }
    buffer.clear();
    source.clear();
  }

  for (var n = 0; n < lines.length; n++) {
    final line = lines[n];
    if (n > 0 && _isBreak(lines[n - 1], line)) flush();
    for (var i = line.start; i < line.end; i++) {
      final c = page.fullText[i];
      if (c == '\u00ad' || c == '\u0002' || c == '\ufffe') continue;
      final space = c.trim().isEmpty;
      if (space && (buffer.isEmpty || buffer.toString().endsWith(' '))) {
        continue;
      }
      buffer.write(space ? ' ' : c);
      source.add(i);
    }
    if (n + 1 < lines.length &&
        !_joinsWord(line, lines[n + 1], buffer, source)) {
      if (buffer.isNotEmpty && !buffer.toString().endsWith(' ')) {
        buffer.write(' ');
        source.add(line.end - 1);
      }
    }
  }
  flush();
  return result;
}

/// Joins "exam-" + "ple". Removes a visible hyphen from the buffer.
bool _joinsWord(
  TextLine line,
  TextLine next,
  StringBuffer buffer,
  List<int> source,
) {
  if (!RegExp(r'^\s*[a-z]').hasMatch(next.text)) return false;
  final end = line.text.trimRight();
  if (RegExp('[\u00ad\u0002\ufffe]\$').hasMatch(end)) return true;
  if (!RegExp(r'[a-z][-‐]$').hasMatch(end)) return false;
  final text = buffer.toString().trimRight();
  buffer
    ..clear()
    ..write(text.substring(0, text.length - 1));
  source.length = text.length - 1;
  return true;
}

/// A large gap or a change of text size starts a new paragraph or heading.
bool _isBreak(TextLine a, TextLine b) {
  final ra = a.bounds, rb = b.bounds;
  if (ra == null || rb == null) return false;
  final small = ra.height < rb.height ? ra.height : rb.height;
  final large = ra.height < rb.height ? rb.height : ra.height;
  if (small <= 0) return false;
  return ra.bottom - rb.top > large * 1.3 || large / small > 1.6;
}

List<PdfRect> _rects(
  PdfPageRawText page,
  List<TextLine> lines,
  List<int> source,
  int start,
  int end,
) {
  final rects = <PdfRect>[];
  final first = source[start], last = source[end - 1] + 1;
  for (final line in lines) {
    final from = first > line.start ? first : line.start;
    final to = last < line.end ? last : line.end;
    if (from >= to) continue;
    final rect = _bounds(page, from, to);
    if (rect != null) rects.add(rect);
  }
  return rects;
}

final _boundary = RegExp(
  r'''[.!?…]+["'”’)\]]*\s+(?=["'“‘(\[]*[\p{Lu}\p{N}\u0904-\u0939])'''
  // the Hindi full stop, with the verse number that may follow it
  r'''|[।॥]+(\s*[\d०-९]{1,4}\s*॥)?["'”’)\]]*\s*(?=\S|$)''',
  unicode: true,
);
final _abbreviation = RegExp(
  r'(^|[\s(“"])(Mr|Mrs|Ms|Dr|Prof|St|Sr|Jr|Rev|Hon|Gen|Col|Capt|Lt|Sgt|Mt|vs|etc|e\.g|i\.e|cf|al|Fig|No|Vol|pp?|Ch|Inc|Ltd|Co|\p{Lu}(\.\p{Lu})*|'
  r'डॉ|डा|पं|प्रो|श्री|श्रीमती|कु|सं|रु|पृ|क्र|मो|वि|ई|पू|उ|प्र|एम|बी|ए|जी|सी|डी)\.\s*$',
  unicode: true,
);

/// Longest text sent to the speech engine at once. Short pieces make pausing
/// and resuming precise.
const _maxLength = 350;

/// The Hindi voice needs more time, so it gets shorter pieces.
const _maxHindiLength = 220;

/// Returns (start, end) ranges of the sentences in [text].
List<(int, int)> splitSentences(String text) {
  final longest = isHindi(text) ? _maxHindiLength : _maxLength;
  final result = <(int, int)>[];
  void add(int start, int end) {
    while (start < end && text[start].trim().isEmpty) {
      start++;
    }
    while (end > start && text[end - 1].trim().isEmpty) {
      end--;
    }
    while (end - start > longest) {
      final window = text.substring(start, start + longest);
      var cut = window.lastIndexOf(RegExp(r'[;:,—]\s'));
      if (cut < longest ~/ 3) cut = window.lastIndexOf(' ');
      if (cut <= 0) cut = longest - 1;
      final next = start + cut + 1;
      result.add((start, text[next - 1] == ' ' ? next - 1 : next));
      start = next;
      while (start < end && text[start].trim().isEmpty) {
        start++;
      }
    }
    if (end > start) result.add((start, end));
  }

  var start = 0;
  for (final m in _boundary.allMatches(text)) {
    if (_abbreviation.hasMatch(text.substring(start, m.end))) continue;
    add(start, m.end);
    start = m.end;
  }
  add(start, text.length);
  return result;
}
