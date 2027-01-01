package android.app;

import android.content.*;
import java.util.*;

public class PendingIntent {
  public static final int FLAG_IMMUTABLE = 1,
      FLAG_UPDATE_CURRENT = 2,
      FLAG_NO_CREATE = 4,
      FLAG_CANCEL_CURRENT = 8;
  private static final Map<String, PendingIntent> registry = new HashMap<>();
  public final int id;
  private final String token;
  public Intent intent;

  private PendingIntent(int id, String key, Intent i) {
    this.id = id;
    token = key;
    intent = i;
  }

  private static PendingIntent make(String type, int id, Intent i, int flags) {
    if ((flags & FLAG_IMMUTABLE) == 0) throw new AssertionError("PendingIntent must be immutable");
    String key = type + "-" + id + "-" + i.target + "-" + i.getAction() + "-" + i.getData();
    PendingIntent current = registry.get(key);
    if ((flags & FLAG_NO_CREATE) != 0) return current;
    if (current == null || (flags & FLAG_CANCEL_CURRENT) != 0) {
      current = new PendingIntent(id, key, i);
      registry.put(key, current);
    } else if ((flags & FLAG_UPDATE_CURRENT) != 0) current.intent = i;
    return current;
  }

  public static PendingIntent getActivity(Context c, int id, Intent i, int flags) {
    return make("a", id, i, flags);
  }

  public static PendingIntent getBroadcast(Context c, int id, Intent i, int flags) {
    return make("b", id, i, flags);
  }

  public void cancel() {
    registry.remove(token, this);
  }
}
