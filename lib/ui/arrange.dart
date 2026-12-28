import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../data/library.dart';
import '../data/store.dart';
import 'bookcase.dart';
import 'dialogs.dart';
import 'woodwork.dart';

/// Puts the categories in the reader's own order, or the books of [folder].
/// Every move is saved at once.
class ArrangeScreen extends StatefulWidget {
  const ArrangeScreen({super.key, required this.library, this.folder});

  final Library library;
  final ShelfFolder? folder;

  @override
  State<ArrangeScreen> createState() => _ArrangeScreenState();
}

typedef _Row = ({int id, String title, String detail, Widget picture});

class _ArrangeScreenState extends State<ArrangeScreen> {
  Store get _store => widget.library.store;
  List<_Row>? _rows;
  List<ShelfFolder> _folders = const [];
  Map<int, int> _counts = const {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final books = await _store.books(sort: ShelfSort.manual);
    final folders = await _store.folders();
    if (!mounted) return;
    final folder = widget.folder;
    setState(() {
      _folders = folders;
      _counts = {
        for (final f in folders)
          f.id: books.where((book) => book.folderId == f.id).length,
      };
      _rows = [
        if (folder == null)
          for (final f in folders)
            (
              id: f.id,
              title: f.name,
              detail: switch (_counts[f.id]!) {
                0 => 'No books',
                final count => '${countOfBooks(count)}, tap to arrange',
              },
              picture: const Icon(Icons.folder_outlined),
            )
        else
          for (final book in books)
            if (book.folderId == folder.id)
              (
                id: book.id,
                title: book.title,
                detail: progressText(book),
                picture: SizedBox(
                  width: 36,
                  height: 50,
                  child: BookCover(widget.library.coverOf(book), pixels: 120),
                ),
              ),
      ];
    });
  }

  void _move(int from, int to) {
    final rows = _rows!;
    setState(() => rows.insert(to, rows.removeAt(from)));
    final ids = [for (final row in rows) row.id];
    unawaited(
      widget.folder == null
          ? _store.arrangeFolders(ids)
          : _store.arrangeBooks(ids),
    );
  }

  Future<void> _open(int id) async {
    final folder = _folders.firstWhere((folder) => folder.id == id);
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => ArrangeScreen(library: widget.library, folder: folder),
      ),
    );
  }

  Widget _tile(int index) {
    final row = _rows![index];
    final last = index == _rows!.length - 1;
    final opens = widget.folder == null && _counts[row.id]! > 0;
    return ReorderableDelayedDragStartListener(
      key: ValueKey(row.id),
      index: index,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Paper(
          child: ListTile(
            contentPadding: const EdgeInsets.only(left: 4, right: 4),
            horizontalTitleGap: 8,
            leading: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                ExcludeSemantics(
                  child: ReorderableDragStartListener(
                    index: index,
                    child: const Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 12,
                      ),
                      child: Icon(Icons.drag_indicator_rounded),
                    ),
                  ),
                ),
                row.picture,
              ],
            ),
            title: Text(
              row.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Text(row.detail),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: 'Move ${row.title} up',
                  icon: const Icon(Icons.arrow_upward_rounded),
                  onPressed: index == 0 ? null : () => _move(index, index - 1),
                ),
                IconButton(
                  tooltip: 'Move ${row.title} down',
                  icon: const Icon(Icons.arrow_downward_rounded),
                  onPressed: last ? null : () => _move(index, index + 1),
                ),
              ],
            ),
            onTap: opens ? () => _open(row.id) : null,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final rows = _rows;
    return Scaffold(
      backgroundColor: Wood.of(context).page,
      appBar: WoodAppBar(
        title: switch (widget.folder) {
          null => 'Arrange shelves',
          final folder => 'Arrange ${folder.name}',
        },
      ),
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: rows == null
                ? const CircularProgressIndicator()
                : ReorderableListView.builder(
                    padding: EdgeInsets.fromLTRB(
                      10,
                      14,
                      10,
                      MediaQuery.paddingOf(context).bottom + 20,
                    ),
                    buildDefaultDragHandles: false,
                    proxyDecorator: (child, _, _) =>
                        Material(type: MaterialType.transparency, child: child),
                    itemCount: rows.length,
                    itemBuilder: (context, index) => _tile(index),
                    onReorderItem: _move,
                  ),
          ),
        ),
      ),
    );
  }
}
