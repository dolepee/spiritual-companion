# Spiritual Companion for Android

**2.0.0** · Android 8.0 and later · minimum API 26 · target API 35 · package `dev.dolepee.spiritualcompanion` · version code 200

One printed page after each salah. The app saves your next unread page, keeps separate places for free reading and offers the complete morning and evening collections from this project. Both collections and the Quran open without prayer setup or a sign-in.

## Updating from SC Daily

1. Keep SC Daily 1.1.1 installed. Open the signed 2.0.0 APK and choose **Update**. If Android offers a fresh installation or says the signatures conflict, stop and check the installed package. Never clear storage to force an update.
2. Choose **Open** in the installer. Look for **Spiritual Companion** with the green book and crescent icon. Check the version at the bottom of **Settings**. A normal update retains this package's database, preferences and printed pages.
3. Confirm the next Quran page, both Adhkar counts and timetable. Open **Settings → Madinah Mushaf → Check saved pages** to verify the local print. Keep any older app or downloaded copy until these checks pass.
4. Review **Prayer → Reading reminders** and use **Send a test reminder** with an unfinished reading. Keep reminders active in only one installation. Leave Android's security protections enabled.

| Installation | Package | Relationship to 2.0 |
| --- | --- | --- |
| SC Daily 1.1.1 | `dev.dolepee.spiritualcompanion` | In-place update with the same signing certificate |
| Original Flutter app and early build | `com.example.spiritual_companion` | Separate data and launcher entry |
| Spiritual Companion · Test | `dev.dolepee.spiritual.test` | Separate data, optional source of printed pages |

An update cannot read the private worship history of the other packages. To resume at a known page, use **Settings → Main reading**. Uninstalling or clearing app data can permanently remove local history. Personal progress stays on the device and is excluded from Git.

## Reading and remembrance

- **Home** opens the next page. Choose **Mark page as read** after finishing. If Fajr passes, Dhuhr offers the same unread page. Each prayer can receive one page. A five-page day advances five pages, even across a restart. A prayer mark and reading progress are separate. The confirmation screen can undo the most recent reading.
- **Quran → Continue my reading** advances your main place at any time without claiming a prayer. **Read outside salah** changes the purpose of the current reading and waits for a separate confirmation. After page 604, beginning a new reading is an explicit choice.
- **Free reading** opens a surah, juz, page or ayah independently. Al-Kahf starts partway down page 293. Go back to a previously opened surah through **All reading places**. Where the free page matches the due page, you can explicitly count it towards the main reading.
- **Printed pages** retain the Madinah Hafs standard39-2 colors and line breaks. Pinch, drag, or use the zoom buttons. **Fit** restores the whole sheet. Tap to enter and leave **Focus**. **Settings → Quran display** sets the preferred opening size. **Read by ayah** also offers English, Arabic tafsir, notes and bookmarks.
- **Adhkar** contains all 22 morning and 19 evening entries, with independent counts, search and a resume action. Open **Aa** to compare Amiri with Noto Naskh Arabic, increase the size and control meanings, references and transliteration. Amiri is the default when no font was selected. [See the collection and sources](ADHKAR.md).
- **Prayer** accepts a city, approximate location or manual mosque timetable. Check the times locally. Set a separate 0–60 minute reading delay per prayer, limited by the next prayer, or turn a reminder off. Morning, evening, Friday and prayer-time alerts are optional and independent. [See reminder behavior](ALARMS.md).
- **Quick access** includes an optional home-screen widget and, on supported launchers, long-press actions for daily reading, both Adhkar periods and Al-Kahf. The widget displays the saved page and surah. It does not expose notes or location.
- Other tools include a seven-day journal, tasbih, a Hijri calendar and Qibla bearing. Align the bearing with true north. Confirm dates locally for moon sighting.

## Offline pages and data use

The small APK includes Arabic text, Saheeh International English and Tafsir al-Muyassar for all 6,236 ayahs. At startup the app can import the 604 framed pages from an installed Test build. You can instead choose a previously saved Test 0.1 or 0.2 APK under **Settings → Madinah Mushaf**. Keep around 220 MB free for a first import. The importer reads the local archive, verifies each page and stores private copies. It never installs the selected file. A repair reuses verified pages and validates replacements before publishing them.

Without the matching local book, the offline Arabic text reader remains available. The repository includes the page index and integrity checks. It omits the full printed image archive. Saving a reading, opening a note or reading a page does not require network access. Streaming an entire surah from MP3Quran uses data and starts only by request. The optional location lookup uses Android's approximate location permission. Prayer times are calculated on the device.

## Architecture

This module lives alongside the original Flutter project. Running Flutter builds the original application. The Android module uses a local WebView for its main screens. The Java host provides SQLite, Android alarms, local page verification, the widget, location and audio. An alternate Android interface opens if WebView is unavailable. It shares the local database and both collections. Some advanced tools such as Quran phrase search, verse notes, the Hijri calendar and streaming require the full interface. Use **Settings → Try the full interface** after updating Android System WebView.

| Directory or file | Purpose |
| --- | --- |
| `assets/` | Offline screens, artwork, typography and touch controls |
| `src/dev/dolepee/spiritualcompanion/` | Android activity, native reader, storage and reminders |
| `res/` | Launcher, widget, fallback artwork, local prayer sound and Android resources |
| `assemble_content.py` | Assemble the runtime content from the five original inputs in the repository |
| `page-index.json`, `reader-index.txt`, `page-checks.json` | Printed page ranges, labels and integrity metadata |
| `tests/` | Java/SQLite, Android service adapters, browser tests and release checks |

## Build from a full checkout

Use Linux x86-64 with Bash, curl, unzip, sha256sum, a JDK 21 and Python 3 available as `python`.

```sh
cd android/companion
bash fetch-tools.sh
bash build.sh --compile-only
bash build.sh --unsigned
```

The tool script checks pinned Android 35, ECJ and Adhan Java downloads. The build checks [five original data files](tests/original.sha256) from [the Flutter revision](https://github.com/dolepee/spiritual-companion/tree/130737504aca48e8a324eed575bae64fc181f68d) before generating the runtime data. The unsigned output is `build/Spiritual-Companion-unsigned.apk`. It needs signing before installation. Use a test device for an independent build. It cannot replace an existing installation signed by another key.

See [verification instructions](tests/README.md), [release checks](VERIFICATION.md) and the [design notes](DESIGN.md). The Android drawable exports are checked in. A browser is needed only for regenerating them and running interface checks.

### Maintainer signing

For an update, use a higher version code with the same application ID and signing certificate. The release script accepts the paths in `COMPANION_KEYSTORE_FILE` and `COMPANION_PASSWORD_FILE`. Keep the encrypted PKCS#12 file and separate password file in private locations outside the checkout. Run `bash build.sh` to create, align, sign and verify `Spiritual-Companion.apk`. The expected public certificate SHA-256 fingerprint is `fc7fe94f61757b73acbd21d24d3a22a7d2d935228138630735e5e1893ea8af44`. No private signing material is part of the repository.

### Content and attribution

The original project supplies Quran text, translation, tafsir, Adhkar and the local Adhan recording. See [source notes](ADHKAR.md) and [third-party notices](notices/). Review the applicable rights for text, print images, fonts and recordings before redistribution. This Android module does not change the iOS implementation.
