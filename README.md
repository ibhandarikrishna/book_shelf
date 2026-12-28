# Book Shelf

An offline PDF and comic reader that can read PDF books aloud. See
[requirements-2026-12-25.md](requirements-2026-12-25.md) for the full plan.

## Using the shelf

| To do this | Go to |
|---|---|
| Put categories in your own order | Sort button next to search > **Arrange shelves**, or **Settings > Arrange shelves** |
| Put the books of a category in your own order | Tap the category in **Arrange shelves**, or a book's **⋯ > Arrange books** |
| Sort by recently read, title, date added or your own order | Sort button. The choice is remembered |
| Change a cover | A book's **⋯ > Change cover**: a page of the book, a picture from the device, or the original cover |
| Save or restore everything | **Settings > Save a backup** or **Restore a backup** |

Move things with the up and down arrows or by dragging. Moving a book switches
the shelf to **My order**. A backup keeps books, notes, bookmarks, reading
positions, covers and the order. It does not keep settings, such as the app
password, the sort choice and the chosen voices.

The props on the shelves are shuffled each time the app starts. A shelf with
books gets one to four and an empty shelf four or five, or fewer where there is
no room. None is repeated on a screen until the others that fit have been used.

## Build

The Android SDK, emulator and build caches are on the external drive
`mac_data`, so it must be connected.

```sh
source /Volumes/mac_data/andriod_sdk/env.sh
flutter test                 # run all tests
flutter run                  # run on a connected phone
flutter build apk --release --target-platform android-arm64
flutter clean                # frees about 1 GB of build files
swift tool/generate_app_icons.swift # regenerate app icon assets from assets/icon.png
```

A release build is saved as `build/app/outputs/flutter-apk/Book Shelf.apk`.

## Voices

The natural reading voices are not part of the app. People download or delete
them in Settings, see `lib/audio/voice_store.dart`. They are Supertonic 2
(English) and 3 (Hindi) by Supertone Inc., under the OpenRAIL-M licence in
`assets/voice/LICENSE`.

The app looks for the files in two places:

1. the release `voices-1` of this repository. Make it once with **Actions >
   Publish voices > Run workflow**. The repository must stay public.
2. a mirror on Hugging Face, which is used until that release exists.

The app only accepts files with the digests in `VoicePack`. To change a voice,
update the digests and publish under a new release name, so that older versions
of the app keep working.

Hindi and scanned pages are read from their picture with ML Kit, on the phone.
Always test this in a release build too: shrinking the code can break it (see
`android/app/proguard-rules.pro`).

## Test files

`tool/make_test_pdfs.py` and `tool/make_test_comics.py` create the PDFs and
comics in `test/fixtures`.

## GitHub APK builds

Every push to `main` runs the tests, builds an Android arm64 release APK, and
uploads the APK as a workflow artifact. With all four signing secrets set, the
workflow signs the APK with that key and publishes it as the rolling `latest`
prerelease. Without them, the workflow uploads a debug-signed APK instead and
skips publishing the rolling release. Configure these repository Actions
secrets to publish signed releases. The release file is
named `Book-Shelf.apk`, because GitHub does not allow spaces.

- `ANDROID_KEYSTORE_BASE64`
- `ANDROID_KEYSTORE_PASSWORD`
- `ANDROID_KEY_ALIAS`
- `ANDROID_KEY_PASSWORD`

For the debug key used by this project, copy its Base64 value with
`base64 < "$ANDROID_USER_HOME/debug.keystore" | pbcopy` after sourcing the SDK
setup above. Use `androiddebugkey` for the alias and `android` for both
passwords. Add these values under **Settings → Secrets and variables →
Actions** in the GitHub repository.

## Updating without losing books

Install a new version over the old one; never uninstall first. Android then
keeps all books, notes and settings, as long as both versions are signed with
the same key. **At the moment there are two keys**, so an APK from one place
cannot update an app that came from the other:

| APK | SHA-256 fingerprint of its key |
| --- | --- |
| Built on this computer | `3E:64:06:39…`, `/Volumes/mac_data/andriod_sdk/user-home/debug.keystore` |
| Release `latest` on GitHub | `32:01:88:1C…`, only in the repository secrets |

Keep updating from the same place. To have one key everywhere, put the first key
in the four secrets above, but only if no phone uses the app from GitHub: those
could no longer be updated. `apksigner verify --print-certs <apk>` shows
the key of an APK.

Every build on this computer uses the first key because of `android/key.properties`,
which is not in the repository. On another computer, copy the key there and
create the file:

```properties
storeFile=/path/to/debug.keystore
storePassword=android
keyAlias=androiddebugkey
keyPassword=android
```

Without that file a build uses the computer's own debug key and prints a
warning. Such an app cannot update an installed one, and `flutter run` may
uninstall the old app, with its books, to make room.

Raise `version` in `pubspec.yaml` for a new version and never lower it: Android
refuses to install an older version over a newer one.

### Installing an update

1. In the app, use **Settings > Save a backup** first, to be safe.
2. Install the new APK over the old app, from the same place as before:
   `Book Shelf.apk` built on this computer, or `Book-Shelf.apk` from GitHub.
3. If Android refuses because the app conflicts with the installed one, the key
   is different. **Do not uninstall.** Nothing is lost; use the APK from the
   other place.

### Key backups

If a key is lost, apps signed with it can never be updated again. The only way
over is then **Save a backup**, uninstall, install, and **Restore a backup**.

Copies of this computer's keys are in two folders, each with a `READ ME.txt`:

- `/Users/krishnabhandari/Book Shelf Keys` on the internal disk
- `/Volumes/mac_data/Book Shelf Keys` on the external drive

| File | Signs | Original |
| --- | --- | --- |
| `book-shelf-main.keystore` | The real app | `/Volumes/mac_data/andriod_sdk/user-home/debug.keystore` |
| `book-shelf-preview.keystore` | Only the preview copy on the emulator | `~/.android/debug.keystore` |

To restore a key, copy the file back to the place of its original, or set
`storeFile` in `android/key.properties` to its full path.

Still open:

- Keep one more copy away from this desk, for example on a USB stick or in a
  password manager.
- The key of the GitHub APK is not in these folders. GitHub does not show saved
  secrets, so it has to come from wherever it was made.

Never put a key in this repository. It is public, and anyone with the key can
make an app that installs over the real one.

## Code

| Folder | Contents |
|---|---|
| `lib/pdf` | Opening PDFs, splitting text into sentences, finding chapters |
| `lib/audio` | Reading aloud, lock-screen and headphone controls |
| `lib/data` | Saved books, notes and chapters, comic files, app lock, backups |
| `lib/ui` | Shelf, reader, contents, settings and lock screens |

In `lib/ui`, `bookcase.dart` places books and props on the shelves,
`shelf_decor.dart` shuffles the props, `shelf_props.dart` draws them,
`arrange.dart` is the screen for the reader's own order, and `cover_pages.dart`
the one for choosing a cover page.
