package android.content;

import android.app.*;
import java.util.*;

public final class Context {
  public static final int MODE_PRIVATE = 0;
  public boolean grant = true;
  public final NotificationManager nm = new NotificationManager();
  public final AlarmManager am = new AlarmManager();
  private final Map<String, SharedPreferences> values = new HashMap<>();

  public Context getApplicationContext() {
    return this;
  }

  public int checkSelfPermission(String k) {
    return grant ? 0 : -1;
  }

  public String getPackageName() {
    return "dev.dolepee.spiritualcompanion";
  }

  public SharedPreferences getSharedPreferences(String n, int mode) {
    return values.computeIfAbsent(n, k -> new SharedPreferences());
  }

  public <T> T getSystemService(Class<T> t) {
    if (t == AlarmManager.class) return t.cast(am);
    if (t == NotificationManager.class) return t.cast(nm);
    throw new AssertionError("Unknown service " + t);
  }
}
