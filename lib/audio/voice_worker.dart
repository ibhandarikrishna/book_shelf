import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa;

class VoiceWorkerException implements Exception {
  const VoiceWorkerException();
}

/// Turns text into sound files on its own thread, so the pages stay smooth.
class VoiceWorker {
  VoiceWorker._(this._isolate, this._requests, Stream<Object?> replies) {
    replies.listen((reply) {
      final (id, done) = reply! as (int, bool);
      final waiting = _waiting.remove(id);
      done
          ? waiting?.complete()
          : waiting?.completeError(const VoiceWorkerException());
    });
  }

  final Isolate _isolate;
  final SendPort _requests;
  final _waiting = <int, Completer<void>>{};
  int _next = 0;

  /// [language] is the code the model expects. More [steps] sound cleaner but
  /// take longer.
  static Future<VoiceWorker> start(
    String folder, {
    required String language,
    required int steps,
  }) async {
    final port = ReceivePort();
    final isolate = await Isolate.spawn(_work, (
      port.sendPort,
      folder,
      language,
      steps,
    ), debugName: 'voice');
    final replies = port.asBroadcastStream();
    final first = await replies.first;
    if (first is SendPort) return VoiceWorker._(isolate, first, replies);
    port.close();
    throw const VoiceWorkerException();
  }

  Future<void> say(String text, {required int voice, required String path}) {
    final id = _next++;
    final waiting = _waiting[id] = Completer<void>();
    _requests.send((id, text, voice, path));
    return waiting.future;
  }

  /// Lets the sentence in progress finish, then frees the memory.
  Future<void> close() async {
    final ended = ReceivePort();
    _isolate.addOnExitListener(ended.sendPort);
    _requests.send(null);
    await ended.first;
    for (final waiting in _waiting.values) {
      waiting.completeError(const VoiceWorkerException());
    }
    _waiting.clear();
  }
}

Future<void> _work((SendPort, String, String, int) start) async {
  final (replies, folder, language, steps) = start;
  final sherpa.OfflineTts voice;
  try {
    sherpa.initBindings();
    String file(String name) => p.join(folder, name);
    voice = sherpa.OfflineTts(
      sherpa.OfflineTtsConfig(
        model: sherpa.OfflineTtsModelConfig(
          supertonic: sherpa.OfflineTtsSupertonicModelConfig(
            durationPredictor: file('duration_predictor.int8.onnx'),
            textEncoder: file('text_encoder.int8.onnx'),
            vectorEstimator: file('vector_estimator.int8.onnx'),
            vocoder: file('vocoder.int8.onnx'),
            ttsJson: file('tts.json'),
            unicodeIndexer: file('unicode_indexer.bin'),
            voiceStyle: file('voice.bin'),
          ),
          numThreads: (Platform.numberOfProcessors ~/ 2).clamp(1, 4),
        ),
      ),
    );
  } on Object {
    replies.send(null);
    return;
  }
  final requests = ReceivePort();
  replies.send(requests.sendPort);
  await for (final request in requests) {
    if (request == null) break;
    final (id, text, number, path) = request as (int, String, int, String);
    try {
      final sound = voice.generateWithConfig(
        text: text,
        config: sherpa.OfflineTtsGenerationConfig(
          sid: number,
          numSteps: steps,
          extra: {'lang': language},
        ),
      );
      if (sound.samples.isEmpty) throw const VoiceWorkerException();
      File(path).writeAsBytesSync(
        toWave(
          sound.samples,
          sound.sampleRate,
          pause: _sentenceEnd.hasMatch(text) ? 0.3 : 0.16,
        ),
      );
      replies.send((id, true));
    } on Object {
      replies.send((id, false));
    }
  }
  requests.close();
  voice.free();
}

final _sentenceEnd = RegExp(r'''[.!?…।]["'”’)\]]*$''');

/// Makes a WAV file with an even loudness, without the silence around the
/// speech, and with a natural [pause] in seconds after it.
Uint8List toWave(Float32List samples, int rate, {required double pause}) {
  const quiet = 0.008;
  var start = 0, end = samples.length;
  while (start < end && samples[start].abs() < quiet) {
    start++;
  }
  while (end > start && samples[end - 1].abs() < quiet) {
    end--;
  }
  final margin = rate ~/ 50;
  start = math.max(0, start - margin);
  end = math.min(samples.length, end + margin * 2);

  var energy = 0.0, count = 0;
  for (var i = start; i < end; i++) {
    if (samples[i].abs() < quiet) continue;
    energy += samples[i] * samples[i];
    count++;
  }
  final level = count == 0 ? 1.0 : math.sqrt(energy / count);
  final gain = (0.12 / level).clamp(0.5, 6.0);

  final length = end - start, total = length + (rate * pause).round();
  final bytes = ByteData(44 + total * 2);
  void name(int at, String text) {
    for (var i = 0; i < 4; i++) {
      bytes.setUint8(at + i, text.codeUnitAt(i));
    }
  }

  name(0, 'RIFF');
  bytes.setUint32(4, 36 + total * 2, Endian.little);
  name(8, 'WAVE');
  name(12, 'fmt ');
  bytes
    ..setUint32(16, 16, Endian.little)
    ..setUint16(20, 1, Endian.little)
    ..setUint16(22, 1, Endian.little)
    ..setUint32(24, rate, Endian.little)
    ..setUint32(28, rate * 2, Endian.little)
    ..setUint16(32, 2, Endian.little)
    ..setUint16(34, 16, Endian.little);
  name(36, 'data');
  bytes.setUint32(40, total * 2, Endian.little);

  final fade = rate ~/ 200;
  for (var i = 0; i < length; i++) {
    var value = samples[start + i] * gain;
    // round off the few loudest peaks instead of clipping them
    if (value.abs() > 0.8) {
      final over = (value.abs() - 0.8) / 0.2;
      value = value.sign * (0.8 + 0.2 * over / (1 + over));
    }
    final edge = math.min(i, length - 1 - i);
    if (edge < fade) value *= edge / fade;
    bytes.setInt16(44 + i * 2, (value * 32767).round(), Endian.little);
  }
  return bytes.buffer.asUint8List();
}
