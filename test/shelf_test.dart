import 'dart:io';

import 'package:book_shelf/audio/narrator.dart';
import 'package:book_shelf/audio/speech.dart';
import 'package:book_shelf/data/library.dart';
import 'package:book_shelf/data/store.dart';
import 'package:book_shelf/ui/shelf.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _SilentSpeech implements SpeechEngine {
  @override
  Future<bool> speak(String text, {void Function(int)? onProgress}) async =>
      false;

  @override
  Future<void> stop() async {}

  @override
  Future<void> setSpeed(double speed) async {}

  @override
  Future<List<Voice>> voices() async => [];

  @override
  Future<void> setVoice(Voice voice) async {}
}

void main() {
  sqfliteFfiInit();

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 8; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('shows a welcoming empty library state', (tester) async {
    final setup = await tester.runAsync(
      () async => (
        folder: await Directory.systemTemp.createTemp('book_shelf_test'),
        store: await Store.open(
          inMemoryDatabasePath,
          factory: databaseFactoryFfiNoIsolate,
        ),
      ),
    );
    if (setup == null) throw StateError('Unable to prepare shelf test data.');
    final folder = setup.folder;
    final store = setup.store;
    addTearDown(() async {
      await tester.runAsync(() async {
        await store.close();
        await folder.delete(recursive: true);
      });
    });

    await tester.pumpWidget(
      MaterialApp(
        home: ShelfScreen(
          library: Library(store, folder),
          narrator: Narrator(_SilentSpeech()),
        ),
      ),
    );
    await settle(tester);

    expect(find.text('A shelf of your own'), findsOneWidget);
    expect(find.text('Add your first book'), findsOneWidget);
  });

  testWidgets('shows imported books in the responsive library grid', (
    tester,
  ) async {
    final setup = await tester.runAsync(
      () async => (
        folder: await Directory.systemTemp.createTemp('book_shelf_test'),
        store: await Store.open(
          inMemoryDatabasePath,
          factory: databaseFactoryFfiNoIsolate,
        ),
      ),
    );
    if (setup == null) throw StateError('Unable to prepare shelf test data.');
    final folder = setup.folder;
    final store = setup.store;
    addTearDown(() async {
      await tester.runAsync(() async {
        await store.close();
        await folder.delete(recursive: true);
      });
    });
    await tester.runAsync(
      () => store.addBook(
        title: 'The Little Prince',
        file: 'book.pdf',
        cover: 'missing-cover.png',
        pages: 96,
        chapters: const [],
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: ShelfScreen(
          library: Library(store, folder),
          narrator: Narrator(_SilentSpeech()),
        ),
      ),
    );
    await settle(tester);

    expect(find.text('Your books'), findsOneWidget);
    expect(find.text('The Little Prince'), findsOneWidget);
    expect(find.text('96 pages'), findsOneWidget);
  });
}
