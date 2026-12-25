import 'package:book_shelf/audio/spoken_text.dart';
import 'package:book_shelf/pdf/chapters.dart';
import 'package:book_shelf/pdf/sentences.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdfrx/pdfrx.dart';

/// Lays text out as lines 12 points high and 16 apart.
PdfPageRawText page(String text) {
  final rects = <PdfRect>[];
  var x = 0.0, y = 800.0;
  for (final c in text.split('')) {
    if (c == '\n') {
      rects.add(PdfRect.empty);
      x = 0;
      y -= 16;
    } else {
      rects.add(PdfRect(x, y, x + 6, y - 12));
      x += 6;
    }
  }
  return PdfPageRawText(text, rects);
}

List<String> spoken(String text, {Set<String> edges = const {}}) => [
  for (final s in sentencesOf(page(text), neighbourEdges: edges)) s.text,
];

void main() {
  test('splits sentences but not abbreviations or decimals', () {
    expect(
      spoken('Mr. Hale paid 3.50 to J. R. Smith. "Why?" he said. It ended.'),
      ['Mr. Hale paid 3.50 to J. R. Smith.', '"Why?" he said.', 'It ended.'],
    );
  });

  test('joins lines and hyphenated words', () {
    expect(spoken('This is an exam-\nple of a\nsentence.'), [
      'This is an example of a sentence.',
    ]);
  });

  test('highlights every line of a sentence and nothing else', () {
    final s = sentencesOf(page('One two.\nThree\nfour. Five.'));
    expect(s.map((e) => e.rects.length), [1, 2, 1]);
    expect(s[1].rects[1].left, 0);
    expect(s[1].rects[1].right, 30);
    expect(s[2].rects.single.left, 36);
  });

  test('skips page numbers and repeated headers, keeps the rest', () {
    const body = 'First line.\nSecond line.\nThird line.\nFourth line.';
    final other = edgeLines(page('My Book 11\nother\na\nb\nc\nd\n11'));
    expect(spoken('My Book 12\n$body\n12', edges: other), [
      'First line.',
      'Second line.',
      'Third line.',
      'Fourth line.',
    ]);
  });

  test('cuts very long sentences without losing words', () {
    final text = List.generate(200, (i) => 'word$i').join(' ');
    final parts = [
      for (final (a, b) in splitSentences(text)) text.substring(a, b),
    ];
    expect(parts.length, greaterThan(2));
    expect(parts.every((p) => p.length <= 351), isTrue);
    expect(parts.join(' '), text);
  });

  test('reads contents entries in common layouts', () {
    final entries = parseContents(
      'Contents\nChapter 1 The Start ..... 1\nThe Middle 45\n'
      'Chapter 3\n90\nThe End\n. . . 120',
    );
    expect(entries.map((e) => (e.title, e.printedPage)), [
      ('Chapter 1 The Start', 1),
      ('The Middle', 45),
      ('Chapter 3', 90),
      ('The End', 120),
    ]);
  });

  test('one wrong number does not remove the entries after it', () {
    final kept = keepAscending(const [
      ContentsEntry('a', 1),
      ContentsEntry('b', 900),
      ContentsEntry('c', 20),
      ContentsEntry('d', 30),
    ]);
    expect(kept.map((e) => e.title), ['a', 'c', 'd']);
  });

  test('rewrites print shorthand into words to say', () {
    for (final (printed, spoken) in [
      ('CHAPTER ONE', 'Chapter One'),
      ('CHAPTER XIV: THE END', 'Chapter XIV: The End'),
      ('NASA and the UNESCO list', 'NASA and the Unesco list'),
      ('Mr. Hale left at 7:45.', 'Mr. Hale left at 7:45.'),
      ('See Fig. 3 on p. 45.', 'See Figure 3 on page 45.'),
      ('cats vs. dogs, e.g. mine', 'cats versus dogs, for example, mine'),
      ('It grew 5% a year.[12]', 'It grew 5 percent a year.'),
      ('• First point', 'First point'),
      ('No. He said no.', 'No. He said no.'),
      ('I AM', 'I AM'),
    ]) {
      expect(spokenText(printed), spoken);
    }
  });
}
