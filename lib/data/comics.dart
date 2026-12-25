import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:archive/archive_io.dart' as zip;
import 'package:koni_archive_core/koni_archive_core.dart';
import 'package:koni_rar/koni_rar.dart';
import 'package:path/path.dart' as p;

import '../pdf/open_book.dart';

/// Why a file could not be added, in words for the reader.
class UnreadableBook implements Exception {
  const UnreadableBook(this.reason);

  final String reason;
}

enum FileFormat { pdf, zip, rar }

/// Looks inside the file, because many .cbr files are really ZIP files.
Future<FileFormat?> formatOf(File file) async {
  final head = <int>[];
  await file.openRead(0, 1024).forEach(head.addAll);
  final text = latin1.decode(head);
  if (text.startsWith('PK\x03\x04')) return FileFormat.zip;
  if (text.startsWith('Rar!\x1a\x07')) return FileFormat.rar;
  if (text.contains('%PDF-')) return FileFormat.pdf;
  return null;
}

const _pictures = {'.jpg', '.jpeg', '.png', '.gif', '.webp', '.bmp'};

bool _isHidden(String path) =>
    path.split('/').any((part) => part.startsWith('.') || part == '__MACOSX');

bool _isPage(String path) =>
    _pictures.contains(p.posix.extension(path).toLowerCase()) &&
    !_isHidden(path);

/// Apps, e-books and office documents are ZIP files with some pictures too.
void _requireComic(Iterable<String> paths) {
  final files = paths.where((path) => !_isHidden(path)).toList();
  final pages = files.where(_isPage).length;
  if (pages == 0) throw const UnreadableBook('there are no pictures inside');
  if (pages * 2 < files.length ||
      files.any((path) => path.startsWith('META-INF/'))) {
    throw const UnreadableBook('it is not a PDF or comic file');
  }
}

/// Orders "page 2" before "page 10".
int compareNaturally(String a, String b) {
  final parts = RegExp(r'\d+|\D+');
  final left = parts.allMatches(a.toLowerCase()).map((m) => m[0]!).toList();
  final right = parts.allMatches(b.toLowerCase()).map((m) => m[0]!).toList();
  for (var i = 0; i < left.length && i < right.length; i++) {
    final x = BigInt.tryParse(left[i]), y = BigInt.tryParse(right[i]);
    final order = x != null && y != null
        ? x.compareTo(y)
        : left[i].compareTo(right[i]);
    if (order != 0) return order;
  }
  return left.length.compareTo(right.length);
}

String _pageName(int index, String path) =>
    '${'${index + 1}'.padLeft(5, '0')}'
    '${p.posix.extension(path).toLowerCase()}';

/// Unpacks the pictures of a comic into [folder], in reading order, and
/// returns how many pages there are. The first page is always readable.
Future<int> unpackComic(
  File source,
  FileFormat format,
  Directory folder,
) async {
  await folder.create(recursive: true);
  final from = source.path, to = folder.path;
  final names = await Isolate.run(
    () async => format == FileFormat.rar
        ? await _unpackRar(from, to)
        : _unpackZip(from, to),
  );
  final pages = <List<Object>>[];
  for (final name in names) {
    final size = await _pictureSize(File(p.join(to, name)));
    pages.add([name, size?.width ?? 0, size?.height ?? 0]);
  }
  if (pages.every((page) => page[1] == 0)) {
    throw const UnreadableBook('its pictures could not be read');
  }
  await File(p.join(to, _index)).writeAsString(jsonEncode(pages));
  return pages.length;
}

const _index = 'pages.json';

List<String> _unpackZip(String from, String to) {
  final input = zip.InputFileStream(from);
  try {
    final archive = zip.ZipDecoder().decodeStream(input);
    _requireComic(archive.files.where((f) => f.isFile).map((f) => f.name));
    final files = archive.files
        .where((f) => f.isFile && !f.isSymbolicLink && _isPage(f.name))
        .toList();
    if (files.any((f) {
      final raw = f.rawContent;
      return raw is zip.ZipFile && raw.flags & 1 != 0;
    })) {
      throw const UnreadableBook('it is locked with a password');
    }
    files.sort((a, b) => compareNaturally(a.name, b.name));
    final names = <String>[];
    for (final (i, file) in files.indexed) {
      final name = _pageName(i, file.name);
      final output = zip.OutputFileStream(p.join(to, name));
      try {
        file.writeContent(output);
      } finally {
        output.closeSync();
      }
      names.add(name);
    }
    return names;
  } finally {
    input.closeSync();
  }
}

Future<List<String>> _unpackRar(String from, String to) async {
  final source = _FileSource(File(from));
  try {
    final reader = await const RarFormat().createReader(
      source,
      const ArchiveReadOptions(),
    );
    _requireComic(reader.entries.where((e) => e.isFile).map((e) => e.path));
    final entries = reader.entries
        .where((e) => e.isFile && _isPage(e.path))
        .toList();
    final order = [...entries]
      ..sort((a, b) => compareNaturally(a.path, b.path));
    // solid archives unpack fastest in the order they were packed
    for (final entry in entries) {
      final output = File(
        p.join(to, _pageName(order.indexOf(entry), entry.path)),
      ).openWrite();
      try {
        await output.addStream(reader.openRead(entry));
      } finally {
        await output.close();
      }
    }
    return [for (final (i, e) in order.indexed) _pageName(i, e.path)];
  } on EncryptedArchiveException {
    throw const UnreadableBook('it is locked with a password');
  } on UnsupportedFeatureException {
    throw const UnreadableBook(
      'this kind of RAR file is not supported. Convert it to CBZ',
    );
  } finally {
    await source.close();
  }
}

class _FileSource implements ByteSource {
  _FileSource(File file) : _file = file.openSync(), length = file.lengthSync();

  final RandomAccessFile _file;

  @override
  final int length;

  @override
  String? get name => null;

  @override
  Future<Uint8List> read(int offset, int length) async {
    if (offset < 0 || length < 0 || offset + length > this.length) {
      throw UnexpectedEofException('Read past the end of the file');
    }
    _file.setPositionSync(offset);
    return _file.readSync(length);
  }

  @override
  Future<void> close() => _file.close();
}

Future<ui.Size?> _pictureSize(File file) async {
  ui.ImmutableBuffer? buffer;
  ui.ImageDescriptor? picture;
  try {
    buffer = await ui.ImmutableBuffer.fromFilePath(file.path);
    picture = await ui.ImageDescriptor.encoded(buffer);
    return ui.Size(picture.width.toDouble(), picture.height.toDouble());
  } on Object {
    // a damaged page stays in the book, shown as unreadable
    return null;
  } finally {
    picture?.dispose();
    buffer?.dispose();
  }
}

class ComicBook extends OpenBook {
  ComicBook._(this._folder, this._pages);

  static Future<ComicBook> openFolder(Directory folder) async {
    final index = File(p.join(folder.path, _index));
    final rows = jsonDecode(await index.readAsString()) as List<Object?>;
    return ComicBook._(folder, [
      for (final row in rows.cast<List<Object?>>())
        (
          name: row[0]! as String,
          width: (row[1]! as num).toDouble(),
          height: (row[2]! as num).toDouble(),
        ),
    ]);
  }

  final Directory _folder;
  final List<({String name, double width, double height})> _pages;

  @override
  int get pageCount => _pages.length;

  /// The first page that can be shown, used as the cover.
  int get coverPage => _pages.indexWhere((page) => page.width > 0) + 1;

  @override
  double aspectRatio(int number) {
    final page = _pages[number - 1];
    return page.width > 0 && page.height > 0 ? page.width / page.height : 2 / 3;
  }

  @override
  Future<ui.Image?> render(int number, int width) async {
    final page = _pages[number - 1];
    if (page.width == 0) return null;
    final buffer = await ui.ImmutableBuffer.fromFilePath(
      p.join(_folder.path, page.name),
    );
    // never larger than the original: that costs memory and adds no detail
    final codec = await ui.instantiateImageCodecFromBuffer(
      buffer,
      targetWidth: width < page.width ? width : null,
    );
    try {
      return (await codec.getNextFrame()).image;
    } finally {
      codec.dispose();
    }
  }
}
