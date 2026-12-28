import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:archive/archive_io.dart';
import 'package:path/path.dart' as p;

import 'library.dart';
import 'store.dart';

/// The file is not a backup made by this app.
class InvalidBackup implements Exception {}

const _index = 'library.json';
const _files = 'files';
const _version = 1;

/// Writes every book, with its notes, bookmarks, chapters and reading
/// position, into one ZIP file.
Future<void> writeBackup(Library library, File target) async {
  final index = jsonEncode({
    'version': _version,
    ...await library.store.dump(),
  });
  final folder = library.folder.path;
  final books = [
    for (final book in await library.store.books()) ...[book.file, book.cover],
  ];
  final path = target.path;
  await Isolate.run(() async {
    final zip = ZipFileEncoder()..create(path, level: ZipFileEncoder.store);
    zip.addArchiveFile(ArchiveFile.string(_index, index));
    for (final name in books) {
      final full = p.join(folder, name);
      if (FileSystemEntity.isDirectorySync(full)) {
        for (final page in Directory(full).listSync().whereType<File>()) {
          await zip.addFile(page, '$_files/$name/${p.basename(page.path)}');
        }
      } else if (FileSystemEntity.isFileSync(full)) {
        await zip.addFile(File(full), '$_files/$name');
      }
    }
    await zip.close();
  });
}

typedef _Rows = List<Map<String, Object?>>;

/// Adds back whatever the backup has and the shelf does not. Nothing on the
/// shelf is changed or removed. Returns how many books were added.
Future<int> restoreBackup(Library library, File source) async {
  final work = Directory(p.join(library.folder.path, 'restore'));
  if (await work.exists()) await work.delete(recursive: true);
  await work.create(recursive: true);
  try {
    final from = source.path, to = work.path;
    await Isolate.run(() => _unpack(from, to));
    final Map<String, _Rows> data;
    try {
      final json = jsonDecode(
        await File(p.join(to, _index)).readAsString(),
      ) as Map<String, Object?>;
      if (json['version'] != _version) throw InvalidBackup();
      data = {
        for (final table in [
          'folders',
          'books',
          'bookmarks',
          'notes',
          'chapters',
        ])
          table: (json[table]! as List<Object?>).cast<Map<String, Object?>>(),
      };
    } on InvalidBackup {
      rethrow;
    } on Object {
      throw InvalidBackup();
    }
    return await _merge(library, data, p.join(to, _files));
  } finally {
    await work.delete(recursive: true);
  }
}

Future<int> _merge(
  Library library,
  Map<String, _Rows> data,
  String files,
) async {
  final store = library.store;
  final folders = {
    for (final f in data['folders']!) f['id']: f['name'] as String?,
  };
  final present = await store.books();
  var added = 0;
  // books go to the end of their shelf, so they are added in their old order
  num place(Map<String, Object?> row) => switch (row['position']) {
    final num position => position,
    _ => 0, // made by an older version
  };
  final places = {for (final f in data['folders']!) f['id']: place(f)};
  final books = data['books']!.indexed.toList()
    ..sort((a, b) {
      final shelf = (places[a.$2['folder_id']] ?? 0).compareTo(
        places[b.$2['folder_id']] ?? 0,
      );
      if (shelf != 0) return shelf;
      final book = place(a.$2).compareTo(place(b.$2));
      return book != 0 ? book : a.$1.compareTo(b.$1);
    });
  for (final (_, row) in books) {
    final file = row['file'], cover = row['cover'];
    if (file is! String || cover is! String) throw InvalidBackup();
    final digest = row['digest'];
    final same = present
        .where((b) => b.file == file || (digest != null && b.digest == digest))
        .firstOrNull;
    if (same == null) {
      final from = p.join(files, p.basename(file));
      final to = p.join(library.folder.path, p.basename(file));
      if (await FileSystemEntity.isDirectory(from)) {
        await Directory(from).rename(to);
      } else if (await FileSystemEntity.isFile(from)) {
        await File(from).rename(to);
      } else {
        continue; // its file was already missing when the backup was made
      }
      final picture = File(p.join(files, p.basename(cover)));
      if (await picture.exists()) {
        await picture.rename(p.join(library.folder.path, p.basename(cover)));
      }
      added++;
    }
    final folder = folders[row['folder_id']];
    await store.restoreBook(
      {...row, 'file': p.basename(file), 'cover': p.basename(cover)},
      {
        for (final table in ['bookmarks', 'notes', 'chapters'])
          table: [
            for (final part in data[table]!)
              if (part['book_id'] == row['id']) part,
          ],
      },
      folderId: same != null || folder == null || folder.trim().isEmpty
          ? Store.unsorted
          : await store.createFolder(folder),
      into: same?.id,
    );
  }
  return added;
}

/// Only names this app writes are unpacked, so a crafted file cannot place
/// anything outside the work folder.
final _safeName = RegExp(
  '^($_index|$_files(/[A-Za-z0-9][A-Za-z0-9.]*){1,2})\$',
);

void _unpack(String from, String to) {
  final input = InputFileStream(from);
  try {
    final archive = ZipDecoder().decodeStream(input);
    for (final file in archive.files) {
      if (!file.isFile || file.isSymbolicLink) continue;
      if (!_safeName.hasMatch(file.name)) continue;
      final target = File(p.joinAll([to, ...file.name.split('/')]));
      target.parent.createSync(recursive: true);
      final output = OutputFileStream(target.path);
      try {
        file.writeContent(output);
      } finally {
        output.closeSync();
      }
    }
  } finally {
    input.closeSync();
  }
}
