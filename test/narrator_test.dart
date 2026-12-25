import 'dart:async';

import 'package:book_shelf/audio/narrator.dart';
import 'package:book_shelf/audio/speech.dart';
import 'package:book_shelf/pdf/sentences.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeSpeech implements SpeechEngine {
  final said = <String>[];
  final speeds = <double>[];
  void Function(int)? progress;
  Completer<bool>? _now;
  bool broken = false;

  /// Lets the current sentence end.
  Future<void> finish() async {
    _now!.complete(true);
    _now = null;
    await pumpEventQueue();
  }

  @override
  Future<bool> speak(String text, {void Function(int)? onProgress}) {
    if (broken) throw SpeechException();
    said.add(text);
    progress = onProgress;
    return (_now = Completer()).future;
  }

  @override
  Future<void> stop() async {
    _now?.complete(false);
    _now = null;
  }

  @override
  Future<void> setSpeed(double speed) async => speeds.add(speed);
  @override
  Future<List<Voice>> voices() async => [];
  @override
  Future<void> setVoice(Voice voice) async {}
}

class FakeBook implements NarratedBook {
  FakeBook(this.text, {this.chapterPages = const []});

  final List<List<String>> text;
  (int, int)? saved;

  @override
  final List<int> chapterPages;
  @override
  String get title => 'Fake';
  @override
  Uri? get cover => null;
  @override
  int get pageCount => text.length;
  @override
  Future<List<Sentence>> sentences(int page) async => [
    for (final s in text[page - 1]) Sentence(s, const []),
  ];
  @override
  Future<void> savePosition(int page, int sentence) async =>
      saved = (page, sentence);
}

void main() {
  late FakeSpeech speech;
  late List<NarratorMessage> messages;

  Narrator start(FakeBook book, {int page = 1, int sentence = 0}) {
    speech = FakeSpeech();
    messages = [];
    return Narrator(speech, onMessage: messages.add)
      ..openBook(book, page: page, sentence: sentence, speed: 1);
  }

  test('reads on to the next page and stops at the end', () async {
    final n = start(
      FakeBook([
        ['A.', 'B.'],
        ['C.'],
      ]),
    );
    await n.play();
    await pumpEventQueue();
    for (var i = 0; i < 3; i++) {
      await speech.finish();
    }
    expect(speech.said, ['A.', 'B.', 'C.']);
    expect(n.page, 2);
    expect(n.playing, isFalse);
    expect(messages, [NarratorMessage.finished]);
  });

  test('pause and resume repeats the sentence and never skips', () async {
    final book = FakeBook([
      ['A.', 'B.', 'C.'],
    ]);
    final n = start(book);
    await n.play();
    await pumpEventQueue();
    await speech.finish();
    await n.pause();
    await pumpEventQueue();
    expect(book.saved, (1, 1));
    await n.play();
    await pumpEventQueue();
    expect(speech.said, ['A.', 'B.', 'B.']);
  });

  test('a new speed applies at once', () async {
    final n = start(
      FakeBook([
        ['A.', 'B.'],
      ]),
    );
    await n.play();
    await pumpEventQueue();
    await n.setSpeed(1.5);
    await pumpEventQueue();
    expect(speech.speeds.last, 1.5);
    expect(speech.said, ['A.', 'A.']);
    expect(n.playing, isTrue);
  });

  test('a sentence split by a page break is read in one go', () async {
    final n = start(
      FakeBook([
        ['The door'],
        ['was open.', 'Next.'],
      ]),
    );
    await n.play();
    await pumpEventQueue();
    expect(speech.said, ['The door was open.']);
    expect(n.page, 1);
    speech.progress!(9);
    await pumpEventQueue();
    expect(n.page, 2);
    await speech.finish();
    expect(speech.said.last, 'Next.');
  });

  test('moves by sentence across pages and by chapter', () async {
    final n = start(
      FakeBook(
        [
          ['A.', 'B.'],
          ['C.'],
          ['D.'],
        ],
        chapterPages: [1, 3],
      ),
      page: 2,
    );
    await n.skipToPrevious();
    expect(n.page, 1);
    await n.play();
    await pumpEventQueue();
    expect(speech.said, ['B.']);
    await n.skipToNext();
    await pumpEventQueue();
    expect(speech.said.last, 'C.');
    await n.nextChapter();
    await pumpEventQueue();
    expect(speech.said.last, 'D.');
    await n.previousChapter();
    await pumpEventQueue();
    expect(speech.said.last, 'A.');
  });

  test('skips picture pages, and explains a scanned book', () async {
    final n = start(
      FakeBook([
        ['A.'],
        [],
        ['B.'],
      ]),
    );
    await n.play();
    await pumpEventQueue();
    await speech.finish();
    expect(speech.said, ['A.', 'B.']);
    expect(messages, [NarratorMessage.skipped]);

    final scan = start(FakeBook(List.filled(40, [])), page: 3);
    await scan.play();
    await pumpEventQueue();
    expect(messages, [NarratorMessage.noText]);
    expect(scan.playing, isFalse);
    expect(scan.page, 3);
  });

  test('stays on the page when a short book is all pictures', () async {
    final n = start(FakeBook([[], [], []]), page: 2);
    await n.play();
    await pumpEventQueue();
    expect(messages, [NarratorMessage.noText]);
    expect(n.page, 2);
  });

  test('reports a missing voice', () async {
    final n = start(
      FakeBook([
        ['A.'],
      ]),
    );
    speech.broken = true;
    await n.play();
    await pumpEventQueue();
    expect(messages, [NarratorMessage.voiceProblem]);
    expect(n.playing, isFalse);
  });
}
