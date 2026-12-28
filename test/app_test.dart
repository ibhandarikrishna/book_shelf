import 'dart:async';
import 'dart:io';

import 'package:book_shelf/audio/narrator.dart';
import 'package:book_shelf/audio/voice_store.dart';
import 'package:book_shelf/data/app_lock.dart';
import 'package:book_shelf/data/library.dart';
import 'package:book_shelf/data/store.dart';
import 'package:book_shelf/main.dart';
import 'package:book_shelf/ui/bookcase.dart';
import 'package:book_shelf/ui/lock_screen.dart';
import 'package:book_shelf/ui/reader.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'silent_speech.dart';

class _Owner implements OwnerCheck {
  bool agrees = false;

  @override
  Future<bool> get available async => true;
  @override
  Future<bool> confirm() async => agrees;
}

/// The whole app on a phone-sized screen, with real files and database.
class _Phone {
  _Phone(this.t);

  final WidgetTester t;
  final owner = _Owner();
  final narrator = Narrator(SilentSpeech());
  late final Store store;
  late final AppLock lock;

  Future<void> start(
    List<String> files, {
    Size size = const Size(412, 900),
    String? password,
  }) async {
    t.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final folder = Directory.systemTemp.createTempSync('app_test');
    await t.runAsync(() async {
      Pdfrx.cacheDirectoryPath = folder.path;
      await pdfrxFlutterInitialize();
      store = await Store.open(
        '${folder.path}/library.db',
        factory: databaseFactoryFfiNoIsolate,
      );
      final library = Library(store, folder);
      for (final file in files) {
        await library.import('test/fixtures/$file', file, () async => null);
      }
      lock = AppLock(store, owner);
      if (password != null) await lock.setPassword(password);
      await lock.load();
      await t.pumpWidget(
        BookShelfApp(
          library: library,
          narrator: narrator,
          lock: lock,
          voices: VoiceStore(folder),
        ),
      );
    });
    addTearDown(() async {
      await t.pumpWidget(const SizedBox());
      await settle();
      await t.runAsync(store.close);
      folder.deleteSync(recursive: true);
    });
    await settle();
  }

  /// Lets real file and PDF work finish, then draws.
  Future<void> settle() async {
    for (var i = 0; i < 10; i++) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 40)),
      );
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> tap(Finder finder) async {
    await t.tap(finder, warnIfMissed: false);
    await settle();
  }

  Future<void> scrollTo(Finder finder) async {
    await t.scrollUntilVisible(
      finder,
      120,
      scrollable: find.byType(Scrollable).last,
    );
    await t.ensureVisible(finder);
    await settle();
  }

  Future<Book> book() async => (await t.runAsync(store.books))!.single;
}

void main() {
  sqfliteFfiInit();

  testWidgets('a reopened book keeps its speed and sentence', (t) async {
    final phone = _Phone(t);
    await phone.start(['printed.pdf']);
    await phone.tap(find.text('printed'));

    await phone.tap(find.byTooltip('Reading speed'));
    await phone.tap(find.text('4×').last);
    expect(phone.narrator.speed, 4);
    await phone.tap(find.text('0.25×').last);
    expect(phone.narrator.speed, 0.25);
    await phone.tap(find.byTooltip('Faster'));
    expect(phone.narrator.speed, 0.3);
    await phone.tap(find.text('1.5×'));
    await t.tapAt(const Offset(200, 30));
    await phone.settle();
    await phone.tap(find.byTooltip('Next chapter'));
    for (var i = 0; i < 2; i++) {
      await phone.tap(find.byTooltip('Next sentence'));
    }
    final page = phone.narrator.page;
    final saved = await phone.book();
    expect(saved.audioSentence, greaterThan(0));
    await t.pageBack();
    await phone.settle();

    await phone.tap(find.text('printed').first);
    final reader = t.widget<ReaderScreen>(find.byType(ReaderScreen));
    expect(phone.narrator.speed, 1.5);
    expect(phone.narrator.page, page);
    expect(reader.book.audioSentence, saved.audioSentence);
  });

  for (final width in [320.0, 360.0]) {
    testWidgets('every audio button fits a $width wide phone', (t) async {
      final phone = _Phone(t);
      await phone.start(['printed.pdf'], size: Size(width, 720));
      await phone.tap(find.text('printed'));
      for (final button in ['Reading speed', 'Next chapter', 'Choose voice']) {
        final box = t.getRect(find.byTooltip(button));
        expect(box.left, greaterThanOrEqualTo(0));
        expect(box.right, lessThanOrEqualTo(width));
        expect(box.width, greaterThanOrEqualTo(36));
      }
    });
  }

  testWidgets('offers a natural voice once, and reads without it too', (
    t,
  ) async {
    final phone = _Phone(t);
    await phone.start(['printed.pdf']);
    await phone.tap(find.text('printed'));
    await phone.tap(find.byTooltip('Next chapter'));
    await phone.tap(find.byTooltip('Read aloud'));
    expect(find.textContaining('Download English'), findsOneWidget);
    await phone.tap(find.text('Read with the phone’s voice'));
    expect(find.textContaining('Download English'), findsNothing);
    await phone.tap(find.byTooltip('Pause'));
    await phone.tap(find.byTooltip('Read aloud'));
    expect(find.textContaining('Download English'), findsNothing);
  });

  testWidgets('a chosen voice is kept', (t) async {
    final phone = _Phone(t);
    await phone.start(['printed.pdf']);
    await phone.tap(find.text('printed'));
    await phone.tap(find.byTooltip('Choose voice'));
    expect(find.text('Phone voice 1'), findsNothing);
    await phone.tap(find.text('Kabir'));
    expect(await t.runAsync(() => phone.store.setting('hindi_voice')), 'Kabir');
    await phone.scrollTo(find.text('Voices of your phone'));
    await phone.tap(find.text('Voices of your phone'));
    await phone.scrollTo(find.text('Phone voice 1'));
    await phone.tap(find.text('Phone voice 1'));
    expect(
      await t.runAsync(() => phone.store.setting('reader_voice')),
      'en-gb-x-1',
    );
  });

  testWidgets('a chapter button offers the way back', (t) async {
    final phone = _Phone(t);
    await phone.start(['printed.pdf']);
    await phone.tap(find.text('printed'));
    await phone.tap(find.byTooltip('Next chapter'));
    expect(find.text('6 / 17'), findsOneWidget);
    await phone.tap(find.text('Back to page 1'));
    expect(find.text('1 / 17'), findsOneWidget);
  });

  testWidgets('turns pages by sliding, from the right, and downwards', (
    t,
  ) async {
    final phone = _Phone(t);
    await phone.start(['comic.cbz']);
    await phone.tap(find.text('comic'));
    expect(find.text('1 / 11'), findsOneWidget);
    expect(find.byTooltip('Read aloud'), findsNothing);

    Future<void> choose(String option) async {
      await phone.tap(find.byTooltip('Page turning and direction'));
      await phone.tap(find.text(option));
      await t.tapAt(const Offset(200, 30));
      await phone.settle();
    }

    Future<void> swipe(Offset by) async {
      await t.flingFrom(const Offset(206, 400), by, 1200);
      await phone.settle();
    }

    const left = Offset(-150, 0), right = Offset(150, 0);

    await choose('Slide');
    await swipe(left);
    expect(find.text('2 / 11'), findsOneWidget);
    await swipe(right);
    expect(find.text('1 / 11'), findsOneWidget);

    await choose('Right to left');
    await swipe(right);
    expect(find.text('2 / 11'), findsOneWidget);
    await t.tapAt(const Offset(20, 400));
    await t.pump(const Duration(milliseconds: 400));
    await phone.settle();
    expect(find.text('3 / 11'), findsOneWidget);

    await choose('Curl');
    // a curling page is grabbed at its outer edge
    await t.flingFrom(const Offset(40, 400), const Offset(300, 0), 1500);
    await phone.settle();
    expect(find.text('4 / 11'), findsOneWidget);

    await choose('Scroll down');
    expect(find.text('4 / 11'), findsOneWidget);
    await t.dragFrom(const Offset(206, 600), const Offset(0, -500));
    await phone.settle();
    expect(find.text('5 / 11'), findsOneWidget);
    for (var i = 0; i < 12; i++) {
      await swipe(const Offset(0, -300));
    }
    expect(find.text('11 / 11'), findsOneWidget);

    final saved = await phone.book();
    expect(saved.lastPage, 11);
    expect(saved.direction, ReadingDirection.vertical);
  });

  testWidgets('the lock hides the app until the password is right', (t) async {
    final phone = _Phone(t);
    await phone.start(['printed.pdf'], password: 'lantern');
    expect(find.text('printed'), findsNothing);

    Future<void> enter(String password) async {
      await t.enterText(find.byType(TextField), password);
      await phone.tap(find.text('Unlock'));
      await phone.settle();
    }

    await enter('wrong');
    expect(find.textContaining('not right'), findsOneWidget);
    await enter('lantern');
    expect(find.byType(LockScreen), findsNothing);
    await phone.tap(find.text('printed'));
    expect(find.byType(ReaderScreen), findsOneWidget);

    // a short absence is fine, a longer one locks
    final now = DateTime.now();
    phone.lock
      ..left(now)
      ..returned(now.add(const Duration(seconds: 10)));
    expect(phone.lock.locked, isFalse);
    phone.lock
      ..left(now)
      ..returned(now.add(const Duration(minutes: 1)));
    await phone.settle();
    expect(find.byType(LockScreen), findsOneWidget);

    // back must not close the book behind the lock
    unawaited(t.binding.handlePopRoute());
    await phone.settle();
    await phone.tap(find.textContaining('phone’s lock'));
    expect(find.byType(LockScreen), findsOneWidget);
    phone.owner.agrees = true;
    await phone.tap(find.textContaining('phone’s lock'));
    expect(find.byType(LockScreen), findsNothing);
    expect(find.byType(ReaderScreen), findsOneWidget);
  });

  testWidgets('the settings bookcase fills a tablet and scrolls on a phone', (
    t,
  ) async {
    final phone = _Phone(t);
    await phone.start([], size: const Size(876, 1400));
    await phone.tap(find.byIcon(Icons.settings_rounded));
    final base = t.getRect(find.byType(BookcaseBase));
    expect(base.bottom, 1384);
    expect(base.width, 856);
    expect(t.getRect(find.byType(ShelfFiller)).bottom, base.top);

    t.view.physicalSize = const Size(320, 600);
    await phone.settle();
    await phone.scrollTo(find.byType(BookcaseBase));
    expect(t.getSize(find.byType(ShelfFiller)).height, 0);
    expect(t.takeException(), isNull);
  });

  testWidgets('books and categories can be moved up and down', (t) async {
    final phone = _Phone(t);
    await phone.start(['printed.pdf', 'links.pdf', 'outline.pdf']);
    final store = phone.store;
    await t.runAsync(() => store.createFolder('Fiction'));
    await phone.settle();
    Future<List<String>> order() async => [
      for (final book in (await t.runAsync(
        () => store.books(sort: ShelfSort.manual),
      ))!)
        book.title,
    ];

    await phone.tap(find.byTooltip('Sort books'));
    await phone.tap(find.text('Arrange shelves'));
    await phone.tap(find.byTooltip('Move Fiction up'));
    final folders = (await t.runAsync(store.folders))!;
    expect(folders.map((folder) => folder.name), ['Fiction', 'Unsorted']);

    await phone.tap(find.text('Unsorted'));
    expect(await order(), ['printed', 'links', 'outline']);
    await phone.tap(find.byTooltip('Move printed down'));
    expect(await order(), ['links', 'printed', 'outline']);
    final up = t.widget<IconButton>(
      find.ancestor(
        of: find.byTooltip('Move links up'),
        matching: find.byType(IconButton),
      ),
    );
    expect(up.onPressed, isNull);

    // dragging works too
    final handle = find.byIcon(Icons.drag_indicator_rounded).last;
    final drag = await t.startGesture(t.getCenter(handle));
    await t.pump(const Duration(milliseconds: 100));
    for (var i = 0; i < 10; i++) {
      await drag.moveBy(const Offset(0, -25));
      await t.pump(const Duration(milliseconds: 50));
    }
    await drag.up();
    await phone.settle();
    expect(await order(), ['outline', 'links', 'printed']);

    // the shelf shows the new order: the first book faces out
    await t.pageBack();
    await phone.settle();
    await t.pageBack();
    await phone.settle();
    expect(
      t.widget<FaceBook>(find.byType(FaceBook).first).book.title,
      'outline',
    );
    expect(t.takeException(), isNull);
  });

  testWidgets('a page can be chosen as the cover', (t) async {
    final phone = _Phone(t);
    await phone.start(['printed.pdf']);
    final before = (await phone.book()).cover;
    await t.longPress(find.text('printed'), warnIfMissed: false);
    await phone.settle();
    await phone.tap(find.text('Change cover'));
    await phone.tap(find.text('A page of this book'));
    await phone.settle();
    await phone.tap(find.text('2'));
    await phone.settle();
    expect((await phone.book()).cover, isNot(before));
    expect(find.text('Changing the cover'), findsNothing);
    expect(find.byType(FaceBook), findsOneWidget);
  });

  testWidgets('settings turn the lock on and off', (t) async {
    final phone = _Phone(t);
    await phone.start([]);
    await phone.tap(find.byIcon(Icons.settings_rounded));
    expect(find.byTooltip('Download English'), findsOneWidget);
    await phone.scrollTo(find.byType(Switch));
    await phone.tap(find.byType(Switch));
    await t.enterText(find.byType(TextField).last, 'lantern');
    await phone.tap(find.text('Next'));
    await t.enterText(find.byType(TextField).last, 'lanterm');
    await phone.tap(find.text('Save'));
    await phone.settle();
    expect(phone.lock.enabled, isFalse);
    expect(find.textContaining('were different'), findsOneWidget);

    await phone.tap(find.byType(Switch));
    await t.enterText(find.byType(TextField).last, 'lantern');
    await phone.tap(find.text('Next'));
    await t.enterText(find.byType(TextField).last, 'lantern');
    await phone.tap(find.text('Save'));
    await phone.settle();
    expect(phone.lock.enabled, isTrue);
    expect(
      await t.runAsync(() => phone.store.setting('lock')),
      isNot(contains('lantern')),
    );
    await phone.tap(find.byType(Switch));
    expect(phone.lock.enabled, isFalse);
  });
}
