import 'dart:async';

import 'package:flutter_tts/flutter_tts.dart';

import 'spoken_text.dart';

/// What the narrator needs from a voice.
abstract interface class SpeechEngine {
  /// Speaks [text]. Returns true when it was spoken to the end, and false when
  /// it was stopped. Throws [SpeechException] when the engine fails.
  Future<bool> speak(String text, {void Function(int offset)? onProgress});

  /// Gets [texts] ready, most urgent first, so they can follow without a gap.
  void prepare(List<String> texts);
  Future<void> stop();

  /// Returns false when only the next sentence will use the new speed.
  Future<bool> setSpeed(double speed);
  Future<List<Voice>> voices();
  Future<void> setVoice(Voice voice);

  /// Frees memory until something is spoken again.
  Future<void> rest();
}

class SpeechException implements Exception {}

const slowestSpeed = 0.25;
const fastestSpeed = 4.0;

class Voice {
  const Voice(this.name, this.locale, {this.about = ''});

  /// Marks the voices that come with the app.
  static const natural = 'natural';

  final String name;
  final String locale;

  /// A few words on how it sounds.
  final String about;

  bool get isNatural => locale == natural;

  @override
  bool operator ==(Object other) =>
      other is Voice && other.name == name && other.locale == locale;

  @override
  int get hashCode => Object.hash(name, locale);
}

/// The voice built into the phone.
class PhoneSpeech implements SpeechEngine {
  PhoneSpeech() {
    _tts
      ..setStartHandler(() => _started = true)
      ..setCompletionHandler(() {
        // ignore a late report from a sentence that was already stopped
        if (_started) _finish(true);
      })
      ..setCancelHandler(() {})
      ..setProgressHandler((_, start, _, _) => _onProgress?.call(start))
      ..setErrorHandler((_) {
        final waiting = _waiting;
        _waiting = null;
        waiting?.completeError(SpeechException());
      });
  }

  final _tts = FlutterTts();
  Completer<bool>? _waiting;
  void Function(int)? _onProgress;
  bool _started = false;
  bool _languageSet = false;

  void _finish(bool complete) {
    final waiting = _waiting;
    _waiting = null;
    waiting?.complete(complete);
  }

  @override
  Future<bool> speak(
    String text, {
    void Function(int offset)? onProgress,
  }) async {
    _finish(false);
    final waiting = _waiting = Completer<bool>();
    _started = false;
    _onProgress = onProgress;
    if (!_languageSet) {
      await _tts.setLanguage('en-US');
      _languageSet = true;
    }
    if (waiting.isCompleted) return waiting.future;
    // progress counts letters, so then the text must stay as printed
    final accepted = await _tts.speak(
      onProgress == null ? spokenText(text) : text,
    );
    if (accepted != 1 && identical(_waiting, waiting)) {
      _waiting = null;
      throw SpeechException();
    }
    return waiting.future;
  }

  @override
  void prepare(List<String> texts) {}

  @override
  Future<void> stop() async {
    _finish(false);
    await _tts.stop();
  }

  /// The plugin treats 0.5 as normal speed.
  @override
  Future<bool> setSpeed(double speed) async {
    await _tts.setSpeechRate(speed * 0.5);
    return false;
  }

  @override
  Future<List<Voice>> voices() async {
    final all = await _tts.getVoices as List<Object?>? ?? const [];
    final result = <Voice>[];
    for (final v in all.whereType<Map<Object?, Object?>>()) {
      final locale = '${v['locale']}';
      // voices that need internet would break offline listening
      if (!locale.toLowerCase().startsWith('en') ||
          '${v['network_required']}' == '1' ||
          '${v['features']}'.contains('notInstalled')) {
        continue;
      }
      result.add(Voice('${v['name']}', locale));
    }
    return result..sort(
      (a, b) => '${a.locale}${a.name}'.compareTo('${b.locale}${b.name}'),
    );
  }

  @override
  Future<void> setVoice(Voice voice) async {
    _languageSet = true;
    await _tts.setVoice({'name': voice.name, 'locale': voice.locale});
  }

  @override
  Future<void> rest() async {}
}

/// Reads with a natural voice, and with the phone's own voice when that was
/// chosen or when the natural one cannot run.
class BookSpeech implements SpeechEngine {
  BookSpeech({required this.natural, required this.phone, this.onFallback});

  final SpeechEngine natural;
  final SpeechEngine phone;

  /// Called when the phone's voice has to step in.
  void Function()? onFallback;

  bool _usePhone = false;
  double _speed = 1;

  SpeechEngine get _engine => _usePhone ? phone : natural;

  @override
  Future<bool> speak(
    String text, {
    void Function(int offset)? onProgress,
  }) async {
    if (!_usePhone) {
      try {
        return await natural.speak(text, onProgress: onProgress);
      } on SpeechException {
        _usePhone = true;
        await phone.setSpeed(_speed);
        onFallback?.call();
      }
    }
    return phone.speak(text, onProgress: onProgress);
  }

  @override
  void prepare(List<String> texts) => _engine.prepare(texts);

  @override
  Future<void> stop() => _engine.stop();

  @override
  Future<bool> setSpeed(double speed) {
    _speed = speed;
    return _engine.setSpeed(speed);
  }

  @override
  Future<List<Voice>> voices() async {
    final all = [...await natural.voices()];
    try {
      all.addAll(await phone.voices());
    } on Exception {
      if (all.isEmpty) rethrow;
    }
    return all;
  }

  @override
  Future<void> setVoice(Voice voice) async {
    await _engine.stop();
    _usePhone = !voice.isNatural;
    await _engine.setVoice(voice);
    await _engine.setSpeed(_speed);
  }

  @override
  Future<void> rest() => natural.rest();
}
