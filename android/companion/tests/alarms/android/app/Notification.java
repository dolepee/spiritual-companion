package android.app;

import android.content.Context;

public class Notification {
  public static final int VISIBILITY_PRIVATE = 0;
  public static final String CATEGORY_REMINDER = "reminder";
  public String title, body, channel;
  public PendingIntent tap;
  public long ttl;

  public static class Builder {
    final Notification card = new Notification();

    public Builder(Context c, String id) {
      card.channel = id;
    }

    public Builder setSmallIcon(int i) {
      return this;
    }

    public Builder setContentTitle(String t) {
      card.title = t;
      return this;
    }

    public Builder setContentText(String t) {
      card.body = t;
      return this;
    }

    public Builder setCategory(String t) {
      return this;
    }

    public Builder setVisibility(int i) {
      return this;
    }

    public Builder setAutoCancel(boolean a) {
      return this;
    }

    public Builder setTimeoutAfter(long t) {
      card.ttl = t;
      return this;
    }

    public Builder setContentIntent(PendingIntent p) {
      card.tap = p;
      return this;
    }

    public Notification build() {
      return card;
    }
  }
}
