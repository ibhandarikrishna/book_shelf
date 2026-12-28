import 'dart:io';

import 'package:book_shelf/audio/narrator.dart';
import 'package:book_shelf/audio/voice_store.dart';
import 'package:book_shelf/data/app_lock.dart';
import 'package:book_shelf/data/library.dart';
import 'package:book_shelf/data/store.dart';
import 'package:book_shelf/ui/bookcase.dart';
import 'package:book_shelf/ui/shelf.dart';
import 'package:book_shelf/ui/shelf_decor.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'silent_speech.dart';

class _NoOwnerCheck implements OwnerCheck {
  @override
  Future<bool> get available async => false;

  @override
  Future<bool> confirm() async => false;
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
    tester.view
      ..physicalSize = const Size(876, 1400)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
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
          narrator: Narrator(SilentSpeech()),
          lock: AppLock(store, _NoOwnerCheck()),
          voices: VoiceStore(folder),
        ),
      ),
    );
    await settle(tester);

    expect(find.text('Your shelves are waiting'), findsOneWidget);
    expect(find.text('Add books to a shelf'), findsOneWidget);
    expect(find.text('A shelf of your own'), findsNothing);
    expect(tester.getSize(find.byType(ShelfFiller)).height, greaterThan(0));
    expect(
      tester.getSize(find.byType(ShelfFiller)).width,
      tester.getSize(find.byType(BookcaseBase)).width,
    );
    expect(tester.getBottomLeft(find.byType(BookcaseBase)).dy, 1384);
  });

  testWidgets('shows imported books on responsive bookshelf rows', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(876, 1400)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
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
          narrator: Narrator(SilentSpeech()),
          lock: AppLock(store, _NoOwnerCheck()),
          voices: VoiceStore(folder),
        ),
      ),
    );
    await settle(tester);

    expect(find.text('Unsorted'), findsOneWidget);
    expect(find.text('The Little Prince'), findsOneWidget);
    expect(find.text('96 pages'), findsOneWidget);
    expect(tester.getSize(find.byType(ShelfFiller)).height, greaterThan(0));
    expect(
      tester.getSize(find.byType(ShelfFiller)).width,
      tester.getSize(find.byType(BookcaseBase)).width,
    );
    expect(tester.getBottomLeft(find.byType(BookcaseBase)).dy, 1316);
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
          narrator: Narrator(SilentSpeech()),
          lock: AppLock(store, _NoOwnerCheck()),
          voices: VoiceStore(folder),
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

  test('arranges every book once, in order, within the shelf width', () {
    final counts = <int>{};
    for (final count in [1, 2, 5, 6, 40]) {
      List<Book> booksIn(int folder) => [
        for (var id = 1; id <= count; id++)
          Book({
            'id': id,
            'title': 'Book $id',
            'file': '',
            'cover': '',
            'pages': id * 97 % 900,
            'last_page': 1,
            'audio_page': 1,
            'audio_sentence': 0,
            'speed': 1,
            'added': 0,
            'folder_id': folder,
          }),
      ];
      for (final width in [100.0, 272.0, 344.0, 852.0]) {
        for (final scale in [1.0, 1.5, 2.0]) {
          for (var folder = 1; folder <= 6; folder++) {
            final books = booksIn(folder);
            final rows = arrangeShelves(
              books,
              width,
              ShelfLook.of(folder),
              PropDeck(seed: folder),
              scale: scale,
            );
            final shown = [
              for (final piece in rows.expand((row) => row).expand((g) => g))
                ...switch (piece) {
                  FacePiece(:final book) => [book.id],
                  SpinePiece(:final book) => [book.id],
                  StackPiece(:final books) => books.map((book) => book.id),
                  DecorPiece() => <int>[],
                },
            ];
            final reason = '$count books, width $width, scale $scale';
            expect(shown, books.map((book) => book.id), reason: reason);
            for (final row in rows) {
              final props = [
                for (final piece in row.expand((group) => group))
                  ...switch (piece) {
                    StackPiece(:final top) => [?top],
                    DecorPiece(:final kind) => [kind],
                    _ => <Decor>[],
                  },
              ];
              expect(props.toSet(), hasLength(props.length), reason: reason);
              expect(props.length, lessThanOrEqualTo(4), reason: reason);
              if (width > 800 && scale == 1) {
                expect(props, isNotEmpty, reason: reason);
                counts.add(props.length);
              }
              final used = row
                  .expand((group) => group)
                  .fold(0.0, (sum, piece) => sum + piece.width);
              expect(used, lessThanOrEqualTo(width), reason: reason);
            }
          }
        }
      }
    }
    expect(counts, {1, 2, 3, 4});
  });

  test('empty shelves hold four or five props that never crowd', () {
    final counts = <int>{};
    for (var seed = 0; seed < 60; seed++) {
      for (final width in [100.0, 322.0, 828.0]) {
        final shelf = PropDeck(seed: seed).dealShelf(width);
        var end = 0.0;
        for (final (kind, x) in shelf) {
          expect(x - end, greaterThanOrEqualTo(21.9));
          end = x + kind.width;
        }
        expect(end, lessThanOrEqualTo(width - 21.9));
        expect(shelf, isNotEmpty);
        if (width == 828) counts.add(shelf.length);
      }
    }
    expect(counts, {4, 5});
    expect(PropDeck(seed: 1).dealShelf(40), isEmpty);
  });

  test('a screen repeats no prop, and puts them in different places', () {
    final books = [
      for (var id = 1; id <= 5; id++)
        Book({
          'id': id,
          'title': 'Book $id',
          'file': '',
          'cover': '',
          'pages': 200,
          'last_page': 1,
          'audio_page': 1,
          'audio_sentence': 0,
          'speed': 1,
          'added': 0,
          'folder_id': 1,
        }),
    ];
    final places = <String>{};
    for (var seed = 0; seed < 60; seed++) {
      final deck = PropDeck(seed: seed);
      final shown = <Decor>[];
      for (var folder = 1; folder <= 3; folder++) {
        for (final row in arrangeShelves(
          books,
          828,
          ShelfLook.of(folder),
          deck,
        )) {
          for (final (i, group) in row.indexed) {
            if (group.first case DecorPiece(:final kind)) {
              shown.add(kind);
              places.add(
                i == 0
                    ? 'start'
                    : i == row.length - 1
                    ? 'end'
                    : 'middle',
              );
            }
          }
        }
      }
      final rest = PropDeck.after(deck);
      for (var i = 0; i < 2; i++) {
        shown.addAll(rest.dealShelf(828).map((prop) => prop.$1));
      }
      expect(shown.toSet(), hasLength(shown.length), reason: 'seed $seed');
    }
    expect(places, {'start', 'middle', 'end'});
  });

  testWidgets('spine books and the category list lead to book options', (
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
    final (:folder, :store) = setup;
    addTearDown(() async {
      await tester.runAsync(() async {
        await store.close();
        await folder.delete(recursive: true);
      });
    });
    await tester.runAsync(() async {
      for (final title in ['Atlas', 'Biology']) {
        await store.addBook(
          title: title,
          file: 'book.pdf',
          cover: 'missing-cover.png',
          pages: 40,
          chapters: const [],
        );
      }
    });
    await tester.pumpWidget(
      MaterialApp(
        home: ShelfScreen(
          library: Library(store, folder),
          narrator: Narrator(SilentSpeech()),
          lock: AppLock(store, _NoOwnerCheck()),
          voices: VoiceStore(folder),
        ),
      ),
    );
    await settle(tester);

    // the newest book faces out, so the older one shows its spine
    await tester.longPress(find.text('Atlas'), warnIfMissed: false);
    await settle(tester);
    expect(find.text('Remove from shelf'), findsOneWidget);
    await tester.tapAt(const Offset(20, 20));
    await settle(tester);

    await tester.tap(find.text('Unsorted'));
    await settle(tester);
    expect(find.widgetWithText(ListTile, 'Atlas'), findsOneWidget);
    expect(find.widgetWithText(ListTile, 'Biology'), findsOneWidget);
    await tester.tap(find.byTooltip('Rename category'));
    await settle(tester);
    await tester.enterText(find.byType(TextField).last, 'Study');
    await tester.tap(find.text('Save'));
    await settle(tester);
    expect(find.widgetWithText(ListTile, 'Study'), findsOneWidget);
  });

  test('an update from version 1.0 keeps books, categories and notes', () async {
    final folder = await Directory.systemTemp.createTemp('book_shelf_test');
    addTearDown(() => folder.delete(recursive: true));
    final path = '${folder.path}/library.db';
    final old = await databaseFactoryFfi.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 3,
        onCreate: (db, _) async {
          for (final sql in [
            'CREATE TABLE folders(id INTEGER PRIMARY KEY, name TEXT NOT NULL, '
                'added INTEGER NOT NULL)',
            'CREATE TABLE books(id INTEGER PRIMARY KEY, title TEXT NOT NULL, '
                'file TEXT NOT NULL, cover TEXT NOT NULL, '
                'folder_id INTEGER NOT NULL DEFAULT 1, '
                'pages INTEGER NOT NULL, last_page INTEGER NOT NULL DEFAULT 1, '
                'audio_page INTEGER NOT NULL DEFAULT 1, '
                'audio_sentence INTEGER NOT NULL DEFAULT 0, '
                'speed REAL NOT NULL DEFAULT 1, added INTEGER NOT NULL, '
                'opened INTEGER, '
                "kind TEXT NOT NULL DEFAULT 'pdf', "
                "direction TEXT NOT NULL DEFAULT 'ltr', digest TEXT)",
            'CREATE TABLE notes(id INTEGER PRIMARY KEY, '
                'book_id INTEGER NOT NULL REFERENCES books(id) '
                'ON DELETE CASCADE, page INTEGER NOT NULL, text TEXT NOT NULL, '
                'created INTEGER NOT NULL, edited INTEGER NOT NULL)',
            'CREATE TABLE settings(key TEXT PRIMARY KEY, value TEXT NOT NULL)',
          ]) {
            await db.execute(sql);
          }
        },
      ),
    );
    for (final (i, name) in ['Unsorted', 'Fiction'].indexed) {
      await old.insert('folders', {'id': i + 1, 'name': name, 'added': 0});
    }
    for (final (title, added, opened) in [
      ('First', 1, null),
      ('Second', 2, 9),
      ('Third', 3, null),
    ]) {
      await old.insert('books', {
        'title': title,
        'file': '$title.pdf',
        'cover': '$title.png',
        'folder_id': 2,
        'pages': 50,
        'last_page': 7,
        'added': added,
        'opened': opened,
      });
    }
    await old.insert('notes', {
      'book_id': 1,
      'page': 3,
      'text': 'Remember this',
      'created': 0,
      'edited': 0,
    });
    await old.close();

    final store = await Store.open(path, factory: databaseFactoryFfi);
    addTearDown(store.close);
    final books = await store.books(sort: ShelfSort.manual);
    // the reader's own order starts as the order the old version showed
    expect(books.map((b) => b.title), ['Second', 'Third', 'First']);
    expect(books.every((b) => b.folderId == 2 && b.lastPage == 7), isTrue);
    expect((await store.folders()).map((f) => f.name), ['Unsorted', 'Fiction']);
    expect((await store.notes(1)).single.text, 'Remember this');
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
    final book = (await store.books()).single;
    expect(book.folderId, 1);
    expect(book.kind, BookKind.pdf);
    expect(book.direction, ReadingDirection.ltr);
    expect((await store.folders()).single.name, 'Unsorted');
  });
}
