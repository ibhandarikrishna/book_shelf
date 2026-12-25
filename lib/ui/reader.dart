import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../audio/narrator.dart';
import '../audio/speech.dart';
import '../audio/spoken_hindi.dart';
import '../audio/voice_store.dart';
import '../data/library.dart';
import '../data/store.dart';
import '../pdf/open_book.dart';
import '../pdf/sentences.dart';
import 'book_pages.dart';
import 'bookcase.dart';
import 'contents.dart';
import 'dialogs.dart';
import 'listening.dart';
import 'page_picture.dart';
import 'voice_downloads.dart';
import 'woodwork.dart';

class ReaderScreen extends StatefulWidget {
  const ReaderScreen({
    super.key,
    required this.library,
    required this.narrator,
    required this.voices,
    required this.book,
    required this.open,
    this.slide = false,
  });

  final Library library;
  final Narrator narrator;
  final VoiceStore voices;
  final Book book;
  final OpenBook open;

  /// Whether pages slide instead of curling.
  final bool slide;

  /// The setting that keeps [slide].
  static const slideSetting = 'slide';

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
  late final _pages = BookPagesController(_page - 1);
  late ReadingDirection _direction = widget.book.direction;
  late bool _slide = widget.slide;

  /// Comics are pictures, so they have no audio.
  bool get _hasAudio => widget.book.kind == BookKind.pdf;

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
    if (_hasAudio) {
      // continue the audio mid-page only if the reader is still on that page
      _narrator.openBook(
        this,
        page: _page,
        sentence: book.audioPage == _page ? book.audioSentence : 0,
        speed: book.speed,
      );
      _narrator.addListener(_followNarrator);
    }
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _store.removeListener(_load);
    _narrator.removeListener(_followNarrator);
    unawaited(
      _hasAudio
          ? _narrator.closeBook().whenComplete(_open.close)
          : _open.close(),
    );
    _zoom.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // pages do not curl while the screen is off, so catch up on return
    if (state == AppLifecycleState.resumed && _pages.page != _page - 1) {
      _pages.jumpTo(_page - 1);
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
      if (next && visible && _pages.page == page - 2 && !_pages.isTurning) {
        _pages.next();
      } else {
        _pages.jumpTo(page - 1);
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
    if (_hasAudio) unawaited(_narrator.goToPage(page));
  }

  void _jump(int page) {
    if (page == _page) return;
    _returnTo = _page;
    _show(page);
    _pages.jumpTo(page - 1);
    if (_hasAudio) unawaited(_narrator.goToPage(page));
  }

  Future<void> _skipChapter(Future<void> Function() skip) async {
    final from = _page;
    await skip();
    if (mounted && _page != from) setState(() => _returnTo = from);
  }

  void _resetZoom() {
    _zoom.value = Matrix4.identity();
    _scale = 1;
  }

  void _tapped(double width) {
    if (_scale > 1) return;
    final left = _tapAt.dx < width * 0.2, right = _tapAt.dx > width * 0.8;
    if (_direction == ReadingDirection.vertical || !left && !right) {
      setState(() => _bars = !_bars);
    } else if (right == (_direction == ReadingDirection.ltr)) {
      _pages.next();
    } else {
      _pages.previous();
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

  Future<void> _view() => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => StatefulBuilder(
      builder: (context, refresh) {
        void change(VoidCallback update) {
          setState(() {
            update();
            _resetZoom();
          });
          refresh(() {});
        }

        return SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: [
              const SheetHeading('Reading direction for this book'),
              for (final direction in ReadingDirection.values)
                ChoiceTile(
                  label: direction.label,
                  icon: switch (direction) {
                    ReadingDirection.ltr => Icons.arrow_forward_rounded,
                    ReadingDirection.rtl => Icons.arrow_back_rounded,
                    ReadingDirection.vertical => Icons.arrow_downward_rounded,
                  },
                  chosen: _direction == direction,
                  onTap: () {
                    change(() => _direction = direction);
                    _store.saveDirection(_id, direction);
                  },
                ),
              const SheetHeading('Page turning for all books'),
              for (final slide in [false, true])
                ChoiceTile(
                  label: slide ? 'Slide' : 'Curl',
                  icon: slide
                      ? Icons.swipe_rounded
                      : Icons.auto_stories_rounded,
                  chosen: _slide == slide,
                  onTap: _direction == ReadingDirection.vertical
                      ? null
                      : () {
                          change(() => _slide = slide);
                          _store.saveSetting(
                            ReaderScreen.slideSetting,
                            '$slide',
                          );
                        },
                ),
              if (_direction == ReadingDirection.vertical)
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 4, 16, 16),
                  child: Text('Not used while scrolling down.'),
                ),
            ],
          ),
        );
      },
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

  static String _voiceSetting({required bool hindi}) =>
      hindi ? 'hindi_voice' : 'reader_voice';

  Future<void> _voices() async {
    List<Voice> voices;
    try {
      voices = await _narrator.speech.voices();
    } on Exception {
      voices = const [];
    }
    final chosen = <Voice>[];
    for (final hindi in [true, false]) {
      final setting = _voiceSetting(hindi: hindi);
      final name = await _store.setting(setting);
      final locale = await _store.setting('${setting}_locale');
      final voice = name == null || locale == null
          ? voices.where((v) => v.isNatural && v.isHindi == hindi).firstOrNull
          : Voice(name, locale);
      if (voice != null) chosen.add(voice);
    }
    if (!mounted) return;
    final wasPlaying = _narrator.playing;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => VoiceSheet(
        narrator: _narrator,
        store: widget.voices,
        voices: voices,
        chosen: chosen,
        onChosen: (voice) async {
          final setting = _voiceSetting(hindi: voice.isHindi);
          await _store.saveSetting(setting, voice.name);
          await _store.saveSetting('${setting}_locale', voice.locale);
        },
      ),
    );
    if (!mounted) return;
    // a voice may still be introducing itself
    if (!_narrator.playing) await _narrator.pause();
    if (wasPlaying) await _narrator.play();
  }

  /// Languages whose voice was offered since the app started.
  static final _offered = <VoicePack>{};

  Future<void> _play() async {
    final words = (await sentences(_page)).map((s) => s.text).join(' ');
    final pack = isHindi(words) ? VoicePack.hindi : VoicePack.english;
    if (!mounted) return;
    if (words.isNotEmpty && !widget.voices.has(pack) && _offered.add(pack)) {
      final start = await showModalBottomSheet<bool>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (_) => VoiceOffer(voices: widget.voices, pack: pack),
      );
      if (start != true || !mounted) return;
    }
    await _narrator.play();
  }

  Future<void> _speeds() => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => SpeedSheet(speed: _narrator.speed, onChanged: _setSpeed),
  );

  Future<void> _setSpeed(double speed) async {
    await _store.saveSpeed(_id, speed);
    await _narrator.setSpeed(speed);
  }

  // ----------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    final marked = _bookmarks.contains(_page);
    return Scaffold(
      backgroundColor: Wood.walnut.page,
      appBar: !_bars
          ? null
          : WoodAppBar(
              title: title,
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
                  tooltip: 'Page turning and direction',
                  icon: const Icon(Icons.menu_book_rounded),
                  onPressed: _view,
                ),
                IconButton(
                  tooltip: 'Chapters, bookmarks and notes',
                  icon: const Icon(Icons.toc),
                  onPressed: _contents,
                ),
              ],
            ),
      body: WoodBackdrop(
        wood: Wood.walnut,
        child: SafeArea(child: _content()),
      ),
      bottomNavigationBar: _bars ? _controls() : null,
    );
  }

  Widget _content() {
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
                child: _onDesk(
                  size.biggest,
                  BookPages(
                    controller: _pages,
                    pageCount: pageCount,
                    aspectRatio: (index) => _open.aspectRatio(index + 1),
                    direction: _direction,
                    slide: _slide,
                    pageColor: _hasAudio ? Colors.white : Colors.black,
                    enabled: _scale == 1 && _fingers < 2,
                    onPageChanged: _turned,
                    pageBuilder: (_, index) {
                      final number = index + 1;
                      return Stack(
                        fit: StackFit.expand,
                        children: [
                          PagePicture(
                            book: _open,
                            number: number,
                            pixelWidth: number == _page ? sharp : base,
                            highlights: _hasAudio && number == _narrator.page
                                ? _narrator.current?.rects ?? const []
                                : const [],
                          ),
                          if (_bookmarks.contains(number))
                            const Positioned(
                              top: 0,
                              right: 16,
                              child: Ribbon(),
                            ),
                          if (_notes.any((n) => n.page == number))
                            Positioned(
                              top: 0,
                              left: 0,
                              child: IconButton(
                                tooltip: 'Show notes on this page',
                                icon: const Icon(
                                  Icons.sticky_note_2_rounded,
                                  color: Color(0xFFE0A526),
                                  shadows: [
                                    Shadow(color: Wood.ink, blurRadius: 1.5),
                                  ],
                                ),
                                onPressed: () => _pageNotes(number),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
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

  /// Most pages of a book share one shape. The middle of a sample ignores the
  /// odd cover or double page.
  late final double _shape = () {
    final step = (pageCount / 25).ceil();
    final shapes = [
      for (var page = 1; page <= pageCount; page += step)
        _open.aspectRatio(page),
    ]..sort();
    return shapes[shapes.length ~/ 2];
  }();

  /// Lays the open book on the desk. Swipes beside a narrow page turn it too.
  Widget _onDesk(Size desk, Widget pages) {
    final scrolling = _direction == ReadingDirection.vertical;
    final space = Size(desk.width - 12, desk.height - 16);
    final page = scrolling
        ? desk
        : applyBoxFit(BoxFit.contain, Size(_shape, 1), space).destination;
    return Stack(
      alignment: Alignment.center,
      children: [
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onHorizontalDragEnd: _scale > 1 || scrolling
                ? null
                : (drag) {
                    final speed = drag.primaryVelocity ?? 0;
                    if (speed.abs() < 200) return;
                    (speed < 0) == (_direction == ReadingDirection.ltr)
                        ? _pages.next()
                        : _pages.previous();
                  },
          ),
        ),
        SizedBox.fromSize(
          size: page,
          child: CustomPaint(
            painter: scrolling ? null : const PageStackPainter(),
            child: pages,
          ),
        ),
      ],
    );
  }

  Widget _controls() {
    final chapter = _chapters.where((c) => c.page <= _page).lastOrNull;
    return CustomPaint(
      painter: const ShelfEdgePainter(),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: 8),
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 12, 8, 0),
              child: Paper(
                padding: const EdgeInsets.fromLTRB(4, 6, 4, 6),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (chapter != null)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                        child: Text(
                          chapter.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: handFont,
                            fontSize: 17,
                            height: 1.2,
                            color: Wood.softInk,
                          ),
                        ),
                      ),
                    _pageSlider(),
                    if (_hasAudio) _audioButtons(),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _pageSlider() => Row(
    children: [
      Expanded(
        child: Directionality(
          textDirection: _direction == ReadingDirection.rtl
              ? TextDirection.rtl
              : TextDirection.ltr,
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
      ),
      TextButton(
        style: TextButton.styleFrom(foregroundColor: Wood.ink),
        onPressed: _askPage,
        child: Text('${_sliding ?? _page} / $pageCount'),
      ),
    ],
  );

  /// Every button gets an equal share of the width, so the row always fits.
  Widget _audioButtons() {
    final playing = _narrator.playing;
    Widget button(String tooltip, IconData icon, VoidCallback onPressed) =>
        IconButton(
          tooltip: tooltip,
          color: Wood.ink,
          padding: EdgeInsets.zero,
          icon: Icon(icon),
          onPressed: onPressed,
        );
    return Row(
      children: [
        for (final child in [
          Tooltip(
            message: 'Reading speed',
            child: TextButton(
              style: TextButton.styleFrom(
                foregroundColor: Wood.ink,
                padding: EdgeInsets.zero,
                minimumSize: const Size(36, 48),
              ),
              onPressed: _speeds,
              child: FittedBox(
                child: Text(
                  speedLabel(_narrator.speed),
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
          if (chapterPages.isNotEmpty)
            button(
              'Previous chapter',
              Icons.first_page_rounded,
              () => _skipChapter(_narrator.previousChapter),
            ),
          button(
            'Previous sentence',
            Icons.skip_previous_rounded,
            _narrator.skipToPrevious,
          ),
          IconButton.filled(
            tooltip: playing ? 'Pause' : 'Read aloud',
            style: IconButton.styleFrom(
              backgroundColor: Wood.accent,
              foregroundColor: Wood.cream,
              side: const BorderSide(color: Wood.ink, width: 1.4),
            ),
            padding: EdgeInsets.zero,
            iconSize: 30,
            icon: Icon(
              playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
            ),
            onPressed: playing ? _narrator.pause : _play,
          ),
          button(
            'Next sentence',
            Icons.skip_next_rounded,
            _narrator.skipToNext,
          ),
          if (chapterPages.isNotEmpty)
            button(
              'Next chapter',
              Icons.last_page_rounded,
              () => _skipChapter(_narrator.nextChapter),
            ),
          button('Choose voice', Icons.record_voice_over_rounded, _voices),
        ])
          Expanded(child: Center(child: child)),
      ],
    );
  }
}
