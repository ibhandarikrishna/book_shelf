import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../pdf/open_book.dart';
import 'bookcase.dart';
import 'page_picture.dart';
import 'woodwork.dart';

/// All pages of a book as small pictures. Closes with the number of the page
/// that was chosen as the cover.
class CoverPagesScreen extends StatelessWidget {
  const CoverPagesScreen({super.key, required this.book});

  final OpenBook book;

  static const _widest = 150.0;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Wood.of(context).page,
    appBar: const WoodAppBar(title: 'Choose a cover page'),
    body: SafeArea(
      bottom: false,
      child: GridView.builder(
        padding: EdgeInsets.fromLTRB(
          14,
          14,
          14,
          MediaQuery.paddingOf(context).bottom + 20,
        ),
        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: _widest,
          mainAxisSpacing: 14,
          crossAxisSpacing: 14,
          childAspectRatio: 0.66,
        ),
        itemCount: book.pageCount,
        itemBuilder: (context, index) => _PageTile(
          book: book,
          number: index + 1,
          pixelWidth: (_widest * MediaQuery.devicePixelRatioOf(context))
              .round(),
        ),
      ),
    ),
  );
}

class _PageTile extends StatefulWidget {
  const _PageTile({
    required this.book,
    required this.number,
    required this.pixelWidth,
  });

  final OpenBook book;
  final int number, pixelWidth;

  @override
  State<_PageTile> createState() => _PageTileState();
}

class _PageTileState extends State<_PageTile> {
  /// Pages that only fly past while scrolling are not drawn.
  late final Timer _wait;
  bool _show = false;

  @override
  void initState() {
    super.initState();
    _wait = Timer(
      const Duration(milliseconds: 150),
      () => setState(() => _show = true),
    );
  }

  @override
  void dispose() {
    _wait.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: 'Use page ${widget.number} as the cover',
    excludeSemantics: true,
    onTap: _choose,
    child: Paper(
      child: InkWell(
        onTap: _choose,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(6, 6, 6, 4),
          child: Column(
            children: [
              Expanded(
                child: _show
                    ? PagePicture(
                        book: widget.book,
                        number: widget.number,
                        pixelWidth: widget.pixelWidth,
                      )
                    : const SizedBox.expand(),
              ),
              const SizedBox(height: 2),
              Text(
                '${widget.number}',
                textScaler: MediaQuery.textScalerOf(context)
                    .clamp(maxScaleFactor: 1.6),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  void _choose() => Navigator.pop(context, widget.number);
}
