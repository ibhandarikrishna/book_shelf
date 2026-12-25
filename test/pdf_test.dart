import 'package:book_shelf/pdf/chapters.dart';
import 'package:book_shelf/pdf/open_book.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdfrx/pdfrx.dart';

Future<OpenBook> open(String name) async {
  final book = OpenBook(await PdfDocument.openFile('test/fixtures/$name.pdf'));
  addTearDown(book.close);
  return book;
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    Pdfrx.cacheDirectoryPath = '.dart_tool/pdfrx_test';
    await pdfrxFlutterInitialize();
  });

  const titles = [
    'The Old Lighthouse',
    'A Letter Arrives',
    'Across the Water',
    'Home Again',
  ];
  for (final (file, source) in [
    ('outline', ChapterSource.outline),
    ('links', ChapterSource.links),
    ('printed', ChapterSource.text),
  ]) {
    test('finds chapters: $file', () async {
      final book = await open(file);
      final found = await findChapters(book.document, book.text);
      expect(found.map((c) => c.title), titles);
      expect(found.map((c) => c.page), [6, 9, 12, 15]);
      expect(found.every((c) => c.source == source), isTrue);
    });
  }

  for (final file in ['no_contents', 'scan']) {
    test('finds no chapters: $file', () async {
      final book = await open(file);
      expect(await findChapters(book.document, book.text), isEmpty);
    });
  }

  test('reads a real page without header or page number', () async {
    final sentences = await (await open('outline')).sentences(6);
    final text = sentences.map((s) => s.text).toList();
    expect(text.take(3), [
      'The Old Lighthouse',
      'Mr. Hale climbed the narrow stairs slowly.',
      'The lamp had gone out, and the sea was loud.',
    ]);
    expect(text.join(' '), contains('waited for the morning.'));
    expect(text.join(' '), isNot(contains('The Lighthouse Book')));
    expect(
      text,
      contains('He paid 3.50 for the oil and waited for the morning.'),
    );
    expect(text, contains('Mr. Hale climbed the narrow stairs slowly.'));
    expect(text.where((t) => !RegExp(r'[.?"]$').hasMatch(t)), [
      'The Old Lighthouse',
    ]);
    expect(sentences.every((s) => s.rects.isNotEmpty), isTrue);
  });

  test('scanned pages have nothing to read', () async {
    expect(await (await open('scan')).sentences(2), isEmpty);
  });
}
