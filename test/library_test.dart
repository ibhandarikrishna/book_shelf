import 'dart:io';
import 'dart:ui' as ui;

import 'package:archive/archive_io.dart';
import 'package:book_shelf/data/backup.dart';
import 'package:book_shelf/data/comics.dart';
import 'package:book_shelf/data/library.dart';
import 'package:book_shelf/data/store.dart';
import 'package:book_shelf/pdf/chapters.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    sqfliteFfiInit();
    Pdfrx.cacheDirectoryPath = '.dart_tool/pdfrx_test';
    await pdfrxFlutterInitialize();
  });

  Future<Library> newLibrary() async {
    final root = await Directory.systemTemp.createTemp('library_test');
    final folder = await Directory('${root.path}/books').create();
    // in-memory databases would be shared between two libraries
    final store = await Store.open(
      '${root.path}/library.db',
      factory: databaseFactoryFfiNoIsolate,
    );
    addTearDown(() async {
      await store.close();
      await root.delete(recursive: true);
    });
    return Library(store, folder);
  }

  Future<void> add(Library library, String file, {int folder = 1}) => library
      .import('test/fixtures/$file', file, () async => null, folderId: folder);

  for (final file in ['comic.cbz', 'stored.cbr']) {
    test('imports $file with its pages in reading order', () async {
      final library = await newLibrary();
      await add(library, file);
      final book = (await library.store.books()).single;
      expect(book.kind, BookKind.comic);
      expect(book.pages, 11);
      expect(library.coverOf(book).existsSync(), isTrue);

      final open = await library.open(book, () async => null);
      addTearDown(open.close);
      // only page 5 of the fixture is a double page
      expect(
        [for (var n = 1; n <= 11; n++) open.aspectRatio(n) > 1],
        [for (var n = 1; n <= 11; n++) n == 5],
      );
      final image = await open.image(2, 100);
      expect(image!.width, 100);
      image.dispose();
      expect(await open.sentences(1), isEmpty);

      await library.delete(book);
      expect(library.folder.listSync(), isEmpty);
    });
  }

  test('unpacks a compressed RAR file', () async {
    final folder = Directory.systemTemp.createTempSync('unpack_test');
    addTearDown(() => folder.deleteSync(recursive: true));
    // its three pages are filler bytes, not real pictures
    await expectLater(
      unpackComic(File('test/fixtures/comic.cbr'), FileFormat.rar, folder),
      throwsA(isA<UnreadableBook>()),
    );
    expect(folder.listSync().map((f) => f.statSync().size), [1032, 1032, 1032]);
  });

  test('refuses files it cannot read and leaves nothing behind', () async {
    final library = await newLibrary();
    for (final file in ['locked.rar', 'comic.cbr', '../../pubspec.yaml']) {
      await expectLater(add(library, file), throwsA(isA<UnreadableBook>()));
    }
    expect(await library.store.books(), isEmpty);
    expect(library.folder.listSync(), isEmpty);
  });

  test('does not take an app or e-book for a comic', () async {
    final library = await newLibrary();
    final icon = ArchiveFile.string('res/icon.png', 'x');
    for (final others in [
      ['classes.dex', 'resources.arsc'],
      ['META-INF/container.xml'],
    ]) {
      final file = File('${library.folder.parent.path}/other.zip')
        ..writeAsBytesSync(
          ZipEncoder().encode(
            [
              icon,
              for (final name in others) ArchiveFile.string(name, 'x'),
            ].fold(Archive(), (archive, file) => archive..add(file)),
          ),
        );
      await expectLater(
        library.import(file.path, 'other.zip', () async => null),
        throwsA(
          isA<UnreadableBook>().having(
            (e) => e.reason,
            'reason',
            contains('not'),
          ),
        ),
      );
    }
    expect(library.folder.listSync(), isEmpty);
  });

  test('does not add the same file twice', () async {
    final library = await newLibrary();
    await add(library, 'outline.pdf');
    await expectLater(
      add(library, 'outline.pdf'),
      throwsA(isA<DuplicateBook>()),
    );
    expect(await library.store.books(), hasLength(1));
  });

  test('recognises a book added before digests were kept', () async {
    final library = await newLibrary();
    File('test/fixtures/scan.pdf').copySync('${library.folder.path}/old.pdf');
    await library.store.addBook(
      title: 'Old',
      file: 'old.pdf',
      cover: 'old.png',
      pages: 1,
      chapters: const [],
    );
    await expectLater(add(library, 'scan.pdf'), throwsA(isA<DuplicateBook>()));
  });

  test('page numbers sort as numbers', () {
    final names = ['p10.jpg', 'P2.jpg', 'p1.jpg', 'a/p3.jpg']
      ..sort(compareNaturally);
    expect(names, ['a/p3.jpg', 'p1.jpg', 'P2.jpg', 'p10.jpg']);
  });

  test('the cover can be a page, a picture, or the original again', () async {
    final library = await newLibrary();
    await add(library, 'printed.pdf');
    Future<Book> book() async => (await library.store.books()).single;
    final original = library.coverOf(await book());
    final first = await original.readAsBytes();
    final open = await library.open(await book(), () async => null);
    addTearDown(open.close);

    await library.usePageAsCover(await book(), open, 3);
    final page = library.coverOf(await book());
    expect(await page.readAsBytes(), isNot(first));
    expect(original.existsSync(), isFalse);

    // a tall and wide picture is made small, and the picked file stays
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder).drawColor(const ui.Color(0xFF336699), ui.BlendMode.src);
    final large = await recorder.endRecording().toImage(2400, 1200);
    final bytes = await large.toByteData(format: ui.ImageByteFormat.png);
    final picked = File('${library.folder.parent.path}/photo.png');
    await picked.writeAsBytes(bytes!.buffer.asUint8List());
    await library.usePictureAsCover(await book(), picked);
    final photo = library.coverOf(await book());
    final codec = await ui.instantiateImageCodec(await photo.readAsBytes());
    final image = (await codec.getNextFrame()).image;
    expect((image.width, image.height), (1440, 720));
    expect(picked.existsSync(), isTrue);

    // something that is no picture changes nothing
    await expectLater(
      library.usePictureAsCover(await book(), File('test/fixtures/scan.pdf')),
      throwsException,
    );
    expect(library.coverOf(await book()).path, photo.path);
    expect(photo.existsSync(), isTrue);

    await library.usePageAsCover(await book(), open, open.coverPage);
    expect(await library.coverOf(await book()).readAsBytes(), first);
    // only the book and its one cover are left
    expect(library.folder.listSync(), hasLength(2));
  });

  group('backup', () {
    test('keeps the own order of categories and books', () async {
      final from = await newLibrary();
      final fiction = await from.store.createFolder('Fiction');
      final study = await from.store.createFolder('Study');
      await add(from, 'printed.pdf', folder: fiction);
      await add(from, 'links.pdf', folder: study);
      await add(from, 'outline.pdf', folder: study);
      final ids = {
        for (final book in await from.store.books()) book.title: book.id,
      };
      await from.store.arrangeBooks([ids['outline']!, ids['links']!]);
      await from.store.arrangeFolders([study, Store.unsorted, fiction]);
      final file = File('${from.folder.path}/backup.zip');
      await writeBackup(from, file);

      final to = await newLibrary();
      expect(await restoreBackup(to, file), 3);
      expect(
        [for (final folder in await to.store.folders()) folder.name],
        ['Unsorted', 'Study', 'Fiction'],
      );
      expect(
        [
          for (final book in await to.store.books(sort: ShelfSort.manual))
            book.title,
        ],
        ['outline', 'links', 'printed'],
      );
    });

    test('restores books, folders, notes and position elsewhere', () async {
      final from = await newLibrary(), to = await newLibrary();
      final study = await from.store.createFolder('Study');
      await add(from, 'outline.pdf', folder: study);
      await add(from, 'comic.cbz');
      final book = (await from.store.books(search: 'outline')).single;
      await from.store.savePage(book.id, 7);
      await from.store.saveNote(book.id, 3, 'Remember this');
      await from.store.toggleBookmark(book.id, 4);
      await from.store.saveDirection(book.id, ReadingDirection.rtl);
      await from.store.saveSetting('lock', 'secret');

      final file = File('${from.folder.path}/backup.zip');
      await writeBackup(from, file);
      final names = ZipDecoder()
          .decodeBytes(file.readAsBytesSync())
          .files
          .map((f) => f.name);
      expect(names, contains('files/${book.file}'));
      expect(
        String.fromCharCodes(
          ZipDecoder()
              .decodeBytes(file.readAsBytesSync())
              .findFile('library.json')!
              .content,
        ),
        isNot(contains('secret')),
      );

      // ids differ on the other phone
      await to.store.createFolder('Other');
      expect(await restoreBackup(to, file), 2);
      final restored = (await to.store.books(search: 'outline')).single;
      expect(restored.lastPage, 7);
      expect(restored.direction, ReadingDirection.rtl);
      expect(
        (await to.store.folders())
            .firstWhere((f) => f.id == restored.folderId)
            .name,
        'Study',
      );
      expect((await to.store.notes(restored.id)).single.text, 'Remember this');
      expect(await to.store.bookmarks(restored.id), [4]);
      expect(await to.store.chapters(restored.id), hasLength(4));
      final open = await to.open(restored, () async => null);
      expect(open.pageCount, book.pages);
      await open.close();
      final comic = (await to.store.books(search: 'comic')).single;
      final pages = await to.open(comic, () async => null);
      expect(pages.pageCount, 11);
      await pages.close();

      // a second time adds nothing twice, but brings back a deleted note
      await to.store.deleteNote((await to.store.notes(restored.id)).single.id);
      await to.store.savePage(restored.id, 9);
      expect(await restoreBackup(to, file), 0);
      expect(await to.store.books(), hasLength(2));
      expect(await to.store.notes(restored.id), hasLength(1));
      expect(await to.store.bookmarks(restored.id), [4]);
      expect((await to.store.book(restored.id)).lastPage, 9);
      expect(Directory('${to.folder.path}/restore').existsSync(), isFalse);
    });

    test('rejects other ZIP files and never writes outside', () async {
      final library = await newLibrary();
      await expectLater(
        restoreBackup(library, File('test/fixtures/comic.cbz')),
        throwsA(isA<InvalidBackup>()),
      );
      final evil = File('${library.folder.path}/evil.zip')
        ..writeAsBytesSync(
          ZipEncoder().encode(
            Archive()..add(ArchiveFile.string('files/../../evil.txt', 'x')),
          ),
        );
      await expectLater(
        restoreBackup(library, evil),
        throwsA(isA<InvalidBackup>()),
      );
      expect(
        library.folder.parent
            .listSync(recursive: true)
            .where((f) => f.path.endsWith('evil.txt')),
        isEmpty,
      );
    });
  });

  test('removing a category keeps its books', () async {
    final store = (await newLibrary()).store;
    final study = await store.createFolder('Study');
    await store.createFolder('Fiction');
    final book = await store.addBook(
      title: 'A',
      file: 'a',
      cover: 'a',
      pages: 1,
      chapters: const <FoundChapter>[],
      folderId: study,
    );
    await expectLater(
      store.renameFolder(study, 'FICTION'),
      throwsA(isA<FolderNameTaken>()),
    );
    await store.renameFolder(study, 'study');
    await store.deleteFolder(study);
    expect((await store.book(book)).folderId, Store.unsorted);
    expect((await store.folders()).map((f) => f.name), ['Unsorted', 'Fiction']);
  });
}
