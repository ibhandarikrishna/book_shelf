import 'dart:io';

import 'package:book_shelf/audio/narrator.dart';
import 'package:book_shelf/audio/speech.dart';
import 'package:book_shelf/data/library.dart';
import 'package:book_shelf/data/store.dart';
import 'package:book_shelf/ui/reader.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class SilentSpeech implements SpeechEngine {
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

  testWidgets('imports a book, turns pages, zooms and goes back', (t) async {
    final folder = Directory.systemTemp.createTempSync('book_shelf_test');
    addTearDown(() => folder.deleteSync(recursive: true));

    /// Lets real file and PDF work finish, then draws.
    Future<void> settle() async {
      for (var i = 0; i < 8; i++) {
        await t.runAsync(() => Future<void>.delayed(_tick));
        await t.pump(const Duration(milliseconds: 100));
      }
    }

    late Store store;
    late Book book;
    await t.runAsync(() async {
      Pdfrx.cacheDirectoryPath = folder.path;
      await pdfrxFlutterInitialize();
      store = await Store.open(
        inMemoryDatabasePath,
        factory: databaseFactoryFfiNoIsolate,
      );
      final library = Library(store, folder);
      await library.import(
        'test/fixtures/printed.pdf',
        'My_Book.pdf',
        () async => null,
      );
      book = (await store.books()).single;
      expect(book.title, 'My Book');
      expect(library.coverOf(book).lengthSync(), greaterThan(0));
      expect(await store.chapters(book.id), hasLength(4));
      final open = await library.open(book, () async => null);
      await t.pumpWidget(
        MaterialApp(
          home: ReaderScreen(
            library: library,
            narrator: Narrator(SilentSpeech()),
            book: book,
            open: open,
          ),
        ),
      );
    });
    await settle();
    expect(find.text('1 / 17'), findsOneWidget);

    // swipe forward, and the page is saved
    await t.flingFrom(const Offset(700, 300), const Offset(-500, 0), 1500);
    await settle();
    expect(find.text('2 / 17'), findsOneWidget);
    await t.runAsync(() async {
      expect((await store.book(book.id)).lastPage, 2);
    });

    // double tap zooms in, and a swipe then moves the page instead
    double scale() => t
        .widget<InteractiveViewer>(find.byType(InteractiveViewer))
        .transformationController!
        .value
        .getMaxScaleOnAxis();
    Future<void> doubleTap() async {
      await t.tapAt(const Offset(400, 300));
      await t.pump(const Duration(milliseconds: 80));
      await t.tapAt(const Offset(400, 300));
      await settle();
    }

    await doubleTap();
    expect(scale(), 2.5);
    await t.flingFrom(const Offset(700, 300), const Offset(-500, 0), 1500);
    await settle();
    expect(find.text('2 / 17'), findsOneWidget);
    await doubleTap();
    expect(scale(), 1);

    // jump to a chapter, then return
    await t.tap(find.byTooltip('Chapters, bookmarks and notes'));
    await settle();
    await t.tap(find.text('Across the Water'));
    await settle();
    expect(find.text('12 / 17'), findsOneWidget);
    await t.tap(find.text('Back to page 2'));
    await settle();
    expect(find.text('2 / 17'), findsOneWidget);

    await t.pumpWidget(const SizedBox());
    await settle();
    await t.runAsync(store.close);
  });
}

const _tick = Duration(milliseconds: 30);
