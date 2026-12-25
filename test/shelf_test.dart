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

    expect(find.text('Your shelves are waiting'), findsOneWidget);
    expect(find.text('Add PDFs to a shelf'), findsOneWidget);
    expect(find.text('A shelf of your own'), findsNothing);
  });

  testWidgets('shows imported books on responsive bookshelf rows', (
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

    expect(find.text('Unsorted'), findsOneWidget);
    expect(find.text('The Little Prince'), findsOneWidget);
    expect(find.text('96 pages'), findsOneWidget);
  });

  testWidgets('shows books under their own folder categories', (tester) async {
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
    final study = await tester.runAsync(() => store.createFolder('Study'));
    if (study == null) throw StateError('Unable to create test folder.');
    await tester.runAsync(
      () => store.addBook(
        title: 'Math',
        file: 'math.pdf',
        cover: 'missing-cover.png',
        pages: 40,
        chapters: const [],
        folderId: study,
      ),
    );
    await tester.runAsync(
      () => store.addBook(
        title: 'Novel',
        file: 'novel.pdf',
        cover: 'missing-cover.png',
        pages: 80,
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

    expect(find.text('Unsorted'), findsOneWidget);
    expect(find.text('Novel'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Study'),
      240,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Study'), findsOneWidget);
    expect(find.text('Math'), findsOneWidget);
  });

  test('upgrades existing books into the Unsorted folder', () async {
    final folder = await Directory.systemTemp.createTemp('book_shelf_test');
    addTearDown(() => folder.delete(recursive: true));
    final path = '${folder.path}/library.db';
    final oldStore = await databaseFactoryFfi.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (db, _) async {
          await db.execute(
            'CREATE TABLE books(id INTEGER PRIMARY KEY, title TEXT NOT NULL, '
            'file TEXT NOT NULL, cover TEXT NOT NULL, pages INTEGER NOT NULL, '
            'last_page INTEGER NOT NULL DEFAULT 1, '
            'audio_page INTEGER NOT NULL DEFAULT 1, '
            'audio_sentence INTEGER NOT NULL DEFAULT 0, '
            'speed REAL NOT NULL DEFAULT 1, added INTEGER NOT NULL, '
            'opened INTEGER)',
          );
        },
      ),
    );
    await oldStore.insert('books', {
      'title': 'Existing book',
      'file': 'existing.pdf',
      'cover': 'existing.png',
      'pages': 12,
      'added': DateTime.now().millisecondsSinceEpoch,
    });
    await oldStore.close();

    final store = await Store.open(path, factory: databaseFactoryFfi);
    addTearDown(store.close);
    expect((await store.books()).single.folderId, 1);
    expect((await store.folders()).single.name, 'Unsorted');
  });
}
