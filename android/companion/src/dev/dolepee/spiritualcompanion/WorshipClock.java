package dev.dolepee.spiritualcompanion;

import java.time.*;

final class WorshipClock {
  static long next(long now, ZoneId zone, int minute, boolean friday) {
    LocalDate from = Instant.ofEpochMilli(now).atZone(zone).toLocalDate();
    LocalTime at = LocalTime.of(minute / 60, minute % 60);
    for (int n = 0; n <= 7; n++) {
      LocalDate d = from.plusDays(n);
      if (friday && d.getDayOfWeek() != DayOfWeek.FRIDAY) continue;
      long candidate = d.atTime(at).atZone(zone).toInstant().toEpochMilli();
      if (candidate > now) return candidate;
    }
    throw new IllegalArgumentException("Invalid alert schedule");
  }
}
