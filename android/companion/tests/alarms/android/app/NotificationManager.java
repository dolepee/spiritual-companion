package android.app;

import java.util.*;

public final class NotificationManager {
  public static final int IMPORTANCE_NONE = 0, IMPORTANCE_DEFAULT = 3, IMPORTANCE_HIGH = 4;
  public boolean allowed = true;
  public int sent;
  public final Map<String, NotificationChannel> channels = new HashMap<>();
  public final Map<Integer, Notification> cards = new HashMap<>();

  public void createNotificationChannel(NotificationChannel channel) {
    channels.putIfAbsent(channel.id, channel);
  }

  public NotificationChannel getNotificationChannel(String id) {
    return channels.get(id);
  }

  public boolean areNotificationsEnabled() {
    return allowed;
  }

  public void notify(int i, Notification n) {
    if (!allowed) throw new SecurityException();
    if (n.tap == null || n.ttl <= 0 || !channels.containsKey(n.channel))
      throw new AssertionError("Invalid card");
    cards.put(i, n);
    sent++;
  }

  public void cancel(int id) {
    cards.remove(id);
  }
}
