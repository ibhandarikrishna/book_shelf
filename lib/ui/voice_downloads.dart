import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../audio/voice_store.dart';
import 'dialogs.dart';

String megabytes(int bytes) => '${(bytes / 1000000).round()} MB';

/// One language in the list of voices: get it, watch it arrive, or delete it.
class VoicePackTile extends StatelessWidget {
  const VoicePackTile({super.key, required this.voices, required this.pack});

  final VoiceStore voices;
  final VoicePack pack;

  Future<void> _delete(BuildContext context) async {
    final sure = await confirm(
      context,
      title: 'Delete the ${pack.label} voices?',
      detail:
          'This frees ${megabytes(pack.size)}. Your phone’s own voice reads '
          'instead, and you can download these again at any time.',
      action: 'Delete',
    );
    if (sure) await voices.delete(pack);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: voices,
    builder: (context, _) {
      final state = voices.stateOf(pack);
      return ListTile(
        leading: const Icon(Icons.record_voice_over_outlined),
        title: Text(pack.label),
        subtitle: switch (state) {
          VoiceInstalled() => Text(
            '${pack.voices} natural voices · ${megabytes(pack.size)} used',
          ),
          VoiceDownloading(:final progress) => Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                LinearProgressIndicator(
                  value: progress,
                  minHeight: 6,
                  borderRadius: BorderRadius.circular(4),
                  semanticsLabel: 'Downloading ${pack.label}',
                ),
                const SizedBox(height: 4),
                Text('Downloading, ${(progress * 100).floor()}%'),
              ],
            ),
          ),
          VoiceMissing(:final problem, :final begun) => Text(
            problem ??
                (begun
                    ? 'The download is not finished yet.'
                    : '${pack.voices} natural voices · '
                          'download up to ${megabytes(pack.size)}'),
          ),
        },
        trailing: switch (state) {
          VoiceInstalled() => IconButton(
            tooltip: 'Delete ${pack.label}',
            icon: const Icon(Icons.delete_outline_rounded),
            onPressed: () => _delete(context),
          ),
          VoiceDownloading() => IconButton(
            tooltip: 'Cancel download',
            icon: const Icon(Icons.close_rounded),
            onPressed: () => voices.cancel(pack),
          ),
          VoiceMissing(:final begun) => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (begun)
                IconButton(
                  tooltip: 'Remove the unfinished download',
                  icon: const Icon(Icons.delete_outline_rounded),
                  onPressed: () => voices.delete(pack),
                ),
              IconButton.filled(
                tooltip: begun
                    ? 'Continue downloading ${pack.label}'
                    : 'Download ${pack.label}',
                // a list tile would otherwise colour the icon like the button
                style: IconButton.styleFrom(
                  backgroundColor: Theme.of(context).colorScheme.primary,
                  foregroundColor: Theme.of(context).colorScheme.onPrimary,
                ),
                icon: const Icon(Icons.download_rounded),
                onPressed: () => voices.download(pack),
              ),
            ],
          ),
        },
      );
    },
  );
}

/// Who made the voices, and the terms they come with.
class VoiceLicenceTile extends StatelessWidget {
  const VoiceLicenceTile({super.key});

  Future<void> _show(BuildContext context) async {
    final text = await rootBundle.loadString('assets/voice/LICENSE');
    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Terms of the voices'),
        content: SingleChildScrollView(
          child: Text(text, style: const TextStyle(fontSize: 13)),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListTile(
    leading: const Icon(Icons.info_outline_rounded),
    title: const Text('About the voices'),
    subtitle: const Text(
      'Supertonic by Supertone Inc. The app uses the internet only for these '
      'downloads.',
    ),
    onTap: () => _show(context),
  );
}

/// Offered once when a book is read aloud and its natural voice is not here.
class VoiceOffer extends StatelessWidget {
  const VoiceOffer({super.key, required this.voices, required this.pack});

  final VoiceStore voices;
  final VoicePack pack;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(4, 0, 4, 16),
      child: ListenableBuilder(
        listenable: voices,
        builder: (context, _) {
          final state = voices.stateOf(pack);
          final ready = state is VoiceInstalled;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              SheetHeading(
                ready
                    ? 'Ready to read to you'
                    : 'Would you like a natural voice?',
              ),
              if (!ready)
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 4, 16, 8),
                  child: Text(
                    'It sounds like a person and works without internet once it '
                    'is here. Wi-Fi is best for the download. Until then your '
                    'phone’s own voice can read.',
                  ),
                ),
              if (state is VoiceDownloading ||
                  state is VoiceMissing && state.problem != null)
                VoicePackTile(voices: voices, pack: pack),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (ready)
                      FilledButton.icon(
                        icon: const Icon(Icons.play_arrow_rounded),
                        onPressed: () => Navigator.pop(context, true),
                        label: const Text('Start reading'),
                      )
                    else ...[
                      if (state is VoiceMissing && state.problem == null)
                        FilledButton.icon(
                          icon: const Icon(Icons.download_rounded),
                          onPressed: () => voices.download(pack),
                          label: Text(
                            'Download ${pack.label} '
                            '(up to ${megabytes(pack.size)})',
                          ),
                        ),
                      const SizedBox(height: 4),
                      TextButton(
                        style: TextButton.styleFrom(
                          minimumSize: const Size(48, 48),
                        ),
                        onPressed: () => Navigator.pop(context, true),
                        child: const Text('Read with the phone’s voice'),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          );
        },
      ),
    ),
  );
}
