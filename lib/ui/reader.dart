import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:paper_curl/paper_curl.dart';

import '../audio/narrator.dart';
import '../audio/speech.dart';
import '../data/library.dart';
import '../data/store.dart';
import '../pdf/open_book.dart';
import '../pdf/sentences.dart';
import 'contents.dart';
import 'dialogs.dart';
import 'page_picture.dart';

class ReaderScreen extends StatefulWidget {
  const ReaderScreen({
    super.key,
    required this.library,
    required this.narrator,
    required this.book,
    required this.open,
  });

  final Library library;
  final Narrator narrator;
  final Book book;
  final OpenBook open;

  @override
  State<ReaderScreen> createState() => _ReaderScreenState();
}

class _ReaderScreenState extends State<ReaderScreen>
    with WidgetsBindingObserver
    implements NarratedBook {
  Store get _store => widget.library.store;
  Narrator get _narrator => widget.narrator;
  OpenBook get _open => widget.open;
  int get _id => widget.book.id;

  late int _page = widget.book.lastPage.clamp(1, _open.pageCount);
  late final _curl = PageCurlController(initialPage: _page - 1);
  final _zoom = TransformationController();

  List<Chapter> _chapters = const [];
  Set<int> _bookmarks = const {};
  List<Note> _notes = const [];

  bool _bars = true;
  int _fingers = 0;
  double _scale = 1;
  int? _sliding;

  /// Where the reader was before the last jump.
  int? _returnTo;
  Offset _tapAt = Offset.zero;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _store.addListener(_load);
    final book = widget.book;
    // continue the audio mid-page only if the reader is still on that page
    _narrator.openBook(
      this,
      page: _page,
      sentence: book.audioPage == _page ? book.audioSentence : 0,
      speed: book.speed,
    );
    _narrator.addListener(_followNarrator);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _store.removeListener(_load);
    _narrator.removeListener(_followNarrator);
    unawaited(_narrator.closeBook().whenComplete(_open.close));
    _zoom.dispose();
    _curl.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // pages do not curl while the screen is off, so catch up on return
    if (state == AppLifecycleState.resumed && _curl.page != _page - 1) {
      _curl.jumpToPage(_page - 1);
    }
  }

  Future<void> _load() async {
    final chapters = await _store.chapters(_id);
    final bookmarks = await _store.bookmarks(_id);
    final notes = await _store.notes(_id);
    if (!mounted) return;
    setState(() {
      _chapters = chapters;
      _bookmarks = bookmarks.toSet();
      _notes = notes;
    });
  }

  // --------------------------------------------------------- narrated book

  @override
  String get title => widget.book.title;

  @override
  Uri? get cover => widget.library.coverOf(widget.book).uri;

  @override
  int get pageCount => _open.pageCount;

  @override
  Future<List<Sentence>> sentences(int page) => _open.sentences(page);

  @override
  List<int> get chapterPages =>
      ({for (final c in _chapters) c.page}.toList()..sort());

  @override
  Future<void> savePosition(int page, int sentence) =>
      _store.saveAudio(_id, page, sentence);

  void _followNarrator() {
    if (!mounted) return;
    final page = _narrator.page;
    if (page != _page) {
      final next = page == _page + 1;
      _show(page);
      final visible =
          WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
      if (next && visible && _curl.page == page - 2 && !_curl.isTurning) {
        _curl.nextPage();
      } else {
        _curl.jumpToPage(page - 1);
      }
    } else {
      setState(() {});
    }
  }

  // ----------------------------------------------------------------- pages

  void _show(int page) {
    setState(() {
      _page = page;
      _resetZoom();
    });
    unawaited(_store.savePage(_id, page));
  }

  void _turned(int index) {
    final page = index + 1;
    if (page == _page) return;
    _show(page);
    unawaited(_narrator.goToPage(page));
  }

  void _jump(int page) {
    if (page == _page) return;
    _returnTo = _page;
    _show(page);
    _curl.jumpToPage(page - 1);
    unawaited(_narrator.goToPage(page));
  }

  void _resetZoom() {
    _zoom.value = Matrix4.identity();
    _scale = 1;
  }

  void _tapped(double width) {
    if (_scale > 1) return;
    if (_tapAt.dx < width * 0.2) {
      _curl.previousPage();
    } else if (_tapAt.dx > width * 0.8) {
      _curl.nextPage();
    } else {
      setState(() => _bars = !_bars);
    }
  }

  void _doubleTapped() => setState(() {
    if (_scale > 1) {
      _resetZoom();
      return;
    }
    _scale = 2.5;
    _zoom.value = Matrix4.identity()
      ..translateByDouble(-_tapAt.dx * 1.5, -_tapAt.dy * 1.5, 0, 1)
      ..scaleByDouble(2.5, 2.5, 1, 1);
  });

  void _touch(int change) {
    final before = _fingers;
    _fingers = (_fingers + change).clamp(0, 10);
    if ((before > 1) != (_fingers > 1)) setState(() {});
  }

  // --------------------------------------------------------------- actions

  Future<void> _contents([int tab = 0]) async {
    final page = await Navigator.push(
      context,
      MaterialPageRoute<int>(
        builder: (_) => ContentsScreen(
          store: _store,
          book: widget.book,
          page: _page,
          tab: tab,
        ),
      ),
    );
    if (page != null && mounted) _jump(page.clamp(1, pageCount));
  }

  Future<void> _addNote() async {
    final page = _page;
    final text = await askText(context, title: 'Note on page $page', lines: 4);
    if (text != null) await _store.saveNote(_id, page, text);
  }

  Future<void> _pageNotes(int page) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => ListenableBuilder(
      listenable: _store,
      builder: (_, _) => FutureBuilder(
        future: _store.notes(_id),
        builder: (_, data) => SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * 0.6,
            ),
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final n in data.data ?? _notes)
                  if (n.page == page)
                    NoteTile(store: _store, book: _id, note: n),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  Future<void> _askPage() async {
    final text = await askText(
      context,
      title: 'Go to page (1 to $pageCount)',
      action: 'Go',
      number: true,
    );
    final page = int.tryParse(text ?? '');
    if (page != null && mounted) _jump(page.clamp(1, pageCount));
  }

  Future<void> _voices() async {
    List<Voice> voices;
    try {
      voices = await _narrator.speech.voices();
    } on Exception {
      voices = const [];
    }
    final saved = await _store.setting('voice');
    if (!mounted) return;
    final voice = await showModalBottomSheet<Voice>(
      context: context,
      builder: (context) => SafeArea(
        child: voices.isEmpty
            ? const ListTile(
                title: Text('No offline English voice was found.'),
                subtitle: Text(
                  "Install one in your phone's text-to-speech settings.",
                ),
              )
            : ListView(
                children: [
                  for (final (i, v) in voices.indexed)
                    ListTile(
                      title: Text('Voice ${i + 1}'),
                      subtitle: Text('${v.locale} · ${v.name}'),
                      trailing: v.name == saved
                          ? const Icon(Icons.check)
                          : null,
                      onTap: () => Navigator.pop(context, v),
                    ),
                ],
              ),
      ),
    );
    if (voice == null) return;
    final wasPlaying = _narrator.playing;
    await _narrator.pause();
    await _narrator.speech.setVoice(voice);
    await _store.saveSetting('voice', voice.name);
    await _store.saveSetting('voice_locale', voice.locale);
    if (wasPlaying) await _narrator.play();
  }

  Future<void> _setSpeed(double speed) async {
    await _store.saveSpeed(_id, speed);
    await _narrator.setSpeed(speed);
  }

  // ----------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    final marked = _bookmarks.contains(_page);
    return Scaffold(
      backgroundColor: const Color(0xFF1C2520),
      appBar: !_bars
          ? null
          : AppBar(
              backgroundColor: const Color(0xFF263B33),
              foregroundColor: Colors.white,
              title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
              actions: [
                IconButton(
                  tooltip: marked ? 'Remove bookmark' : 'Add bookmark',
                  icon: Icon(marked ? Icons.bookmark : Icons.bookmark_border),
                  onPressed: () => _store.toggleBookmark(_id, _page),
                ),
                IconButton(
                  tooltip: 'Add note',
                  icon: const Icon(Icons.note_add_outlined),
                  onPressed: _addNote,
                ),
                IconButton(
                  tooltip: 'Chapters, bookmarks and notes',
                  icon: const Icon(Icons.toc),
                  onPressed: _contents,
                ),
              ],
            ),
      body: SafeArea(child: _pages()),
      bottomNavigationBar: _bars ? _controls() : null,
    );
  }

  Widget _pages() {
    final screen = MediaQuery.sizeOf(context);
    final density = MediaQuery.devicePixelRatioOf(context);
    final base = (screen.shortestSide * density).round().clamp(600, 1600);
    // sharper picture of the visible page while zoomed in
    final sharp = (base * _scale.clamp(1, 2.5)).round().clamp(600, 3000);
    return LayoutBuilder(
      builder: (context, size) => Stack(
        fit: StackFit.expand,
        children: [
          Listener(
            onPointerDown: (_) => _touch(1),
            onPointerUp: (_) => _touch(-1),
            onPointerCancel: (_) => _touch(-1),
            child: GestureDetector(
              onTapDown: (d) => _tapAt = d.localPosition,
              onTap: () => _tapped(size.maxWidth),
              onDoubleTapDown: (d) => _tapAt = d.localPosition,
              onDoubleTap: _doubleTapped,
              child: InteractiveViewer(
                transformationController: _zoom,
                maxScale: 5,
                minScale: 1,
                panEnabled: _scale > 1,
                onInteractionEnd: (_) {
                  final scale = _zoom.value.getMaxScaleOnAxis();
                  setState(() => _scale = scale < 1.05 ? 1 : scale);
                },
                child: PageCurlView(
                  controller: _curl,
                  itemCount: pageCount,
                  pageColor: Colors.white,
                  enableGestures:
                      _curl.isTurning || (_scale == 1 && _fingers < 2),
                  onPageChanged: _turned,
                  itemBuilder: (_, index) {
                    final number = index + 1;
                    final page = Stack(
                      fit: StackFit.expand,
                      children: [
                        PagePicture(
                          book: _open,
                          number: number,
                          pixelWidth: number == _page ? sharp : base,
                          highlights: number == _narrator.page
                              ? _narrator.current?.rects ?? const []
                              : const [],
                        ),
                        if (_bookmarks.contains(number))
                          const Positioned(
                            top: -4,
                            right: 12,
                            child: Icon(
                              Icons.bookmark,
                              color: Colors.red,
                              size: 32,
                            ),
                          ),
                        if (_notes.any((n) => n.page == number))
                          Positioned(
                            top: 0,
                            left: 0,
                            child: IconButton(
                              tooltip: 'Show notes on this page',
                              icon: const Icon(
                                Icons.sticky_note_2,
                                color: Colors.amber,
                              ),
                              onPressed: () => _pageNotes(number),
                            ),
                          ),
                      ],
                    );
                    // neighbouring pages lie underneath, out of sight
                    return ExcludeSemantics(
                      excluding: number != _page,
                      child: page,
                    );
                  },
                ),
              ),
            ),
          ),
          if (_returnTo case final page?)
            Positioned(
              bottom: 12,
              left: 0,
              right: 0,
              child: Center(
                child: InputChip(
                  avatar: const Icon(Icons.undo),
                  label: Text('Back to page $page'),
                  onPressed: () {
                    _jump(page);
                    setState(() => _returnTo = null);
                  },
                  onDeleted: () => setState(() => _returnTo = null),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _controls() {
    final chapters = chapterPages;
    final playing = _narrator.playing;
    final theme = Theme.of(context);
    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.16),
            blurRadius: 20,
            offset: const Offset(0, -6),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Text(
                    'PAGE',
                    style: theme.textTheme.labelSmall?.copyWith(
                      letterSpacing: 1.4,
                      color: theme.colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Expanded(
                    child: Slider(
                      min: 1,
                      max: pageCount < 2 ? 2 : pageCount.toDouble(),
                      value: (_sliding ?? _page).toDouble(),
                      semanticFormatterCallback: (v) => 'Page ${v.round()}',
                      onChanged: pageCount < 2
                          ? null
                          : (v) => setState(() => _sliding = v.round()),
                      onChangeEnd: (v) {
                        setState(() => _sliding = null);
                        _jump(v.round());
                      },
                    ),
                  ),
                  TextButton(
                    onPressed: _askPage,
                    child: Text('${_sliding ?? _page} / $pageCount'),
                  ),
                ],
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  PopupMenuButton<double>(
                    tooltip: 'Reading speed',
                    initialValue: _narrator.speed,
                    onSelected: _setSpeed,
                    itemBuilder: (_) => [
                      for (final speed in const [
                        0.5,
                        0.75,
                        1.0,
                        1.25,
                        1.5,
                        1.75,
                        2.0,
                      ])
                        PopupMenuItem(value: speed, child: Text('${speed}x')),
                    ],
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(
                        '${_narrator.speed}×',
                        style: theme.textTheme.labelLarge,
                      ),
                    ),
                  ),
                  if (chapters.isNotEmpty)
                    IconButton(
                      tooltip: 'Previous chapter',
                      icon: const Icon(Icons.first_page_rounded),
                      onPressed: _narrator.previousChapter,
                    ),
                  IconButton(
                    tooltip: 'Previous sentence',
                    icon: const Icon(Icons.skip_previous_rounded),
                    onPressed: _narrator.skipToPrevious,
                  ),
                  const SizedBox(width: 4),
                  IconButton.filled(
                    tooltip: playing ? 'Pause' : 'Read aloud',
                    iconSize: 30,
                    icon: Icon(
                      playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                    ),
                    onPressed: playing ? _narrator.pause : _narrator.play,
                  ),
                  const SizedBox(width: 4),
                  IconButton(
                    tooltip: 'Next sentence',
                    icon: const Icon(Icons.skip_next_rounded),
                    onPressed: _narrator.skipToNext,
                  ),
                  if (chapters.isNotEmpty)
                    IconButton(
                      tooltip: 'Next chapter',
                      icon: const Icon(Icons.last_page_rounded),
                      onPressed: _narrator.nextChapter,
                    ),
                  IconButton(
                    tooltip: 'Choose voice',
                    icon: const Icon(Icons.record_voice_over_rounded),
                    onPressed: _voices,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
