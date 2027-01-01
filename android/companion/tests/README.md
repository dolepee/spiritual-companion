# Verifying the Android module

Run these commands in the module directory. [Release checks](../VERIFICATION.md) describe the verified build. Runtime caches and all signing material are excluded.

## Java, scheduling and content

```sh
bash fetch-tools.sh
bash build.sh --compile-only
bash tests/run.sh
bash tests/alarms.sh
node tests/library-checks.js
node tests/dates-checks.js
node tests/tools-checks.js
python -B tests/verify-ranges.py
```

Use Java 21, Python 3, Node 18+ and the utilities in the main README. The JVM tests build the actual Java routine and timetable against small Android API adapters. They use real SQLite files through SQLite JDBC, exercise duplicate taps, failed transactions and reopen a previous process’s database. The travel test saves an Ibadan timetable, switches temporarily to a time zone incompatible with those coordinates and verifies both readers remain available until the timetable recovers. Test dependencies are fetched from Maven Central and checked against `tests/dependencies.sha256`. Outputs are local to `tests/.work`. Dates and locations are fixtures.

To check the five original inputs when this module is next to the pinned Flutter assets, run `sha256sum -c tests/original.sha256`. The signed build runs `python -B tests/verify_apk.py Spiritual-Companion.apk` before the identity check. Use this with a supplied signed APK to check it against the source export without signing again. Run `python -B tests/verify_identity.py Spiritual-Companion.apk` separately for the signed package identity. The asset script compares the bundled files, checks the original data and checks every ayah key against the English translation and Arabic tafsir.

## Reminder delivery simulation

The alarm suite compiles the production AlarmReceiver, Alarms, WorshipAlerts, WorshipClock, Times and Routine classes against test substitutes for Android system services. A package-local test clock controls timestamps for every source in this isolated test compilation. The suite exercises real scheduling decisions and SQLite writes, and records requests to AlarmManager, notification channels and PendingIntents. The Android substitutes are only for these tests. They are excluded from the APK. These checks cannot prove a phone manufacturer will deliver an alarm under power saving.

## Local page import

```sh
bash tests/books.sh "/path/to/Spiritual-Companion-0.1-test.apk"
python -B tests/extract_pages.py "/path/to/Spiritual-Companion-0.1-test.apk"
```

Use your existing Test 0.1 or 0.2 APK. The first check runs the two production import paths independently, rejects invalid data and reads every page with the source absent. It writes two temporary 604-page copies under build. The second command prepares the browser test fixture from verified images. It only writes new files and checks any existing edition before reuse. The local archive is never installed by these scripts. The optional reference-PDF verification is described in `tests/verify-ranges.py`.

## Interface

After the Java checks and printed fixture, install Playwright for Python and its Chromium browser on your development machine. Set the environment variable CHROMIUM to the executable path if using a separate Chromium build.

```sh
python -B tests/gestures.py
python -B tests/screens.py
python -B tests/integration.py
python -B tests/preview.py
python -B tests/packaged.py /path/to/Spiritual-Companion-2.0.0.apk
```

The packaged check reads the scripts and fonts directly from the signed APK. It mirrors the Android local resource rules in an offline Chromium context and decodes all 604 images at their original sizes. The other browser tests use source assets. All run with a Java SQLite bridge and a controlled clock. The tests check every original Adhkar item in the reader, repeated counts, completion and undo, search, 12 views at five screen widths, prayer windows, separate study progress and the Arabic fallback. They simulate Android permission and notification results. They cannot establish that a particular phone will deliver reminders under battery restrictions or that a particular audio server will stream successfully. The preview contains captured example screens with sample data.

## In-place upgrade

With a trusted SC Daily 1.1.1 source archive and the dependencies from the Java checks, run the following optional comparison.

```sh
python -B tests/upgrade.py /path/to/Spiritual-Companion-Daily-1.1.1-Source.zip
```

The test verifies the entire input archive by digest before compiling only the old reader, timetable and test adapter. Two independent JVM versions open the same disposable SQLite file. It checks three font configurations, prayer history, alerts, the main page, separate surahs, personal notes, saved verses, manual times, tasbih, Adhkar progress and an undo across process restarts. Use synthetic data only.

The gesture tests send touch events to the reader and verify the pinch anchor, page movement, one-tap Focus, Back, Fit, landscape and the reading preferences. The integration suite also holds Focus across a missed Fajr, confirms a single Dhuhr reading and reverses it.

## Device review

Keep SC Daily 1.1.1 and its data on the test device. Record the main page, settings and a count before upgrading in place. Verify the updated label, version and retained data. If the printed book was previously imported, verify the 604 local pages without the source file. Open both Adhkar groups from Home before setup. Check one count through a restart. Verify the local Mushaf status, the page 2 frame and the Al-Kahf shortcut. Set the correct timetable, allow notifications and use the test reminder. Check opening a real after-salah reminder, returning from a missed window and turning off an individual reminder. Keep the existing installation and all private progress until you confirm the new app on the intended phone.

## Installation identity

Run `python -B tests/verify_identity.py Spiritual-Companion.apk` with the downloaded Android tools. This checks the compiled manifest and launch activity, original and Test package separation, local import visibility, reminder action identifiers, Settings version and release certificate. The build script runs this check on every signed release. Future upgrades must keep the Daily ID and its certificate and use a higher version code. A package with the same ID and a different certificate generally cannot replace an installed app. See [Android app signing](https://developer.android.com/studio/publish/app-signing).
