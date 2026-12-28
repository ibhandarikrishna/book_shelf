# Instructions for working on Book Shelf

Book Shelf is an offline Flutter reader for PDFs and comics. Read
[README.md](../README.md) for building, signing and updating, and
[requirements-2026-12-25.md](../requirements-2026-12-25.md) for what the app
must do. Update both when a change makes them wrong.

## Never lose the reader's books

- Never uninstall `dev.bookshelf.book_shelf` or clear its data on any device,
  and never tell the user to, unless they ask for it and have a backup.
- An update must install over the old version. Keep the application id, keep the
  signing key, and never lower `version` in `pubspec.yaml`.
- If an install fails with `INSTALL_FAILED_UPDATE_INCOMPATIBLE`, the keys
  differ. Stop and find the right key. Do not uninstall to get past it.
- `flutter run` can uninstall an app signed with another key. Check
  `android/key.properties` first, or use `adb install -r`.
- When the database changes, raise `version` in `Store.open`, add a step to
  `onUpgrade`, and keep the old steps. Test it by opening a database of the
  previous version that has books in it, as `test/shelf_test.dart` does.
- A new column of `books` that a backup should keep must be added to
  `_bookColumns` in `lib/data/store.dart`. Older backups must still restore.
- Store file names, never full paths. The app's folder can move in an update.

## Signing keys

- Never commit a keystore, `android/key.properties` or a password for a release
  key. The repository is public.
- Builds on the Mac and the APK on GitHub use different keys. The README lists
  the fingerprints, where the originals and their copies are, and how to restore
  them.
- For a preview next to the real app, add `applicationIdSuffix = ".preview"` to
  the debug build type for that one build, and take it out again afterwards.

## Shelves and props

- A shelf with books has one to four props and an empty one four or five, fewer
  where there is no room. Kinds and places are random. All shelves of a screen
  take their props from one `PropDeck`, so that none is repeated too soon.
- The arrangement may change when the app starts, not while scrolling.
- A new prop needs an entry in `Decor`, a drawing in `lib/ui/shelf_props.dart`,
  and a `_family` if it looks like another one. Props are drawn in code, in ink
  and watercolour style, with the same level of detail as the others.
- The bookcase fills the screen on the home and settings pages.
- Props are decoration: they are hidden from screen readers and never look like
  a book that can be opened.

## Before finishing a change

```sh
dart format lib test
flutter analyze
flutter test
```

- Check changes to the screens on the Samsung tablet emulator, and at the width
  of a phone, about 390.
- Every button needs a label for screen readers, and dragging always needs
  buttons that do the same.
- Write texts in the app and in the documents in plain, short English.
