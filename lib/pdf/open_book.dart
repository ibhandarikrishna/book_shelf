import 'dart:async';
import 'dart:ui' as ui;

import 'package:pdfrx/pdfrx.dart';

import 'sentences.dart';

/// An open PDF with small caches for its text and page pictures.
class OpenBook {
  OpenBook(this.document);

  final PdfDocument document;
  final _texts = <int, Future<PdfPageRawText?>>{};
  final _images = <(int, int), Future<ui.Image?>>{};
  bool _closed = false;

  int get pageCount => document.pages.length;
  PdfPage page(int number) => document.pages[number - 1];

  Future<PdfPageRawText?> text(int number) =>
      _cached(_texts, number, 24, () => page(number).loadText());

  Future<List<Sentence>> sentences(int number) async {
    final own = await text(number);
    if (own == null) return [];
    final edges = <String>{};
    for (final n in [number - 2, number - 1, number + 1, number + 2]) {
      if (n < 1 || n > pageCount) continue;
      final other = await text(n);
      if (other != null) edges.addAll(edgeLines(other));
    }
    return sentencesOf(own, neighbourEdges: edges);
  }

  /// Returns a picture the caller owns and must dispose.
  Future<ui.Image?> image(int number, int width) async {
    final shared = await _cached(
      _images,
      (number, width),
      6,
      () => renderPage(page(number), width),
      onEvict: (image) => image?.dispose(),
    );
    if (_closed || shared == null) return null;
    return shared.clone();
  }

  Future<void> close() async {
    _closed = true;
    for (final f in _images.values) {
      unawaited(f.then((i) => i?.dispose(), onError: (_) {}));
    }
    _images.clear();
    _texts.clear();
    await document.dispose();
  }

  Future<T> _cached<K, T>(
    Map<K, Future<T>> cache,
    K key,
    int limit,
    Future<T> Function() load, {
    void Function(T)? onEvict,
  }) {
    final hit = cache.remove(key);
    final value = hit ?? load();
    cache[key] = value;
    if (cache.length > limit) {
      final old = cache.remove(cache.keys.first);
      if (old != null && onEvict != null) unawaited(_evict(old, onEvict));
    }
    return value;
  }
}

/// Waits a moment, so that callers already waiting can clone the value first.
Future<void> _evict<T>(Future<T> old, void Function(T) onEvict) async {
  try {
    final value = await old;
    await Future<void>.delayed(const Duration(seconds: 1));
    onEvict(value);
  } on Exception {
    // it never loaded, so there is nothing to release
  }
}

Future<ui.Image?> renderPage(PdfPage page, int width) async {
  final height = (width * page.height / page.width).round();
  final rendered = await page.render(
    fullWidth: width.toDouble(),
    fullHeight: height.toDouble(),
    width: width,
    height: height,
    backgroundColor: 0xffffffff,
  );
  if (rendered == null) return null;
  try {
    return await rendered.createImage();
  } finally {
    rendered.dispose();
  }
}
