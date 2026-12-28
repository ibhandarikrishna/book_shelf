import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../data/store.dart';

/// Asks for text. Returns null when cancelled.
Future<String?> askText(
  BuildContext context, {
  required String title,
  String initial = '',
  String action = 'Save',
  bool secret = false,
  bool number = false,
  int lines = 1,
}) => showDialog<String>(
  context: context,
  builder: (_) => _TextDialog(title, initial, action, secret, number, lines),
);

class _TextDialog extends StatefulWidget {
  const _TextDialog(
    this.title,
    this.initial,
    this.action,
    this.secret,
    this.number,
    this.lines,
  );

  final String title, initial, action;
  final bool secret, number;
  final int lines;

  @override
  State<_TextDialog> createState() => _TextDialogState();
}

class _TextDialogState extends State<_TextDialog> {
  late final _text = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _submit() {
    final value = widget.secret ? _text.text : _text.text.trim();
    if (value.isNotEmpty) Navigator.pop(context, value);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: TextField(
      controller: _text,
      autofocus: true,
      obscureText: widget.secret,
      minLines: widget.lines,
      maxLines: widget.secret ? 1 : (widget.lines > 1 ? 10 : 1),
      keyboardType: widget.number
          ? TextInputType.number
          : (widget.lines > 1 ? TextInputType.multiline : null),
      onSubmitted: widget.lines > 1 ? null : (_) => _submit(),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(onPressed: _submit, child: Text(widget.action)),
    ],
  );
}

Future<bool> confirmDelete(BuildContext context, String title, String detail) =>
    confirm(context, title: title, detail: detail, action: 'Delete');

Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String detail,
  required String action,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(detail),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(action),
          ),
        ],
      ),
    ) ??
    false;

String countOfBooks(int count) => count == 1 ? '1 book' : '$count books';

Future<void> renameFolder(
  BuildContext context,
  Store store,
  ShelfFolder folder,
) async {
  final name = await askText(
    context,
    title: 'Rename category',
    initial: folder.name,
  );
  if (name == null) return;
  try {
    await store.renameFolder(folder.id, name);
  } on FolderNameTaken {
    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('You already have “$name”'),
        content: const Text('Choose a different name for this category.'),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }
}

/// Returns whether the category was deleted.
Future<bool> deleteFolder(
  BuildContext context,
  Store store,
  ShelfFolder folder,
  int count,
) async {
  final rest = (await store.folders())
      .firstWhere((folder) => folder.id == Store.unsorted)
      .name;
  if (!context.mounted) return false;
  final sure = await confirmDelete(
    context,
    'Delete “${folder.name}”?',
    count == 0
        ? 'This category is empty.'
        : 'No book is deleted. ${countOfBooks(count)} will move to “$rest”.',
  );
  if (sure) await store.deleteFolder(folder.id);
  return sure;
}

/// The file picker copies what was picked. The app has its own copy by now.
Future<void> clearPickedFiles() async {
  try {
    await FilePicker.clearTemporaryFiles();
  } on Object {
    // not every platform makes copies
  }
}

class SheetHeading extends StatelessWidget {
  const SheetHeading(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
    child: Semantics(
      header: true,
      child: Text(text, style: Theme.of(context).textTheme.titleMedium),
    ),
  );
}

/// One option out of several, with a tick when it is the chosen one.
class ChoiceTile extends StatelessWidget {
  const ChoiceTile({
    super.key,
    required this.label,
    required this.icon,
    required this.chosen,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool chosen;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    inMutuallyExclusiveGroup: true,
    checked: chosen,
    child: ListTile(
      enabled: onTap != null,
      leading: Icon(icon),
      title: Text(label),
      trailing: chosen ? const Icon(Icons.check_rounded) : null,
      onTap: onTap,
    ),
  );
}
