import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:book_shelf/audio/voice_store.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';

final _large = List.generate(300000, (i) => i * 7 % 251);
final _small = utf8.encode('{"voice": 1}');

/// A small stand-in with the shape of a real voice.
final _pack = VoicePack(
  name: 'test',
  label: 'Test',
  voices: 1,
  folder: 'voice-test',
  mirror: '',
  files: [
    VoiceFile('tts.json', _small.length, '${sha256.convert(_small)}'),
    VoiceFile('model.onnx', _large.length, '${sha256.convert(_large)}'),
  ],
);

void main() {
  late HttpServer server;
  late Directory folder;
  late List<String> asked;

  /// What the server does with a request. True when it dealt with it.
  late Future<bool> Function(HttpRequest request) special;

  setUp(() async {
    folder = await Directory.systemTemp.createTemp('voice_test');
    asked = [];
    special = (_) async => false;
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      final range = request.headers.value('range');
      asked.add('${request.uri.path}${range == null ? '' : ' $range'}');
      if (await special(request)) return;
      final name = request.uri.pathSegments.last;
      var bytes = name.startsWith('tts') ? _small : _large;
      if (name.endsWith('.gz')) bytes = gzip.encode(bytes);
      final response = request.response;
      if (range != null) {
        final from = int.parse(RegExp(r'\d+').firstMatch(range)![0]!);
        response.statusCode = HttpStatus.partialContent;
        bytes = bytes.sublist(from);
      }
      response
        ..contentLength = bytes.length
        ..add(bytes);
      await response.close();
    });
  });
  tearDown(() async {
    await server.close(force: true);
    await folder.delete(recursive: true);
  });

  Uri at(String place, String name) =>
      Uri.parse('http://127.0.0.1:${server.port}/$place/$name');

  VoiceStore newStore() => VoiceStore(
    folder,
    sources: [
      VoiceSource((_, file) => at('own', '${file.name}.gz'), zipped: true),
      VoiceSource((_, file) => at('mirror', file.name)),
    ],
  );

  List<int> installed(String name) =>
      File('${folder.path}/voice-test/$name').readAsBytesSync();

  Future<bool> refuse(HttpRequest request, int status) async {
    request.response.statusCode = status;
    await request.response.close();
    return true;
  }

  test('downloads and unpacks from the first place', () async {
    final store = newStore();
    final seen = <double>[];
    store.addListener(() {
      if (store.stateOf(_pack) case VoiceDownloading(:final progress)) {
        seen.add(progress);
      }
    });
    await store.download(_pack);
    expect(store.has(_pack), isTrue);
    expect(installed('model.onnx'), _large);
    expect(installed('tts.json'), _small);
    expect(asked, ['/own/tts.json.gz', '/own/model.onnx.gz']);
    expect(seen, [...seen]..sort());
    expect(folder.listSync(), hasLength(1));
  });

  test('uses the mirror when the first place has nothing', () async {
    special = (request) async =>
        request.uri.path.startsWith('/own') && await refuse(request, 404);
    final store = newStore();
    await store.download(_pack);
    expect(installed('model.onnx'), _large);
    expect(asked, [
      '/own/tts.json.gz',
      '/mirror/tts.json',
      '/mirror/model.onnx',
    ]);
  });

  test('continues a broken download where it stopped', () async {
    special = (request) async {
      if (request.uri.path.startsWith('/own')) return refuse(request, 404);
      if (!request.uri.path.endsWith('model.onnx')) return false;
      final socket = await request.response.detachSocket(writeHeaders: false);
      socket.add(
        utf8.encode(
          'HTTP/1.1 200 OK\r\nContent-Length: ${_large.length}\r\n\r\n',
        ),
      );
      socket.add(_large.sublist(0, 100000));
      await socket.flush();
      await socket.close();
      return true;
    };
    final store = newStore();
    await store.download(_pack);
    final state = store.stateOf(_pack) as VoiceMissing;
    expect(state.begun, isTrue);
    expect(state.problem, contains('connection'));

    asked.clear();
    special = (request) async =>
        request.uri.path.startsWith('/own') && await refuse(request, 404);
    final later = newStore();
    await later.download(_pack);
    expect(later.has(_pack), isTrue);
    expect(installed('model.onnx'), _large);
    expect(asked, ['/own/model.onnx.gz', '/mirror/model.onnx bytes=100000-']);
  });

  test('never keeps a file that is not the right one', () async {
    special = (request) async {
      if (!request.uri.path.contains('model')) return false;
      final wrong = [..._large]..[5] = 0;
      request.response.add(
        request.uri.path.endsWith('.gz') ? gzip.encode(wrong) : wrong,
      );
      await request.response.close();
      return true;
    };
    final store = newStore();
    await store.download(_pack);
    expect((store.stateOf(_pack) as VoiceMissing).problem, contains('damaged'));
    expect(Directory('${folder.path}/voice-test').existsSync(), isFalse);
    expect(
      folder
          .listSync(recursive: true)
          .where((file) => file.path.contains('model')),
      isEmpty,
    );
  });

  test('cancelling leaves nothing behind', () async {
    final reached = Completer<void>();
    special = (request) async {
      if (!request.uri.path.contains('model')) return false;
      request.response
        ..contentLength = 1000000
        ..add(_large);
      await request.response.flush();
      if (!reached.isCompleted) reached.complete();
      return true;
    };
    final store = newStore();
    final download = store.download(_pack);
    await reached.future;
    store.cancel(_pack);
    await download;
    final state = store.stateOf(_pack) as VoiceMissing;
    expect((state.problem, state.begun), (null, false));
    expect(folder.listSync(), isEmpty);
  });

  test('deletes only after the voice was let go', () async {
    final store = newStore();
    await store.download(_pack);
    var wasThere = false;
    store.onDelete = () async =>
        wasThere = Directory('${folder.path}/voice-test').existsSync();
    await store.delete(_pack);
    expect(wasThere, isTrue);
    expect(store.has(_pack), isFalse);
    expect(folder.listSync(), isEmpty);
  });
}
