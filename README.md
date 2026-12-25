# Book Shelf

An offline PDF book reader that can read books aloud. See
[requirements-2026-12-25.md](requirements-2026-12-25.md) for the full plan.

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

Double-click `open-emulator-2026-12-25.command` to start the emulator with the
app on it. Before unplugging the drive, double-click
`stop-emulator-2026-12-25.command` to turn off the emulator and build tools,
then eject the drive in Finder.

`tool/make_test_pdfs.py` creates the PDFs in `test/fixtures`.

## GitHub APK builds

Every push to `main` runs the tests, builds an Android arm64 release APK, and
uploads the APK as a workflow artifact. With all four signing secrets set, the
workflow signs the APK with that key and publishes it as the rolling `latest`
prerelease. Without them, the workflow uploads a debug-signed APK instead and
skips publishing the rolling release. Configure these repository Actions
secrets to publish signed releases. The APK file is named `book_shelf.apk`.

- `ANDROID_KEYSTORE_BASE64`
- `ANDROID_KEYSTORE_PASSWORD`
- `ANDROID_KEY_ALIAS`
- `ANDROID_KEY_PASSWORD`

For the debug key used by this project, copy its Base64 value with
`base64 < "$ANDROID_USER_HOME/debug.keystore" | pbcopy` after sourcing the SDK
setup above. Use `androiddebugkey` for the alias and `android` for both
passwords. Add these values under **Settings → Secrets and variables →
Actions** in the GitHub repository.

Use the same keystore that signed any installed copy of the app if you want to
update it without uninstalling and losing its app data. Keep a secure backup of
the keystore; it is not stored in the repository.

## Code

| Folder | Contents |
|---|---|
| `lib/pdf` | Opening PDFs, splitting text into sentences, finding chapters |
| `lib/audio` | Reading aloud, lock-screen and headphone controls |
| `lib/data` | Saved books, pages, bookmarks, notes and chapters |
| `lib/ui` | Shelf, reader and contents screens |
