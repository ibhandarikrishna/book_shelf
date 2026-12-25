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
  List<ShelfFolder>? _folders;
  ShelfSort _sort = ShelfSort.recent;
  String _search = '';
  final _searchController = TextEditingController();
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
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final search = _search, sort = _sort;
    final books = await _library.store.books(sort: sort, search: search);
    final folders = await _library.store.folders();
    if (mounted && search == _search && sort == _sort) {
      setState(() {
        _books = books;
        _folders = folders;
      });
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
    if (files.isEmpty || !mounted) return;
    final folderId = await _chooseFolder();
    if (folderId == null || !mounted) return;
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
        await _library.import(
          path,
          file.name,
          () => _password(file.name),
          folderId: folderId,
        );
      } on Exception {
        failed.add(file.name);
      }
    }
    if (!mounted) return;
    setState(() => _busy = null);
    if (failed.isNotEmpty) _say('Could not add: ${failed.join(', ')}');
  }

  Future<int?> _chooseFolder({String? title}) async {
    final folders = _folders ?? await _library.store.folders();
    if (!mounted) return null;
    final selected = await showModalBottomSheet<int>(
      context: context,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            if (title != null)
              ListTile(
                title: Text(title),
                titleTextStyle: Theme.of(context).textTheme.titleMedium,
              ),
            for (final folder in folders)
              ListTile(
                leading: const Icon(Icons.folder_outlined),
                title: Text(folder.name),
                onTap: () => Navigator.pop(context, folder.id),
              ),
            ListTile(
              leading: const Icon(Icons.create_new_folder_outlined),
              title: const Text('Create a folder'),
              onTap: () => Navigator.pop(context, -1),
            ),
          ],
        ),
      ),
    );
    if (!mounted || selected == null) return null;
    if (selected != -1) return selected;
    final name = await askText(
      context,
      title: 'Create a shelf category',
      action: 'Create',
    );
    if (name == null || !mounted) return null;
    try {
      return await _library.store.createFolder(name);
    } on Exception {
      if (mounted) _say('The folder could not be created.');
      return null;
    }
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
              leading: const Icon(Icons.drive_file_move_outline),
              title: const Text('Move to folder'),
              onTap: () => Navigator.pop(context, 'move'),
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
    } else if (choice == 'move') {
      final folderId = await _chooseFolder(title: 'Move book to');
      if (folderId != null) await _library.store.moveBook(book.id, folderId);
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
    final folders = _folders;
    return Scaffold(
      floatingActionButton: books?.isNotEmpty == true || _search.isNotEmpty
          ? FloatingActionButton.extended(
              onPressed: _busy == null ? _add : null,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Add PDFs'),
            )
          : null,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1120),
            child: CustomScrollView(
              slivers: [
                SliverToBoxAdapter(child: _header()),
                SliverToBoxAdapter(child: _searchField()),
                if (_busy case final busy?)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(24, 4, 24, 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            busy,
                            style: Theme.of(context).textTheme.labelLarge,
                          ),
                          const SizedBox(height: 8),
                          const LinearProgressIndicator(),
                        ],
                      ),
                    ),
                  ),
                if (books == null || folders == null)
                  const SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (books.isEmpty)
                  SliverToBoxAdapter(child: _emptyLibrary())
                else ...[
                  SliverToBoxAdapter(child: _sectionHeading(books.length)),
                  if (_search.isEmpty)
                    if (books.where((book) => book.opened != null).firstOrNull
                        case final recent?)
                      SliverToBoxAdapter(child: _continueReading(recent)),
                  for (final folder in folders)
                    if (books
                            .where((book) => book.folderId == folder.id)
                            .toList()
                        case final folderBooks when folderBooks.isNotEmpty)
                      ..._folderSlivers(folder, folderBooks),
                  const SliverToBoxAdapter(child: SizedBox(height: 88)),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _header() => Padding(
    padding: const EdgeInsets.fromLTRB(24, 20, 18, 8),
    child: Column(
      children: [
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: PopupMenuButton<ShelfSort>(
            tooltip: 'Sort books',
            initialValue: _sort,
            onSelected: (sort) {
              setState(() => _sort = sort);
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
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Icon(
                  Icons.tune_rounded,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Your reading nook',
                    style: Theme.of(context).textTheme.headlineMedium
                        ?.copyWith(fontSize: 32),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'A place for the books you love.',
                    maxLines: 2,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            ClipOval(
              child: Image.asset(
                'assets/book_shelf_icon.png',
                width: 92,
                height: 92,
                fit: BoxFit.cover,
                excludeFromSemantics: true,
              ),
            ),
          ],
        ),
      ],
    ),
  );

  Widget _searchField() => Padding(
    padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
    child: TextField(
      controller: _searchController,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: 'Search your books',
        prefixIcon: const Icon(Icons.search_rounded),
        suffixIcon: _search.isEmpty
            ? null
            : IconButton(
                tooltip: 'Clear search',
                icon: const Icon(Icons.close_rounded),
                onPressed: () {
                  _searchController.clear();
                  setState(() => _search = '');
                  _load();
                },
              ),
      ),
      onChanged: (value) {
        setState(() => _search = value.trim());
        _load();
      },
    ),
  );

  Widget _sectionHeading(int count) => Padding(
    padding: const EdgeInsets.fromLTRB(24, 8, 24, 8),
    child: Row(
      children: [
        Text('Your books', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(width: 8),
        Text(
          '$count',
          style: Theme.of(context).textTheme.labelLarge
              ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
      ],
    ),
  );

  List<Widget> _folderSlivers(ShelfFolder folder, List<Book> books) => [
    SliverToBoxAdapter(child: _folderHeading(folder, books.length)),
    SliverPadding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
      sliver: SliverLayoutBuilder(
        builder: (context, constraints) {
          final textScale = MediaQuery.textScalerOf(context).scale(1);
          final columns =
              (constraints.crossAxisExtent / (textScale > 1.3 ? 280 : 190))
                  .floor()
                  .clamp(1, 6);
          return SliverList.builder(
            itemCount: (books.length + columns - 1) ~/ columns,
            itemBuilder: (context, rowIndex) =>
                _bookshelfRow(books, rowIndex, columns, textScale),
          );
        },
      ),
    ),
  ];

  Widget _folderHeading(ShelfFolder folder, int count) {
    final accent = HSLColor.fromAHSL(
      1,
      (folder.id * 137.508) % 360,
      0.32,
      0.48,
    ).toColor();
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 18, 18, 8),
      child: Row(
        children: [
          Container(
            width: 4,
            height: 28,
            decoration: BoxDecoration(
              color: accent,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              folder.name,
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
          Text(
            '$count',
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          PopupMenuButton<String>(
            tooltip: 'Category options',
            onSelected: (choice) async {
              if (choice == 'rename') {
                final name = await askText(
                  context,
                  title: 'Rename category',
                  initial: folder.name,
                );
                if (name != null) {
                  await _library.store.renameFolder(folder.id, name);
                }
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'rename', child: Text('Rename category')),
            ],
          ),
        ],
      ),
    );
  }

  Widget _bookshelfRow(
    List<Book> books,
    int rowIndex,
    int columns,
    double textScale,
  ) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final rowBooks = books.skip(rowIndex * columns).take(columns).toList();
    return Container(
      margin: const EdgeInsets.only(bottom: 24),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? const [Color(0xFF40352B), Color(0xFF342A22)]
              : const [Color(0xFFF0E2CE), Color(0xFFE4CFB1)],
        ),
        border: Border.all(
          color: isDark ? const Color(0xFF5D4835) : const Color(0xFFD4B891),
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var index = 0; index < columns; index++)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: index < rowBooks.length
                          ? _BookCard(
                              book: rowBooks[index],
                              cover: _library.coverOf(rowBooks[index]),
                              textScale: textScale,
                              onOpen: _open,
                              onMenu: _menu,
                            )
                          : const SizedBox.shrink(),
                    ),
                  ),
              ],
            ),
          ),
          Container(
            height: 16,
            margin: const EdgeInsets.fromLTRB(6, 0, 6, 8),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: isDark
                    ? const [Color(0xFF8A6442), Color(0xFF5D402B)]
                    : const [Color(0xFFD2A875), Color(0xFFAD7B4F)],
              ),
              border: Border.all(
                color: isDark
                    ? const Color(0xFF513A28)
                    : const Color(0xFF9A6E46),
              ),
              borderRadius: BorderRadius.circular(7),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.12),
                  blurRadius: 5,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _emptyLibrary() => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            shape: BoxShape.circle,
          ),
          child: Padding(
            padding: const EdgeInsets.all(26),
            child: Icon(
              _search.isEmpty
                  ? Icons.auto_stories_rounded
                  : Icons.search_off_rounded,
              size: 44,
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          _search.isEmpty ? 'Your shelves are waiting' : 'No matching books',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 10),
        Text(
          _search.isEmpty
              ? 'Add PDFs to a folder and they’ll appear together on their own shelf.'
              : 'Try a different title or clear your search.',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyLarge
              ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
        if (_search.isEmpty) ...[
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: _add,
            icon: const Icon(Icons.add_rounded),
            label: const Text('Add PDFs to a shelf'),
          ),
        ] else ...[
          const SizedBox(height: 16),
          TextButton.icon(
            onPressed: () {
              _searchController.clear();
              setState(() => _search = '');
              _load();
            },
            icon: const Icon(Icons.close_rounded),
            label: const Text('Clear search'),
          ),
        ],
      ],
    ),
  );

  Widget _continueReading(Book book) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
    child: Material(
      color: const Color(0xFF263B33),
      borderRadius: BorderRadius.circular(24),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _open(book),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.file(
                  _library.coverOf(book),
                  width: 58,
                  height: 82,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => const SizedBox(
                    width: 58,
                    height: 82,
                    child: Icon(Icons.menu_book_rounded, color: Colors.white),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'PICK UP WHERE YOU LEFT OFF',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: const Color(0xFFE7B85F),
                        letterSpacing: 1.2,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 7),
                    Text(
                      book.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Page ${book.lastPage} of ${book.pages}',
                      style: Theme.of(context).textTheme.bodySmall
                          ?.copyWith(color: const Color(0xFFD1D8D0)),
                    ),
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: book.progress,
                        minHeight: 4,
                        backgroundColor: Colors.white24,
                        color: const Color(0xFFE7B85F),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Icon(
                Icons.arrow_forward_rounded,
                color: Colors.white.withValues(alpha: 0.9),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _BookCard extends StatelessWidget {
  const _BookCard({
    required this.book,
    required this.cover,
    required this.textScale,
    required this.onOpen,
    required this.onMenu,
  });

  final Book book;
  final File cover;
  final double textScale;
  final void Function(Book) onOpen;
  final void Function(Book) onMenu;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      button: true,
      label: '${book.title}, ${(book.progress * 100).round()} percent read',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: 0.70,
            child: Material(
              color: theme.colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(14),
              clipBehavior: Clip.antiAlias,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  InkWell(
                    onTap: () => onOpen(book),
                    onLongPress: () => onMenu(book),
                    child: Image.file(
                      cover,
                      fit: BoxFit.cover,
                      cacheWidth: 480,
                      excludeFromSemantics: true,
                      errorBuilder: (_, _, _) => Center(
                        child: Icon(
                          Icons.menu_book_rounded,
                          size: 38,
                          color: theme.colorScheme.primary,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 8,
                    right: 8,
                    child: Material(
                      color: Colors.black.withValues(alpha: 0.3),
                      shape: const CircleBorder(),
                      child: IconButton(
                        tooltip: 'Book options',
                        visualDensity: VisualDensity.compact,
                        iconSize: 20,
                        color: Colors.white,
                        onPressed: () => onMenu(book),
                        icon: const Icon(Icons.more_horiz_rounded),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            book.title,
            maxLines: textScale > 1.3 ? 3 : 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w600,
              height: 1.2,
            ),
          ),
          const SizedBox(height: 5),
          Row(
            children: [
              Expanded(
                child: Text(
                  book.opened == null
                      ? '${book.pages} pages'
                      : 'Page ${book.lastPage} of ${book.pages}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
          if (book.opened != null) ...[
            const SizedBox(height: 7),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: book.progress,
                minHeight: 3,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
