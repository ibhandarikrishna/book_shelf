import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdfrx/pdfrx.dart';

import 'audio/narrator.dart';
import 'audio/natural_speech.dart';
import 'audio/speech.dart';
import 'audio/voice_store.dart';
import 'data/app_lock.dart';
import 'data/library.dart';
import 'data/store.dart';
import 'pdf/page_reader.dart';
import 'ui/lock_screen.dart';
import 'ui/shelf.dart';
import 'ui/theme.dart';

final _messenger = GlobalKey<ScaffoldMessengerState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await pdfrxFlutterInitialize();

  final support = (await getApplicationSupportDirectory()).path;
  final folder = Directory(p.join(support, 'books'));
  await folder.create(recursive: true);
  final store = await Store.open(p.join(folder.path, 'library.db'));

  final voices = VoiceStore(Directory(support));
  await voices.load();
  final natural = NaturalSpeech(
    voices,
    Directory(p.join((await getTemporaryDirectory()).path, 'speech')),
  );
  voices.onDelete = natural.rest;
  final speech = BookSpeech(natural: natural, phone: PhoneSpeech());
  final narrator = await AudioService.init(
    builder: () => Narrator(speech),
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
  speech.onFallback = () =>
      narrator.onMessage?.call(NarratorMessage.phoneVoice);
  await _restoreVoice(store, narrator);

  final lock = AppLock(store, PhoneOwnerCheck());
  await lock.load();

  runApp(
    BookShelfApp(
      library: Library(store, folder, reader: PhonePageReader()),
      narrator: narrator,
      lock: lock,
      voices: voices,
    ),
  );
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
  for (final setting in const ['reader_voice', 'hindi_voice']) {
    final name = await store.setting(setting);
    final locale = await store.setting('${setting}_locale');
    if (name == null || locale == null) continue;
    try {
      await narrator.speech.setVoice(Voice(name, locale));
    } on Exception {
      // the voice was removed from the phone; the default one is used
    }
  }
}

class BookShelfApp extends StatefulWidget {
  const BookShelfApp({
    super.key,
    required this.library,
    required this.narrator,
    required this.lock,
    required this.voices,
  });

  final Library library;
  final Narrator narrator;
  final AppLock lock;
  final VoiceStore voices;

  @override
  State<BookShelfApp> createState() => _BookShelfAppState();
}

/// Listens before the app's own navigator does, so that the back button cannot
/// close pages behind the lock.
class _BookShelfAppState extends State<BookShelfApp>
    with WidgetsBindingObserver {
  AppLock get _lock => widget.lock;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        _lock.returned();
      case AppLifecycleState.hidden || AppLifecycleState.paused:
        _lock.left();
      case AppLifecycleState.inactive || AppLifecycleState.detached:
        break;
    }
  }

  @override
  Future<bool> didPopRoute() async {
    if (!_lock.locked) return false;
    await SystemNavigator.pop();
    return true;
  }

  @override
  bool handleStartBackGesture(PredictiveBackEvent backEvent) => _lock.locked;

  @override
  void handleCommitBackGesture() {
    if (_lock.locked) SystemNavigator.pop();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Book Shelf',
    scaffoldMessengerKey: _messenger,
    theme: bookShelfTheme(Brightness.light),
    darkTheme: bookShelfTheme(Brightness.dark),
    builder: (_, child) => LockGate(lock: _lock, child: child!),
    home: ShelfScreen(
      library: widget.library,
      narrator: widget.narrator,
      lock: _lock,
      voices: widget.voices,
    ),
  );
}
