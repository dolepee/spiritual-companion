package dev.dolepee.spiritualcompanion;

import com.batoulapps.adhan.*;
import com.batoulapps.adhan.data.DateComponents;
import java.time.*;
import java.util.*;
import org.json.*;

final class Times {
  static final String[] NAMES = {"Fajr", "Dhuhr", "Asr", "Maghrib", "Isha"};
  static final String[] METHODS = {
    "MUSLIM_WORLD_LEAGUE",
    "EGYPTIAN",
    "KARACHI",
    "NORTH_AMERICA",
    "MOON_SIGHTING_COMMITTEE",
    "SINGAPORE"
  };

  static int between(int n, int min, int max) {
    if (n < min || n > max) throw new IllegalArgumentException("Check the entered values.");
    return n;
  }

  static JSONObject settings(JSONObject req) throws JSONException {
    JSONObject cfg = new JSONObject();
    boolean fixed = req.getBoolean("fixed");
    cfg.put("fixed", fixed);
    if (fixed) {
      JSONArray input = req.getJSONArray("manual"), out = new JSONArray();
      int previous = -1;
      for (int i = 0; i < 5; i++) {
        int t = between(input.getInt(i), 0, 1439);
        if (t <= previous)
          throw new IllegalArgumentException("Enter prayer times in order, from Fajr to Isha.");
        previous = t;
        out.put(t);
      }
      cfg.put("manual", out);
    } else {
      double lat = req.getDouble("lat"), lon = req.getDouble("lon");
      if (!Double.isFinite(lat)
          || !Double.isFinite(lon)
          || Math.abs(lat) > 90
          || Math.abs(lon) > 180)
        throw new IllegalArgumentException("Check your latitude and longitude.");
      cfg.put("lat", lat)
          .put("lon", lon)
          .put("method", between(req.getInt("method"), 0, METHODS.length - 1))
          .put("hanafi", req.getBoolean("hanafi"));
    }
    return cfg;
  }

  static long[] day(JSONObject cfg, LocalDate date, ZoneId zone) throws JSONException {
    long[] result = new long[5];
    if (cfg.getBoolean("fixed")) {
      JSONArray a = cfg.getJSONArray("manual");
      for (int i = 0; i < 5; i++) {
        int n = a.getInt(i);
        result[i] = date.atTime(n / 60, n % 60).atZone(zone).toInstant().toEpochMilli();
      }
    } else {
      CalculationParameters p =
          CalculationMethod.valueOf(METHODS[cfg.getInt("method")]).getParameters();
      p.madhab = cfg.getBoolean("hanafi") ? Madhab.HANAFI : Madhab.SHAFI;
      PrayerTimes times =
          new PrayerTimes(
              new Coordinates(cfg.getDouble("lat"), cfg.getDouble("lon")),
              new DateComponents(date.getYear(), date.getMonthValue(), date.getDayOfMonth()),
              p);
      Date[] a = {times.fajr, times.dhuhr, times.asr, times.maghrib, times.isha};
      for (int i = 0; i < 5; i++) {
        if (a[i] == null)
          throw new IllegalArgumentException(
              "No local time was found. Use your mosque’s timetable.");
        result[i] = Math.floorDiv(a[i].getTime(), 60000L) * 60000L;
      }
      if (!Instant.ofEpochMilli(result[1]).atZone(zone).toLocalDate().equals(date))
        throw new IllegalArgumentException("Check your coordinates and phone time zone.");
    }
    return result;
  }

  static int minute(long millis, ZoneId zone) {
    ZonedDateTime d = Instant.ofEpochMilli(millis).atZone(zone);
    return d.getHour() * 60 + d.getMinute();
  }
}
