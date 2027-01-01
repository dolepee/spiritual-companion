package android.app;

import android.media.AudioAttributes;
import android.net.Uri;

public class NotificationChannel {
  public final String id;
  public int importance;
  public Uri sound;

  public NotificationChannel(String key, String title, int level) {
    id = key;
    importance = level;
  }

  public void setDescription(String text) {}

  public void setLockscreenVisibility(int i) {}

  public void setShowBadge(boolean show) {}

  public int getImportance() {
    return importance;
  }

  public void setSound(Uri uri, AudioAttributes a) {
    sound = uri;
  }

  public void enableVibration(boolean on) {}
}
