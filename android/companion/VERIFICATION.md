# Android 2.0.0 verification

The release is an in-place update of SC Daily 1.1.1 for Android. The checkout contains buildable source and tests. APKs, print archives, private signing materials and personal application data are deliberately excluded.

## Release identity

| Check | Result |
| --- | --- |
| Application ID | `dev.dolepee.spiritualcompanion` |
| Previous → current version | 1.1.1 (111) → 2.0.0 (200) |
| New launcher label | Spiritual Companion |
| Signed file | 2,547,816 bytes |
| Signed file SHA-256 | `53c1bd422962ea123db3ee17a1f2126b425dcf340579280d3eea72c081990312` |
| Public certificate SHA-256 | `fc7fe94f61757b73acbd21d24d3a22a7d2d935228138630735e5e1893ea8af44` |

The Android tools verified the signature, alignment, package, version and launcher. The release uses the previous Daily certificate. A clean unsigned build from the staged source matched every one of the 57 runtime entries in the signed APK by SHA-256, including DEX, manifest, resources, fonts, offline texts and interface files. ZIP metadata and signatures can vary between builds.

## Automated checks

| Area | What passed |
| --- | --- |
| Upgrading | The 1.1.1 Java code created disposable databases. The new code reopened each in a separate process. All 32 snapshot fields agreed, allowing only the new default where a font was unset. Explicit Amiri and Noto Naskh choices persisted. A separate Android 15 Robolectric check with native SQLite reopened a database written by the former code and matched all 29 fields of the application response. |
| Prayer and reading | Missing Fajr kept the same page for Dhuhr. Five separate confirmations advanced five pages. Duplicate taps, stale requests, restart, travel, midnight, manual assignments and page 604 were checked. Confirming and reversing a personal or after-salah reading restored the journal. |
| Free reading | Al-Kahf, Yaseen and the daily reading kept independent places. A personal reading from the main place advanced only after confirmation. Bookmarks, notes, verse search and history survived navigation. The native membership lookup agreed with the ayah references for all 68,856 page and surah combinations, preserving all 54 shared pages. A focused section of a shared page opens the full page before the user can mark it complete. |
| Adhkar | Both bundled Arabic typefaces cover the characters used in the Quran and Adhkar. All stored fields in 22 morning and 19 evening entries matched the original project. The interface displayed every Arabic entry, transcription, meaning and reference. Repetition, undo, separate periods, day change and restart were exercised. |
| Quran content | 114 surahs, 30 juz, 604 ranges, 54 multi-surah pages and 6,236 ordered ayahs matched the original data. Arabic, translation and tafsir were present for each ayah. |
| Local print | Both the installed archive and file-picker paths imported a verified 604-page fixture. Removing the source still left every page readable. Damaged and missing pages were repaired without replacing intact copies. |
| Packaged interface | Offline Chromium served the scripts and fonts from the signed APK using the application resource rules. Every local page passed size and SHA-256 checks and decoded at the indexed dimensions. No external resource requests were made in this flow. |
| Interaction | Real browser touch events exercised anchored pinch zoom, one-finger pan, one-tap Focus, repeated swipe-to-zoom taps, keyboard zoom, Back, Fit, rotation and direction of free-reading page turns. Focus was retained over a Fajr-to-Dhuhr transition. Delayed Quran text requests were exercised during search, navigation and dismissal. The responsive suite exercised 12 destinations at 320, 360, 412, 790 and 1280 CSS pixels. |
| Reminders | Android service adapters exercised alarm scheduling and expiry, channel selection, permission changes, per-prayer delays, suppression of duplicate or late alerts, and separate Adhkar and Friday notifications. |
| Other tools | Qibla bearing fixtures, tasbih, calendar navigation and both Hijri calendar implementations passed. Design tokens exported successfully and the design specification had no lint errors or warnings. |

## Device checks

The interface suite uses a browser and the production Java reading logic through a SQLite adapter. It does not establish how a particular phone handles Android background limits, manufacturer battery management, streaming, launcher widgets or system WebView differences. After installation, verify the version, next unread page, Adhkar counts, timetable and stored Madinah pages. Check one real reminder with the phone locked. Keep earlier installations and any saved Test APK until the checks pass.

See the [test instructions](tests/README.md) for the commands and optional private fixtures.
