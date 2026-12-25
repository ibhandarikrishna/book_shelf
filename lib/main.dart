import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdfrx/pdfrx.dart';

import 'audio/narrator.dart';
import 'audio/speech.dart';
import 'data/library.dart';
import 'data/store.dart';
import 'ui/shelf.dart';

final _messenger = GlobalKey<ScaffoldMessengerState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await pdfrxFlutterInitialize();

  final folder = Directory(
    p.join((await getApplicationSupportDirectory()).path, 'books'),
  );
  await folder.create(recursive: true);
  final store = await Store.open(p.join(folder.path, 'library.db'));

  final narrator = await AudioService.init(
    builder: () => Narrator(PhoneSpeech()),
    config: const AudioServiceConfig(
      androidNotificationChannelId: 'dev.bookshelf.audio',
      androidNotificationChannelName: 'Audiobook',
      // keeps the lock-screen play button working after a pause
      androidStopForegroundOnPause: false,
    ),
  );
  await _connectAudio(narrator);
  narrator.onMessage = (message) => _messenger.currentState?.showSnackBar(
    SnackBar(content: Text(message.text), duration: const Duration(seconds: 6)),
  );
  await _restoreVoice(store, narrator);

  runApp(BookShelfApp(library: Library(store, folder), narrator: narrator));
}

/// Pauses for calls, other audio and unplugged headphones.
Future<void> _connectAudio(Narrator narrator) async {
  final session = await AudioSession.instance;
  await session.configure(const AudioSessionConfiguration.speech());
  var resume = false;
  narrator.activate = () async {
    if (Platform.isAndroid) await AudioService.androidForceEnableMediaButtons();
    return session.setActive(true);
  };
  session.interruptionEventStream.listen((event) {
    if (event.begin) {
      resume = narrator.playing && event.type != AudioInterruptionType.unknown;
      narrator.pause();
    } else if (resume) {
      resume = false;
      narrator.play();
    }
  });
  session.becomingNoisyEventStream.listen((_) => narrator.pause());
}

Future<void> _restoreVoice(Store store, Narrator narrator) async {
  final name = await store.setting('voice');
  final locale = await store.setting('voice_locale');
  if (name == null || locale == null) return;
  try {
    await narrator.speech.setVoice(Voice(name, locale));
  } on Exception {
    // the voice was removed from the phone; the default one is used
  }
}

class BookShelfApp extends StatelessWidget {
  const BookShelfApp({
    super.key,
    required this.library,
    required this.narrator,
  });

  final Library library;
  final Narrator narrator;

  @override
  Widget build(BuildContext context) {
    ThemeData theme(Brightness b) => ThemeData(
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xFF8A5A2B),
        brightness: b,
      ),
    );
    return MaterialApp(
      title: 'Book Shelf',
      scaffoldMessengerKey: _messenger,
      theme: theme(Brightness.light),
      darkTheme: theme(Brightness.dark),
      home: ShelfScreen(library: library, narrator: narrator),
    );
  }
}
