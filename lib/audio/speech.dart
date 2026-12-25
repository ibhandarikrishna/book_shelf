import 'dart:async';

import 'package:flutter_tts/flutter_tts.dart';

/// What the narrator needs from a speech engine. Kept small so that a natural
/// on-device voice can replace the phone's voice later.
abstract interface class SpeechEngine {
  /// Speaks [text]. Returns true when it was spoken to the end, and false when
  /// it was stopped. Throws [SpeechException] when the engine fails.
  Future<bool> speak(String text, {void Function(int offset)? onProgress});
  Future<void> stop();
  Future<void> setSpeed(double speed);
  Future<List<Voice>> voices();
  Future<void> setVoice(Voice voice);
}

class SpeechException implements Exception {}

class Voice {
  const Voice(this.name, this.locale);

  final String name;
  final String locale;
}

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
    final accepted = await _tts.speak(text);
    if (accepted != 1 && identical(_waiting, waiting)) {
      _waiting = null;
      throw SpeechException();
    }
    return waiting.future;
  }

  @override
  Future<void> stop() async {
    _finish(false);
    await _tts.stop();
  }

  /// The plugin treats 0.5 as normal speed.
  @override
  Future<void> setSpeed(double speed) => _tts.setSpeechRate(speed * 0.5);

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
}
