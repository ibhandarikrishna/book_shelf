import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../audio/narrator.dart';
import '../audio/voice_store.dart';
import '../data/app_lock.dart';
import '../data/comics.dart';
import '../data/library.dart';
import '../data/store.dart';
import 'arrange.dart';
import 'bookcase.dart';
import 'cover_pages.dart';
import 'dialogs.dart';
import 'reader.dart';
import 'settings.dart';
import 'shelf_decor.dart';

class ShelfScreen extends StatefulWidget {
  const ShelfScreen({
    super.key,
    required this.library,
    required this.narrator,
    required this.lock,
    required this.voices,
  });

  final Library library;
  final Narrator narrator;
  final AppLock lock;
  final VoiceStore voices;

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

  /// A book covers the shelf, so page turns do not have to redraw it.
  bool _reading = false;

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
    if (_reading) return;
    final search = _search;
    final sort = await _library.store.sort();
    final books = await _library.store.books(sort: sort, search: search);
    final folders = await _library.store.folders();
    if (mounted && search == _search) {
      setState(() {
        _sort = sort;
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
      // many phones do not know comic files by name, so all files are offered
      files = await FilePicker.pickFiles();
    } on Exception {
      if (mounted) _say('The file picker could not be opened.');
      return;
    }
    if (files.isEmpty || !mounted) return;
    final folderId = await _chooseFolder();
    if (folderId == null || !mounted) return;
    final problems = <String>[];
    for (final (i, file) in files.indexed) {
      final path = file.path;
      if (path == null) {
        problems.add('“${file.name}” could not be read.');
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
      } on DuplicateBook catch (e) {
        problems.add('“${e.title}” is already on your shelf.');
      } on UnreadableBook catch (e) {
        problems.add('“${file.name}” was not added: ${e.reason}.');
      } on Exception {
        problems.add('“${file.name}” could not be added.');
      }
    }
    await clearPickedFiles();
    if (!mounted) return;
    setState(() => _busy = null);
    if (problems.isNotEmpty) _say(problems.join('\n'));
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
      _reading = true;
      await _library.store.markOpened(book.id);
      // the shelf's own copy can miss the newest audio position and speed
      final latest = await _library.store.book(book.id);
      final slide = await _library.store.setting(ReaderScreen.slideSetting);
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
            voices: widget.voices,
            book: latest,
            open: open,
            slide: slide == 'true',
          ),
        ),
      );
    } on PdfPasswordException {
      if (mounted) _say('The book was not opened. Check the password.');
    } on Exception {
      if (mounted) _say('This book could not be opened.');
    } finally {
      _reading = false;
      if (mounted) {
        setState(() => _busy = null);
        await _load();
      }
    }
  }

  Future<void> _menu(Book book) async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            ListTile(title: Text(book.title, maxLines: 2)),
            ListTile(
              leading: const Icon(Icons.edit),
              title: const Text('Rename'),
              onTap: () => Navigator.pop(context, 'rename'),
            ),
            ListTile(
              leading: const Icon(Icons.image_outlined),
              title: const Text('Change cover'),
              onTap: () => Navigator.pop(context, 'cover'),
            ),
            ListTile(
              leading: const Icon(Icons.swap_vert_rounded),
              title: const Text('Arrange books'),
              onTap: () => Navigator.pop(context, 'arrange'),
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
    } else if (choice == 'cover') {
      await _changeCover(book);
    } else if (choice == 'arrange') {
      final folder = _folders?.where((f) => f.id == book.folderId).firstOrNull;
      if (folder != null) await _arrange(folder);
    } else if (choice == 'move') {
      final folderId = await _chooseFolder(title: 'Move book to');
      if (folderId != null) await _library.store.moveBook(book.id, folderId);
    } else if (choice == 'delete' &&
        await confirmDelete(
          context,
          'Remove "${book.title}"?',
          'Its notes and bookmarks are deleted too. '
              'Your original file is not touched.',
        )) {
      await _library.delete(book);
    }
  }

  /// Opens the books of [folder] to be put in order, or all categories.
  Future<void> _arrange([ShelfFolder? folder]) => Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (_) => ArrangeScreen(library: _library, folder: folder),
    ),
  );

  Future<void> _changeCover(Book book) async {
    if (_busy != null) return;
    final choice = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            const SheetHeading('Change cover'),
            ListTile(
              leading: const Icon(Icons.auto_stories_outlined),
              title: const Text('A page of this book'),
              onTap: () => Navigator.pop(context, 'page'),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('A picture from this device'),
              onTap: () => Navigator.pop(context, 'picture'),
            ),
            ListTile(
              leading: const Icon(Icons.restore_rounded),
              title: const Text('The original cover'),
              onTap: () => Navigator.pop(context, 'original'),
            ),
          ],
        ),
      ),
    );
    if (choice == null || !mounted) return;
    setState(() => _busy = 'Changing the cover');
    try {
      if (choice == 'picture') {
        final path = (await FilePicker.pickFile(type: FileType.image))?.path;
        if (path == null) return;
        await _library.usePictureAsCover(book, File(path));
      } else {
        final open = await _library.open(book, () => _password(book.title));
        try {
          if (!mounted) return;
          final page = choice == 'original'
              ? open.coverPage
              : await Navigator.push(
                  context,
                  MaterialPageRoute<int>(
                    builder: (_) => CoverPagesScreen(book: open),
                  ),
                );
          if (page == null) return;
          await _library.usePageAsCover(book, open, page);
        } finally {
          await open.close();
        }
      }
    } on PdfPasswordException {
      if (mounted) _say('The book was not opened. Check the password.');
    } on Exception {
      if (mounted) _say('That could not be used as a cover. Try another one.');
    } finally {
      if (choice == 'picture') await clearPickedFiles();
      if (mounted) setState(() => _busy = null);
    }
  }

  /// Every book in one category as a plain list, with full titles.
  Future<void> _showFolder(ShelfFolder folder) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => ListenableBuilder(
      listenable: _library.store,
      builder: (context, _) => FutureBuilder(
        future: (
          _library.store.folders(),
          _library.store.sort().then(
            (sort) => _library.store.books(sort: sort, search: _search),
          ),
        ).wait,
        builder: (context, snapshot) {
          final data = snapshot.data;
          final name =
              data?.$1.where((f) => f.id == folder.id).firstOrNull?.name ??
              folder.name;
          final books = [
            ...?data?.$2.where((book) => book.folderId == folder.id),
          ];
          return DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.6,
            maxChildSize: 0.92,
            builder: (context, controller) => ListView.builder(
              controller: controller,
              itemCount: books.length + 1,
              itemBuilder: (context, index) {
                if (index == 0) {
                  return ListTile(
                    title: Text(name),
                    titleTextStyle: Theme.of(context).textTheme.titleLarge,
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (books.length > 1)
                          IconButton(
                            tooltip: 'Arrange books',
                            icon: const Icon(Icons.swap_vert_rounded),
                            onPressed: () => _arrange(
                              ShelfFolder(id: folder.id, name: name),
                            ),
                          ),
                        IconButton(
                          tooltip: 'Rename category',
                          icon: const Icon(Icons.edit_outlined),
                          onPressed: () => renameFolder(
                            context,
                            _library.store,
                            ShelfFolder(id: folder.id, name: name),
                          ),
                        ),
                        if (folder.id != Store.unsorted)
                          IconButton(
                            tooltip: 'Delete category',
                            icon: const Icon(Icons.delete_outline_rounded),
                            onPressed: () async {
                              final gone = await deleteFolder(
                                context,
                                _library.store,
                                ShelfFolder(id: folder.id, name: name),
                                books.length,
                              );
                              if (gone && context.mounted) {
                                Navigator.pop(context);
                              }
                            },
                          ),
                      ],
                    ),
                  );
                }
                final book = books[index - 1];
                return ListTile(
                  leading: SizedBox(
                    width: 36,
                    height: 50,
                    child: BookCover(_library.coverOf(book), pixels: 120),
                  ),
                  title: Text(book.title),
                  subtitle: Text(progressText(book)),
                  trailing: IconButton(
                    tooltip: 'Options for ${book.title}',
                    icon: const Icon(Icons.more_horiz_rounded),
                    onPressed: () => _menu(book),
                  ),
                  onTap: () {
                    Navigator.pop(context);
                    _open(book);
                  },
                );
              },
            ),
          );
        },
      ),
    ),
  );

  void _clearSearch() {
    _searchController.clear();
    setState(() => _search = '');
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final books = _books;
    final wood = Wood.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: wood.page,
        floatingActionButton: books?.isNotEmpty == true || _search.isNotEmpty
            ? FloatingActionButton.extended(
                onPressed: _busy == null ? _add : null,
                backgroundColor: const Color(0xFFF3C766),
                foregroundColor: Wood.ink,
                shape: RoundedRectangleBorder(
                  side: BorderSide(color: wood.line, width: 1.5),
                  borderRadius: BorderRadius.circular(16),
                ),
                icon: const Icon(Icons.add_rounded),
                label: const Text('Add books'),
              )
            : null,
        body: SafeArea(
          bottom: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 900),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final deck = PropDeck();
                    final items = _bookcase(
                      deck,
                      shelfSpace(constraints.maxWidth),
                      MediaQuery.textScalerOf(context).scale(16) / 16,
                    );
                    final bottomPadding =
                        MediaQuery.paddingOf(context).bottom +
                        (books?.isEmpty == true ? 16 : 84);
                    return CustomScrollView(
                      slivers: [
                        SliverList(
                          delegate: SliverChildBuilderDelegate(
                            (context, index) =>
                                MediaQuery.withClampedTextScaling(
                                  maxScaleFactor: _maxScale,
                                  child: items[index](),
                                ),
                            childCount: items.length,
                          ),
                        ),
                        SliverBookcaseEnd(
                          bottom: bottomPadding,
                          deck: books == null ? null : deck,
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Text on the shelves grows up to this much; a category's list has no limit.
  static const _maxScale = 2.0;

  /// The bookcase from top to bottom. Each part is built only when scrolled to.
  List<Widget Function()> _bookcase(
    PropDeck deck,
    double width,
    double textScale,
  ) {
    final books = _books, folders = _folders;
    final scale = textScale.clamp(1.0, _maxScale);
    final shelfHeight = 214 * (1 + (scale - 1) * 0.6);
    final items = <Widget Function()>[
      () => const BookcaseCrown(title: 'My Reading Nook'),
      () => ShelfBay(board: false, seed: 5, child: _tools()),
    ];
    if (books == null || folders == null) {
      items.add(
        () => const ShelfBay(
          minHeight: 214,
          child: Center(
            heightFactor: 3,
            child: CircularProgressIndicator(color: Wood.ink),
          ),
        ),
      );
    } else if (books.isEmpty) {
      items.add(() => ShelfBay(seed: 11, child: _invitation()));
      if (_search.isEmpty) {
        for (var i = 0; i < 2; i++) {
          final shelf = deck.dealShelf(width);
          items.add(
            () => ShelfBay(
              seed: 30 + i * 9,
              minHeight: 150,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: standing(shelf),
              ),
            ),
          );
        }
      }
    } else {
      final recent = _search.isEmpty
          ? books
                .where((book) => book.opened != null)
                .fold<Book?>(
                  null,
                  (a, b) => a == null || b.opened! > a.opened! ? b : a,
                )
          : null;
      if (recent != null) {
        final props = deck.dealShelf(
          width - NowReading.widthOn(width),
          most: 1 + deck.random.nextInt(4),
        );
        items.add(
          () => ShelfBay(
            seed: 17,
            minHeight: shelfHeight,
            tag: const ShelfTag(label: 'Now reading', look: ShelfLook.reading),
            child: NowReading(
              book: recent,
              cover: _library.coverOf(recent),
              width: width,
              onOpen: _open,
              props: props,
            ),
          ),
        );
      }
      for (final folder in folders) {
        final own = books.where((book) => book.folderId == folder.id).toList();
        if (own.isEmpty) continue;
        final look = ShelfLook.of(folder.id);
        final rows = arrangeShelves(own, width, look, deck, scale: scale);
        for (final (i, row) in rows.indexed) {
          items.add(
            () => ShelfBay(
              seed: folder.id * 101 + i * 13,
              minHeight: shelfHeight,
              tag: i == 0
                  ? ShelfTag(
                      label: folder.name,
                      look: look,
                      hint: '${countOfBooks(own.length)}, show as list',
                      onTap: () => _showFolder(folder),
                    )
                  : null,
              child: ShelfRowView(
                row: row,
                look: look,
                coverOf: _library.coverOf,
                onOpen: _open,
                onMenu: _menu,
              ),
            ),
          );
        }
      }
    }
    return items;
  }

  Widget _tools() {
    final wood = Wood.of(context);
    OutlineInputBorder border(double width) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: BorderSide(color: wood.line, width: width),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchController,
                  textInputAction: TextInputAction.search,
                  style: const TextStyle(fontSize: 16, color: Wood.ink),
                  cursorColor: Wood.ink,
                  decoration: InputDecoration(
                    hintText: 'Search your books',
                    hintStyle: const TextStyle(color: Color(0xFF6A4F3C)),
                    fillColor: wood.paper,
                    hoverColor: Colors.transparent,
                    filled: true,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 14),
                    enabledBorder: border(1.4),
                    focusedBorder: border(2.4),
                    prefixIcon: const Icon(
                      Icons.search_rounded,
                      color: Wood.ink,
                    ),
                    suffixIcon: _search.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Clear search',
                            color: Wood.ink,
                            icon: const Icon(Icons.close_rounded),
                            onPressed: _clearSearch,
                          ),
                  ),
                  onChanged: (value) {
                    setState(() => _search = value.trim());
                    _load();
                  },
                ),
              ),
              const SizedBox(width: 8),
              PopupMenuButton<ShelfSort>(
                tooltip: 'Sort books',
                onSelected: _library.store.saveSort,
                itemBuilder: (_) => [
                  for (final sort in ShelfSort.values)
                    CheckedPopupMenuItem(
                      value: sort,
                      checked: sort == _sort,
                      child: Text(sort.label),
                    ),
                  const PopupMenuDivider(),
                  PopupMenuItem(
                    onTap: _arrange,
                    child: const ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.swap_vert_rounded),
                      title: Text('Arrange shelves'),
                    ),
                  ),
                ],
                child: const PaperNote(
                  radius: 10,
                  padding: EdgeInsets.all(11),
                  child: Icon(Icons.sort_rounded, color: Wood.ink),
                ),
              ),
              const SizedBox(width: 8),
              Tooltip(
                message: 'Settings',
                child: Semantics(
                  button: true,
                  child: GestureDetector(
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => SettingsScreen(
                          library: _library,
                          lock: widget.lock,
                          voices: widget.voices,
                        ),
                      ),
                    ),
                    child: const PaperNote(
                      radius: 10,
                      padding: EdgeInsets.all(11),
                      child: Icon(Icons.settings_rounded, color: Wood.ink),
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (_busy case final busy?)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: PaperNote(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(busy, style: const TextStyle(color: Wood.ink)),
                    const SizedBox(height: 8),
                    const LinearProgressIndicator(
                      color: Color(0xFF9A4F1F),
                      backgroundColor: Color(0x338E5D34),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _invitation() {
    final searching = _search.isNotEmpty;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 0, 4, 6),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: PaperNote(
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                searching ? 'No matching books' : 'Your shelves are waiting',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontFamily: handFont,
                  fontSize: 28,
                  height: 1.1,
                  color: Wood.ink,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                searching
                    ? 'Try a different title or clear your search.'
                    : 'Add PDFs or comics to a folder and they’ll appear on '
                          'their own shelf.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 15,
                  height: 1.35,
                  color: Color(0xFF5A4030),
                ),
              ),
              const SizedBox(height: 14),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF7C3B14),
                  foregroundColor: const Color(0xFFFFF6E3),
                  minimumSize: const Size(48, 48),
                ),
                onPressed: searching
                    ? _clearSearch
                    : (_busy == null ? _add : null),
                icon: Icon(searching ? Icons.close_rounded : Icons.add_rounded),
                label: Text(
                  searching ? 'Clear search' : 'Add books to a shelf',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
