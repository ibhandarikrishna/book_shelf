import 'dart:io';
import 'dart:isolate';
import 'dart:ui' as ui;

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:pdfrx/pdfrx.dart';

import '../pdf/chapters.dart';
import '../pdf/open_book.dart';
import '../pdf/page_reader.dart';
import 'comics.dart';
import 'store.dart';

/// Asks for a PDF password. Null means the reader cancelled.
typedef AskPassword = Future<String?> Function();

/// The same file is on the shelf already.
class DuplicateBook implements Exception {
  const DuplicateBook(this.title);

  final String title;
}

/// Copies books into the app and removes them again.
class Library {
  Library(this.store, this.folder, {this.reader});

  final Store store;
  final Directory folder;

  /// Reads pages that are only pictures, and Hindi pages.
  final PageReader? reader;

  File fileOf(Book book) => File(p.join(folder.path, book.file));
  File coverOf(Book book) => File(p.join(folder.path, book.cover));

  Future<void> import(
    String source,
    String name,
    AskPassword password, {
    int folderId = Store.unsorted,
  }) async {
    final original = File(source);
    final format = await formatOf(original);
    if (format == null) {
      throw const UnreadableBook('it is not a PDF or comic file');
    }
    final digest = await _digest(source);
    final same = await _bookWith(digest, await original.length());
    if (same != null) throw DuplicateBook(same.title);

    final isPdf = format == FileFormat.pdf;
    final key = DateTime.now().microsecondsSinceEpoch.toString();
    final file = p.join(folder.path, isPdf ? '$key.pdf' : key);
    final cover = File(p.join(folder.path, '$key.png'));
    OpenBook? book;
    try {
      var chapters = const <FoundChapter>[];
      var coverPage = 1;
      if (isPdf) {
        await original.copy(file);
        final pdf = book = PdfBook(
          await PdfDocument.openFile(file, passwordProvider: password),
        );
        try {
          chapters = await findChapters(pdf.document, pdf.text);
        } on Exception {
          // a damaged outline must not stop the book from being added
        }
      } else {
        final pictures = Directory(file);
        await unpackComic(original, format, pictures);
        final comic = book = await ComicBook.openFolder(pictures);
        coverPage = comic.coverPage;
      }
      final image = await book.render(coverPage, 480);
      final png = await image?.toByteData(format: ui.ImageByteFormat.png);
      image?.dispose();
      if (png != null) await cover.writeAsBytes(png.buffer.asUint8List());

      await store.addBook(
        title: p.basenameWithoutExtension(name).replaceAll('_', ' ').trim(),
        file: p.basename(file),
        cover: p.basename(cover.path),
        pages: book.pageCount,
        chapters: chapters,
        folderId: folderId,
        kind: isPdf ? BookKind.pdf : BookKind.comic,
        digest: digest,
      );
    } catch (_) {
      await _remove(file);
      await _remove(cover.path);
      rethrow;
    } finally {
      await book?.close();
    }
  }

  Future<String> _digest(String path) => Isolate.run(
    () async => '${await sha256.bind(File(path).openRead()).first}',
  );

  Future<Book?> _bookWith(String digest, int length) async {
    for (final book in await store.books()) {
      if (book.digest == digest) return book;
      if (book.digest != null || book.kind != BookKind.pdf) continue;
      // added by an older version, which did not keep the digest
      final file = fileOf(book);
      if (!await file.exists() || await file.length() != length) continue;
      final own = await _digest(file.path);
      await store.saveDigest(book.id, own);
      if (own == digest) return book;
    }
    return null;
  }

  Future<OpenBook> open(
    Book book,
    AskPassword password,
  ) async => switch (book.kind) {
    BookKind.pdf => PdfBook(
      await PdfDocument.openFile(fileOf(book).path, passwordProvider: password),
      reader: reader,
    ),
    BookKind.comic => await ComicBook.openFolder(Directory(fileOf(book).path)),
  };

  Future<void> delete(Book book) async {
    await store.deleteBook(book.id);
    await _remove(fileOf(book).path);
    await _remove(coverOf(book).path);
  }

  Future<void> _remove(String path) async {
    switch (await FileSystemEntity.type(path)) {
      case FileSystemEntityType.notFound:
        break;
      case FileSystemEntityType.directory:
        await Directory(path).delete(recursive: true);
      default:
        await File(path).delete();
    }
  }
}
