package dev.dolepee.spiritualcompanion;

import android.content.Context;
import android.database.Cursor;
import android.database.sqlite.SQLiteDatabase;
import android.database.sqlite.SQLiteOpenHelper;
import java.time.*;
import java.util.*;
import org.json.*;

final class Routine extends SQLiteOpenHelper {
  static final class Slot {
    public final String id, name;
    public final long start, end, remind;
    public final int page, index;

    Slot(String day, int n, long start, long end, int delay, boolean on, int page) {
      name = Times.NAMES[n];
      index = n;
      id = day + "/" + name;
      this.start = start;
      this.end = end;
      this.page = page;
      long at = start + delay * 60000L;
      remind = on && at < end ? at : 0L;
    }
  }

  private static Routine instance;

  private Routine(Context c) {
    super(c, "companion.db", null, 1);
  }

  static synchronized SQLiteDatabase db(Context c) {
    if (instance == null) instance = new Routine(c.getApplicationContext());
    return instance.getWritableDatabase();
  }

  @Override
  public void onCreate(SQLiteDatabase d) {
    d.execSQL("CREATE TABLE prefs(k TEXT PRIMARY KEY,v TEXT NOT NULL)");
    d.execSQL(
        "CREATE TABLE readings(slot TEXT PRIMARY KEY,page INTEGER NOT NULL,finished INTEGER NOT"
            + " NULL)");
  }

  @Override
  public void onUpgrade(SQLiteDatabase d, int from, int to) {}

  static String get(SQLiteDatabase d, String k, String fallback) {
    try (Cursor cursor = d.rawQuery("SELECT v FROM prefs WHERE k=?", new String[] {k})) {
      return cursor.moveToFirst() ? cursor.getString(0) : fallback;
    }
  }

  static void put(SQLiteDatabase d, String k, Object o) {
    d.execSQL("INSERT OR REPLACE INTO prefs(k,v) VALUES(?,?)", new Object[] {k, String.valueOf(o)});
  }

  static int number(SQLiteDatabase d, String key, int def) {
    return Integer.parseInt(get(d, key, "" + def));
  }

  static boolean configured(Context c) {
    return !get(db(c), "schedule", "").isEmpty();
  }

  static boolean enabled(Context c) {
    return number(db(c), "alerts", 0) == 1;
  }

  static int page(Context c) {
    return number(db(c), "page", 2);
  }

  static List<Slot> slots(Context c) {
    if (!configured(c)) return Collections.emptyList();
    try {
      return build(db(c), new JSONObject(get(db(c), "schedule", "{}")), System.currentTimeMillis());
    } catch (Exception ex) {
      return Collections.emptyList();
    }
  }

  static List<Slot> build(SQLiteDatabase d, JSONObject cfg, long now) throws JSONException {
    ZoneId zone = ZoneId.systemDefault();
    LocalDate day = Instant.ofEpochMilli(now).atZone(zone).toLocalDate().minusDays(1);
    Map<String, Integer> completed = new HashMap<>();
    try (Cursor q =
        d.rawQuery(
            "SELECT slot,page FROM readings WHERE slot>=? AND slot<?",
            new String[] {day.toString(), day.plusDays(4).toString()})) {
      while (q.moveToNext()) completed.put(q.getString(0), q.getInt(1));
    }
    int[] delays = new int[5];
    boolean[] on = new boolean[5];
    for (int i = 0; i < 5; i++) {
      delays[i] = number(d, "delay" + i, 5);
      on[i] = number(d, "on" + i, 1) == 1;
    }
    List<Slot> all = new ArrayList<>(20);
    long[] start = Times.day(cfg, day, zone);
    for (int j = 0; j < 4; j++, day = day.plusDays(1)) {
      long[] tomorrow = Times.day(cfg, day.plusDays(1), zone);
      for (int i = 0; i < 5; i++) {
        long end = i == 4 ? tomorrow[0] : start[i + 1];
        if (end <= start[i])
          throw new IllegalArgumentException(
              "Prayer times overlap. Check your location or use manual times.");
        all.add(
            new Slot(
                day.toString(),
                i,
                start[i],
                end,
                delays[i],
                on[i],
                completed.getOrDefault(day + "/" + Times.NAMES[i], 0)));
      }
      start = tomorrow;
    }
    return all;
  }

  static Slot current(List<Slot> list, long now) {
    for (Slot s : list) if (s.start <= now && now < s.end) return s;
    throw new IllegalArgumentException("Review the timetable and the phone’s time zone.");
  }

  private static JSONObject snapshot(SQLiteDatabase d, JSONObject cfg, List<Slot> list, long now)
      throws JSONException {
    ZoneId zone = ZoneId.systemDefault();
    JSONObject a =
        new JSONObject()
            .put("configured", cfg != null)
            .put("zone", zone.getId())
            .put("page", number(d, "page", 2))
            .put("dark", number(d, "dark", 0) == 1)
            .put("size", number(d, "size", 30))
            .put("alerts", number(d, "alerts", 0) == 1);
    LocalDate today = Instant.ofEpochMilli(now).atZone(zone).toLocalDate();
    Slot active = cfg == null ? null : current(list, now);
    String day = active == null ? today.toString() : active.id.substring(0, 10);
    for (String k : new String[] {"bookmarks", "notes", "tasbih", "options", "places", "verses"})
      a.put(k, new JSONObject(get(d, k, "{}")));
    // An explicit false belongs to people who have chosen Noto Naskh.
    JSONObject opts = a.getJSONObject("options");
    if (!opts.has("amiri")) opts.put("amiri", true);
    a.put("extra", new JSONArray(get(d, "extra/" + day, "[]")));
    a.put("prayed", number(d, "prayed/" + day, 0));
    a.put("today", today.toString());
    JSONObject read = new JSONObject();
    JSONArray delay = new JSONArray(),
        on = new JSONArray(),
        minutes = new JSONArray(),
        remind = new JSONArray(),
        counts = new JSONArray();
    for (Slot s : list)
      if (s.id.startsWith(day)) {
        delay.put(number(d, "delay" + s.index, 5));
        on.put(number(d, "on" + s.index, 1) == 1);
        minutes.put(Times.minute(s.start, zone));
        remind.put(s.remind == 0 ? -1 : Times.minute(s.remind, zone));
        if (s.page > 0) read.put("" + s.index, s.page);
      }
    for (int t = 0; t < 2; t++) counts.put(new JSONObject(get(d, "adhkar/" + day + "/" + t, "{}")));
    if (cfg == null) {
      try (Cursor cursor =
          d.rawQuery(
              "SELECT slot,page FROM readings WHERE slot>=? AND slot<?",
              new String[] {day, today.plusDays(1).toString()})) {
        while (cursor.moveToNext())
          for (int i = 0; i < 5; i++)
            if ((day + "/" + Times.NAMES[i]).equals(cursor.getString(0)))
              read.put("" + i, cursor.getInt(1));
      }
      return a.put("counts", counts)
          .put("read", read)
          .put("index", -1)
          .put("day", day)
          .put("slot", day + "/manual")
          .put("until", today.plusDays(1).atStartOfDay(zone).toInstant().toEpochMilli());
    }
    return a.put("schedule", cfg)
        .put("index", active.index)
        .put("day", day)
        .put("slot", active.id)
        .put("until", active.end)
        .put("nextTime", Times.minute(active.end, zone))
        .put("delays", delay)
        .put("enabled", on)
        .put("minutes", minutes)
        .put("remind", remind)
        .put("read", read)
        .put("counts", counts);
  }

  // Only the last confirmation is reversible. A fresh ticket prevents a stale
  // screen from undoing a later reading of the same page.
  private static String rememberReading(
      SQLiteDatabase d, String day, int page, String slot, long now, boolean recorded)
      throws JSONException {
    String ticket = UUID.randomUUID().toString();
    put(
        d,
        "lastReading",
        new JSONObject()
            .put("ticket", ticket)
            .put("day", day)
            .put("page", page)
            .put("slot", slot)
            .put("time", now)
            .put("recorded", recorded));
    return ticket;
  }

  private static void undoReading(SQLiteDatabase d, String ticket, String day)
      throws JSONException {
    JSONObject last = new JSONObject(get(d, "lastReading", "{}"));
    int page = last.optInt("page");
    String changed = "The saved reading changed. Reopen Home to check your place.";
    if (page < 1
        || page > 604
        || ticket.isEmpty()
        || !ticket.equals(last.optString("ticket"))
        || !day.equals(last.optString("day"))
        || number(d, "page", 2) != (page == 604 ? 0 : page + 1))
      throw new IllegalArgumentException(changed);
    String slot = last.getString("slot");
    if (!slot.isEmpty()) {
      try (Cursor row =
          d.rawQuery(
              "SELECT page FROM readings WHERE slot=? AND finished=?",
              new String[] {slot, String.valueOf(last.getLong("time"))})) {
        if (!row.moveToFirst() || row.getInt(0) != page)
          throw new IllegalArgumentException(changed);
      }
      d.execSQL(
          "DELETE FROM readings WHERE slot=? AND page=? AND finished=?",
          new Object[] {slot, page, last.getLong("time")});
    } else if (last.getBoolean("recorded")) {
      String key = "extra/" + day;
      JSONArray extra = new JSONArray(get(d, key, "[]"));
      if (extra.length() == 0 || extra.optInt(extra.length() - 1) != page)
        throw new IllegalArgumentException(changed);
      extra.remove(extra.length() - 1);
      put(d, key, extra);
    }
    put(d, "page", page);
    put(d, "lastReading", "{}");
  }

  static synchronized JSONObject execute(Context c, JSONObject req, long now) throws JSONException {
    SQLiteDatabase d = db(c);
    String op = req.getString("op");
    d.beginTransaction();
    try {
      String ticket = null;
      String prev = get(d, "schedule", "");
      JSONObject cfg = prev.isEmpty() ? null : new JSONObject(prev);
      if ("setup".equals(op) || "preview".equals(op)) {
        cfg = Times.settings(req);
        if ("setup".equals(op)) {
          if (prev.isEmpty() && get(d, "page", "").isEmpty())
            put(d, "page", Times.between(req.getInt("page"), 1, 604));
          put(d, "schedule", cfg);
        }
      }
      if ("delay".equals(op)) {
        int i = Times.between(req.getInt("index"), 0, 4);
        put(d, "on" + i, req.getBoolean("on") ? 1 : 0);
        put(d, "delay" + i, Times.between(req.getInt("delay"), 0, 60));
      }
      if ("alerts".equals(op)) put(d, "alerts", req.getBoolean("on") ? 1 : 0);
      if ("dark".equals(op)) put(d, "dark", req.getBoolean("on") ? 1 : 0);
      if ("size".equals(op)) put(d, "size", Times.between(req.getInt("size"), 24, 46));
      // A saved city can become unusable after travel or a change of season.
      // Keep it for the return trip. The two readers must still open in manual mode.
      boolean reviewSchedule = false;
      List<Slot> list = Collections.emptyList();
      if (cfg != null) {
        try {
          list = build(d, cfg, now);
          current(list, now);
        } catch (IllegalArgumentException unavailable) {
          if ("setup".equals(op) || "preview".equals(op)) throw unavailable;
          reviewSchedule = true;
          cfg = null;
          list = Collections.emptyList();
        }
      }
      if ("bookmark".equals(op) || "note".equals(op)) {
        String key = "bookmark".equals(op) ? "bookmarks" : "notes";
        String pageKey = "" + Times.between(req.getInt("page"), 1, 604);
        JSONObject m = new JSONObject(get(d, key, "{}"));
        if ("bookmark".equals(op)) {
          if (req.getBoolean("on")) m.put(pageKey, true);
          else m.remove(pageKey);
        } else {
          String text = req.getString("text").trim();
          if (text.length() > 2000)
            throw new IllegalArgumentException("Limit each note to 2,000 characters.");
          if (text.isEmpty()) m.remove(pageKey);
          else m.put(pageKey, text);
          if (m.toString().getBytes(java.nio.charset.StandardCharsets.UTF_8).length > 1000000)
            throw new IllegalArgumentException("There is no more space for notes.");
        }
        put(d, key, m);
      }
      if ("options".equals(op)) {
        JSONObject options = req.getJSONObject("data");
        if (options.toString().length() > 4096)
          throw new IllegalArgumentException("Check preferences.");
        put(d, "options", options);
      }
      if ("verse".equals(op)) {
        String ref = req.getString("ref");
        String text = req.getString("text").trim();
        if (!ref.matches("[1-9][0-9]{0,2}:[1-9][0-9]{0,2}") || text.length() > 1500)
          throw new IllegalArgumentException("Check the verse or shorten your note.");
        JSONObject m = new JSONObject(get(d, "verses", "{}"));
        if (req.getBoolean("saved")) m.put(ref, text);
        else m.remove(ref);
        if (m.toString().getBytes(java.nio.charset.StandardCharsets.UTF_8).length > 400000)
          throw new IllegalArgumentException("There is no more space for verse notes.");
        put(d, "verses", m);
      }
      if ("browse".equals(op)) {
        int chapter = Times.between(req.getInt("chapter"), 0, 114);
        int page = Times.between(req.getInt("page"), 1, 604);
        JSONObject places = new JSONObject(get(d, "places", "{}"));
        if (chapter > 0) places.put("" + chapter, page);
        places.put("page", page).put("chapter", chapter);
        put(d, "places", places);
      }
      if ("undoReading".equals(op)) {
        String day =
            cfg == null
                ? Instant.ofEpochMilli(now).atZone(ZoneId.systemDefault()).toLocalDate().toString()
                : current(list, now).id.substring(0, 10);
        undoReading(d, req.optString("ticket"), day);
        if (cfg != null) list = build(d, cfg, now);
      }
      if ("advance".equals(op)) {
        int p = Times.between(req.getInt("page"), 1, 604);
        if (p != number(d, "page", 2))
          throw new IllegalArgumentException("Your next unread page changed. Reopen it from Home.");
        String day =
            cfg == null
                ? Instant.ofEpochMilli(now).atZone(ZoneId.systemDefault()).toLocalDate().toString()
                : current(list, now).id.substring(0, 10);
        JSONArray extra = new JSONArray(get(d, "extra/" + day, "[]"));
        ticket = rememberReading(d, day, p, "", now, extra.length() < 604);
        if (extra.length() < 604) {
          extra.put(p);
          put(d, "extra/" + day, extra);
        }
        put(d, "page", p == 604 ? 0 : p + 1);
      }
      if ("tasbih".equals(op)) {
        JSONObject obj = req.getJSONObject("data");
        if (obj.toString().length() > 4000)
          throw new IllegalArgumentException("Please shorten the entry.");
        put(d, "tasbih", obj);
      }
      if ("start".equals(op)) {
        if (number(d, "page", 2) != req.getInt("previous"))
          throw new IllegalArgumentException("Reopen your saved page.");
        put(d, "page", Times.between(req.getInt("page"), 1, 604));
        put(d, "lastReading", "{}");
      }
      if ("mark".equals(op) || "restart".equals(op) || "count".equals(op) || "prayed".equals(op)) {
        Slot active = cfg == null ? null : current(list, now);
        String day =
            active == null
                ? Instant.ofEpochMilli(now).atZone(ZoneId.systemDefault()).toLocalDate().toString()
                : active.id.substring(0, 10);
        int p = number(d, "page", 2);
        if ("mark".equals(op)) {
          String slot =
              active == null
                  ? day + "/" + Times.NAMES[Times.between(req.getInt("index"), 0, 4)]
                  : active.id;
          boolean completed = active != null && active.page != 0;
          if (active == null)
            try (Cursor q =
                d.rawQuery("SELECT page FROM readings WHERE slot=?", new String[] {slot})) {
              completed = q.moveToFirst();
            }
          if (completed || p == 0 || req.getInt("page") != p || !slot.equals(req.getString("slot")))
            throw new IllegalArgumentException(
                "The prayer or saved page changed. Reopen your reading from Home.");
          d.execSQL(
              "INSERT INTO readings(slot,page,finished) VALUES(?,?,?)",
              new Object[] {slot, p, now});
          ticket = rememberReading(d, day, p, slot, now, true);
          put(d, "page", p == 604 ? 0 : p + 1);
          if (cfg != null) list = build(d, cfg, now);
        } else if ("prayed".equals(op)) {
          if (!day.equals(req.getString("day")))
            throw new IllegalArgumentException("A new day has started. Reopen Prayer.");
          int bit = 1 << Times.between(req.getInt("index"), 0, 4),
              mask = number(d, "prayed/" + day, 0);
          put(d, "prayed/" + day, req.getBoolean("on") ? (mask | bit) : (mask & ~bit));
        } else if ("restart".equals(op)) {
          if (p == 0) {
            put(d, "page", 1);
            put(d, "lastReading", "{}");
          }
        } else {
          if (!day.equals(req.getString("day")))
            throw new IllegalArgumentException("A new prayer day has started. Reopen Adhkar.");
          int period = Times.between(req.getInt("period"), 0, 1);
          String id = "" + Times.between(req.getInt("id"), 1, 9999);
          int total = Times.between(req.getInt("total"), 1, 100);
          String key = "adhkar/" + day + "/" + period;
          JSONObject counts = new JSONObject(get(d, key, "{}"));
          counts.put(
              id,
              Math.max(
                  0,
                  Math.min(total, counts.optInt(id, 0) + Times.between(req.getInt("by"), -1, 1))));
          put(d, key, counts);
        }
      }
      JSONObject result = snapshot(d, cfg, list, now);
      if (ticket != null) result.put("undoTicket", ticket);
      if (reviewSchedule) result.put("reviewSchedule", true);
      if ("history".equals(op)) {
        LocalDate end = LocalDate.parse(result.getString("day"));
        JSONObject days = new JSONObject();
        for (int index = 6; index >= 0; index--)
          days.put(end.minusDays(index).toString(), new JSONObject());
        try (Cursor rows =
            d.rawQuery(
                "SELECT slot,page FROM readings WHERE slot>=? AND slot<? ORDER BY finished ASC",
                new String[] {end.minusDays(6).toString(), end.plusDays(1).toString()})) {
          while (rows.moveToNext()) {
            String key = rows.getString(0);
            days.getJSONObject(key.substring(0, 10)).put(key.substring(11), rows.getInt(1));
          }
        }
        JSONObject more = new JSONObject();
        for (int i = 0; i < 7; i++) {
          String key = end.minusDays(i).toString();
          more.put(key, new JSONArray(get(d, "extra/" + key, "[]")));
        }
        result.put("history", days).put("more", more);
      }
      d.setTransactionSuccessful();
      return result;
    } finally {
      d.endTransaction();
    }
  }
}
