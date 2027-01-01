package dev.dolepee.spiritualcompanion;

import android.Manifest;
import android.app.AlarmManager;
import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.content.pm.PackageManager;
import android.net.Uri;
import android.os.Build;
import android.util.Log;
import java.util.Collections;
import java.util.HashSet;
import java.util.List;
import java.util.Set;

/** Local Android reminders. No timer here changes reading progress. */
public final class Alarms {
  private Alarms() {}

  private static final String TAG = "CompanionAlarms";
  private static final String CHANNEL = "reading_after_salah_v1";
  private static final String PREFS = "local_reminder_delivery_v1";
  private static final String FIRE = "dev.dolepee.spiritualcompanion.READING_DUE";
  private static final String ARMED_ID = "planned_slot";
  private static final String ARMED_DUE = "planned_time";
  private static final String SHOWN_ID = "visible_slot";
  private static final String SHOWN_PAGE = "visible_page";
  private static final String SENT = "delivered_slots";
  private static final int CARD = 2100;
  private static final int NEXT = 2101;
  private static final int IMMUTABLE_UPDATE =
      PendingIntent.FLAG_IMMUTABLE | PendingIntent.FLAG_UPDATE_CURRENT;

  private static SharedPreferences prefs(Context c) {
    return c.getSharedPreferences(PREFS, Context.MODE_PRIVATE);
  }

  /** Creating an existing channel preserves Android's user-selected settings. */
  private static NotificationManager notifications(Context c) {
    NotificationManager manager = c.getSystemService(NotificationManager.class);
    if (manager != null && manager.getNotificationChannel(CHANNEL) == null) {
      NotificationChannel channel =
          new NotificationChannel(
              CHANNEL, "Reading after salah", NotificationManager.IMPORTANCE_DEFAULT);
      channel.setDescription("A reminder to read one page of the Quran after each prayer.");
      channel.setLockscreenVisibility(Notification.VISIBILITY_PRIVATE);
      channel.setShowBadge(false);
      manager.createNotificationChannel(channel);
    }
    return manager;
  }

  public static boolean allowed(Context c) {
    try {
      NotificationManager nm = notifications(c);
      if (nm == null || !nm.areNotificationsEnabled()) return false;
      if (Build.VERSION.SDK_INT >= 33
          && c.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS)
              != PackageManager.PERMISSION_GRANTED) return false;
      NotificationChannel channel = nm.getNotificationChannel(CHANNEL);
      return channel != null && channel.getImportance() != NotificationManager.IMPORTANCE_NONE;
    } catch (RuntimeException e) {
      return false;
    }
  }

  public static boolean precise(Context c) {
    try {
      AlarmManager am = c.getSystemService(AlarmManager.class);
      return am != null && (Build.VERSION.SDK_INT < 31 || am.canScheduleExactAlarms());
    } catch (RuntimeException e) {
      return false;
    }
  }

  private static Intent alarmIntent(Context c) {
    return new Intent(c, AlarmReceiver.class).setAction(FIRE);
  }

  private static void cancelAlarm(Context c) {
    PendingIntent existing =
        PendingIntent.getBroadcast(
            c, NEXT, alarmIntent(c), PendingIntent.FLAG_IMMUTABLE | PendingIntent.FLAG_NO_CREATE);
    if (existing != null) {
      AlarmManager am = c.getSystemService(AlarmManager.class);
      if (am != null) am.cancel(existing);
      existing.cancel();
    }
    prefs(c).edit().remove(ARMED_ID).remove(ARMED_DUE).apply();
  }

  private static void cancelCard(Context c) {
    NotificationManager nm = c.getSystemService(NotificationManager.class);
    if (nm != null) nm.cancel(CARD);
    prefs(c).edit().remove(SHOWN_ID).remove(SHOWN_PAGE).apply();
  }

  /** Replace the sole pending alarm. A null slot is a quiet, non-waking calendar refresh. */
  private static void schedule(Context c, Routine.Slot slot, long now) {
    AlarmManager am = c.getSystemService(AlarmManager.class);
    if (am == null) return;
    String id = slot == null ? "" : slot.id;
    long due = slot == null ? now + 12 * 60 * 60 * 1000L : slot.remind;
    Intent intent = alarmIntent(c).putExtra("slot", id).putExtra("due", due);
    PendingIntent alarm =
        PendingIntent.getBroadcast(
            c, NEXT, intent, PendingIntent.FLAG_IMMUTABLE | PendingIntent.FLAG_CANCEL_CURRENT);
    long trigger = Math.max(due, now);
    if (slot == null) {
      am.set(AlarmManager.RTC, trigger, alarm);
    } else {
      boolean scheduled = false;
      if (precise(c)) {
        try {
          am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, trigger, alarm);
          scheduled = true;
        } catch (SecurityException changedWhileScheduling) {
          // The user can revoke special access between the capability check and set().
        }
      }
      if (!scheduled) am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, trigger, alarm);
    }
    prefs(c).edit().putString(ARMED_ID, id).putLong(ARMED_DUE, due).apply();
  }

  private static boolean contains(Routine.Slot slot, long now) {
    return slot.start <= now && now < slot.end;
  }

  private static boolean readable(Routine.Slot slot) {
    return slot.page == 0 && slot.remind > 0 && slot.remind >= slot.start && slot.remind < slot.end;
  }

  private static boolean post(Context c, Routine.Slot slot, int page, boolean test) {
    if (!allowed(c) || page < 1 || page > 604) return false;
    long now = System.currentTimeMillis();
    if (!contains(slot, now) || slot.page != 0) return false;

    // Include the slot in the PendingIntent identity so an old tap cannot turn
    // into a different prayer if the card is replaced while it is being opened.
    Uri uri =
        new Uri.Builder()
            .scheme("companion")
            .authority("reading")
            .appendPath(test ? "test" : "after")
            .appendPath(slot.id)
            .build();
    Intent open =
        new Intent(c, MainActivity.class)
            .setData(uri)
            .putExtra("open", "read")
            .putExtra("slot", slot.id)
            .addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP | Intent.FLAG_ACTIVITY_SINGLE_TOP);
    PendingIntent tap = PendingIntent.getActivity(c, CARD, open, IMMUTABLE_UPDATE);
    String title = test ? "Test reading reminder" : "A page after " + slot.name;
    String text = "Continue reading the Quran on page " + page + ".";
    long ttl = slot.end - now;
    if (test) ttl = Math.min(ttl, 2 * 60 * 1000L);
    Notification notification =
        new Notification.Builder(c, CHANNEL)
            .setSmallIcon(R.drawable.ic_stat)
            .setContentTitle(title)
            .setContentText(text)
            .setCategory(Notification.CATEGORY_REMINDER)
            .setVisibility(Notification.VISIBILITY_PRIVATE)
            .setAutoCancel(true)
            .setTimeoutAfter(ttl)
            .setContentIntent(tap)
            .build();
    try {
      NotificationManager nm = c.getSystemService(NotificationManager.class);
      if (nm == null) return false;
      nm.notify(CARD, notification);
      prefs(c).edit().putString(SHOWN_ID, slot.id).putInt(SHOWN_PAGE, page).apply();
      return true;
    } catch (SecurityException permissionChanged) {
      return false;
    }
  }

  /** Explicit test. It never consumes the scheduled reminder or records a reading. */
  public static synchronized boolean test(Context c) {
    try {
      if (!Routine.configured(c) || !allowed(c)) return false;
      long now = System.currentTimeMillis();
      int page = Routine.page(c);
      for (Routine.Slot slot : Routine.slots(c)) {
        if (contains(slot, now)) return post(c, slot, page, true);
      }
    } catch (RuntimeException e) {
      Log.w(TAG, "Test notification unavailable", e);
    }
    return false;
  }

  public static synchronized void refresh(Context c) {
    receive(c, null);
  }

  static synchronized void receive(Context c, Intent event) {
    try {
      WorshipAlerts.receive(c.getApplicationContext(), event);
      if (event == null || !WorshipAlerts.FIRE.equals(event.getAction()))
        reconcile(c.getApplicationContext(), event);
    } catch (RuntimeException e) {
      // A system service failure must not prevent opening or saving the Quran.
      Log.w(TAG, "Reminder reconciliation could not finish", e);
    }
  }

  private static void reconcile(Context c, Intent event) {
    if (!Routine.configured(c) || !Routine.enabled(c) || !allowed(c)) {
      cancelCard(c);
      cancelAlarm(c);
      return;
    }
    int page = Routine.page(c);
    if (page <= 0 || page > 604) {
      cancelCard(c);
      cancelAlarm(c);
      return;
    }
    List<Routine.Slot> slots = Routine.slots(c);
    long now = System.currentTimeMillis();
    SharedPreferences p = prefs(c);
    String planned = p.getString(ARMED_ID, "");
    long due = p.getLong(ARMED_DUE, 0);
    String visible = p.getString(SHOWN_ID, "");
    boolean alarm = event != null && FIRE.equals(event.getAction());
    boolean calendarChanged = event != null && !alarm;
    boolean keepCard = false;
    boolean anyEnabled = false;
    Routine.Slot next = null;
    Set<String> sent = new HashSet<>(p.getStringSet(SENT, Collections.<String>emptySet()));
    Set<String> relevant = new HashSet<>();
    for (Routine.Slot slot : slots) {
      relevant.add(slot.id);
      if (slot.remind > 0) anyEnabled = true;
      if (!readable(slot) || slot.end <= now) continue;
      if (contains(slot, now) && visible.equals(slot.id) && p.getInt(SHOWN_PAGE, 0) == page) {
        keepCard = true;
      }
      if (next != null || sent.contains(slot.id)) continue;
      if (slot.remind > now) {
        next = slot;
        continue;
      }
      // No catch-up. A late inexact delivery must still be in the same prayer,
      // for the same pending alarm and unchanged local schedule.
      if (calendarChanged || !contains(slot, now) || !slot.id.equals(planned) || due != slot.remind)
        continue;
      boolean matches =
          alarm
              && slot.id.equals(event.getStringExtra("slot"))
              && due == event.getLongExtra("due", 0);
      if (matches) {
        if (post(c, slot, page, false)) {
          sent.add(slot.id);
          keepCard = true;
        }
      } else {
        // A foreground refresh or old broadcast raced a still-valid alarm.
        next = slot;
      }
    }
    if (!keepCard && !visible.isEmpty()) cancelCard(c);
    if (!slots.isEmpty()) sent.retainAll(relevant);
    p.edit().putStringSet(SENT, sent).apply();
    if (next != null || anyEnabled || slots.isEmpty()) schedule(c, next, now);
    else cancelAlarm(c);
  }
}
