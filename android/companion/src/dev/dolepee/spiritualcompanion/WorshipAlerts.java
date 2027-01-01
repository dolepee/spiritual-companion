package dev.dolepee.spiritualcompanion;

import android.app.*;
import android.content.*;
import android.media.AudioAttributes;
import android.net.Uri;
import android.util.Log;
import java.time.*;
import org.json.*;

/** Prayer-time notices, Adhkar and Friday reading are independent of the daily page. */
final class WorshipAlerts {
  static final String FIRE = "dev.dolepee.spiritualcompanion.WORSHIP_DUE";
  private static final String[] TYPES = {"prayer", "morning", "evening", "friday"};
  private static final int BASE = 2300;
  private static final int IMM = PendingIntent.FLAG_IMMUTABLE;
  private static final String CALENDAR = "worship_routine_1";
  private static final String[] ADHAN = {"", "salah_tone_1", "salah_adhan_1", "salah_quiet_1"};

  private static int mode(JSONObject options, int i) {
    return i == 0
        ? Math.max(0, Math.min(3, options.optInt("adhanMode", 0)))
        : options.optBoolean(TYPES[i] + "On") ? 1 : 0;
  }

  private static void channel(Context c, NotificationManager manager, int i, int m) {
    String name = i == 0 ? ADHAN[m] : CALENDAR;
    if (manager.getNotificationChannel(name) != null) return;
    String label =
        i == 0
            ? (m == 1 ? "Prayer time" : m == 2 ? "Prayer time · Adhan" : "Prayer time · Silent")
            : "Adhkar and Friday reading";
    NotificationChannel ch =
        new NotificationChannel(
            name,
            label,
            i == 0 && m != 3
                ? NotificationManager.IMPORTANCE_HIGH
                : NotificationManager.IMPORTANCE_DEFAULT);
    ch.setShowBadge(false);
    ch.setLockscreenVisibility(Notification.VISIBILITY_PRIVATE);
    if (i == 0 && m == 2)
      ch.setSound(
          Uri.parse("android.resource://" + c.getPackageName() + "/raw/adhan"),
          new AudioAttributes.Builder()
              .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
              .setUsage(AudioAttributes.USAGE_NOTIFICATION)
              .build());
    if (i == 0 && m == 3) {
      ch.setSound(null, null);
      ch.enableVibration(false);
    }
    manager.createNotificationChannel(ch);
  }

  private static Intent fire(Context c, int i) {
    return new Intent(c, AlarmReceiver.class)
        .setAction(FIRE)
        .setData(Uri.parse("companion://worship/" + TYPES[i]));
  }

  private static void post(
      Context c, NotificationManager manager, int i, int m, String name, long ttl) {
    channel(c, manager, i, m);
    Intent view =
        new Intent(c, MainActivity.class)
            .setData(Uri.parse("companion://open/" + TYPES[i]))
            .putExtra("open", TYPES[i])
            .addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP | Intent.FLAG_ACTIVITY_SINGLE_TOP);
    PendingIntent tap =
        PendingIntent.getActivity(c, BASE + i, view, IMM | PendingIntent.FLAG_UPDATE_CURRENT);
    String title =
        i == 0
            ? "Time for " + name
            : i == 1 ? "Morning Adhkar" : i == 2 ? "Evening Adhkar" : "Friday · Surah Al-Kahf";
    String body =
        i == 0
            ? "Open your prayer timetable."
            : i == 3
                ? "Read Al-Kahf at your own pace. Your daily place stays saved."
                : "Continue your remembrances in Spiritual Companion.";
    Notification n =
        new Notification.Builder(c, i == 0 ? ADHAN[m] : CALENDAR)
            .setSmallIcon(R.drawable.ic_stat)
            .setContentTitle(title)
            .setContentText(body)
            .setCategory(Notification.CATEGORY_REMINDER)
            .setVisibility(Notification.VISIBILITY_PRIVATE)
            .setTimeoutAfter(ttl)
            .setContentIntent(tap)
            .setAutoCancel(true)
            .build();
    manager.notify(BASE + i, n);
  }

  static void receive(Context c, Intent event) {
    try {
      boolean fire = event != null && FIRE.equals(event.getAction());
      if (event != null
          && !fire
          && event.getAction() != null
          && event.getAction().endsWith(".READING_DUE")) return;
      AlarmManager am = c.getSystemService(AlarmManager.class);
      NotificationManager nm = c.getSystemService(NotificationManager.class);
      if (am == null || nm == null) return;
      JSONObject options = new JSONObject(Routine.get(Routine.db(c), "options", "{}"));
      SharedPreferences pref = c.getSharedPreferences("worship_alerts", Context.MODE_PRIVATE);
      long now = System.currentTimeMillis();
      for (int i = 0; i < TYPES.length; i++) {
        if (fire
            && (!TYPES[i].equals(event.getStringExtra("type"))
                || event.getData() == null
                || !event.getData().equals(fire(c, i).getData()))) continue;
        String key = TYPES[i];
        int m = mode(options, i);
        long planned = pref.getLong(key, 0);
        if (m == 0 || !nm.areNotificationsEnabled() || (i == 0 && !Routine.configured(c))) {
          if (planned != 0) {
            PendingIntent old =
                PendingIntent.getBroadcast(
                    c, BASE + i, fire(c, i), IMM | PendingIntent.FLAG_NO_CREATE);
            if (old != null) {
              am.cancel(old);
              old.cancel();
            }
            pref.edit().remove(key).apply();
            nm.cancel(BASE + i);
          }
          continue;
        }
        int minute = options.optInt(key + "Time", i == 1 ? 390 : i == 2 ? 1050 : 480);
        if (minute < 0 || minute > 1439) continue;
        long next = 0, expires = 0;
        String name = "";
        if (i == 0) {
          for (Routine.Slot slot : Routine.slots(c)) {
            if (slot.start == planned) {
              expires = Math.min(slot.end, slot.start + 15 * 60000L);
              name = slot.name;
            }
            if (slot.start > now && next == 0) next = slot.start;
          }
        } else {
          ZoneId zone = ZoneId.systemDefault();
          next = WorshipClock.next(now, zone, minute, i == 3);
          if (planned > 0 && WorshipClock.next(planned - 1, zone, minute, i == 3) == planned)
            expires = planned + (i == 3 ? 6 : 3) * 3600000L;
        }
        boolean matches =
            fire
                && planned == event.getLongExtra("due", 0L)
                && planned > 0
                && planned <= now
                && now < expires;
        if (matches && pref.getLong(key + "Last", 0L) != planned) {
          try {
            post(c, nm, i, m, name, expires - now);
            pref.edit().putLong(key + "Last", planned).apply();
          } catch (SecurityException denied) {
            Log.w("CompanionApp", "Notification access is off.");
          }
        }
        if (!fire
            && event == null
            && planned > 0
            && planned <= now
            && now < expires
            && pref.getLong(key + "Last", 0L) != planned) continue;
        if (next <= now) continue;
        Intent signal = fire(c, i).putExtra("type", key).putExtra("due", next);
        PendingIntent future =
            PendingIntent.getBroadcast(
                c, BASE + i, signal, IMM | PendingIntent.FLAG_CANCEL_CURRENT);
        boolean exact = false;
        if (Alarms.precise(c)) {
          try {
            am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, next, future);
            exact = true;
          } catch (SecurityException rejected) {
          }
        }
        if (!exact) am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, next, future);
        pref.edit().putLong(key, next).apply();
      }
    } catch (Exception unavailable) {
      Log.w("CompanionApp", "Additional alerts could not be scheduled.");
    }
  }
}
