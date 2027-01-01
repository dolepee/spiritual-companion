package android.app;

import android.content.Intent;
import java.util.*;

public class AlarmManager {
  public static final int RTC = 1, RTC_WAKEUP = 0;
  public boolean exact, failExact;

  public static class Delivery {
    public final long at;
    public final Intent intent;
    public final String mode;

    Delivery(long when, PendingIntent p, String m) {
      at = when;
      intent = p.intent;
      mode = m;
    }
  }

  public final Map<Integer, Delivery> queue = new HashMap<>();

  public boolean canScheduleExactAlarms() {
    return exact;
  }

  public void set(int t, long time, PendingIntent p) {
    queue.put(p.id, new Delivery(time, p, "background"));
  }

  public void setExactAndAllowWhileIdle(int t, long time, PendingIntent p) {
    if (!exact || failExact) throw new SecurityException();
    queue.put(p.id, new Delivery(time, p, "exact"));
  }

  public void setAndAllowWhileIdle(int t, long time, PendingIntent p) {
    queue.put(p.id, new Delivery(time, p, "inexact"));
  }

  public void cancel(PendingIntent p) {
    queue.remove(p.id);
  }
}
