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
```

`tool/make_test_pdfs.py` creates the PDFs in `test/fixtures`.

## Code

| Folder | Contents |
|---|---|
| `lib/pdf` | Opening PDFs, splitting text into sentences, finding chapters |
| `lib/audio` | Reading aloud, lock-screen and headphone controls |
| `lib/data` | Saved books, pages, bookmarks, notes and chapters |
| `lib/ui` | Shelf, reader and contents screens |
