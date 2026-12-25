# Book Shelf

An offline PDF and comic reader that can read PDF books aloud. See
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

Use the same keystore that signed any installed copy of the app if you want to
update it without uninstalling and losing its app data. Keep a secure backup of
the keystore; it is not stored in the repository.

## Code

| Folder | Contents |
|---|---|
| `lib/pdf` | Opening PDFs, splitting text into sentences, finding chapters |
| `lib/audio` | Reading aloud, lock-screen and headphone controls |
| `lib/data` | Saved books, notes and chapters, comic files, app lock, backups |
| `lib/ui` | Shelf, reader, contents, settings and lock screens |
