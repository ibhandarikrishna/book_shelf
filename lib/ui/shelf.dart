import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../audio/narrator.dart';
import '../data/library.dart';
import '../data/store.dart';
import 'dialogs.dart';
import 'reader.dart';

class ShelfScreen extends StatefulWidget {
  const ShelfScreen({super.key, required this.library, required this.narrator});

  final Library library;
  final Narrator narrator;

  @override
  State<ShelfScreen> createState() => _ShelfScreenState();
}

class _ShelfScreenState extends State<ShelfScreen> {
  Library get _library => widget.library;
  List<Book>? _books;
  ShelfSort _sort = ShelfSort.recent;
  String _search = '';
  bool _searching = false;
  String? _busy;

  @override
  void initState() {
    super.initState();
    _library.store.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    _library.store.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final search = _search, sort = _sort;
    final books = await _library.store.books(sort: sort, search: search);
    if (mounted && search == _search && sort == _sort) {
      setState(() => _books = books);
    }
  }

  void _say(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<String?> _password(String name) async => mounted
      ? askText(
          context,
          title: 'Password for "$name"',
          action: 'Open',
          secret: true,
        )
      : null;

  Future<void> _add() async {
    final List<PlatformFile> files;
    try {
      files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf'],
      );
    } on Exception {
      if (mounted) _say('The file picker could not be opened.');
      return;
    }
    final failed = <String>[];
    for (final (i, file) in files.indexed) {
      final path = file.path;
      if (path == null) {
        failed.add(file.name);
        continue;
      }
      if (!mounted) return;
      setState(() => _busy = 'Adding ${i + 1} of ${files.length}');
      try {
        await _library.import(path, file.name, () => _password(file.name));
      } on Exception {
        failed.add(file.name);
      }
    }
    if (!mounted) return;
    setState(() => _busy = null);
    if (failed.isNotEmpty) _say('Could not add: ${failed.join(', ')}');
  }

  Future<void> _open(Book book) async {
    if (_busy != null) return;
    setState(() => _busy = 'Opening');
    try {
      final open = await _library.open(book, () => _password(book.title));
      await _library.store.markOpened(book.id);
      if (!mounted) {
        await open.close();
        return;
      }
      setState(() => _busy = null);
      await Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => ReaderScreen(
            library: _library,
            narrator: widget.narrator,
            book: book,
            open: open,
          ),
        ),
      );
    } on PdfPasswordException {
      if (mounted) _say('The book was not opened. Check the password.');
    } on Exception {
      if (mounted) _say('This book could not be opened.');
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _menu(Book book) async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(title: Text(book.title, maxLines: 2)),
            ListTile(
              leading: const Icon(Icons.edit),
              title: const Text('Rename'),
              onTap: () => Navigator.pop(context, 'rename'),
            ),
            ListTile(
              leading: const Icon(Icons.delete),
              title: const Text('Remove from shelf'),
              onTap: () => Navigator.pop(context, 'delete'),
            ),
          ],
        ),
      ),
    );
    if (!mounted) return;
    if (choice == 'rename') {
      final title = await askText(
        context,
        title: 'Rename book',
        initial: book.title,
      );
      if (title != null) await _library.store.rename(book.id, title);
    } else if (choice == 'delete' &&
        await confirmDelete(
          context,
          'Remove "${book.title}"?',
          'Its notes and bookmarks are deleted too. '
              'Your original PDF file is not touched.',
        )) {
      await _library.delete(book);
    }
  }

  @override
  Widget build(BuildContext context) {
    final books = _books;
    return Scaffold(
      appBar: AppBar(
        title: _searching
            ? TextField(
                autofocus: true,
                decoration: const InputDecoration(
                  hintText: 'Search titles',
                  border: InputBorder.none,
                ),
                onChanged: (v) {
                  _search = v.trim();
                  _load();
                },
              )
            : const Text('Book Shelf'),
        actions: [
          IconButton(
            tooltip: _searching ? 'Close search' : 'Search',
            icon: Icon(_searching ? Icons.close : Icons.search),
            onPressed: () {
              setState(() => _searching = !_searching);
              _search = '';
              _load();
            },
          ),
          PopupMenuButton<ShelfSort>(
            tooltip: 'Sort',
            icon: const Icon(Icons.sort),
            initialValue: _sort,
            onSelected: (v) {
              _sort = v;
              _load();
            },
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: ShelfSort.recent,
                child: Text('Recently read'),
              ),
              PopupMenuItem(value: ShelfSort.title, child: Text('Title')),
              PopupMenuItem(value: ShelfSort.added, child: Text('Date added')),
            ],
          ),
        ],
        bottom: _busy == null
            ? null
            : PreferredSize(
                preferredSize: const Size.fromHeight(28),
                child: Column(
                  children: [Text(_busy!), const LinearProgressIndicator()],
                ),
              ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _busy == null ? _add : null,
        icon: const Icon(Icons.add),
        label: const Text('Add books'),
      ),
      body: switch (books) {
        null => const SizedBox.shrink(),
        [] => Center(
          child: Text(
            _search.isEmpty
                ? 'Your shelf is empty.\nTap "Add books" to choose a PDF.'
                : 'No book matches "$_search".',
            textAlign: TextAlign.center,
          ),
        ),
        _ => LayoutBuilder(
          builder: (context, size) {
            final perRow = (size.maxWidth / 130).floor().clamp(2, 10);
            return ListView.builder(
              padding: const EdgeInsets.only(top: 16, bottom: 96),
              itemCount: (books.length / perRow).ceil(),
              itemBuilder: (_, row) => _ShelfRow(
                perRow: perRow,
                books: books.skip(row * perRow).take(perRow).toList(),
                library: _library,
                onOpen: _open,
                onMenu: _menu,
              ),
            );
          },
        ),
      },
    );
  }
}

class _ShelfRow extends StatelessWidget {
  const _ShelfRow({
    required this.perRow,
    required this.books,
    required this.library,
    required this.onOpen,
    required this.onMenu,
  });

  final int perRow;
  final List<Book> books;
  final Library library;
  final void Function(Book) onOpen;
  final void Function(Book) onMenu;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (var i = 0; i < perRow; i++)
              Expanded(
                child: i < books.length
                    ? _Cover(
                        book: books[i],
                        file: library.coverOf(books[i]),
                        onOpen: onOpen,
                        onMenu: onMenu,
                      )
                    : const SizedBox.shrink(),
              ),
          ],
        ),
      ),
      // the wooden plank
      Container(
        height: 14,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFB98350), Color(0xFF6E4420)],
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black38,
              blurRadius: 6,
              offset: Offset(0, 4),
            ),
          ],
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 20),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < perRow; i++)
              Expanded(
                child: i < books.length
                    ? ExcludeSemantics(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: Text(
                            books[i].title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
          ],
        ),
      ),
    ],
  );
}

class _Cover extends StatelessWidget {
  const _Cover({
    required this.book,
    required this.file,
    required this.onOpen,
    required this.onMenu,
  });

  final Book book;
  final File file;
  final void Function(Book) onOpen;
  final void Function(Book) onMenu;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: '${book.title}, ${(book.progress * 100).round()} percent read',
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Material(
        elevation: 5,
        color: Colors.white,
        borderRadius: const BorderRadius.horizontal(right: Radius.circular(4)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => onOpen(book),
          onLongPress: () => onMenu(book),
          child: Column(
            children: [
              AspectRatio(
                aspectRatio: 0.7,
                child: Image.file(
                  file,
                  fit: BoxFit.cover,
                  alignment: Alignment.topCenter,
                  cacheWidth: 480,
                  excludeFromSemantics: true,
                  errorBuilder: (_, _, _) =>
                      const Icon(Icons.menu_book, color: Colors.brown),
                ),
              ),
              ExcludeSemantics(
                child: LinearProgressIndicator(
                  value: book.progress,
                  minHeight: 4,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
