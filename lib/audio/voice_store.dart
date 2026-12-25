import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

/// One file of a voice. The digest makes sure that nothing else is ever used,
/// wherever it was downloaded from.
class VoiceFile {
  const VoiceFile(this.name, this.size, this.sha256);

  final String name;
  final int size;
  final String sha256;
}

/// The natural voices of one language. They share the same files.
class VoicePack {
  const VoicePack({
    required this.name,
    required this.label,
    required this.voices,
    required this.folder,
    required this.mirror,
    required this.files,
  });

  static const english = VoicePack(
    name: 'english',
    label: 'English',
    voices: 10,
    folder: 'voice-supertonic-2026-03-06',
    mirror:
        'https://huggingface.co/csukuangfj2/'
        'sherpa-onnx-supertonic-tts-int8-2026-03-06/resolve/'
        '5dec5897b86e2b293790eedb5e1f561a3295651f',
    files: [
      VoiceFile(
        'duration_predictor.int8.onnx',
        1521526,
        '6d556b3691165c364be91dc0bd894656b5949f5acd2750d8ec2f954010845011',
      ),
      VoiceFile(
        'text_encoder.int8.onnx',
        27431318,
        'dd5f535ed629f7df86071043e15f541ce1b2ab7f1bdbce4c7892b307bca79fa3',
      ),
      VoiceFile(
        'vector_estimator.int8.onnx',
        40686657,
        '9cce89801068dc998719fbc91777f99f3f4d16ee36592281f8703f32e305daa2',
      ),
      VoiceFile(
        'vocoder.int8.onnx',
        25977132,
        'db99c36fb871fbfb128b903662995f2e22213e875f2434f319f8d10ee0f10e90',
      ),
      VoiceFile(
        'tts.json',
        8699,
        'ee531d9af9b80438a2ed703e22155ee6c83b12595ab22fd3bb6de94c7502fe96',
      ),
      VoiceFile(
        'unicode_indexer.bin',
        262144,
        '06557ec23778a2c67130a99e28f5f550b9598fc1f04049cbb35d864549913154',
      ),
      VoiceFile(
        'voice.bin',
        517168,
        '12e0919ffc641ff20858026a4c655fbd9e5c414800bb1b756c9d4011e2536325',
      ),
    ],
  );

  static const hindi = VoicePack(
    name: 'hindi',
    label: 'हिन्दी · Hindi',
    voices: 2,
    folder: 'voice-supertonic-3-2026-05-11',
    mirror:
        'https://huggingface.co/csukuangfj2/'
        'sherpa-onnx-supertonic-3-tts-int8-2026-05-11/resolve/'
        'cca5a0e6c96e1d2c720986bf7e75fcc81dee3ae4',
    files: [
      VoiceFile(
        'duration_predictor.int8.onnx',
        3700147,
        'c3eb91414d5ff8a7a239b7fe9e34e7e2bf8a8140d8375ffb14718b1c639325db',
      ),
      VoiceFile(
        'text_encoder.int8.onnx',
        36416150,
        'c7befd5ea8c3119769e8a6c1486c4edc6a3bc8365c67621c881bbb774b9902ff',
      ),
      VoiceFile(
        'vector_estimator.int8.onnx',
        78400833,
        '20cd86fa5c6effedfda0e7cffe5b0569ca401c440a0c3a1d72bf39286c0db3fd',
      ),
      VoiceFile(
        'vocoder.int8.onnx',
        25991073,
        'e923d60f53f95eb1ce235f1dc33ec56d9c057823c96fa6f8acf98f32b0da6152',
      ),
      VoiceFile(
        'tts.json',
        8253,
        '42078d3aef1cd43ab43021f3c54f47d2d75ceb4e75f627f118890128b06a0d09',
      ),
      VoiceFile(
        'unicode_indexer.bin',
        262144,
        '8402ca48e5189a8950138580b0fff64db6f072f24ac07cd54ba8b2fbb9883b30',
      ),
      VoiceFile(
        'voice.bin',
        517168,
        '67d5209b0ee8ce6c74105ffbe12fe6a7628aea3b4ba2fcb308a4a67938a93ce8',
      ),
    ],
  );

  static const values = [english, hindi];

  final String name;
  final String label;

  /// How many people can read with it.
  final int voices;
  final String folder;
  final String mirror;
  final List<VoiceFile> files;

  int get size => files.fold(0, (sum, file) => sum + file.size);
}

/// A place to download from.
class VoiceSource {
  const VoiceSource(this.address, {this.zipped = false});

  final Uri Function(VoicePack pack, VoiceFile file) address;

  /// Whether the files are packed with gzip.
  final bool zipped;

  /// The release made by .github/workflows/publish-voices.yml comes first. The
  /// mirror belongs to the author of the speech engine and has the same files.
  static final all = [
    VoiceSource(
      (pack, file) => Uri.parse(
        'https://github.com/ibhandarikrishna/book_shelf/releases/download/'
        'voices-1/${pack.name}-${file.name}.gz',
      ),
      zipped: true,
    ),
    VoiceSource((pack, file) => Uri.parse('${pack.mirror}/${file.name}')),
  ];
}

sealed class VoiceState {
  const VoiceState();
}

class VoiceMissing extends VoiceState {
  const VoiceMissing({this.problem, this.begun = false});

  /// Why the last download stopped, in words for the reader.
  final String? problem;

  /// Whether a part is here already, so that a download would continue.
  final bool begun;
}

class VoiceDownloading extends VoiceState {
  const VoiceDownloading(this.progress);

  /// From 0 to 1.
  final double progress;
}

class VoiceInstalled extends VoiceState {
  const VoiceInstalled();
}

/// The natural voices on this phone. This is the only part of the app that
/// uses the internet, and only while a download that was asked for is running.
class VoiceStore extends ChangeNotifier {
  VoiceStore(this._parent, {List<VoiceSource>? sources})
    : _sources = sources ?? VoiceSource.all;

  final Directory _parent;
  final List<VoiceSource> _sources;
  final _states = <VoicePack, VoiceState>{};
  final _running = <VoicePack, _Download>{};

  /// Called before files are deleted, so that nobody is using them.
  Future<void> Function()? onDelete;

  static const _patience = Duration(seconds: 30);

  VoiceState stateOf(VoicePack pack) => _states[pack] ?? const VoiceMissing();

  bool has(VoicePack pack) => stateOf(pack) is VoiceInstalled;

  Directory folderOf(VoicePack pack) =>
      Directory(p.join(_parent.path, pack.folder));

  Directory _partOf(VoicePack pack) => Directory('${folderOf(pack).path}.part');

  Future<void> load() async {
    for (final pack in VoicePack.values) {
      _states[pack] = await _isComplete(pack, folderOf(pack))
          ? const VoiceInstalled()
          : VoiceMissing(begun: await _partOf(pack).exists());
    }
    notifyListeners();
  }

  Future<bool> _isComplete(VoicePack pack, Directory folder) async {
    for (final file in pack.files) {
      if (!await _isThere(File(p.join(folder.path, file.name)), file.size)) {
        return false;
      }
    }
    return true;
  }

  Future<bool> _isThere(File file, int size) async =>
      await file.exists() && await file.length() == size;

  void _set(VoicePack pack, VoiceState state) {
    _states[pack] = state;
    notifyListeners();
  }

  /// Downloads [pack], or continues where the last try stopped.
  Future<void> download(VoicePack pack) async {
    if (_running.containsKey(pack) || has(pack)) return;
    final download = _running[pack] = _Download(pack.size);
    _set(pack, const VoiceDownloading(0));
    final part = _partOf(pack);
    try {
      await part.create(recursive: true);
      for (final file in pack.files) {
        final target = File(p.join(part.path, file.name));
        // files get their final name only after they were checked
        if (!await _isThere(target, file.size)) {
          await _fetch(pack, file, target, download);
        }
        download.finished += file.size;
        _report(pack, download, 0);
      }
      final folder = folderOf(pack);
      if (await folder.exists()) await folder.delete(recursive: true);
      await part.rename(folder.path);
      _set(pack, const VoiceInstalled());
    } on Object catch (e) {
      if (download.cancelled) {
        if (await part.exists()) await part.delete(recursive: true);
        _set(pack, const VoiceMissing());
      } else {
        debugPrint('Download of ${pack.name} stopped: $e');
        _set(
          pack,
          VoiceMissing(
            begun: true,
            problem: switch (e) {
              FileSystemException() =>
                'There is not enough free space on this phone.',
              _BadFile() => 'The download was damaged. Please try again.',
              _ => 'The connection was lost. What you have so far is kept.',
            },
          ),
        );
      }
    } finally {
      download.client.close(force: true);
      _running.remove(pack);
    }
  }

  void _report(VoicePack pack, _Download download, double ofFile) {
    if (download.cancelled) return;
    final progress = (download.finished + ofFile) / download.size;
    final last = _states[pack];
    // a hundred steps are enough to look smooth
    if (last is VoiceDownloading && progress - last.progress < 0.01) return;
    _set(pack, VoiceDownloading(progress.clamp(0, 1)));
  }

  Future<void> _fetch(
    VoicePack pack,
    VoiceFile file,
    File target,
    _Download download,
  ) async {
    late Object problem;
    for (final (i, source) in _sources.indexed) {
      if (download.unavailable.contains(source)) continue;
      final part = File('${target.path}.$i');
      try {
        await _receive(
          download.client,
          source.address(pack, file),
          part,
          (share) => _report(pack, download, share * file.size),
        );
        if (download.cancelled) throw const _Cancelled();
        if (await _unpack(part, target, file, zipped: source.zipped)) return;
        problem = const _BadFile();
      } on _NotFound catch (e) {
        problem = e;
        download.unavailable.add(source);
      } on FileSystemException {
        rethrow; // another place would not help
      } on Exception catch (e) {
        if (download.cancelled) rethrow;
        problem = e;
      }
    }
    throw problem;
  }

  /// Saves what is at [address] in [part], which may hold the beginning.
  Future<void> _receive(
    HttpClient client,
    Uri address,
    File part,
    void Function(double share) onProgress,
  ) async {
    var have = await part.exists() ? await part.length() : 0;
    final request = await client.getUrl(address);
    // the size must be the size of the file itself
    request.headers.set(HttpHeaders.acceptEncodingHeader, 'identity');
    if (have > 0) {
      request.headers.set(HttpHeaders.rangeHeader, 'bytes=$have-');
    }
    final response = await request.close().timeout(_patience);
    if (response.statusCode == HttpStatus.requestedRangeNotSatisfiable) {
      return; // it was complete already
    }
    if (response.statusCode == HttpStatus.ok) {
      have = 0; // sent from the start
    } else if (response.statusCode != HttpStatus.partialContent) {
      throw _NotFound(response.statusCode);
    }
    final total = have + response.contentLength;
    final output = await part.open(
      mode: have == 0 ? FileMode.write : FileMode.append,
    );
    try {
      await for (final bytes in response.timeout(_patience)) {
        await output.writeFrom(bytes);
        have += bytes.length;
        if (response.contentLength > 0) onProgress(have / total);
      }
    } finally {
      await output.close();
    }
  }

  /// Turns [part] into [target] if it is exactly the file it should be.
  Future<bool> _unpack(
    File part,
    File target,
    VoiceFile file, {
    required bool zipped,
  }) async {
    final from = part.path, expected = file.sha256;
    final ready = '${target.path}.new';
    final good = await Isolate.run(() async {
      try {
        if (zipped) {
          await File(from)
              .openRead()
              .transform(gzip.decoder)
              .cast<List<int>>()
              .pipe(File(ready).openWrite());
        } else {
          await File(from).rename(ready);
        }
        final digest = await sha256.bind(File(ready).openRead()).first;
        return '$digest' == expected;
      } on FormatException {
        return false;
      }
    });
    if (await part.exists()) await part.delete();
    if (good) {
      await File(ready).rename(target.path);
    } else if (await File(ready).exists()) {
      await File(ready).delete();
    }
    return good;
  }

  /// Stops a download and removes what arrived so far.
  void cancel(VoicePack pack) {
    final download = _running[pack];
    if (download == null) return;
    download
      ..cancelled = true
      ..client.close(force: true);
  }

  /// Removes the voice, or the beginning of one.
  Future<void> delete(VoicePack pack) async {
    if (_running.containsKey(pack)) return;
    await onDelete?.call();
    for (final folder in [folderOf(pack), _partOf(pack)]) {
      if (await folder.exists()) await folder.delete(recursive: true);
    }
    _set(pack, const VoiceMissing());
  }
}

class _Download {
  _Download(this.size);

  final int size;
  final client = HttpClient()..connectionTimeout = VoiceStore._patience;

  /// Places that do not have the files.
  final unavailable = <VoiceSource>{};
  int finished = 0;
  bool cancelled = false;
}

class _Cancelled implements Exception {
  const _Cancelled();
}

class _BadFile implements Exception {
  const _BadFile();
}

class _NotFound implements Exception {
  const _NotFound(this.status);

  final int status;

  @override
  String toString() => 'the server answered $status';
}
