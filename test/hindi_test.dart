import 'package:book_shelf/audio/speech.dart';
import 'package:book_shelf/audio/spoken_hindi.dart';
import 'package:book_shelf/audio/spoken_text.dart';
import 'package:book_shelf/pdf/open_book.dart';
import 'package:book_shelf/pdf/page_reader.dart';
import 'package:book_shelf/pdf/sentences.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdfrx/pdfrx.dart';

import 'silent_speech.dart';

/// Lines of print, one below the other.
List<SeenLine> _print(List<String> lines) => [
  for (final (y, line) in lines.indexed)
    SeenLine(Rect.fromLTWH(10, 20.0 + y * 30, 400, 20), [
      for (final (x, word) in line.split(' ').indexed)
        (text: word, box: Rect.fromLTWH(10.0 + x * 50, 22.0 + y * 30, 45, 15)),
    ]),
];

/// A page 1000 high, measured from the bottom as PDFs do.
PdfRect _onPage(Rect box) =>
    PdfRect(box.left, 1000 - box.top, box.right, 1000 - box.bottom);

PdfPageRawText _page(List<String> lines) => rawTextOf(_print(lines), _onPage)!;

List<String> _sentences(List<String> lines) =>
    sentencesOf(_page(lines)).map((s) => s.text).toList();

class _FakeReader implements PageReader {
  final asked = <int>[];

  @override
  Future<PdfPageRawText?> read(PdfPage page) async {
    asked.add(page.pageNumber);
    final word = const ['सूरज', 'चाँद', 'तारा'][page.pageNumber % 3];
    return _page(['आज $word निकला।', 'सबने $word देखा।']);
  }
}

class _Remembering extends SilentSpeech {
  final said = <String>[];

  @override
  Future<bool> speak(String text, {void Function(int)? onProgress}) async {
    said.add(text);
    return true;
  }
}

void main() {
  test('splits Hindi at its own full stop', () {
    expect(
      _sentences([
        'डॉ. शर्मा सुबह आए। “कौन है वहाँ?” उसने',
        'पूछा। सन १९४७ में देश स्वतंत्र हुआ।',
      ]),
      [
        'डॉ. शर्मा सुबह आए।',
        '“कौन है वहाँ?”',
        'उसने पूछा।',
        'सन १९४७ में देश स्वतंत्र हुआ।',
      ],
    );
    expect(_sentences(['गह पकड़ी जब मूल ॥ 112 ॥ जो जन भीगे ॥ ११३ ॥']), [
      'गह पकड़ी जब मूल ॥ 112 ॥',
      'जो जन भीगे ॥ ११३ ॥',
    ]);
  });

  test('skips Hindi page numbers but not lines with a number', () {
    expect(_sentences(['सन 1947 में', 'भारत स्वतंत्र हुआ।', '१२']), [
      'सन 1947 में भारत स्वतंत्र हुआ।',
    ]);
  });

  test('keeps pieces for the Hindi voice short', () {
    final long = List.filled(80, 'किताब').join(' ');
    expect(
      splitSentences(long).every((piece) => piece.$2 - piece.$1 <= 220),
      isTrue,
    );
  });

  test('says Hindi numbers and shorthand in words', () {
    for (final (printed, spoken) in [
      ('सन १९४७ में', 'सन उन्नीस सौ सैंतालीस में'),
      ('2025 में', 'दो हज़ार पच्चीस में'),
      ('₹1,500 यानी 15%', 'एक हज़ार पाँच सौ रुपये यानी पंद्रह प्रतिशत'),
      ('सुबह 7:45 बजे', 'सुबह सात बजकर पैंतालीस मिनट'),
      ('रात 9:00 बजे', 'रात नौ बजे'),
      ('5वीं कक्षा, 2.5 लाख', 'पाँचवीं कक्षा, दो दशमलव पाँच लाख'),
      ('1234567 लोग', 'बारह लाख चौंतीस हज़ार पाँच सौ सड़सठ लोग'),
      ('डॉ. शर्मा और पं. नेहरू', 'डॉक्टर शर्मा और पंडित नेहरू'),
      ('जब मूल ॥ 112 ॥', 'जब मूल।'),
      ('उसने MP3 चलाया।', 'उसने MP3 चलाया।'),
    ]) {
      expect(spokenText(printed), spoken);
    }
    expect({for (var i = 0; i < 100; i++) hindiNumber(i)}, hasLength(100));
  });

  test('puts recognised print in order and repairs it', () {
    final lines = _print(['पहली पंक्ति |', 'दूसरी ऑँख ||', 'Third line |']);
    final page = rawTextOf(lines.reversed.toList(), _onPage)!;
    expect(page.fullText, 'पहली पंक्ति ।\nदूसरी आँख ॥\nThird line |');
    expect(page.charRects, hasLength(page.fullText.length));
    // the highlight covers the words of the sentence at the height of its line
    final rect = sentencesOf(page).first.rects.single;
    expect((rect.left, rect.right), (10, 155));
    expect((rect.top, rect.bottom), (980, 960));
  });

  test('knows when stored text cannot be used', () {
    final english = List.filled(5, 'It was a dark night and the sea was loud.');
    final oldFont = List.filled(8, 'dchjk ihNk D;k jgk] xg idM+h tc ewy');
    expect(judgeStoredText(' 12 \n'), StoredText.missing);
    expect(judgeStoredText('होरी ने जवाब कदया'), StoredText.hindi);
    expect(judgeStoredText(english.join(' ')), StoredText.good);
    expect(judgeStoredText(oldFont.join(' ')), StoredText.doubtful);
  });

  test('reads pictures of pages, and leaves good text alone', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    Pdfrx.cacheDirectoryPath = '.dart_tool/pdfrx_test';
    await pdfrxFlutterInitialize();
    Future<PdfBook> open(String name, PageReader reader) async {
      final book = PdfBook(
        await PdfDocument.openFile('test/fixtures/$name.pdf'),
        reader: reader,
      );
      addTearDown(book.close);
      return book;
    }

    final reader = _FakeReader();
    final scan = await open('scan', reader);
    expect((await scan.sentences(2)).map((s) => s.text), [
      'आज तारा निकला।',
      'सबने तारा देखा।',
    ]);
    await scan.sentences(2);
    expect(reader.asked.where((page) => page == 2), hasLength(1));

    final unused = _FakeReader();
    await (await open('outline', unused)).sentences(6);
    expect(unused.asked, isEmpty);
  });

  test('Hindi keeps its own voice when the phone reads English', () async {
    final natural = _Remembering(), phone = _Remembering();
    final both = BookSpeech(natural: natural, phone: phone);
    await both.setVoice(const Voice('en-gb-x-1', 'en-GB'));
    await both.speak('Hello.');
    await both.speak('नमस्ते।');
    expect(phone.said, ['Hello.']);
    expect(natural.said, ['नमस्ते।']);
  });

  test('the phone reads until the natural voice arrives', () async {
    final natural = _Absent(), phone = _Remembering();
    final both = BookSpeech(natural: natural, phone: phone);
    await both.speak('नमस्ते।');
    natural.here = true;
    await both.speak('फिर मिलेंगे।');
    expect(phone.said, ['नमस्ते।']);
    expect(natural.said, ['फिर मिलेंगे।']);
  });
}

class _Absent extends _Remembering {
  bool here = false;

  @override
  Future<bool> speak(String text, {void Function(int)? onProgress}) async {
    if (!here) throw VoiceNotHere();
    return super.speak(text, onProgress: onProgress);
  }
}
