import 'package:material_ui/material_ui.dart';

import '../data/store.dart';
import 'dialogs.dart';

/// Chapters, bookmarks and notes of a book. Pops with the page to open.
class ContentsScreen extends StatefulWidget {
  const ContentsScreen({
    super.key,
    required this.store,
    required this.book,
    required this.page,
    this.tab = 0,
  });

  final Store store;
  final Book book;
  final int page;
  final int tab;

  @override
  State<ContentsScreen> createState() => _ContentsScreenState();
}

class _ContentsScreenState extends State<ContentsScreen> {
  Store get _store => widget.store;
  int get _id => widget.book.id;
  List<Chapter>? _chapters;
  List<int> _bookmarks = const [];
  List<Note> _notes = const [];

  @override
  void initState() {
    super.initState();
    _store.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    _store.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final chapters = await _store.chapters(_id);
    final bookmarks = await _store.bookmarks(_id);
    final notes = await _store.notes(_id);
    if (!mounted) return;
    setState(() {
      _chapters = chapters;
      _bookmarks = bookmarks;
      _notes = notes;
    });
  }

  void _go(int page) => Navigator.pop(context, page);

  Future<void> _editChapter([Chapter? chapter]) async {
    final title = await askText(
      context,
      title: chapter == null ? 'Chapter title' : 'Edit chapter title',
      initial: chapter?.title ?? '',
      action: 'Next',
    );
    if (title == null || !mounted) return;
    final entered = await askText(
      context,
      title: 'Starts on page (1 to ${widget.book.pages})',
      initial: '${chapter?.page ?? widget.page}',
      number: true,
    );
    if (entered == null || !mounted) return;
    final page = int.tryParse(entered);
    if (page == null || page < 1 || page > widget.book.pages) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Enter a page from 1 to ${widget.book.pages}.')),
      );
      return;
    }
    await _store.saveChapter(_id, title, page, id: chapter?.id);
  }

  Widget _empty(String text) => Center(
    child: Padding(
      padding: const EdgeInsets.all(40),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.auto_stories_outlined,
            size: 38,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
          const SizedBox(height: 16),
          Text(
            text,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    ),
  );

  Widget _chapterList() {
    final chapters = _chapters;
    if (chapters == null) return const SizedBox.shrink();
    if (chapters.isEmpty) {
      return _empty(
        'No chapters were found in this book.\n'
        'Tap "Add chapter" to make your own list.',
      );
    }
    final current = chapters.lastIndexWhere((c) => c.page <= widget.page);
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
      itemCount: chapters.length,
      itemBuilder: (_, i) {
        final c = chapters[i];
        return Padding(
          padding: EdgeInsets.only(left: 18.0 * c.level),
          child: Card(
            margin: EdgeInsets.zero,
            clipBehavior: Clip.antiAlias,
            child: ListTile(
              selected: i == current,
              selectedTileColor: Theme.of(context).colorScheme.primaryContainer
                  .withValues(alpha: 0.45),
              leading: CircleAvatar(
                backgroundColor: i == current
                    ? Theme.of(context).colorScheme.primary
                    : Theme.of(context).colorScheme.surfaceContainerHighest,
                foregroundColor: i == current
                    ? Theme.of(context).colorScheme.onPrimary
                    : Theme.of(context).colorScheme.onSurfaceVariant,
                child: Text('${c.page}'),
              ),
              title: Text(
                c.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: Text('${c.source.label} · Page ${c.page}'),
              onTap: () => _go(c.page),
              trailing: PopupMenuButton<String>(
                tooltip: 'Chapter options',
                onSelected: (v) async {
                  if (v == 'edit') {
                    await _editChapter(c);
                  } else if (await confirmDelete(
                    context,
                    'Remove chapter?',
                    '"${c.title}" is removed from the list. The book is unchanged.',
                  )) {
                    await _store.deleteChapter(c.id);
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'edit', child: Text('Edit')),
                  PopupMenuItem(value: 'delete', child: Text('Remove')),
                ],
              ),
            ),
          ),
        );
      },
      separatorBuilder: (_, _) => const SizedBox(height: 8),
    );
  }

  Widget _bookmarkList() => _bookmarks.isEmpty
      ? _empty('No bookmarks yet.')
      : ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: _bookmarks.length,
          itemBuilder: (_, index) {
            final page = _bookmarks[index];
            return Card(
              margin: EdgeInsets.zero,
              child: ListTile(
                leading: Icon(
                  Icons.bookmark_rounded,
                  color: Theme.of(context).colorScheme.primary,
                ),
                title: Text('Page $page'),
                subtitle: switch (_chapters
                    ?.where((c) => c.page <= page)
                    .lastOrNull) {
                  final c? => Text(c.title),
                  _ => null,
                },
                onTap: () => _go(page),
                trailing: IconButton(
                  tooltip: 'Remove bookmark',
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => _store.toggleBookmark(_id, page),
                ),
              ),
            );
          },
          separatorBuilder: (_, _) => const SizedBox(height: 8),
        );

  Widget _noteList() => _notes.isEmpty
      ? _empty('No notes yet.')
      : ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: _notes.length,
          itemBuilder: (_, index) {
            final note = _notes[index];
            return Card(
              margin: EdgeInsets.zero,
              child: NoteTile(
                store: _store,
                book: _id,
                note: note,
                onTap: () => _go(note.page),
              ),
            );
          },
          separatorBuilder: (_, _) => const SizedBox(height: 8),
        );

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: 3,
    initialIndex: widget.tab,
    child: Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Contents'),
            Text(
              widget.book.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        bottom: const TabBar(
          indicatorSize: TabBarIndicatorSize.label,
          dividerColor: Colors.transparent,
          labelPadding: EdgeInsets.symmetric(horizontal: 20),
          tabs: [
            Tab(text: 'Chapters'),
            Tab(text: 'Bookmarks'),
            Tab(text: 'Notes'),
          ],
        ),
      ),
      body: TabBarView(
        children: [
          Scaffold(
            body: _chapterList(),
            floatingActionButton: FloatingActionButton.extended(
              onPressed: _editChapter,
              icon: const Icon(Icons.add),
              label: const Text('Add chapter'),
            ),
          ),
          _bookmarkList(),
          _noteList(),
        ],
      ),
    ),
  );
}

class NoteTile extends StatelessWidget {
  const NoteTile({
    super.key,
    required this.store,
    required this.book,
    required this.note,
    this.onTap,
  });

  final Store store;
  final int book;
  final Note note;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => ListTile(
    leading: const Icon(Icons.sticky_note_2_outlined),
    title: Text(note.text),
    subtitle: Text('Page ${note.page}'),
    onTap: onTap,
    trailing: PopupMenuButton<String>(
      tooltip: 'Note options',
      onSelected: (v) async {
        if (v == 'edit') {
          final text = await askText(
            context,
            title: 'Edit note',
            initial: note.text,
            lines: 4,
          );
          if (text != null) {
            await store.saveNote(book, note.page, text, id: note.id);
          }
        } else if (await confirmDelete(
          context,
          'Delete note?',
          'This cannot be undone.',
        )) {
          await store.deleteNote(note.id);
        }
      },
      itemBuilder: (_) => const [
        PopupMenuItem(value: 'edit', child: Text('Edit')),
        PopupMenuItem(value: 'delete', child: Text('Delete')),
      ],
    ),
  );
}
