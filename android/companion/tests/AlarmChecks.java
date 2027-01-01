package dev.dolepee.spiritualcompanion;

import android.app.*;
import android.content.*;
import java.time.*;
import java.util.*;
import org.json.*;

// Test-only clock in this package. The production sources compile unchanged.
final class System {
  static long now;

  static long currentTimeMillis() {
    return now;
  }
}

final class MainActivity {}

final class R {
  static class drawable {
    static int ic_stat = 1;
  }
}

public class AlarmChecks {
  static final Context c = new Context();
  static final AlarmReceiver receiver = new AlarmReceiver();
  static final int READ = 2101, CARD = 2100;

  static long time(int minute) {
    return LocalDate.of(2026, 12, 25)
        .atStartOfDay(ZoneId.of("Africa/Lagos"))
        .plusMinutes(minute)
        .toInstant()
        .toEpochMilli();
  }

  static void at(int m) {
    System.now = time(m);
  }

  static void ok(boolean value, String message) {
    if (!value) throw new AssertionError(message);
    java.lang.System.out.println("PASS " + message);
  }

  static JSONObject set(String op, Object... args) {
    JSONObject req = new JSONObject().put("op", op);
    for (int i = 0; i < args.length; i += 2) req.put((String) args[i], args[i + 1]);
    return Routine.execute(c, req, System.now);
  }

  static AlarmManager.Delivery pending(int n) {
    AlarmManager.Delivery d = c.am.queue.get(n);
    if (d == null) throw new AssertionError("Nothing pending for " + n);
    return d;
  }

  static Intent send(int n, int when) {
    at(when);
    Intent intent = pending(n).intent;
    c.am.queue.remove(n);
    receiver.onReceive(c, intent);
    return intent;
  }

  static boolean page(int page) {
    return Routine.page(c) == page;
  }

  static void enabled(boolean flag) {
    set("alerts", "on", flag);
    Alarms.refresh(c);
  }

  static void delay(int index, boolean on, int minutes) {
    set("delay", "index", index, "on", on, "delay", minutes);
    Alarms.refresh(c);
  }

  static void optional(JSONObject data) {
    set("options", "data", data);
    Alarms.refresh(c);
  }

  static void readingChecks() {
    at(300);
    Alarms.refresh(c);
    ok(
        c.am.queue.isEmpty() && !Alarms.test(c),
        "Fresh install has no background reading reminders");
    set(
        "setup",
        "manual",
        new JSONArray(new int[] {320, 762, 960, 1115, 1191}),
        "page",
        2,
        "fixed",
        true);
    Alarms.refresh(c);
    ok(c.am.queue.isEmpty() && page(2), "Saving a timetable leaves alerts opt-in");
    c.grant = false;
    enabled(true);
    ok(c.am.queue.isEmpty(), "Android 13+ notification denial blocks reminders");
    c.grant = true;
    Alarms.refresh(c);
    ok(
        pending(READ).at == time(325) && pending(READ).mode.equals("inexact"),
        "Without exact access schedule +5 minutes");
    c.am.exact = true;
    Alarms.refresh(c);
    ok(pending(READ).mode.equals("exact"), "Precise access reschedules the same prayer");
    c.am.failExact = true;
    delay(0, true, 15);
    ok(
        pending(READ).mode.equals("inexact") && pending(READ).at == time(335),
        "Permission race falls back safely and respects Fajr +15");
    c.am.failExact = false;
    delay(1, true, 17);
    delay(2, false, 0);
    ok(
        pending(READ).at == time(335) && c.am.queue.size() == 1,
        "Other prayer edits leave one Fajr alarm");
    Intent expiring = pending(READ).intent;
    at(770);
    receiver.onReceive(c, expiring);
    ok(
        c.nm.sent == 0 && page(2) && pending(READ).at == time(779),
        "Late Fajr delivery is suppressed, Dhuhr keeps page 2 and +17");
    ok(
        Alarms.test(c)
            && c.nm.cards.get(CARD).ttl == 120000L
            && pending(READ).at == time(779)
            && page(2),
        "Test reminder expires independently without credit");
    Intent dhuhr = send(READ, 779);
    Notification card = c.nm.cards.get(CARD);
    ok(
        card.title.contains("Dhuhr")
            && card.body.contains("page 2.")
            && card.ttl == time(960) - time(779),
        "Dhuhr sends the current page only until Asr");
    ok(
        "read".equals(card.tap.intent.getStringExtra("open"))
            && "2026-12-25/Dhuhr".equals(card.tap.intent.getStringExtra("slot")),
        "Dhuhr notification opens the matching reading");
    ok(pending(READ).at == time(1120), "Disabled Asr is skipped without affecting Maghrib");
    int posted = c.nm.sent;
    receiver.onReceive(c, dhuhr);
    Alarms.refresh(c);
    ok(
        c.nm.sent == posted && page(2),
        "Duplicate delivery and refresh leave a single reminder and preserve the page");
    set("mark", "slot", "2026-12-25/Dhuhr", "page", 2);
    Alarms.refresh(c);
    ok(
        page(3) && !c.nm.cards.containsKey(CARD) && !Alarms.test(c),
        "Completion clears reminder and prevents another in the same window");
    Intent old = pending(READ).intent;
    delay(3, true, 20);
    at(1120);
    receiver.onReceive(c, old);
    ok(
        c.nm.sent == posted && pending(READ).at == time(1135),
        "Old broadcast cannot undo an updated Maghrib delay");
    send(READ, 1136);
    ok(
        c.nm.cards.get(CARD).body.contains("page 3.") && page(3),
        "An inexact reminder still inside its window shows the new unread page");
    enabled(false);
    ok(
        c.am.queue.isEmpty() && c.nm.cards.isEmpty() && page(3),
        "Disabling reading notifications clears both pending and visible cards");
    enabled(true);
    ok(pending(READ).at == time(1196), "Re-enabling never replays an earlier prayer");
    receiver.onReceive(c, new Intent("android.intent.action.BOOT_COMPLETED"));
    ok(pending(READ).at == time(1196), "Boot reconciliation keeps the next Isha");
    c.nm.channels.get("reading_after_salah_v1").importance = 0;
    Alarms.refresh(c);
    ok(
        c.am.queue.isEmpty() && page(3),
        "A muted Android channel cancels the alarm without losing position");
    c.nm.channels.get("reading_after_salah_v1").importance = 3;
    enabled(false);
  }

  static void worshipChecks() {
    // Move to a later Thursday evening, preserving our reading database.
    int nextFriday = 7 * 1440;
    at(nextFriday - 42);
    JSONObject options =
        new JSONObject()
            .put("morningOn", true)
            .put("morningTime", 390)
            .put("eveningOn", true)
            .put("eveningTime", 1065)
            .put("fridayOn", true)
            .put("fridayTime", 495)
            .put("adhanMode", 2);
    optional(options);
    ok(
        c.am.queue.size() == 4 && !c.am.queue.containsKey(READ),
        "Prayer, both Adhkar and Friday alerts work separately from page reminders");
    ok(
        pending(2300).at == time(nextFriday + 320)
            && pending(2301).at == time(nextFriday + 390)
            && pending(2302).at == time(nextFriday + 1065)
            && pending(2303).at == time(nextFriday + 495),
        "Four independent local alert times");
    send(2300, nextFriday + 320);
    ok(
        c.nm.cards.get(2300).title.contains("Fajr")
            && c.nm.channels.get("salah_adhan_1").sound.toString().endsWith("/raw/adhan"),
        "Prayer notice uses the local Adhan channel");
    int count = c.nm.sent;
    Intent fired = send(2301, nextFriday + 392);
    receiver.onReceive(c, fired);
    ok(
        "morning".equals(c.nm.cards.get(2301).tap.intent.getStringExtra("open"))
            && c.nm.sent == count + 1,
        "Morning opens the correct sitting exactly once");
    ok(
        pending(2301).at == time(nextFriday + 1440 + 390),
        "Morning repeats next day at the chosen time");
    send(2303, nextFriday + 495);
    ok(
        "friday".equals(c.nm.cards.get(2303).tap.intent.getStringExtra("open"))
            && pending(2303).at == time(nextFriday * 2 + 495)
            && page(3),
        "Friday opens independently and schedules the next Friday");
    send(2302, nextFriday + 1068);
    ok(
        "evening".equals(c.nm.cards.get(2302).tap.intent.getStringExtra("open")) && page(3),
        "Evening reminder goes to the evening sitting");
    count = c.nm.sent;
    send(2301, nextFriday + 1440 + 390 + 181);
    ok(
        c.nm.sent == count && pending(2301).at == time(nextFriday + 2880 + 390),
        "Expired Adhkar does not produce stale reminders");
    optional(new JSONObject());
    ok(
        c.am.queue.isEmpty() && c.nm.cards.isEmpty() && page(3),
        "Clearing optional reminders preserves Quran progress");
  }

  public static void main(String[] args) {
    TimeZone.setDefault(TimeZone.getTimeZone("Africa/Lagos"));
    readingChecks();
    worshipChecks();
  }
}
