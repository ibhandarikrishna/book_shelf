import 'package:material_ui/material_ui.dart';

import '../data/store.dart';
import '../pdf/chapters.dart';
import 'bookcase.dart';
import 'dialogs.dart';
import 'shelf_decor.dart';
import 'woodwork.dart';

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

  /// A sheet of paper that is as long as its list.
  Widget _sheet({required int count, required IndexedWidgetBuilder row}) =>
      LayoutBuilder(
        builder: (context, size) {
          final side = ((size.maxWidth - 680) / 2).clamp(12.0, 400.0);
          return ListView(
            padding: EdgeInsets.fromLTRB(side, 34, side, 100),
            children: [
              Paper(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [for (var i = 0; i < count; i++) row(context, i)],
                ),
              ),
            ],
          );
        },
      );

  Widget _chapterList() {
    final chapters = _chapters;
    if (chapters == null) return const SizedBox.shrink();
    if (chapters.isEmpty) {
      return const EmptyNote(
        decor: Decor.teacups,
        title: 'No chapters were found',
        text: 'Tap “Add chapter” to make your own list.',
      );
    }
    final current = chapters.lastIndexWhere((c) => c.page <= widget.page);
    return LayoutBuilder(
      builder: (context, size) {
        final side = ((size.maxWidth - 680) / 2).clamp(12.0, 400.0);
        // drawn row by row, because some books have hundreds of chapters
        return CustomScrollView(
          slivers: [
            SliverPadding(
              padding: EdgeInsets.fromLTRB(side, 34, side, 100),
              sliver: DecoratedSliver(
                decoration: PaperNote.decorationOf(context),
                sliver: SliverPadding(
                  // leaves the outline of the paper free
                  padding: const EdgeInsets.fromLTRB(1.4, 14, 1.4, 14),
                  sliver: SliverList.builder(
                    itemCount: chapters.length + 1,
                    itemBuilder: (_, i) => i == 0
                        ? const Padding(
                            padding: EdgeInsets.fromLTRB(20, 4, 20, 12),
                            child: Text(
                              'Contents',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontFamily: handFont,
                                fontSize: 30,
                                color: Wood.ink,
                              ),
                            ),
                          )
                        : _chapterRow(chapters[i - 1], i - 1 == current),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  /// One line of a printed contents page: title, dots, page number.
  Widget _chapterRow(Chapter chapter, bool current) {
    final top = chapter.level == 0;
    final paper = Wood.of(context).paper;
    final color = current
        ? Color.alphaBlend(const Color(0x73F1C45A), paper)
        : paper;
    Widget onPaper(Widget child, EdgeInsets padding) => ColoredBox(
      color: color,
      child: Padding(padding: padding, child: child),
    );
    return Material(
      color: color,
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              button: true,
              selected: current,
              label:
                  '${chapter.title}, page ${chapter.page}'
                  '${current ? ', you are here' : ''}',
              excludeSemantics: true,
              onTap: () => _go(chapter.page),
              child: InkWell(
                onTap: () => _go(chapter.page),
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    20 + 18.0 * chapter.level.clamp(0, 4),
                    11,
                    0,
                    11,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Stack(
                        alignment: Alignment.bottomCenter,
                        children: [
                          const Positioned.fill(
                            child: CustomPaint(
                              painter: LeaderPainter(Color(0xFF9A7B58)),
                            ),
                          ),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Flexible(
                                child: onPaper(
                                  Text(
                                    chapter.title,
                                    maxLines: 3,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontFamily: top ? handFont : null,
                                      fontSize: top ? 19 : 15,
                                      height: 1.25,
                                      color: Wood.ink,
                                    ),
                                  ),
                                  const EdgeInsets.only(right: 6),
                                ),
                              ),
                              const SizedBox(width: 24),
                              onPaper(
                                Text(
                                  '${chapter.page}',
                                  style: const TextStyle(
                                    fontFamily: handFont,
                                    fontSize: 19,
                                    height: 1.25,
                                    color: Wood.ink,
                                  ),
                                ),
                                const EdgeInsets.only(left: 6),
                              ),
                            ],
                          ),
                        ],
                      ),
                      if (current || chapter.source == ChapterSource.unverified)
                        Text(
                          current
                              ? 'You are here'
                              : 'The page number may be off. Please check.',
                          style: const TextStyle(
                            fontSize: 12.5,
                            height: 1.4,
                            color: Wood.accent,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          PopupMenuButton<String>(
            tooltip: 'Options for ${chapter.title}',
            iconColor: Wood.softInk,
            onSelected: (choice) async {
              if (choice == 'edit') {
                await _editChapter(chapter);
              } else if (await confirmDelete(
                context,
                'Remove chapter?',
                '“${chapter.title}” is removed from the list. The book is '
                    'unchanged.',
              )) {
                await _store.deleteChapter(chapter.id);
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem(enabled: false, child: Text(chapter.source.label)),
              const PopupMenuItem(value: 'edit', child: Text('Edit')),
              const PopupMenuItem(value: 'delete', child: Text('Remove')),
            ],
          ),
        ],
      ),
    );
  }

  Widget _bookmarkList() => _bookmarks.isEmpty
      ? const EmptyNote(
          decor: Decor.gingerCat,
          title: 'No bookmarks yet',
          text: 'While reading, tap the ribbon at the top to mark a page.',
        )
      : _sheet(
          count: _bookmarks.length,
          row: (context, index) {
            final page = _bookmarks[index];
            final chapter = _chapters?.where((c) => c.page <= page).lastOrNull;
            return ListTile(
              leading: const Ribbon(width: 16, height: 34),
              title: Text(
                'Page $page',
                style: const TextStyle(fontFamily: handFont, fontSize: 20),
              ),
              subtitle: chapter == null ? null : Text(chapter.title),
              onTap: () => _go(page),
              trailing: IconButton(
                tooltip: 'Remove bookmark on page $page',
                icon: const Icon(Icons.close_rounded),
                onPressed: () => _store.toggleBookmark(_id, page),
              ),
            );
          },
        );

  Widget _noteList() => _notes.isEmpty
      ? const EmptyNote(
          decor: Decor.mug,
          title: 'No notes yet',
          text: 'While reading, tap the note with a plus to write one.',
        )
      : _sheet(
          count: _notes.length,
          row: (context, index) => NoteTile(
            store: _store,
            book: _id,
            note: _notes[index],
            onTap: () => _go(_notes[index].page),
          ),
        );

  static const _tabColors = [
    Color(0xFFF1D58E),
    Color(0xFFE8B9B4),
    Color(0xFFA9C8DA),
  ];

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: 3,
    initialIndex: widget.tab,
    child: Builder(
      builder: (context) {
        final tabs = DefaultTabController.of(context);
        return ListenableBuilder(
          listenable: tabs,
          builder: (context, _) => Scaffold(
            appBar: WoodAppBar(
              title: widget.book.title,
              lit: true,
              bottom: TabBar(
                indicator: TagIndicator(_tabColors[tabs.index]),
                indicatorSize: TabBarIndicatorSize.tab,
                dividerColor: Colors.transparent,
                labelColor: Wood.ink,
                unselectedLabelColor: Wood.cream,
                labelStyle: const TextStyle(fontFamily: handFont, fontSize: 19),
                labelPadding: const EdgeInsets.symmetric(horizontal: 10),
                tabs: [
                  for (final name in const ['Chapters', 'Bookmarks', 'Notes'])
                    Tab(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(name),
                      ),
                    ),
                ],
              ),
            ),
            floatingActionButton: tabs.index == 0
                ? FloatingActionButton.extended(
                    onPressed: _editChapter,
                    icon: const Icon(Icons.add_rounded),
                    label: const Text('Add chapter'),
                  )
                : null,
            body: WoodBackdrop(
              child: SafeArea(
                top: false,
                bottom: false,
                child: TabBarView(
                  children: [_chapterList(), _bookmarkList(), _noteList()],
                ),
              ),
            ),
          ),
        );
      },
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
