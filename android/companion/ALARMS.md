# Reminder behavior

Reading reminders are opt-in. The reader, prayer log, Adhkar and manual page confirmation can all be used without location or notification permission.

## Prayer day

The configured day runs from Fajr up to the following Fajr. A reading window runs from the selected salah until the next one, including Isha across midnight. Each date and prayer can have at most one acknowledged page. The app saves the page and the next unread position in one SQLite transaction. When a prayer passes without a page, the next prayer offers the same unread page. Old notifications do not create a backlog. At page 604 a new cycle requires an explicit choice.

A city or approximate location allows daily calculation with the selected method, Asr preference and offsets. Fixed local times repeat until edited. Local clock and time zone apply. With no timetable the app uses local calendar dates and a manual prayer selector.

## Delivery

- Set an individual delay from 0 to 60 minutes for each of the five prayers or turn a particular reminder off. A reminder at or beyond the next salah is suppressed.
- The reading channel has one next Android alarm and one expiring notification. At delivery the app checks the current window, permission, scheduled time, previous delivery and unread page. Tapping opens the reader. The test reminder does not count as reading.
- Separate optional alerts cover the beginning of each prayer, morning and evening Adhkar at chosen local times, and Friday Al-Kahf. These open the relevant section. Android notification channel settings determine sound and vibration. The optional Adhan is a notification sound. A device may shorten it.
- Android 13+ needs notification permission. Android 12+ may require special Alarms & reminders access for precise timing. Inexact alarms, Doze, system limits, force-stop and manufacturer battery management can affect delivery. The app checks again on opening and after supported system time, time zone, boot, app update and exact-alarm permission broadcasts.
- Check times against the local mosque. Timetable examples in test fixtures are illustrative. Turn off Test alerts separately if the old app stays installed.

## Verification

The Java checks exercise calculated times, time zones, duplicate completion, rollback and the next unread page. Browser tests exercise the same SQLite reading logic through a test adapter and verify the navigation that follows a reminder. On each phone, check **Send a test reminder** in an active, unfinished window, then confirm real delivery with the screen locked after setup. Local device permissions and power management can affect the result.
