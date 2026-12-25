import 'package:pdfrx/pdfrx.dart';

import 'sentences.dart';

/// How a chapter was found, shown to the reader.
enum ChapterSource {
  outline('PDF outline'),
  links('Links on the contents page'),
  text('Read from the contents page'),
  unverified('Read from the contents page, please check'),
  manual('Added by you');

  const ChapterSource(this.label);
  final String label;
}

class FoundChapter {
  const FoundChapter(this.title, this.page, this.level, this.source);

  final String title;

  /// 1-based page in the PDF.
  final int page;
  final int level;
  final ChapterSource source;
}

/// An entry on a printed contents page. [printedPage] is the number in the
/// book, which often differs from the PDF page.
class ContentsEntry {
  const ContentsEntry(this.title, this.printedPage);

  final String title;
  final int printedPage;
}

typedef PageTextLoader = Future<PdfPageRawText?> Function(int page);

Future<List<FoundChapter>> findChapters(
  PdfDocument doc,
  PageTextLoader loadText,
) async {
  final outline = <FoundChapter>[];
  void walk(List<PdfOutlineNode> nodes, int level) {
    for (final node in nodes) {
      final page = node.dest?.pageNumber;
      final title = _clean(node.title);
      if (page != null &&
          page >= 1 &&
          page <= doc.pages.length &&
          title.isNotEmpty) {
        outline.add(FoundChapter(title, page, level, ChapterSource.outline));
      }
      walk(node.children, level + 1);
    }
  }

  walk(await doc.loadOutline(), 0);
  if (outline.length >= 2) return outline;

  final contents = await findContentsPages(doc.pages.length, loadText);
  if (contents.isEmpty) return outline;

  final linked = <FoundChapter>[];
  for (final n in contents) {
    final text = await loadText(n);
    if (text == null) continue;
    linked.addAll(await _linkedChapters(doc.pages[n - 1], text));
  }
  if (linked.length >= 2) return linked;

  final entries = <ContentsEntry>[
    for (final n in contents)
      if (await loadText(n) case final text?) ...parseContents(text.fullText),
  ];
  final ordered = keepAscending(entries);
  if (ordered.length < 2) return outline;
  return locateEntries(
    ordered,
    pageCount: doc.pages.length,
    firstPage: contents.last + 1,
    loadText: loadText,
  );
}

final _heading = RegExp(
  r'^\s*(table\s+of\s+contents|contents|index)\s*$',
  caseSensitive: false,
  multiLine: true,
);

/// Finds the printed contents page near the front, and its following pages.
Future<List<int>> findContentsPages(
  int pageCount,
  PageTextLoader loadText,
) async {
  final last = pageCount < 40 ? pageCount : 40;
  for (var n = 1; n <= last; n++) {
    final text = (await loadText(n))?.fullText ?? '';
    if (!_heading.hasMatch(text.replaceAll('\r', ''))) continue;
    final pages = [n];
    for (var next = n + 1; next <= pageCount && next < n + 10; next++) {
      final more = (await loadText(next))?.fullText ?? '';
      if (parseContents(more).length < 3) break;
      pages.add(next);
    }
    return pages;
  }
  return [];
}

Future<List<FoundChapter>> _linkedChapters(
  PdfPage page,
  PdfPageRawText text,
) async {
  final links = await page.loadLinks(enableAutoLinkDetection: false);
  final result = <FoundChapter>[];
  for (final line in linesOf(text)) {
    final bounds = line.bounds;
    if (bounds == null) continue;
    for (final link in links) {
      final target = link.dest?.pageNumber;
      if (target == null || target < 1) continue;
      if (!link.rects.any(
        (r) =>
            r.containsPoint(bounds.center) ||
            (r.overlaps(bounds) && r.containsXy(r.center.x, bounds.center.y)),
      )) {
        continue;
      }
      final title = _clean(
        line.text.replaceFirst(RegExp(r'[\s.·•…_]*\d{0,4}\s*$'), ''),
      );
      if (RegExp(r'\p{L}', unicode: true).hasMatch(title)) {
        result.add(FoundChapter(title, target, 0, ChapterSource.links));
      }
      break;
    }
  }
  return result;
}

final _entry = RegExp(r'^(.*\p{L}.*?)[\s.·•…_\-–]+(\d{1,4})$', unicode: true);

/// Reads lines such as "Chapter 3 ..... 45", including entries whose page
/// number was extracted on the following line.
List<ContentsEntry> parseContents(String text) {
  final result = <ContentsEntry>[];
  String? pending;
  for (final raw in text.split(RegExp(r'[\r\n]+'))) {
    final line = raw.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (line.isEmpty || _heading.hasMatch(line)) continue;
    final match = _entry.firstMatch(line);
    if (match != null && _clean(match[1]!).length <= 120) {
      final title = _clean(match[1]!);
      // "Chapter 3" alone is a title whose number is not a page number
      if (!RegExp(
        r'^(chapter|part|book|section)$',
        caseSensitive: false,
      ).hasMatch(title)) {
        result.add(ContentsEntry(title, int.parse(match[2]!)));
        pending = null;
        continue;
      }
    }
    final number = RegExp(r'^[.\s·…]*(\d{1,4})$').firstMatch(line);
    if (number != null) {
      if (pending != null) {
        result.add(ContentsEntry(pending, int.parse(number[1]!)));
      }
      pending = null;
    } else {
      final title = _clean(line);
      pending = title.isEmpty || title.length > 120 ? null : title;
    }
  }
  return result;
}

/// Drops entries that would make page numbers go backwards. Keeps the longest
/// ascending run, so one wrong number cannot remove all the entries after it.
List<ContentsEntry> keepAscending(List<ContentsEntry> entries) {
  if (entries.isEmpty) return [];
  final best = List.filled(entries.length, 1);
  final previous = List.filled(entries.length, -1);
  var end = 0;
  for (var i = 0; i < entries.length; i++) {
    for (var j = 0; j < i; j++) {
      if (entries[j].printedPage <= entries[i].printedPage &&
          best[j] + 1 > best[i]) {
        best[i] = best[j] + 1;
        previous[i] = j;
      }
    }
    if (best[i] > best[end]) end = i;
  }
  final result = <ContentsEntry>[];
  for (var i = end; i >= 0; i = previous[i]) {
    result.add(entries[i]);
  }
  return result.reversed.toList();
}

/// Works out the difference between printed and PDF page numbers by looking
/// for the chapter titles on the pages themselves.
Future<List<FoundChapter>> locateEntries(
  List<ContentsEntry> entries, {
  required int pageCount,
  required int firstPage,
  required PageTextLoader loadText,
}) async {
  final heads = <int, String>{};
  Future<bool> hasTitle(int page, String title) async {
    if (page < firstPage || page > pageCount) return false;
    final head = heads[page] ??= _head((await loadText(page))?.fullText ?? '');
    final key = _key(title);
    return key.length >= 3 && head.contains(key);
  }

  final sample = entries.take(8).toList();
  final votes = <int, int>{};
  for (var offset = -5; offset <= 60; offset++) {
    for (final e in sample) {
      if (await hasTitle(e.printedPage + offset, e.title)) {
        votes[offset] = (votes[offset] ?? 0) + 1;
      }
    }
  }
  // On a tie the smallest offset wins: running headers repeat the title on
  // later pages, and the chapter starts on the first of them.
  var offset = 0, most = 0;
  for (final MapEntry(:key, :value) in votes.entries) {
    if (value > most) {
      offset = key;
      most = value;
    }
  }

  final result = <FoundChapter>[];
  for (final e in entries) {
    final expected = e.printedPage + offset;
    int? found;
    for (final delta in const [0, 1, -1, 2, -2]) {
      if (await hasTitle(expected + delta, e.title)) {
        found = expected + delta;
        break;
      }
    }
    final page = found ?? expected;
    if (page < 1 || page > pageCount) continue;
    result.add(
      FoundChapter(
        e.title,
        page,
        0,
        found == null ? ChapterSource.unverified : ChapterSource.text,
      ),
    );
  }
  return result;
}

String _clean(String s) => s
    .replaceAll(RegExp(r'[\u0000-\u001f\u00ad\ufffe]'), ' ')
    .replaceAll(RegExp(r'[\s.·•…_]{2,}$|[\s·•…_]+$'), '')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

String _key(String s) =>
    s.toLowerCase().replaceAll(RegExp(r'[^\p{L}\p{N}]', unicode: true), '');

String _head(String text) =>
    _key(text.length > 600 ? text.substring(0, 600) : text);
