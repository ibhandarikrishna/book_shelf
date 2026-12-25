import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;

/// The natural voice comes inside the app, but the engine needs real files.
class VoiceFiles {
  VoiceFiles(this._parent);

  final Directory _parent;

  static const _version = 'voice-supertonic-2026-03-06';
  static const _names = [
    'duration_predictor.int8.onnx',
    'text_encoder.int8.onnx',
    'vector_estimator.int8.onnx',
    'vocoder.int8.onnx',
    'tts.json',
    'unicode_indexer.bin',
    'voice.bin',
  ];

  Future<Directory?>? _installing;

  /// False when the app was built without running tool/get_voice.sh.
  late final Future<bool> available =
      AssetManifest.loadFromAssetBundle(rootBundle).then((manifest) {
        final assets = manifest.listAssets().toSet();
        return _names.every((name) => assets.contains('assets/voice/$name'));
      });

  /// Copies the voice out of the app the first time. Null when there is none.
  Future<Directory?> install() async {
    try {
      return await (_installing ??= _install());
    } on Object {
      _installing = null; // for example a full disk, so try again next time
      rethrow;
    }
  }

  Future<Directory?> _install() async {
    if (!await available) return null;
    final folder = Directory(p.join(_parent.path, _version));
    if (await folder.exists()) return folder;

    await _parent.create(recursive: true);
    await for (final old in _parent.list()) {
      if (p.basename(old.path).startsWith('voice-')) {
        await old.delete(recursive: true);
      }
    }
    // renamed only when complete, so a half-copied voice is never used
    final copy = await Directory('${folder.path}.part').create();
    for (final name in _names) {
      final asset = 'assets/voice/$name';
      final data = await rootBundle.load(asset);
      await File(p.join(copy.path, name)).writeAsBytes(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      );
      rootBundle.evict(asset);
    }
    return copy.rename(folder.path);
  }
}
