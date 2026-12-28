import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';

import '../pdf/chapters.dart';

enum BookKind { pdf, comic }

/// How the pages of a book follow each other.
enum ReadingDirection {
  ltr('Left to right'),
  rtl('Right to left'),
  vertical('Scroll down');

  const ReadingDirection(this.label);
  final String label;
}

/// A category already has this name.
class FolderNameTaken implements Exception {}

class Book {
  Book(Map<String, Object?> r)
    : id = r['id']! as int,
      title = r['title']! as String,
      file = r['file']! as String,
      cover = r['cover']! as String,
      pages = r['pages']! as int,
      lastPage = r['last_page']! as int,
      audioPage = r['audio_page']! as int,
      audioSentence = r['audio_sentence']! as int,
      speed = (r['speed']! as num).toDouble(),
      added = r['added']! as int,
      opened = r['opened'] as int?,
      folderId = r['folder_id']! as int,
      kind = BookKind.values.asNameMap()[r['kind']] ?? BookKind.pdf,
      direction =
          ReadingDirection.values.asNameMap()[r['direction']] ??
          ReadingDirection.ltr,
      digest = r['digest'] as String?;

  final int id;
  final String title;

  /// Names inside the app's books folder. A comic's [file] is a folder of
  /// pictures. Full paths are not stored
  /// because the folder can move when the app is updated.
  final String file;
  final String cover;
  final int pages;
  final int lastPage;
  final int audioPage;
  final int audioSentence;
  final double speed;
  final int added;
  final int? opened;
  final int folderId;
  final BookKind kind;
  final ReadingDirection direction;

  /// SHA-256 of the imported file. Null for books added by older versions.
  final String? digest;

  double get progress =>
      opened == null ? 0 : (pages <= 1 ? 1 : (lastPage - 1) / (pages - 1));
}

class ShelfFolder {
  const ShelfFolder({required this.id, required this.name});

  ShelfFolder.fromRow(Map<String, Object?> row)
    : id = row['id']! as int,
      name = row['name']! as String;

  final int id;
  final String name;
}

class Note {
  Note(Map<String, Object?> r)
    : id = r['id']! as int,
      page = r['page']! as int,
      text = r['text']! as String,
      edited = r['edited']! as int;

  final int id;
  final int page;
  final String text;
  final int edited;
}

class Chapter {
  Chapter(Map<String, Object?> r)
    : id = r['id']! as int,
      title = r['title']! as String,
      page = r['page']! as int,
      level = r['level']! as int,
      source = ChapterSource.values.byName(r['source']! as String);

  final int id;
  final String title;
  final int page;
  final int level;
  final ChapterSource source;
}

enum ShelfSort {
  recent('Recently read'),
  title('Title'),
  added('Date added'),
  manual('My order');

  const ShelfSort(this.label);
  final String label;
}

/// All saved data. Listeners are told whenever something they may show changes.
class Store extends ChangeNotifier {
  Store(this._db);

  final Database _db;

  static Future<Store> open(String path, {DatabaseFactory? factory}) async {
    final db = await (factory ?? databaseFactory).openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 4,
        onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
        onCreate: (db, _) async {
          const owner =
              'book_id INTEGER NOT NULL REFERENCES books(id) ON DELETE CASCADE';
          await db.execute(
            'CREATE TABLE folders(id INTEGER PRIMARY KEY, name TEXT NOT NULL, '
            'added INTEGER NOT NULL, position INTEGER NOT NULL DEFAULT 0)',
          );
          await db.insert('folders', {
            'id': 1,
            'name': 'Unsorted',
            'added': DateTime.now().millisecondsSinceEpoch,
          });
          for (final sql in [
            'CREATE TABLE books(id INTEGER PRIMARY KEY, title TEXT NOT NULL, '
                'file TEXT NOT NULL, cover TEXT NOT NULL, '
                'folder_id INTEGER NOT NULL DEFAULT 1, '
                'pages INTEGER NOT NULL, last_page INTEGER NOT NULL DEFAULT 1, '
                'audio_page INTEGER NOT NULL DEFAULT 1, '
                'audio_sentence INTEGER NOT NULL DEFAULT 0, '
                'speed REAL NOT NULL DEFAULT 1, added INTEGER NOT NULL, '
                'opened INTEGER, '
                "kind TEXT NOT NULL DEFAULT 'pdf', "
                "direction TEXT NOT NULL DEFAULT 'ltr', digest TEXT, "
                'position INTEGER NOT NULL DEFAULT 0)',
            'CREATE TABLE bookmarks(id INTEGER PRIMARY KEY, $owner, '
                'page INTEGER NOT NULL, created INTEGER NOT NULL, '
                'UNIQUE(book_id, page))',
            'CREATE TABLE notes(id INTEGER PRIMARY KEY, $owner, '
                'page INTEGER NOT NULL, text TEXT NOT NULL, '
                'created INTEGER NOT NULL, edited INTEGER NOT NULL)',
            'CREATE INDEX notes_book ON notes(book_id, page)',
            'CREATE TABLE chapters(id INTEGER PRIMARY KEY, $owner, '
                'title TEXT NOT NULL, page INTEGER NOT NULL, '
                'level INTEGER NOT NULL, source TEXT NOT NULL)',
            'CREATE INDEX chapters_book ON chapters(book_id, page)',
            'CREATE TABLE settings(key TEXT PRIMARY KEY, value TEXT NOT NULL)',
          ]) {
            await db.execute(sql);
          }
        },
        onUpgrade: (db, oldVersion, _) async {
          if (oldVersion < 2) {
            await db.execute(
              'CREATE TABLE folders(id INTEGER PRIMARY KEY, name TEXT NOT NULL, '
              'added INTEGER NOT NULL)',
            );
            await db.insert('folders', {
              'id': 1,
              'name': 'Unsorted',
              'added': DateTime.now().millisecondsSinceEpoch,
            });
            await db.execute(
              'ALTER TABLE books ADD COLUMN folder_id INTEGER NOT NULL DEFAULT 1',
            );
          }
          if (oldVersion < 3) {
            for (final column in [
              "kind TEXT NOT NULL DEFAULT 'pdf'",
              "direction TEXT NOT NULL DEFAULT 'ltr'",
              'digest TEXT',
            ]) {
              await db.execute('ALTER TABLE books ADD COLUMN $column');
            }
          }
          if (oldVersion < 4) {
            // the reader's own order starts as the order they see today
            for (final (table, order) in [
              ('folders', 'id'),
              ('books', _orderOf(ShelfSort.recent)),
            ]) {
              await db.execute(
                'ALTER TABLE $table ADD COLUMN position INTEGER NOT NULL '
                'DEFAULT 0',
              );
              final rows = await db.query(
                table,
                columns: ['id'],
                orderBy: order,
              );
              await _number(db, table, [
                for (final row in rows) row['id']! as int,
              ]);
            }
          }
        },
      ),
    );
    return Store(db);
  }

  Future<void> close() => _db.close();

  int get _now => DateTime.now().millisecondsSinceEpoch;

  /// Categories in the reader's own order.
  Future<List<ShelfFolder>> folders() async => [
    for (final row in await _db.query('folders', orderBy: 'position, id'))
      ShelfFolder.fromRow(row),
  ];

  static Future<void> _number(
    DatabaseExecutor db,
    String table,
    List<int> ids,
  ) async {
    final batch = db.batch();
    for (final (i, id) in ids.indexed) {
      batch.update(
        table,
        {'position': i + 1},
        where: 'id = ?',
        whereArgs: [id],
      );
    }
    await batch.commit(noResult: true);
  }

  /// The place after everything in [table].
  static Future<int> _last(DatabaseExecutor db, String table) async =>
      ((await db.rawQuery(
            'SELECT COALESCE(MAX(position), 0) AS last FROM $table',
          )).single['last']!
          as int) +
      1;

  /// Saves the order of all categories.
  Future<void> arrangeFolders(List<int> ids) async {
    await _db.transaction((t) => _number(t, 'folders', ids));
    notifyListeners();
  }

  /// Saves the order of all books in one category, and shows it.
  Future<void> arrangeBooks(List<int> ids) async {
    await _db.transaction((t) => _number(t, 'books', ids));
    await saveSort(ShelfSort.manual);
  }

  static const _sortSetting = 'shelf_sort';

  Future<ShelfSort> sort() async =>
      ShelfSort.values.asNameMap()[await setting(_sortSetting)] ??
      ShelfSort.recent;

  Future<void> saveSort(ShelfSort sort) async {
    await saveSetting(_sortSetting, sort.name);
    notifyListeners();
  }

  Future<int?> _folderNamed(String name) async =>
      (await _db.query(
            'folders',
            columns: ['id'],
            where: 'lower(name) = lower(?)',
            whereArgs: [name],
            limit: 1,
          )).firstOrNull?['id']
          as int?;

  Future<int> createFolder(String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) throw ArgumentError.value(name, 'name');
    final existing = await _folderNamed(trimmed);
    if (existing != null) return existing;
    final id = await _db.transaction(
      (t) async => t.insert('folders', {
        'name': trimmed,
        'added': _now,
        'position': await _last(t, 'folders'),
      }),
    );
    notifyListeners();
    return id;
  }

  Future<void> renameFolder(int id, String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) throw ArgumentError.value(name, 'name');
    if ((await _folderNamed(trimmed) ?? id) != id) throw FolderNameTaken();
    await _db.update(
      'folders',
      {'name': trimmed},
      where: 'id = ?',
      whereArgs: [id],
    );
    notifyListeners();
  }

  /// The category every book can fall back to. It cannot be removed.
  static const unsorted = 1;

  /// Removes a category. Its books move to the end of [unsorted].
  Future<void> deleteFolder(int id) async {
    if (id == unsorted) throw ArgumentError.value(id, 'id');
    await _db.transaction((t) async {
      await t.rawUpdate(
        'UPDATE books SET folder_id = ?, position = position + ? '
        'WHERE folder_id = ?',
        [unsorted, await _last(t, 'books'), id],
      );
      await t.delete('folders', where: 'id = ?', whereArgs: [id]);
    });
    notifyListeners();
  }

  /// Puts a book at the end of another category.
  Future<void> moveBook(int bookId, int folderId) async {
    await _db.transaction(
      (t) async => t.update(
        'books',
        {'folder_id': folderId, 'position': await _last(t, 'books')},
        where: 'id = ? AND folder_id != ?',
        whereArgs: [bookId, folderId],
      ),
    );
    notifyListeners();
  }

  // ---------------------------------------------------------------- books

  static String _orderOf(ShelfSort sort) => switch (sort) {
    ShelfSort.recent => 'COALESCE(opened, added) DESC, id DESC',
    ShelfSort.title => 'title COLLATE NOCASE',
    ShelfSort.added => 'added DESC, id DESC',
    ShelfSort.manual => 'position, id',
  };

  Future<List<Book>> books({
    ShelfSort sort = ShelfSort.recent,
    String search = '',
  }) async {
    final rows = await _db.query(
      'books',
      where: 'instr(lower(title), lower(?)) > 0',
      whereArgs: [search],
      orderBy: _orderOf(sort),
    );
    return rows.map(Book.new).toList();
  }

  Future<Book> book(int id) async =>
      Book((await _db.query('books', where: 'id = ?', whereArgs: [id])).single);

  Future<int> addBook({
    required String title,
    required String file,
    required String cover,
    required int pages,
    required List<FoundChapter> chapters,
    int folderId = unsorted,
    BookKind kind = BookKind.pdf,
    String? digest,
  }) async {
    final id = await _db.transaction((t) async {
      final id = await t.insert('books', {
        'title': title,
        'file': file,
        'cover': cover,
        'folder_id': folderId,
        'pages': pages,
        'added': _now,
        'kind': kind.name,
        'digest': digest,
        'position': await _last(t, 'books'),
      });
      await _insertChapters(t, id, chapters);
      return id;
    });
    notifyListeners();
    return id;
  }

  Future<void> _updateBook(
    int id,
    Map<String, Object?> values, {
    bool notify = true,
  }) async {
    await _db.update('books', values, where: 'id = ?', whereArgs: [id]);
    if (notify) notifyListeners();
  }

  Future<void> rename(int id, String title) =>
      _updateBook(id, {'title': title});

  Future<void> saveCover(int id, String cover) =>
      _updateBook(id, {'cover': cover});

  Future<void> markOpened(int id) => _updateBook(id, {'opened': _now});

  Future<void> savePage(int id, int page) =>
      _updateBook(id, {'last_page': page});

  Future<void> saveDirection(int id, ReadingDirection direction) =>
      _updateBook(id, {'direction': direction.name});

  Future<void> saveDigest(int id, String digest) =>
      _updateBook(id, {'digest': digest}, notify: false);

  Future<void> saveSpeed(int id, double speed) =>
      _updateBook(id, {'speed': speed}, notify: false);

  Future<void> saveAudio(int id, int page, int sentence) => _updateBook(id, {
    'audio_page': page,
    'audio_sentence': sentence,
  }, notify: false);

  Future<void> deleteBook(int id) async {
    await _db.delete('books', where: 'id = ?', whereArgs: [id]);
    notifyListeners();
  }

  // ------------------------------------------------------------ bookmarks

  Future<List<int>> bookmarks(int book) async => [
    for (final r in await _db.query(
      'bookmarks',
      where: 'book_id = ?',
      whereArgs: [book],
      orderBy: 'page',
    ))
      r['page']! as int,
  ];

  Future<void> toggleBookmark(int book, int page) async {
    final removed = await _db.delete(
      'bookmarks',
      where: 'book_id = ? AND page = ?',
      whereArgs: [book, page],
    );
    if (removed == 0) {
      await _db.insert('bookmarks', {
        'book_id': book,
        'page': page,
        'created': _now,
      });
    }
    notifyListeners();
  }

  // ---------------------------------------------------------------- notes

  Future<List<Note>> notes(int book) async => [
    for (final r in await _db.query(
      'notes',
      where: 'book_id = ?',
      whereArgs: [book],
      orderBy: 'page, created',
    ))
      Note(r),
  ];

  Future<void> saveNote(int book, int page, String text, {int? id}) async {
    if (id == null) {
      await _db.insert('notes', {
        'book_id': book,
        'page': page,
        'text': text,
        'created': _now,
        'edited': _now,
      });
    } else {
      await _db.update(
        'notes',
        {'text': text, 'edited': _now},
        where: 'id = ?',
        whereArgs: [id],
      );
    }
    notifyListeners();
  }

  Future<void> deleteNote(int id) async {
    await _db.delete('notes', where: 'id = ?', whereArgs: [id]);
    notifyListeners();
  }

  // ------------------------------------------------------------- chapters

  Future<List<Chapter>> chapters(int book) async => [
    for (final r in await _db.query(
      'chapters',
      where: 'book_id = ?',
      whereArgs: [book],
      orderBy: 'page, id',
    ))
      Chapter(r),
  ];

  Future<void> _insertChapters(
    DatabaseExecutor db,
    int book,
    List<FoundChapter> found,
  ) async {
    final batch = db.batch();
    for (final c in found) {
      batch.insert('chapters', {
        'book_id': book,
        'title': c.title,
        'page': c.page,
        'level': c.level,
        'source': c.source.name,
      });
    }
    await batch.commit(noResult: true);
  }

  Future<void> saveChapter(int book, String title, int page, {int? id}) async {
    final values = {
      'title': title,
      'page': page,
      'source': ChapterSource.manual.name,
    };
    if (id == null) {
      await _db.insert('chapters', {'book_id': book, 'level': 0, ...values});
    } else {
      await _db.update('chapters', values, where: 'id = ?', whereArgs: [id]);
    }
    notifyListeners();
  }

  Future<void> deleteChapter(int id) async {
    await _db.delete('chapters', where: 'id = ?', whereArgs: [id]);
    notifyListeners();
  }

  // ------------------------------------------------------------- settings

  Future<String?> setting(String key) async {
    final rows = await _db.query(
      'settings',
      where: 'key = ?',
      whereArgs: [key],
    );
    return rows.isEmpty ? null : rows.single['value']! as String;
  }

  Future<void> saveSetting(String key, String value) => _db.insert('settings', {
    'key': key,
    'value': value,
  }, conflictAlgorithm: ConflictAlgorithm.replace);

  Future<void> clearSetting(String key) =>
      _db.delete('settings', where: 'key = ?', whereArgs: [key]);

  // --------------------------------------------------------------- backup

  static const _bookParts = ['bookmarks', 'notes', 'chapters'];

  /// All rows a backup keeps. Settings stay out: they hold the app lock.
  Future<Map<String, List<Map<String, Object?>>>> dump() async => {
    for (final table in ['folders', 'books', ..._bookParts])
      table: await _db.query(table),
  };

  /// Adds one book from [dump] data, or, when [into] is a book already on the
  /// shelf, only the bookmarks and notes that book does not have yet.
  Future<void> restoreBook(
    Map<String, Object?> book,
    Map<String, List<Map<String, Object?>>> parts, {
    required int folderId,
    int? into,
  }) async {
    await _db.transaction((t) async {
      final id =
          into ??
          await t.insert('books', {
            for (final MapEntry(:key, :value) in book.entries)
              if (_bookColumns.contains(key)) key: value,
            'folder_id': folderId,
            'position': await _last(t, 'books'),
          });
      for (final table in into == null ? _bookParts : _bookParts.take(2)) {
        for (final row in parts[table] ?? const <Map<String, Object?>>[]) {
          if (into != null && table == 'notes') {
            final same = await t.query(
              'notes',
              columns: ['id'],
              where: 'book_id = ? AND page = ? AND text = ?',
              whereArgs: [id, row['page'], row['text']],
              limit: 1,
            );
            if (same.isNotEmpty) continue;
          }
          await t.insert(table, {
            for (final column in _partColumns[table]!) column: row[column],
            'book_id': id,
          }, conflictAlgorithm: ConflictAlgorithm.ignore);
        }
      }
    });
    notifyListeners();
  }

  static const _bookColumns = {
    'title',
    'file',
    'cover',
    'pages',
    'last_page',
    'audio_page',
    'audio_sentence',
    'speed',
    'added',
    'opened',
    'kind',
    'direction',
    'digest',
  };
  static const _partColumns = {
    'bookmarks': ['page', 'created'],
    'notes': ['page', 'text', 'created', 'edited'],
    'chapters': ['title', 'page', 'level', 'source'],
  };
}
