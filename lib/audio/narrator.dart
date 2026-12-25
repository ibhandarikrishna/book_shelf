import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart';

import '../pdf/sentences.dart';
import 'speech.dart';

/// The book being read aloud.
abstract interface class NarratedBook {
  String get title;
  Uri? get cover;
  int get pageCount;
  Future<List<Sentence>> sentences(int page);

  /// Pages where chapters start, in ascending order.
  List<int> get chapterPages;
  Future<void> savePosition(int page, int sentence);
}

enum NarratorMessage {
  noText('No words were found on this page. It may be a picture.'),
  skipped('Skipped pages without words.'),
  finished('You have reached the end of the book.'),
  phoneVoice(
    'The natural voice could not start, so your phone’s voice is reading.',
  ),
  voiceProblem(
    'No voice could read this. Tap the voice button to download a natural one.',
  );

  const NarratorMessage(this.text);
  final String text;
}

/// Reads a book aloud sentence by sentence, and answers the lock screen and
/// headphone buttons.
class Narrator extends BaseAudioHandler with ChangeNotifier {
  Narrator(this._speech, {this.activate, this.onMessage});

  final SpeechEngine _speech;

  /// Asks the system for audio. Returns false when it is refused.
  Future<bool> Function()? activate;
  void Function(NarratorMessage)? onMessage;

  NarratedBook? _book;
  int _page = 1;
  int _index = 0;
  bool _playing = false;
  double _speed = 1;
  List<Sentence> _sentences = const [];

  /// Changes whenever the current reading loop must stop.
  int _run = 0;

  bool get playing => _playing;
  int get page => _page;
  double get speed => _speed;
  SpeechEngine get speech => _speech;

  /// The sentence to highlight, or null when none.
  Sentence? get current =>
      _index < _sentences.length ? _sentences[_index] : null;

  void openBook(
    NarratedBook book, {
    required int page,
    required int sentence,
    required double speed,
  }) {
    _book = book;
    _page = page;
    _index = sentence;
    _spoke = false;
    _speed = speed;
    _sentences = const [];
    // so that the first sentence starts at once when play is tapped
    unawaited(_prepare(book, page, sentence, _run, count: 1));
    mediaItem.add(
      MediaItem(id: book.title, title: book.title, artUri: book.cover),
    );
  }

  Future<void> closeBook() async {
    await _halt();
    _book = null;
    _sentences = const [];
    await super.stop();
    _publish(AudioProcessingState.idle);
    await _speech.rest();
  }

  /// Moves to [page], from its first sentence, and keeps playing if it was.
  Future<void> goToPage(int page) => _moveTo(page, 0);

  @override
  Future<void> play() async {
    if (_playing || _book == null) return;
    _playing = true;
    final run = ++_run;
    _publish();
    if (activate != null && !await activate!()) {
      if (run == _run) await pause();
      return;
    }
    if (run != _run) return;
    await _speech.setSpeed(_speed);
    if (run == _run) unawaited(_loop(run));
  }

  @override
  Future<void> pause() async {
    await _halt();
    _publish();
  }

  @override
  Future<void> stop() => pause();

  @override
  Future<void> onTaskRemoved() => closeBook();

  @override
  Future<void> setSpeed(double speed) async {
    _speed = speed;
    final live = await _speech.setSpeed(speed);
    if (_playing && !live) {
      await _halt();
      await play();
    } else {
      _publish();
    }
  }

  @override
  Future<void> skipToNext() async {
    if (_book == null) return;
    await _loadIfNeeded();
    if (_index + 1 < _sentences.length) {
      await _moveTo(_page, _index + 1);
    } else if (_page < _book!.pageCount) {
      await _moveTo(_page + 1, 0);
    }
  }

  @override
  Future<void> skipToPrevious() async {
    final book = _book;
    if (book == null) return;
    if (_index > 0) {
      await _moveTo(_page, _index - 1);
    } else if (_page > 1) {
      final before = await book.sentences(_page - 1);
      await _moveTo(_page - 1, before.isEmpty ? 0 : before.length - 1);
    }
  }

  bool get hasChapters => _book?.chapterPages.isNotEmpty ?? false;

  Future<void> nextChapter() async {
    final next = _book?.chapterPages.where((p) => p > _page).firstOrNull;
    if (next != null) await _moveTo(next, 0);
  }

  Future<void> previousChapter() async {
    final before = _book?.chapterPages.where((p) => p < _page).lastOrNull;
    if (before != null) await _moveTo(before, 0);
  }

  // ------------------------------------------------------------- internals

  Future<void> _halt() async {
    _run++;
    _playing = false;
    await _speech.stop();
  }

  Future<void> _moveTo(int page, int index) async {
    final wasPlaying = _playing;
    if (wasPlaying) await _halt();
    if (page != _page) _sentences = const [];
    _page = page;
    _index = index;
    await _save();
    if (wasPlaying) {
      await play();
    } else {
      _publish();
    }
  }

  Future<void> _loadIfNeeded() async {
    final book = _book;
    if (book == null || _sentences.isNotEmpty) return;
    final page = _page;
    final loaded = await book.sentences(page);
    if (page == _page && identical(book, _book)) _sentences = loaded;
  }

  Future<void> _save() async => _book?.savePosition(_page, _index);

  /// How many pages without text to pass over before giving up.
  static const _maxBlankPages = 10;

  Future<void> _loop(int run) async {
    final book = _book!;
    var blank = 0;
    final firstPage = _page;
    try {
      while (run == _run) {
        final page = _page;
        final sentences = await book.sentences(page);
        if (run != _run) return;
        _sentences = sentences;
        if (_index >= sentences.length) {
          if (sentences.isEmpty) blank++;
          if (_page >= book.pageCount || blank > _maxBlankPages) {
            if (blank > _maxBlankPages || (blank > 0 && !_spoke)) {
              _page = firstPage;
              onMessage?.call(NarratorMessage.noText);
            } else {
              onMessage?.call(NarratorMessage.finished);
            }
            _index = 0;
            await pause();
            return;
          }
          _page++;
          _index = 0;
          _sentences = const [];
          continue;
        }
        if (blank > 0) onMessage?.call(NarratorMessage.skipped);
        blank = 0;
        _spoke = true;
        _publish();
        await _save();
        if (run != _run) return;

        final (text: joined, :rest) = await _piece(book, page, _index);
        if (run != _run) return;
        final switchAt = joined.length - (rest?.text.length ?? 0);
        unawaited(
          rest == null
              ? _prepare(book, page, _index + 1, run)
              : _prepare(book, page + 1, 1, run),
        );

        void turnPage() {
          _page = page + 1;
          _index = 0;
          _sentences = const [];
          unawaited(
            _loadIfNeeded().then((_) {
              if (run == _run) _publish();
            }),
          );
          unawaited(_save());
        }

        final done = await _speech.speak(
          joined,
          onProgress: rest == null
              ? null
              : (offset) {
                  if (run == _run && _page == page && offset >= switchAt) {
                    turnPage();
                  }
                },
        );
        if (run != _run || !done) return;
        if (rest != null) {
          _page = page + 1;
          _index = 1;
        } else {
          _index++;
        }
      }
    } on SpeechException {
      if (run != _run) return;
      onMessage?.call(NarratorMessage.voiceProblem);
      await pause();
    }
  }

  /// What to say at one position. A sentence cut by the page end is spoken
  /// together with its other half, so that there is no pause in the middle.
  Future<({String text, Sentence? rest})> _piece(
    NarratedBook book,
    int page,
    int index,
  ) async {
    final sentences = await book.sentences(page);
    final sentence = sentences[index];
    if (index == sentences.length - 1 &&
        !sentence.isComplete &&
        page < book.pageCount) {
      final next = await book.sentences(page + 1);
      if (next.isNotEmpty && _continues(next.first.text)) {
        return (text: _join(sentence.text, next.first.text), rest: next.first);
      }
    }
    return (text: sentence.text, rest: null);
  }

  /// Lets the voice work ahead on the sentences from here on.
  Future<void> _prepare(
    NarratedBook book,
    int page,
    int index,
    int run, {
    int count = 3,
  }) async {
    final texts = <String>[];
    try {
      for (var pages = 0; pages < 3 && texts.length < count;) {
        if (page > book.pageCount) break;
        if (index >= (await book.sentences(page)).length) {
          page++;
          pages++;
          index = 0;
          continue;
        }
        final (:text, :rest) = await _piece(book, page, index);
        texts.add(text);
        if (rest == null) {
          index++;
        } else {
          page++;
          index = 1;
        }
      }
    } on Exception {
      return; // the book was closed, or the page is damaged
    }
    if (run == _run && identical(book, _book)) _speech.prepare(texts);
  }

  /// Lets the reader hear [voice]. Stops the book first.
  Future<void> sample(Voice voice) async {
    await pause();
    final run = _run;
    await _speech.setVoice(voice);
    if (activate != null && !await activate!()) return;
    if (run != _run) return;
    await _speech.setSpeed(_speed);
    try {
      await _speech.speak(
        voice.isHindi
            ? 'नमस्ते, मेरा नाम ${voice.name == 'Asha' ? 'आशा' : 'कबीर'} है। '
                  'चलिए, कहानी आगे पढ़ते हैं।'
            : 'Hello. I’m '
                  '${voice.isNatural ? voice.name : 'your phone’s voice'}. '
                  'Shall we pick up where we left off?',
      );
    } on SpeechException {
      onMessage?.call(NarratorMessage.voiceProblem);
    }
  }

  /// Whether anything was read since the book was opened.
  bool _spoke = false;

  static bool _continues(String text) =>
      RegExp(r'^[a-z\u0904-\u0939]').hasMatch(text);

  static String _join(String a, String b) => RegExp(r'[a-z][-‐]$').hasMatch(a)
      ? '${a.substring(0, a.length - 1)}$b'
      : '$a $b';

  void _publish([AudioProcessingState state = AudioProcessingState.ready]) {
    playbackState.add(
      PlaybackState(
        controls: [
          MediaControl.skipToPrevious,
          if (_playing) MediaControl.pause else MediaControl.play,
          MediaControl.skipToNext,
        ],
        androidCompactActionIndices: const [0, 1, 2],
        processingState: state,
        playing: _playing,
        speed: _speed,
      ),
    );
    notifyListeners();
  }
}
