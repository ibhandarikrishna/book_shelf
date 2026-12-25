import 'dart:async';
import 'dart:collection';
import 'dart:io';

import 'package:just_audio/just_audio.dart';
import 'package:path/path.dart' as p;

import 'speech.dart';
import 'spoken_hindi.dart';
import 'spoken_text.dart';
import 'voice_store.dart';
import 'voice_worker.dart';

/// Reads with a voice that runs on the phone itself, without internet.
///
/// The voice always speaks at its natural pace. Speed is changed while
/// playing, which keeps the pitch and stays clear up to 4x.
class NaturalSpeech implements SpeechEngine {
  NaturalSpeech(this._store, this._clips);

  final VoiceStore _store;

  final _english = _Model(VoicePack.english, 'en', steps: 8);

  /// A larger model, so it takes fewer steps to stay ahead of the reader.
  final _hindi = _Model(VoicePack.hindi, 'hi', steps: 5);

  /// Where spoken sentences wait to be played.
  final Directory _clips;

  static const all = [
    Voice('Margaret', Voice.natural, about: 'Woman, warm and expressive'),
    Voice('Clara', Voice.natural, about: 'Woman, calm'),
    Voice('Rosie', Voice.natural, about: 'Woman, bright and lively'),
    Voice('Nora', Voice.natural, about: 'Woman, brisk'),
    Voice('Edith', Voice.natural, about: 'Woman, low and steady'),
    Voice('Oliver', Voice.natural, about: 'Man, light and expressive'),
    Voice('Henry', Voice.natural, about: 'Man, lively'),
    Voice('George', Voice.natural, about: 'Man, deep and unhurried'),
    Voice('Arthur', Voice.natural, about: 'Man, deep and calm'),
    Voice('Jack', Voice.natural, about: 'Man, deep and brisk'),
    Voice('Asha', Voice.naturalHindi, about: 'Woman, warm and expressive'),
    Voice('Kabir', Voice.naturalHindi, about: 'Man, lively'),
  ];

  /// The model's number for each voice in [all].
  static const _numbers = [2, 0, 1, 3, 4, 8, 5, 9, 6, 7, 2, 5];

  /// Created on first use. The app itself looks after calls and headphones.
  AudioPlayer? _player;

  int _voice = 0;
  int _hindiVoice = all.indexWhere((voice) => voice.isHindi);
  double _speed = 1;

  /// Changes whenever the sentence being spoken must stop.
  int _turn = 0;
  Completer<bool>? _speaking;

  /// Sound files by voice and text, the most recently used last.
  final _ready = <String, Future<String>>{};
  final _wanted = Queue<String>();
  bool _making = false;
  bool _cleaned = false;
  int _clipNumber = 0;

  static const _keep = 8;

  Future<VoiceWorker> _start(_Model model) async {
    try {
      if (!_cleaned) {
        _cleaned = true;
        // sentences left from last time
        if (await _clips.exists()) await _clips.delete(recursive: true);
      }
      await _clips.create(recursive: true);
      return await VoiceWorker.start(
        _store.folderOf(model.pack).path,
        language: model.language,
        steps: model.steps,
      );
    } on Object {
      model.worker = null;
      throw SpeechException();
    }
  }

  Future<String> _clip(String text) async {
    final hindi = isHindi(text);
    final model = hindi ? _hindi : _english;
    final voice = hindi ? _hindiVoice : _voice;
    if (!_store.has(model.pack)) throw VoiceNotHere();
    final key = '$voice|$text';
    final known = _ready.remove(key);
    if (known != null) return _ready[key] = known;

    final path = p.join(_clips.path, '${_clipNumber++}.wav');
    final number = _numbers[voice];
    final made = _ready[key] = (model.worker ??= _start(model)).then((
      worker,
    ) async {
      await worker.say(spokenText(text), voice: number, path: path);
      return path;
    });
    made.then<void>((_) {}, onError: (_) => _ready.remove(key));
    while (_ready.length > _keep) {
      _forget(_ready.remove(_ready.keys.first)!);
    }
    return made;
  }

  void _forget(Future<String> clip) =>
      clip.then<void>((path) => File(path).delete()).ignore();

  @override
  void prepare(List<String> texts) {
    _wanted
      ..clear()
      ..addAll(texts.take(_keep ~/ 2));
    unawaited(_makeWanted());
  }

  /// One at a time, so that a jump elsewhere does not wait for old sentences.
  Future<void> _makeWanted() async {
    if (_making) return;
    _making = true;
    try {
      while (_wanted.isNotEmpty) {
        await _clip(_wanted.removeFirst());
      }
    } on Exception {
      _wanted.clear(); // speak() reports it if it matters
    } finally {
      _making = false;
    }
  }

  @override
  Future<bool> speak(
    String text, {
    void Function(int offset)? onProgress,
  }) async {
    await stop();
    final turn = _turn;
    final speaking = _speaking = Completer<bool>();
    final String path;
    try {
      path = await _clip(text);
    } on VoiceNotHere {
      if (turn != _turn) return false;
      rethrow;
    } on Exception {
      if (turn != _turn) return false;
      throw SpeechException();
    }
    if (turn != _turn) return false;

    final player = _player ??= AudioPlayer(
      handleInterruptions: false,
      handleAudioSessionActivation: false,
    );
    StreamSubscription<Object?>? progress, state;
    try {
      final length = await player.setFilePath(path);
      await player.setSpeed(_speed);
      if (turn != _turn) return false;
      if (onProgress != null && length != null && length > Duration.zero) {
        progress = player
            .createPositionStream(
              minPeriod: const Duration(milliseconds: 50),
              maxPeriod: const Duration(milliseconds: 100),
            )
            .listen((at) {
              final part = at.inMicroseconds / length.inMicroseconds;
              onProgress((part.clamp(0, 1) * text.length).floor());
            });
      }
      state = player.processingStateStream.listen((state) {
        if (state == ProcessingState.completed && !speaking.isCompleted) {
          speaking.complete(true);
        }
      });
      unawaited(player.play());
      return await speaking.future;
    } on PlayerInterruptedException {
      return false;
    } on PlayerException {
      if (turn != _turn) return false;
      throw SpeechException();
    } finally {
      await progress?.cancel();
      await state?.cancel();
    }
  }

  @override
  Future<void> stop() async {
    _turn++;
    final speaking = _speaking;
    _speaking = null;
    if (speaking != null && !speaking.isCompleted) speaking.complete(false);
    await _player?.pause();
  }

  @override
  Future<bool> setSpeed(double speed) async {
    _speed = speed;
    await _player?.setSpeed(speed);
    return true;
  }

  @override
  Future<List<Voice>> voices() async => [
    for (final voice in all)
      if (_store.has(voice.isHindi ? VoicePack.hindi : VoicePack.english))
        voice,
  ];

  @override
  Future<void> setVoice(Voice voice) async {
    final index = all.indexOf(voice);
    if (index < 0) return;
    voice.isHindi ? _hindiVoice = index : _voice = index;
  }

  @override
  Future<void> rest() async {
    await stop();
    _wanted.clear();
    _ready.values.forEach(_forget);
    _ready.clear();
    for (final model in [_english, _hindi]) {
      final worker = model.worker;
      model.worker = null;
      try {
        await (await worker)?.close();
      } on SpeechException {
        // it never started
      }
    }
  }
}

class _Model {
  _Model(this.pack, this.language, {required this.steps});

  final VoicePack pack;
  final String language;
  final int steps;

  /// Started with the first sentence in this language.
  Future<VoiceWorker>? worker;
}
