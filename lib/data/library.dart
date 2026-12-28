import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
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
        book = await ComicBook.openFolder(pictures);
      }
      final image = await book.render(book.coverPage, _coverWidth);
      if (image != null) await _savePicture(image, cover);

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

  static const _coverWidth = 480;

  /// Writes [image] and disposes it.
  Future<void> _savePicture(ui.Image image, File target) async {
    try {
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      if (png == null) throw const FormatException('The picture is empty.');
      await target.writeAsBytes(png.buffer.asUint8List());
    } finally {
      image.dispose();
    }
  }

  /// Makes a page of [open] the cover of [book].
  Future<void> usePageAsCover(Book book, OpenBook open, int page) async {
    final image = await open.render(page, _coverWidth);
    if (image == null) throw const FormatException('The page has no picture.');
    await _replaceCover(book, image);
  }

  /// Makes a copy of [picture] the cover of [book].
  Future<void> usePictureAsCover(Book book, File picture) async {
    final codec = await ui.instantiateImageCodecWithSize(
      await ui.ImmutableBuffer.fromFilePath(picture.path),
      getTargetSize: (width, height) {
        final scale = math.min(
          1.0,
          math.max(_coverWidth / width, _coverWidth * 1.5 / height),
        );
        return ui.TargetImageSize(
          width: math.max(1, (width * scale).round()),
          height: math.max(1, (height * scale).round()),
        );
      },
    );
    final ui.Image image;
    try {
      image = (await codec.getNextFrame()).image;
    } finally {
      codec.dispose();
    }
    await _replaceCover(book, image);
  }

  /// A new name each time, because pictures are remembered by their name.
  Future<void> _replaceCover(Book book, ui.Image image) async {
    final name = '${DateTime.now().microsecondsSinceEpoch}.png';
    final file = File(p.join(folder.path, name));
    final String old;
    try {
      await _savePicture(image, file);
      old = (await store.book(book.id)).cover;
      await store.saveCover(book.id, name);
    } catch (_) {
      await _remove(file.path);
      rethrow;
    }
    await _remove(p.join(folder.path, old));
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
