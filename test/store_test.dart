import 'package:book_shelf/data/store.dart';
import 'package:book_shelf/pdf/chapters.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late Store store;
  sqfliteFfiInit();

  setUp(() async {
    store = await Store.open(
      inMemoryDatabasePath,
      factory: databaseFactoryFfiNoIsolate,
    );
  });
  tearDown(() => store.close());

  Future<int> add(String title) => store.addBook(
    title: title,
    file: '$title.pdf',
    cover: '$title.png',
    pages: 100,
    chapters: const [FoundChapter('One', 5, 0, ChapterSource.outline)],
  );

  test('remembers page, audio position and speed', () async {
    final id = await add('A');
    await store.savePage(id, 42);
    await store.saveAudio(id, 42, 7);
    await store.saveSpeed(id, 1.5);
    final b = await store.book(id);
    expect(
      (b.lastPage, b.audioPage, b.audioSentence, b.speed),
      (
        42, 42, 7, 1.5, //
      ),
    );
  });

  test('sorts and searches, including special characters', () async {
    await add('zebra');
    await add('100% Apple');
    final sorted = await store.books(sort: ShelfSort.title);
    expect(sorted.map((b) => b.title), ['100% Apple', 'zebra']);
    expect(await store.books(search: '%'), hasLength(1));
    expect(await store.books(search: 'ZEB'), hasLength(1));
  });

  Future<List<String>> mine() async => [
    for (final book in await store.books(sort: ShelfSort.manual)) book.title,
  ];

  test('keeps the reader\'s own order of books and categories', () async {
    final [a, b, c] = [await add('A'), await add('B'), await add('C')];
    expect(await mine(), ['A', 'B', 'C']);
    expect(await store.sort(), ShelfSort.recent);
    await store.arrangeBooks([c, a, b]);
    expect(await mine(), ['C', 'A', 'B']);
    expect(await store.sort(), ShelfSort.manual);
    await add('D');
    expect(await mine(), ['C', 'A', 'B', 'D']);

    final fiction = await store.createFolder('Fiction');
    final study = await store.createFolder('Study');
    await store.arrangeFolders([study, Store.unsorted, fiction]);
    await store.createFolder('New');
    expect(
      [for (final folder in await store.folders()) folder.name],
      ['Study', 'Unsorted', 'Fiction', 'New'],
    );

    // books that change category go to its end, and keep their order
    await store.moveBook(c, study);
    await store.moveBook(a, study);
    await store.arrangeBooks([a, c]);
    await store.deleteFolder(study);
    expect(await mine(), ['B', 'D', 'A', 'C']);
  });

  test('bookmarks toggle and notes can be edited', () async {
    final id = await add('A');
    await store.toggleBookmark(id, 9);
    await store.toggleBookmark(id, 3);
    expect(await store.bookmarks(id), [3, 9]);
    await store.toggleBookmark(id, 9);
    expect(await store.bookmarks(id), [3]);

    await store.saveNote(id, 4, 'first');
    final note = (await store.notes(id)).single;
    await store.saveNote(id, 4, 'second', id: note.id);
    expect((await store.notes(id)).single.text, 'second');
  });

  test('removing a book removes everything that belongs to it', () async {
    final id = await add('A');
    final other = await add('B');
    await store.toggleBookmark(id, 1);
    await store.saveNote(id, 1, 'x');
    await store.deleteBook(id);
    expect(await store.bookmarks(id), isEmpty);
    expect(await store.notes(id), isEmpty);
    expect(await store.chapters(id), isEmpty);
    expect(await store.chapters(other), hasLength(1));
  });

  test('chapters can be corrected and removed', () async {
    final id = await add('A');
    final c = (await store.chapters(id)).single;
    await store.saveChapter(id, 'Uno', 6, id: c.id);
    await store.saveChapter(id, 'Zero', 2);
    final all = await store.chapters(id);
    expect(all.map((c) => (c.title, c.page)), [('Zero', 2), ('Uno', 6)]);
    await store.deleteChapter(all.first.id);
    expect(await store.chapters(id), hasLength(1));
  });
}
