# Book Shelf: Requirements

**Status:** Build plan steps 1 to 5 are built and tested on an emulator; testing on a real phone with real books is next
**Date:** 2026-12-25

## 1. Goal

An offline app that keeps PDF books on a shelf, lets you read them with a realistic page curl, and reads them aloud like an audiobook.

**Platforms:** Android first, then iOS and macOS.
**Language for audio:** English.
**Audience:** personal use by one person. No login.
**Main focus:** reading PDFs and listening to them. Everything else comes second.
**Reference app:** SideBooks (PDF & comic viewer), which the user reads with today. It is a guide for the shelf, page curl and chapter list, not a design to copy exactly.

## 2. Features

Priority: **Must** = first Android release. **Later** = after it.

### 2.1 Book shelf (home screen)

| ID | Requirement | Priority |
|---|---|---|
| S1 | The app opens on a warm bookshelf-style home showing every book by its cover (the PDF's first page) and title, grouped under its folder category | Must |
| S2 | Add one or more PDFs from device storage | Must |
| S3 | Imported PDFs are copied into the app, so a book still opens if the original file is moved or deleted | Must |
| S4 | Each book shows reading progress | Must |
| S5 | Tapping a book opens it at the last page read | Must |
| S6 | Rename a book, or remove it after a confirmation | Must |
| S7 | Sort by recently read, title or date added; search by title | Must |
| S8 | Group books into named folders, such as Fiction or Study. Choose or create a folder when importing PDFs, and move existing books between folders | Must |
| S9 | Show each folder as its own labeled shelf category, with a subtle distinct accent and warm wood shelf tiers | Must |
| S10 | Optional app lock with a password; off by default | Must |

**Home screen visual direction:** Follow the cozy illustrated bookshelf style in the user's [bookish-world reference](assets/bookish-world-reference.png) and [shelf-styling reference](assets/shelf-styling-reference.png). The library itself must be made from the user's real PDF books, grouped into separate folder/category sections. Each category gets a visible shelf label and books sit on warm wood shelf tiers; use restrained reading-nook accents. The reference images are style guides only: do not show either image as a page background, library backdrop, or oversized empty-state poster. Keep titles, progress, search, sort and add-book actions clear and accessible, with a layout that adapts to phones, tablets and large text. An empty library should show a compact invitation to add PDFs, not a bookshelf poster.

### 2.2 Reading

| ID | Requirement | Priority |
|---|---|---|
| R1 | Show PDF pages exactly as designed | Must |
| R2 | Turn pages with a curl that follows the finger, forward and backward | Must |
| R3 | Pinch to zoom and pan; the curl is disabled while zoomed in | Must |
| R4 | Save the current page automatically, even if the app is closed suddenly | Must |
| R5 | Jump to a page by number or slider | Must |
| R6 | Open password-protected PDFs by asking for the password | Must |
| R7 | Chapter list with jump to chapter: see section 2.6 | Must |
| R11 | Choose between curl and slide page turning; curl is the default | Must |
| R12 | Choose reading direction for each book: left to right, right to left, or vertical scrolling | Must |
| R8 | Search text inside a book | Later |
| R9 | Night and sepia modes | Later |
| R10 | Two-page view on tablets and Mac | Later |

### 2.3 Bookmarks

The last-read page is automatic (R4). Bookmarks are pages the reader chooses to mark.

| ID | Requirement | Priority |
|---|---|---|
| B1 | Add or remove a bookmark on any page; many per book | Must |
| B2 | List a book's bookmarks and tap one to go to its page | Must |
| B3 | Give a bookmark an optional name | Later |

### 2.4 Notes

| ID | Requirement | Priority |
|---|---|---|
| N1 | Add one or more text notes to a page | Must |
| N2 | Edit a note, or delete it after a confirmation | Must |
| N3 | Show an icon on pages that have notes | Must |
| N4 | List all notes in a book and tap one to go to its page | Must |
| N5 | Search notes across all books | Later |
| N6 | Highlight text and attach a note to it | Later |
| N7 | Export notes as a file | Later |

### 2.5 Audiobook mode (most important feature)

| ID | Requirement | Priority |
|---|---|---|
| A1 | Read the book aloud in English from the current page | Must |
| A2 | Play, pause, and resume from the same sentence or closer | Must |
| A3 | Change speed from 0.25x to 4x; remember the speed for each book | Must |
| A4 | Skip back or forward one sentence | Must |
| A5 | Move to the next page automatically and keep reading | Must |
| A6 | Highlight the sentence being read | Must |
| A7 | Keep playing with the screen off, with lock-screen and headphone controls | Must |
| A8 | Pause for phone calls and when headphones are unplugged | Must |
| A9 | Choose among the available English voices, with natural, human-sounding voices as the default | Must |
| A10 | Join words split across lines, and skip repeated headers, footers and page numbers where they can be detected | Must |
| A11 | Clearly say when a page has no readable text (a scan) | Must |
| A12 | Sleep timer | Later |
| A13 | Read scanned books using on-device text recognition (OCR) | Later, if needed |

### 2.6 Chapters

| ID | Requirement | Priority |
|---|---|---|
| C1 | Find a book's chapters automatically when it is imported | Must |
| C2 | Show the chapters in a list, with sub-chapters indented | Must |
| C3 | Tap a chapter to jump to its first page | Must |
| C4 | Mark the current chapter in the list | Must |
| C5 | After a jump, offer a way back to the previous page | Must |
| C6 | In audiobook mode, start from a chapter and skip to the next or previous one | Must |
| C7 | If no chapters are found, say so and let the reader add them by hand | Must |
| C8 | Rename, correct or remove a detected chapter | Must |

**How chapters are found, in this order:**

1. **The PDF's built-in outline.** Most reliable, but not every PDF has one.
2. **Links on the printed contents page**, when its entries are clickable.
3. **Text of the printed contents page**, reading lines such as "Chapter 3 ..... 45". Printed page 45 is often not the 45th page of the PDF because of the cover and introduction, so the app must work out the difference and check that the chapter title appears on the target page.
4. **Added by hand**, when the other methods fail.

Scanned books without a built-in outline or links need chapters added by hand until OCR is available.

### 2.7 Comic files

Built after the PDF features are working.

| ID | Requirement | Priority |
|---|---|---|
| M1 | Import and open CBZ and ZIP files of images | Must |
| M2 | Import and open CBR and RAR files of images | Must |
| M3 | Comics use the same shelf, page turning, last-page memory, bookmarks and notes as PDFs | Must |

Comic pages are pictures, so audiobook mode is not available for them.

## 3. Quality requirements

- **Offline:** every Must feature works in airplane mode. The one possible exception is a one-time download of the phone's English voice.
- **Privacy:** no account, ads or tracking. Books and notes stay on the device.
- **Speed (targets):** a typical book opens within 2 seconds; page curl runs at 60 frames per second on a mid-range phone; audio starts within 1 second.
- **Large books:** a 1,000-page PDF works without running out of memory.
- **Accessibility:** works with screen readers and large system text.

## 4. Not included in the first release

EPUB and other formats not listed above, cloud sync, accounts or login, a book store, editing PDFs, and languages other than English.

DRM-protected books, such as most purchased Kindle books, cannot be opened.

## 5. Known risks

| Risk | Effect | Plan |
|---|---|---|
| Scanned PDFs contain pictures, not text | Cannot be read aloud | Show a clear message; if this affects the user's books, plan OCR then |
| Multi-column pages, tables and footnotes | Audio may read in the wrong order | Focus on single-column books first; test with real books |
| Printed contents pages have many layouts | Some chapters may be missed or point to the wrong page | Prefer the built-in outline; check titles on the target page; allow corrections |
| Android has no built-in pause for speech | Resume may be imprecise | Speak sentence by sentence and save the position |
| Voice quality differs between phones | May sound robotic | Natural voices come with the app. The phone's voice only steps in if they cannot run |
| Natural voices need a fairly fast processor | An old phone may pause between sentences at high speed | Sentences are made ahead of time; test at 4x on the real phone |
| RAR is a proprietary format | A few old or unusual RAR files cannot be opened | `koni_rar` reads RAR 4 and 5; converting to CBZ is the fallback |
| Forgotten app-lock password | Reader is locked out, with no account to reset it | The phone's fingerprint, face or PIN also unlocks the app. A phone without any of these gets a warning before the lock is turned on |
| Page curl on large PDF pages | May stutter | Prepare nearby pages in advance; test early on a real phone |

## 6. Data stored on the device

- **Folder:** name, shelf accent
- **Book:** title, file, type, folder, reading direction, cover, page count, last page, last audio position, speed, date added, last opened
- **Bookmark:** book, page, name, date
- **Chapter:** book, title, level, start page, how it was found
- **Note:** book, page, text, created and edited dates

## 7. Decisions made

| Decision | Choice | Notes |
|---|---|---|
| How to build it | **Flutter** | One codebase for Android, iOS and macOS. Kotlin Multiplatform, fully native and React Native were considered |
| Audiobook voice | **Natural voice on the device: Supertonic 2** | Ten voices, included in the app, no internet. About 30 times faster than Kokoro in tests, with fewer misread words. Adds about 110 MB to the app. Cloud voices are ruled out because they need internet |
| Scanned books | **No OCR for now** | Reading normal PDFs aloud comes first. If the user's books turn out to be scans, OCR gets planned then |
| Audience | **Personal use, no login** | Installed directly on the phone; no store listing needed |
| Forgotten app password | **Unlock with the phone's own lock** | Fingerprint, face or PIN. The lock keeps people out of the app; it does not encrypt the books |
| Covers on the shelf | **A mix of full covers and spines** | About half the books face out; every spine carries a small cover |
| Backup | **One file, saved where the user chooses** | Holds books, notes, bookmarks and positions. Restoring only adds what is missing |
| SideBooks features | **Include all five** | Curl or slide, folder categories with distinct shelf accents, reading direction, app lock, comic files |

## 8. Proposed technology

| Need | Candidate | Checked so far |
|---|---|---|
| PDF display and text | `pdfrx` | MIT licence; Android, iOS and macOS. Has outline and link support for chapters. In use; highlighting works |
| Built-in voice | `flutter_tts` | Android, iOS and macOS. Word progress needs Android 8 or newer |
| Page curl | `paper_curl` | In use; works with a 1,000-page PDF on an emulator |
| Lock-screen controls | `audio_service` | In use; works with the screen off on an emulator |
| Comics | `archive` for CBZ and ZIP, `koni_rar` for CBR and RAR | MIT licences, no native code. Works with small test files on an emulator |
| App lock | `local_auth` for the phone's own lock | In use; works with a PIN on an emulator |
| Database | SQLite through `sqflite` | In use; simpler than `drift` for this app |
| Natural voice | `sherpa_onnx` with Supertonic 2, played by `just_audio` | In use; keeps up at 4x on an emulator. Model licence: OpenRAIL-M |

Suggested minimum: Android 8.0.

## 9. Build plan

1. **Test the risky parts:** page curl, reading aloud with highlighting, lock-screen playback, and finding chapters, using 3 to 5 of your real books
2. **Shelf and reader:** import, covers, page curl, last-page memory, chapter list
3. **Bookmarks and notes**
4. **Audiobook mode**
5. **SideBooks features:** slide turning, reading direction, folder categories and shelf accents, app lock, then comic files
6. **Polish and install the finished Android app**
7. **iOS, then macOS**
8. **Later features:** OCR if needed, highlights, search

## 10. The first release is done when

- With airplane mode on, you can import a book, read it, listen to it, bookmark it and add notes.
- After a forced close, the book reopens on the same page.
- Audio plays for 30 minutes with the screen off, turning pages correctly.
- Pausing and resuming never skips a sentence.
- Tapping any note or bookmark opens the correct page.
- For a book with a built-in outline, every chapter in the list opens the correct page.
- For a book without one, chapters can be corrected or added by hand.
- CBZ, ZIP, CBR and RAR comics open and remember the last page.
- Folder categories, their shelf accents, reading direction, slide turning and app lock all work.
