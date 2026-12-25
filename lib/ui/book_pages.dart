import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';
import 'package:paper_curl/paper_curl.dart';

import '../data/store.dart';

/// Turns the pages of [BookPages] from code. Pages count from 0.
class BookPagesController {
  BookPagesController(this._page);

  _BookPagesState? _view;
  int _page;

  int get page => _view?._page ?? _page;
  bool get isTurning => _view?._turning ?? false;

  void next() => _view?._step(1);
  void previous() => _view?._step(-1);

  void jumpTo(int page) {
    _page = page;
    _view?._jumpTo(page);
  }
}

/// The pages of a book, turned by curling or sliding, or scrolled downwards.
class BookPages extends StatefulWidget {
  const BookPages({
    super.key,
    required this.controller,
    required this.pageCount,
    required this.aspectRatio,
    required this.pageBuilder,
    required this.onPageChanged,
    required this.direction,
    required this.slide,
    required this.enabled,
    required this.pageColor,
  });

  final BookPagesController controller;
  final int pageCount;

  /// Width divided by height of a page.
  final double Function(int index) aspectRatio;
  final IndexedWidgetBuilder pageBuilder;

  /// Called when the reader, not the controller's jump, reaches a page.
  final ValueChanged<int> onPageChanged;
  final ReadingDirection direction;
  final bool slide;

  /// Whether a finger can turn pages. Off while zoomed in.
  final bool enabled;
  final Color pageColor;

  @override
  State<BookPages> createState() => _BookPagesState();
}

class _BookPagesState extends State<BookPages> {
  late int _page = widget.controller._page;
  PageCurlController? _curl;
  PageController? _slide;
  ScrollController? _scroll;

  /// Where each page starts when scrolling down, plus the end of the last one.
  List<double> _starts = const [];
  double _width = 0;
  double _height = 0;

  /// False while the controller moves the list, so that it does not report
  /// the pages it passes.
  bool _scrolledByHand = false;

  static const _time = Duration(milliseconds: 280);
  static const _space = 10.0;

  bool get _vertical => widget.direction == ReadingDirection.vertical;
  bool get _mirrored => widget.direction == ReadingDirection.rtl;
  bool get _turning => _curl?.isTurning ?? false;

  @override
  void initState() {
    super.initState();
    widget.controller._view = this;
  }

  @override
  void didUpdateWidget(BookPages old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      old.controller._view = null;
      widget.controller._view = this;
    }
    if (old.direction != widget.direction || old.slide != widget.slide) {
      _release();
    }
  }

  @override
  void dispose() {
    // a new view may have taken over the controller already
    if (identical(widget.controller._view, this)) {
      widget.controller._view = null;
    }
    _release();
    super.dispose();
  }

  /// The old view still uses its controller until this frame is drawn.
  void _release() {
    final old = [_curl, _slide, _scroll];
    _curl = null;
    _slide = null;
    _scroll = null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final controller in old) {
        controller?.dispose();
      }
    });
  }

  void _reached(int page) {
    if (page == _page) return;
    _page = widget.controller._page = page;
    widget.onPageChanged(page);
  }

  void _step(int by) {
    final page = _page + by;
    if (page < 0 || page >= widget.pageCount) return;
    if (_curl case final curl?) {
      by > 0 ? curl.nextPage() : curl.previousPage();
    } else if (_slide case final slide? when slide.hasClients) {
      slide.animateToPage(page, duration: _time, curve: Curves.easeOut);
    } else if (_scroll case final scroll? when scroll.hasClients) {
      _scrolledByHand = false;
      scroll.animateTo(
        _starts[page].clamp(0, scroll.position.maxScrollExtent),
        duration: _time,
        curve: Curves.easeOut,
      );
      _reached(page);
    }
  }

  void _jumpTo(int page) {
    _page = page;
    _curl?.jumpToPage(page);
    if (_slide case final slide? when slide.hasClients) slide.jumpToPage(page);
    if (_scroll case final scroll? when scroll.hasClients) {
      _scrolledByHand = false;
      scroll.jumpTo(_starts[page].clamp(0, scroll.position.maxScrollExtent));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_vertical) return _scrolling();
    return widget.slide ? _sliding() : _curling();
  }

  /// The curl only knows books that open to the left, so a right-to-left book
  /// is mirrored, and each page is mirrored back.
  Widget _curling() => Transform.flip(
    flipX: _mirrored,
    child: PageCurlView(
      controller: _curl ??= PageCurlController(initialPage: _page),
      itemCount: widget.pageCount,
      pageColor: widget.pageColor,
      backColor: const Color(0xFFF7F1E3),
      enableGestures: _turning || widget.enabled,
      onPageChanged: _reached,
      itemBuilder: (context, index) => Transform.flip(
        flipX: _mirrored,
        child: _page == index
            ? widget.pageBuilder(context, index)
            // neighbouring pages lie underneath, out of sight
            : ExcludeSemantics(child: widget.pageBuilder(context, index)),
      ),
    ),
  );

  Widget _sliding() => PageView.builder(
    controller: _slide ??= PageController(initialPage: _page),
    reverse: _mirrored,
    allowImplicitScrolling: true,
    physics: widget.enabled ? null : const NeverScrollableScrollPhysics(),
    itemCount: widget.pageCount,
    onPageChanged: _reached,
    itemBuilder: (context, index) => ColoredBox(
      color: widget.pageColor,
      child: widget.pageBuilder(context, index),
    ),
  );

  Widget _scrolling() => LayoutBuilder(
    builder: (context, size) {
      _height = size.maxHeight;
      if (_width != size.maxWidth || _starts.isEmpty) {
        _width = size.maxWidth;
        var end = 0.0;
        _starts = [
          0,
          for (var i = 0; i < widget.pageCount; i++)
            end += _width / widget.aspectRatio(i) + _space,
        ];
        if (_scroll != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) => _jumpTo(_page));
        }
      }
      final scroll = _scroll ??= ScrollController(
        initialScrollOffset: _starts[_page],
      );
      return NotificationListener<ScrollNotification>(
        onNotification: _scrolled,
        child: ListView.builder(
          controller: scroll,
          physics: widget.enabled ? null : const NeverScrollableScrollPhysics(),
          itemCount: widget.pageCount,
          itemExtentBuilder: (index, _) => index < widget.pageCount
              ? _starts[index + 1] - _starts[index]
              : null,
          itemBuilder: (context, index) => Padding(
            padding: const EdgeInsets.only(bottom: _space),
            child: ColoredBox(
              color: widget.pageColor,
              child: widget.pageBuilder(context, index),
            ),
          ),
        ),
      );
    },
  );

  bool _scrolled(ScrollNotification event) {
    if (event.depth != 0) return false;
    if (event is UserScrollNotification &&
        event.direction != ScrollDirection.idle) {
      _scrolledByHand = true;
    }
    if (!_scrolledByHand || event is! ScrollUpdateNotification) return false;
    final position = event.metrics;
    if (position.pixels >= position.maxScrollExtent) {
      _reached(widget.pageCount - 1);
      return false;
    }
    // the page a third of the way down the screen is the one being read
    final line = position.pixels + _height / 3;
    var low = 0, high = widget.pageCount - 1;
    while (low < high) {
      final middle = (low + high + 1) ~/ 2;
      _starts[middle] <= line ? low = middle : high = middle - 1;
    }
    _reached(low);
    return false;
  }
}
