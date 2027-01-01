package dev.dolepee.spiritualcompanion;

import static dev.dolepee.spiritualcompanion.TimeChecks.check;

import android.content.Context;
import android.database.sqlite.SQLiteDatabase;
import java.time.*;
import java.util.*;
import java.util.concurrent.*;
import org.json.*;

/** Each scenario runs in a fresh JVM using a real SQLite database in the test workspace. */
public final class ReadingChecks {
  static final Context app = new Context();
  static final String d = "2026-03-21", next = "2026-03-22";
  static final int[] TIMES = {320, 762, 960, 1115, 1191};
  static final ZoneId tz = ZoneId.of("Africa/Lagos");

  static JSONObject op(String verb) {
    return new JSONObject().put("op", verb);
  }

  static JSONObject setup(int page) {
    return op("setup").put("fixed", true).put("manual", new JSONArray(TIMES)).put("page", page);
  }

  static JSONObject apply(JSONObject r, int minute) {
    long stamp = LocalDate.parse(d).atStartOfDay(tz).plusMinutes(minute).toInstant().toEpochMilli();
    return Routine.execute(app, r, stamp);
  }

  static JSONObject state(int minute) {
    return apply(op("state"), minute);
  }

  static JSONObject mark(String slot, int page) {
    return op("mark").put("slot", slot).put("page", page);
  }

  static JSONObject delay(int index, int minutes, boolean on) {
    return op("delay").put("index", index).put("delay", minutes).put("on", on);
  }

  static JSONObject count(int period, int delta) {
    return op("count")
        .put("period", period)
        .put("day", d)
        .put("id", 761)
        .put("total", 3)
        .put("by", delta);
  }

  static int number(JSONObject s, int period) {
    return s.getJSONArray("counts").getJSONObject(period).optInt("761", 0);
  }

  static void reject(JSONObject request, int minute, String description) {
    try {
      apply(request, minute);
      throw new AssertionError(description);
    } catch (IllegalArgumentException expected) {
      check(true, description);
    }
  }

  static void first() throws Exception {
    check(
        !Routine.configured(app) && Routine.slots(app).isEmpty(), "No alarms before initial setup");
    JSONObject preview = apply(setup(50).put("op", "preview"), 320);
    check(
        preview.getBoolean("configured") && !Routine.configured(app),
        "Preview leaves configuration untouched");
    reject(setup(605), 320, "First unread page must be between 1 and 604");
    check(!Routine.configured(app), "Invalid setup leaves no partial configuration");
    JSONObject start = apply(setup(2), 320);
    check(
        start.getString("slot").equals(d + "/Fajr") && start.getInt("page") == 2,
        "Fajr begins on the exact boundary at page 2");
    check(state(761).getString("slot").equals(d + "/Fajr"), "Fajr remains active until Dhuhr");
    JSONObject noon = state(762);
    check(
        noon.getString("slot").equals(d + "/Dhuhr")
            && noon.getInt("page") == 2
            && noon.getJSONObject("read").length() == 0,
        "Missed Fajr carries page 2 to Dhuhr without a catch-up queue");
    reject(mark(d + "/Fajr", 2), 762, "Stale Fajr intent cannot complete Dhuhr");
    reject(mark(d + "/Dhuhr", 3), 763, "Wrong pending page rejected");
    JSONObject completed = apply(mark(d + "/Dhuhr", 2), 763);
    check(
        completed.getInt("page") == 3 && completed.getJSONObject("read").getInt("1") == 2,
        "Dhuhr credits page 2 and saves page 3 atomically");
    reject(mark(d + "/Dhuhr", 2), 764, "Duplicate completion rejected");
    reject(mark(d + "/Dhuhr", 3), 765, "Second page for the same prayer rejected");
    check(state(960).getInt("page") == 3 && state(960).getInt("index") == 2, "Asr resumes page 3");

    SQLiteDatabase db = Routine.db(app);
    db.execSQL(
        "CREATE TRIGGER abort_page BEFORE INSERT ON prefs WHEN new.k='page' BEGIN SELECT"
            + " RAISE(ABORT,'test save failure'); END");
    try {
      apply(mark(d + "/Asr", 3), 961);
      throw new AssertionError("Injected database write should fail");
    } catch (IllegalStateException expected) {
      if (!expected.toString().contains("test save failure")) throw expected;
    }
    db.execSQL("DROP TRIGGER abort_page");
    check(
        state(961).getInt("page") == 3 && !state(961).getJSONObject("read").has("2"),
        "Failed next-page write rolls back the reading record");

    ExecutorService workers = Executors.newFixedThreadPool(4);
    CountDownLatch startLatch = new CountDownLatch(1);
    List<Future<Boolean>> attempts = new ArrayList<>();
    try {
      for (int n = 0; n < 8; n++)
        attempts.add(
            workers.submit(
                () -> {
                  startLatch.await();
                  try {
                    apply(mark(d + "/Asr", 3), 962);
                    return true;
                  } catch (IllegalArgumentException e) {
                    return false;
                  }
                }));
      startLatch.countDown();
      int credits = 0;
      for (Future<Boolean> result : attempts) if (result.get()) credits++;
      check(
          credits == 1 && state(963).getInt("page") == 4,
          "Eight concurrent completions credit exactly one page");
    } finally {
      workers.shutdownNow();
    }
    apply(delay(0, 15, true), 964);
    apply(delay(1, 17, true), 964);
    JSONObject edited = apply(delay(2, 5, false), 964);
    check(
        edited.getJSONArray("remind").toString().equals("[335,779,-1,1120,1196]"),
        "Fajr +15, Dhuhr +17 and disabled Asr leave the other prayers intact");
    reject(delay(1, 61, false), 964, "Delay beyond 60 minutes rejected");
    JSONObject after = state(965);
    check(
        after.getJSONArray("enabled").getBoolean(1) && after.getJSONArray("delays").getInt(1) == 17,
        "Invalid delay update rolls back the off switch");
    apply(op("dark").put("on", true), 966);
    apply(op("size").put("size", 42), 966);
    apply(op("alerts").put("on", false), 966);
    check(
        !Routine.enabled(app) && state(966).getInt("page") == 4,
        "Turning reminders off keeps the pending page");
    apply(count(0, 1), 966);
    apply(count(0, 1), 966);
    apply(count(0, -1), 966);
    apply(count(1, -1), 966);
    check(
        number(state(966), 0) == 1 && number(state(966), 1) == 0,
        "Adhkar undo and floor of zero are independent per sitting");
    for (int j = 0; j < 5; j++) apply(count(1, 1), 966);
    check(
        number(state(966), 0) == 1 && number(state(966), 1) == 3,
        "Adhkar count never exceeds its target");
    JSONObject midnight = state(1441);
    check(
        midnight.getString("slot").equals(d + "/Isha")
            && midnight.getJSONObject("read").length() == 2
            && number(midnight, 1) == 3,
        "After midnight the previous Isha remains active until Fajr");
    check(
        apply(setup(120), 1442).getInt("page") == 4,
        "Editing schedule cannot replace an existing reading position");
  }

  static void reopen() {
    JSONObject persisted = state(1500);
    check(
        persisted.getInt("page") == 4 && persisted.getJSONObject("read").getInt("2") == 3,
        "Fresh JVM reopens the same saved page and reading ledger");
    check(
        number(persisted, 0) == 1
            && number(persisted, 1) == 3
            && persisted.getBoolean("dark")
            && persisted.getInt("size") == 42,
        "Fresh JVM restores both Adhkar counts and reading preferences");
    check(
        !Routine.enabled(app)
            && persisted.getJSONArray("delays").getInt(0) == 15
            && !persisted.getJSONArray("enabled").getBoolean(2),
        "Fresh JVM restores the individual and global alert settings");
    JSONObject morning = state(1440 + 320);
    check(
        morning.getString("slot").equals(next + "/Fajr")
            && morning.getInt("page") == 4
            && morning.getJSONObject("read").length() == 0,
        "Next Fajr starts a new daily tally without losing page 4");
    check(
        number(morning, 0) == 0 && number(morning, 1) == 0,
        "New Fajr resets only the active Adhkar day");
    reject(count(0, 1), 1760, "Yesterday's stale Adhkar card rejected");
    reject(mark(d + "/Isha", 4), 1760, "Yesterday's Isha cannot take credit after Fajr");
  }

  static void five() {
    apply(setup(2), 320);
    for (int i = 0; i < 5; i++) apply(mark(d + "/" + Times.NAMES[i], i + 2), TIMES[i] + 1);
    check(
        state(1200).getJSONObject("read").length() == 5 && state(1760).getInt("page") == 7,
        "Five pages from page 2 lead to page 7 the next morning");
    JSONObject tight = setup(2).put("manual", new JSONArray(new int[] {320, 762, 960, 1115, 1120}));
    check(
        apply(tight, 1115).getJSONArray("remind").getInt(3) == -1,
        "Reminder coinciding with the next prayer suppressed");
  }

  static void finish() {
    apply(setup(604), 320);
    apply(mark(d + "/Fajr", 604), 321);
    check(state(762).getInt("page") == 0, "Page 604 stops until explicit restart");
    reject(mark(d + "/Dhuhr", 1), 762, "No implicit wrap after the last page");
    check(apply(op("restart"), 762).getInt("page") == 1, "Explicit restart selects page 1");
    check(apply(mark(d + "/Dhuhr", 1), 764).getInt("page") == 2, "New reading progresses normally");
  }

  static void travel() {
    JSONObject location =
        op("setup")
            .put("fixed", false)
            .put("page", 25)
            .put("lat", 7.3775)
            .put("lon", 3.947)
            .put("method", 0)
            .put("hanafi", false);
    apply(location, 500);
    check(state(500).getBoolean("configured"), "Ibadan timetable is available before travel");
    TimeZone.setDefault(TimeZone.getTimeZone("Pacific/Kiritimati"));
    JSONObject away = state(500);
    check(
        !away.getBoolean("configured")
            && away.optBoolean("reviewSchedule")
            && away.getInt("page") == 25,
        "A time zone incompatible with the stored coordinates leaves both readers available");
    JSONObject saved = apply(count(0, 1).put("day", away.getString("day")), 501);
    check(
        number(saved, 0) == 1 && number(saved, 1) == 0,
        "Morning Adhkar still count when the timetable needs review");
    check(
        apply(op("advance").put("page", 25), 502).getInt("page") == 26,
        "Personal Quran reading can advance without a viable schedule");
    reject(
        location.put("op", "preview"),
        504,
        "A newly previewed timetable still requires the correct time zone");
    TimeZone.setDefault(TimeZone.getTimeZone(tz));
    JSONObject back = state(510);
    check(
        back.getBoolean("configured")
            && !back.optBoolean("reviewSchedule")
            && back.getInt("page") == 26,
        "The saved timetable returns without erasing reading progress");
  }

  static void corrections() {
    JSONObject fresh = state(760);
    check(fresh.getJSONObject("options").getBoolean("amiri"), "Amiri is offered on first use");
    apply(
        op("options").put("data", new JSONObject().put("amiri", false).put("printFit", "whole")),
        760);
    check(
        !state(761).getJSONObject("options").getBoolean("amiri"),
        "Explicit Noto Naskh choice survives reload");
    apply(setup(2), 761);
    JSONObject result = apply(mark(d + "/Dhuhr", 2), 763);
    JSONObject undo = op("undoReading").put("ticket", result.getString("undoTicket"));
    apply(op("browse").put("page", 293).put("chapter", 18), 763);
    apply(op("prayed").put("day", d).put("index", 1).put("on", true), 764);
    JSONObject restored = apply(undo, 765);
    check(
        restored.getInt("page") == 2
            && restored.getJSONObject("read").length() == 0
            && restored.getInt("prayed") == 2
            && restored.getJSONObject("places").getInt("18") == 293,
        "Undo restores one page without changing salah or Al-Kahf");
    reject(undo, 765, "A correction can only be made once");
    apply(mark(d + "/Dhuhr", 2), 766);
    reject(undo, 767, "An older confirmation cannot undo a new reading");
    JSONObject personal = apply(op("advance").put("page", 3), 767);
    JSONObject correction =
        apply(op("undoReading").put("ticket", personal.getString("undoTicket")), 768);
    check(
        correction.getInt("page") == 3
            && correction.getJSONArray("extra").length() == 0
            && correction.getJSONObject("read").getInt("1") == 2,
        "Undoing an extra page keeps the after-salah reading");
    apply(op("start").put("previous", 3).put("page", 604), 768);
    JSONObject end = apply(op("advance").put("page", 604), 769);
    check(
        apply(op("undoReading").put("ticket", end.getString("undoTicket")), 770).getInt("page")
            == 604,
        "Undo of page 604 restores the last page");
    JSONObject last = apply(op("advance").put("page", 604), 771);
    apply(op("restart"), 772);
    reject(
        op("undoReading").put("ticket", last.getString("undoTicket")),
        773,
        "Restart invalidates the last correction");
  }

  public static void main(String[] args) throws Exception {
    TimeZone.setDefault(TimeZone.getTimeZone(tz));
    switch (args[0]) {
      case "corrections":
        corrections();
        break;
      case "first":
        first();
        break;
      case "reopen":
        reopen();
        break;
      case "five":
        five();
        break;
      case "finish":
        finish();
        break;
      case "travel":
        travel();
        break;
      default:
        throw new IllegalArgumentException(args[0]);
    }
  }
}
