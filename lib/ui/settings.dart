import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../audio/voice_store.dart';
import '../data/app_lock.dart';
import '../data/backup.dart';
import '../data/library.dart';
import '../data/store.dart';
import 'arrange.dart';
import 'bookcase.dart';
import 'dialogs.dart';
import 'shelf_decor.dart';
import 'voice_downloads.dart';
import 'woodwork.dart';

/// Categories, voices, app lock and backups.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    super.key,
    required this.library,
    required this.lock,
    required this.voices,
  });

  final Library library;
  final AppLock lock;
  final VoiceStore voices;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  Store get _store => widget.library.store;
  List<ShelfFolder> _folders = const [];
  Map<int, int> _counts = const {};
  String? _busy;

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
    final folders = await _store.folders();
    final counts = <int, int>{};
    for (final book in await _store.books()) {
      counts.update(book.folderId, (n) => n + 1, ifAbsent: () => 1);
    }
    if (!mounted) return;
    setState(() {
      _folders = folders;
      _counts = counts;
    });
  }

  void _say(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _addFolder() async {
    final name = await askText(
      context,
      title: 'Create a shelf category',
      action: 'Create',
    );
    if (name != null) await _store.createFolder(name);
  }

  // ------------------------------------------------------------------ lock

  Future<void> _setLock(bool on) async {
    if (!on) {
      await widget.lock.remove();
      _say('App lock is off.');
      return;
    }
    if (!await widget.lock.owner.available) {
      if (!mounted) return;
      final sure = await confirm(
        context,
        title: 'No way back if you forget it',
        detail:
            'This phone has no fingerprint, face or PIN lock. If you forget '
            'the app password, the only way in is to reinstall the app, which '
            'erases your books. Save a backup first.',
        action: 'Continue',
      );
      if (!sure) return;
    }
    await _choosePassword();
  }

  Future<void> _choosePassword() async {
    if (!mounted) return;
    final password = await askText(
      context,
      title: 'Choose a password',
      action: 'Next',
      secret: true,
    );
    if (password == null || !mounted) return;
    if (password.length < 4) {
      _say('Use at least 4 characters.');
      return;
    }
    final again = await askText(
      context,
      title: 'Type it again',
      action: 'Save',
      secret: true,
    );
    if (again == null) return;
    if (again != password) {
      _say('The two passwords were different. Nothing was changed.');
      return;
    }
    await widget.lock.setPassword(password);
    _say('App lock is on.');
  }

  // --------------------------------------------------------------- backups

  Future<void> _work(String label, Future<void> Function() work) async {
    setState(() => _busy = label);
    try {
      await work();
    } on InvalidBackup {
      _say('That file is not a Book Shelf backup.');
    } on Exception {
      _say('$label failed. Check that there is enough free space.');
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _save() => _work('Saving the backup', () async {
    final folder = await Directory.systemTemp.createTemp('backup');
    try {
      final file = File(p.join(folder.path, 'backup.zip'));
      await writeBackup(widget.library, file);
      final day = DateTime.now().toIso8601String().substring(0, 10);
      final name = 'book-shelf-backup-$day.zip';
      final saved = FilePicker.supportsSaveFileFromStream
          ? await FilePicker.saveFileFromStream(
              fileName: name,
              mimeType: 'application/zip',
              data: file.openRead().map(Uint8List.fromList),
            )
          : await FilePicker.saveFile(
              fileName: name,
              mimeType: 'application/zip',
              bytes: await file.readAsBytes(),
            );
      if (saved != null) _say('Backup saved.');
    } finally {
      await folder.delete(recursive: true);
    }
  });

  Future<void> _restore() => _work('Restoring the backup', () async {
    final path = (await FilePicker.pickFile())?.path;
    if (path == null) return;
    try {
      final added = await restoreBackup(widget.library, File(path));
      _say(switch (added) {
        0 => 'Every book in the backup was already on your shelf.',
        1 => '1 book was added back.',
        _ => '$added books were added back.',
      });
    } finally {
      await clearPickedFiles();
    }
  });

  Widget _folderTile(ShelfFolder folder) => ListTile(
    leading: const Icon(Icons.folder_outlined),
    title: Text(folder.name),
    subtitle: Text(countOfBooks(_counts[folder.id] ?? 0)),
    trailing: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: 'Rename ${folder.name}',
          icon: const Icon(Icons.edit_outlined),
          onPressed: () => renameFolder(context, _store, folder),
        ),
        if (folder.id != Store.unsorted)
          IconButton(
            tooltip: 'Delete ${folder.name}',
            icon: const Icon(Icons.delete_outline_rounded),
            onPressed: () =>
                deleteFolder(context, _store, folder, _counts[folder.id] ?? 0),
          ),
      ],
    ),
  );

  Widget _lockTiles() => ListenableBuilder(
    listenable: widget.lock,
    builder: (context, _) => Column(
      children: [
        SwitchListTile(
          secondary: const Icon(Icons.lock_outline_rounded),
          title: const Text('Ask for a password'),
          subtitle: const Text(
            'When the app opens, and after 30 seconds away. If you forget it, '
            'your phone’s fingerprint, face or PIN also works.',
          ),
          value: widget.lock.enabled,
          onChanged: _setLock,
        ),
        if (widget.lock.enabled)
          Semantics(
            container: true,
            child: ListTile(
              leading: const Icon(Icons.password_rounded),
              title: const Text('Change the password'),
              onTap: _choosePassword,
            ),
          ),
      ],
    ),
  );

  /// One group of settings, as a shelf of the bookcase.
  Widget _shelf(String label, int look, List<Widget> rows) => ShelfBay(
    seed: 200 + look * 17,
    tag: ShelfTag(label: label, look: ShelfLook.of(look)),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(2, 14, 2, 8),
      child: Paper(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: rows,
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: _busy == null,
    child: Scaffold(
      backgroundColor: Wood.of(context).page,
      appBar: const WoodAppBar(title: 'Settings'),
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900),
            child: AbsorbPointer(
              absorbing: _busy != null,
              child: CustomScrollView(
                slivers: [
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(10, 14, 10, 0),
                    sliver: SliverList.list(
                      children: [
                        if (_busy case final busy?)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 14),
                            child: Paper(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('$busy…'),
                                  const SizedBox(height: 8),
                                  const LinearProgressIndicator(),
                                ],
                              ),
                            ),
                          ),
                        _shelf('Categories', 1, [
                          for (final folder in _folders) _folderTile(folder),
                          ListTile(
                            leading: const Icon(
                              Icons.create_new_folder_outlined,
                            ),
                            title: const Text('Create a category'),
                            onTap: _addFolder,
                          ),
                          ListTile(
                            leading: const Icon(Icons.swap_vert_rounded),
                            title: const Text('Arrange shelves'),
                            subtitle: const Text(
                              'Put categories and books in your own order.',
                            ),
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute<void>(
                                builder: (_) =>
                                    ArrangeScreen(library: widget.library),
                              ),
                            ),
                          ),
                        ]),
                        _shelf('Voices', 6, [
                          for (final pack in VoicePack.values)
                            VoicePackTile(voices: widget.voices, pack: pack),
                          const VoiceLicenceTile(),
                        ]),
                        _shelf('App lock', 5, [_lockTiles()]),
                        _shelf('Backup', 2, [
                          ListTile(
                            leading: const Icon(Icons.save_alt_rounded),
                            title: const Text('Save a backup'),
                            subtitle: const Text(
                              'One file with your books, notes, bookmarks and '
                              'places. You choose where it goes. The app password '
                              'does not protect it.',
                            ),
                            onTap: _save,
                          ),
                          ListTile(
                            leading: const Icon(Icons.restore_rounded),
                            title: const Text('Restore a backup'),
                            subtitle: const Text(
                              'Adds back what is missing. Nothing on your shelf is '
                              'removed.',
                            ),
                            onTap: _restore,
                          ),
                        ]),
                      ],
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    sliver: SliverBookcaseEnd(
                      bottom: MediaQuery.paddingOf(context).bottom + 16,
                      deck: PropDeck(screen: 1),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
