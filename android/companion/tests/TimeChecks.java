package dev.dolepee.spiritualcompanion;

import java.time.*;
import java.util.*;
import org.json.*;

public final class TimeChecks {
  public static void check(boolean ok, String step) {
    if (!ok) throw new AssertionError(step);
    System.out.println("PASS " + step);
  }

  private static JSONObject manual(int... minutes) {
    return Times.settings(
        new JSONObject().put("fixed", true).put("manual", new JSONArray(minutes)));
  }

  private static JSONObject calculated(double lat, double lon, int method, boolean hanafi) {
    return Times.settings(
        new JSONObject()
            .put("fixed", false)
            .put("lat", lat)
            .put("lon", lon)
            .put("method", method)
            .put("hanafi", hanafi));
  }

  private static void reject(Runnable trial, String name) {
    try {
      trial.run();
      throw new AssertionError(name);
    } catch (IllegalArgumentException expected) {
      check(true, name);
    }
  }

  public static void main(String[] arguments) {
    ZoneId westAfrica = ZoneId.of("Africa/Lagos");
    LocalDate date = LocalDate.of(2026, 3, 21);
    long fri = ZonedDateTime.of(2026, 12, 25, 8, 0, 0, 0, westAfrica).toInstant().toEpochMilli();
    check(
        WorshipClock.next(fri - 1000, westAfrica, 480, true) == fri,
        "Friday alert at the selected local time");
    check(
        WorshipClock.next(fri, westAfrica, 480, true) == fri + 7L * 86400000,
        "Friday alert schedules only once per week");
    check(
        WorshipClock.next(fri, westAfrica, 480, false) == fri + 86400000,
        "Daily alert rolls over at the local time");
    ZoneId uk = ZoneId.of("Europe/London");
    long localSat = ZonedDateTime.of(2026, 3, 28, 9, 0, 0, 0, uk).toInstant().toEpochMilli();
    check(
        WorshipClock.next(localSat, uk, 540, false) == localSat + 23 * 3600000,
        "Adhkar clock time survives a DST change");
    int[] example = {320, 762, 960, 1115, 1191};
    JSONObject timetable = manual(example);
    long[] local = Times.day(timetable, date, westAfrica);
    check(
        Arrays.equals(
            example, Arrays.stream(local).mapToInt(t -> Times.minute(t, westAfrica)).toArray()),
        "All five fixed times round-trip in the selected zone");
    reject(() -> manual(320, 762, 762, 1115, 1191), "Duplicate manual times rejected");
    reject(() -> manual(320, 860, 762, 1115, 1191), "Unordered manual times rejected");
    reject(() -> manual(320, 762, 960, 1115, 1440), "Out-of-range time rejected");
    reject(() -> calculated(91, 0, 0, false), "Invalid latitude rejected");
    reject(() -> calculated(5, 181, 0, false), "Invalid longitude rejected");
    reject(() -> calculated(5, 2, 100, false), "Invalid calculation method rejected");

    ZoneId ny = ZoneId.of("America/New_York");
    LocalDate spring = LocalDate.of(2026, 3, 8), autumn = LocalDate.of(2026, 11, 1);
    check(
        Times.day(timetable, spring, ny)[0] - Times.day(timetable, spring.minusDays(1), ny)[0]
            == 23L * 3600000,
        "Fixed Fajr honors a 23-hour daylight saving transition");
    check(
        Times.day(timetable, autumn, ny)[0] - Times.day(timetable, autumn.minusDays(1), ny)[0]
            == 25L * 3600000,
        "Fixed Fajr honors a 25-hour daylight saving transition");

    double lat = 6.5244, lon = 3.3792;
    for (int method = 0; method < Times.METHODS.length; method++) {
      for (int month = 1; month <= 12; month++) {
        LocalDate d = LocalDate.of(2026, month, 15);
        long[] times = Times.day(calculated(lat, lon, method, false), d, westAfrica);
        long[] hanafi = Times.day(calculated(lat, lon, method, true), d, westAfrica);
        for (int i = 0; i < 5; i++) {
          if (times[i] % 60000 != 0)
            throw new AssertionError("Unstable sub-minute timestamp " + times[i]);
          if (!Instant.ofEpochMilli(times[i]).atZone(westAfrica).toLocalDate().equals(d))
            throw new AssertionError("Wrong local date");
          if (i > 0 && times[i] <= times[i - 1]) throw new AssertionError("Invalid time order");
          if (i == 2 ? hanafi[i] <= times[i] : hanafi[i] != times[i])
            throw new AssertionError(
                "Asr method mismatch " + i + " / " + times[i] + " vs " + hanafi[i]);
        }
      }
    }
    check(
        true,
        "Six calculation methods across 12 Lagos dates preserve order and only Asr changes for"
            + " Hanafi");
    long first = Times.day(calculated(lat, lon, 0, false), date, westAfrica)[0],
        later = Times.day(calculated(lat, lon, 0, false), date.plusMonths(3), westAfrica)[0];
    check(
        Times.minute(first, westAfrica) != Times.minute(later, westAfrica),
        "Seasonal Fajr recalculated");
    reject(
        () -> Times.day(calculated(89, 0, 0, false), LocalDate.of(2026, 6, 21), ZoneId.of("UTC")),
        "Unavailable high-latitude time prompts timetable fallback");
    int[] inLagos =
        Arrays.stream(Times.day(calculated(lat, lon, 0, false), date, westAfrica))
            .mapToInt(t -> Times.minute(t, westAfrica))
            .toArray();
    System.out.println(
        "Sample 2026-03-21, Lagos MWL in local minutes from midnight " + Arrays.toString(inLagos));
  }
}
