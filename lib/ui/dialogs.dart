import 'package:material_ui/material_ui.dart';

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

Future<bool> confirmDelete(
  BuildContext context,
  String title,
  String detail,
) async =>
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
            child: const Text('Delete'),
          ),
        ],
      ),
    ) ??
    false;
