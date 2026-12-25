import 'dart:io';
import 'dart:ui' as ui;

import 'package:path/path.dart' as p;
import 'package:pdfrx/pdfrx.dart';

import '../pdf/chapters.dart';
import '../pdf/open_book.dart';
import 'store.dart';

/// Asks for a PDF password. Null means the reader cancelled.
typedef AskPassword = Future<String?> Function();

/// Copies books into the app and removes them again.
class Library {
  Library(this.store, this.folder);

  final Store store;
  final Directory folder;

  File fileOf(Book book) => File(p.join(folder.path, book.file));
  File coverOf(Book book) => File(p.join(folder.path, book.cover));

  Future<void> import(
    String source,
    String name,
    AskPassword password, {
    int folderId = 1,
  }) async {
    final key = DateTime.now().microsecondsSinceEpoch.toString();
    final file = File(p.join(folder.path, '$key.pdf'));
    final cover = File(p.join(folder.path, '$key.png'));
    try {
      await File(source).copy(file.path);
      final book = OpenBook(
        await PdfDocument.openFile(file.path, passwordProvider: password),
      );
      try {
        final image = await renderPage(book.page(1), 480);
        final png = await image?.toByteData(format: ui.ImageByteFormat.png);
        image?.dispose();
        if (png != null) await cover.writeAsBytes(png.buffer.asUint8List());

        var chapters = const <FoundChapter>[];
        try {
          chapters = await findChapters(book.document, book.text);
        } on Exception {
          // a damaged outline must not stop the book from being added
        }
        await store.addBook(
          title: p.basenameWithoutExtension(name).replaceAll('_', ' ').trim(),
          file: p.basename(file.path),
          cover: p.basename(cover.path),
          pages: book.pageCount,
          chapters: chapters,
          folderId: folderId,
        );
      } finally {
        await book.close();
      }
    } catch (_) {
      await _remove(file);
      await _remove(cover);
      rethrow;
    }
  }

  Future<OpenBook> open(Book book, AskPassword password) async => OpenBook(
    await PdfDocument.openFile(fileOf(book).path, passwordProvider: password),
  );

  Future<void> delete(Book book) async {
    await store.deleteBook(book.id);
    await _remove(fileOf(book));
    await _remove(coverOf(book));
  }

  Future<void> _remove(File file) async {
    if (await file.exists()) await file.delete();
  }
}
