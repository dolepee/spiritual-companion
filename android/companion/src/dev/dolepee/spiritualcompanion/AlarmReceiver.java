package dev.dolepee.spiritualcompanion;

import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;

/** Handles explicit local alarms and system date, time and permission changes. */
public final class AlarmReceiver extends BroadcastReceiver {
  @Override
  public void onReceive(Context context, Intent intent) {
    Alarms.receive(context, intent);
  }
}
