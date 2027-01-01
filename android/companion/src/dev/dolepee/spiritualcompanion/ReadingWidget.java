package dev.dolepee.spiritualcompanion;

import android.app.PendingIntent;
import android.appwidget.AppWidgetManager;
import android.appwidget.AppWidgetProvider;
import android.content.ComponentName;
import android.content.Context;
import android.content.Intent;
import android.widget.RemoteViews;
import java.io.BufferedReader;
import java.io.InputStreamReader;
import java.nio.charset.StandardCharsets;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import org.json.JSONObject;

/** Opt-in home screen widget. No location, notes, network requests or periodic wakeups. */
public final class ReadingWidget extends AppWidgetProvider {
  private static final ExecutorService queue = Executors.newSingleThreadExecutor();

  @Override
  public void onUpdate(Context context, AppWidgetManager manager, int[] ids) {
    PendingResult pending = goAsync();
    Context app = context.getApplicationContext();
    queue.execute(
        () -> {
          try {
            draw(app);
          } finally {
            if (pending != null) pending.finish();
          }
        });
  }

  static void changed(Context context, String op) {
    switch (op) {
      case "setup":
      case "start":
      case "advance":
      case "mark":
      case "undoReading":
      case "restart":
        Context app = context.getApplicationContext();
        queue.execute(() -> draw(app));
        break;
    }
  }

  private static PendingIntent launch(Context app, String name, int code) {
    Intent intent =
        new Intent(app, MainActivity.class)
            .setAction(app.getPackageName() + ".WIDGET_" + name)
            .putExtra("open", name)
            .addFlags(
                Intent.FLAG_ACTIVITY_NEW_TASK
                    | Intent.FLAG_ACTIVITY_CLEAR_TOP
                    | Intent.FLAG_ACTIVITY_SINGLE_TOP);
    return PendingIntent.getActivity(
        app, code, intent, PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE);
  }

  private static String title(Context app, int page) {
    if (page == 0) return "Mushaf complete";
    String label = "Page " + page;
    try (BufferedReader r =
        new BufferedReader(
            new InputStreamReader(app.getAssets().open("content.js"), StandardCharsets.UTF_8))) {
      r.readLine();
      String row = r.readLine();
      JSONObject pages = new JSONObject(row.substring(row.indexOf('=') + 1, row.lastIndexOf(';')));
      return label + "  ·  " + pages.getJSONArray(String.valueOf(page)).getString(0);
    } catch (Exception ignored) {
      return label;
    }
  }

  private static void draw(Context app) {
    try {
      AppWidgetManager manager = AppWidgetManager.getInstance(app);
      int[] ids = manager.getAppWidgetIds(new ComponentName(app, ReadingWidget.class));
      if (ids.length == 0) return;
      RemoteViews views = new RemoteViews(app.getPackageName(), R.layout.reading_widget);
      int page = Routine.page(app);
      views.setTextViewText(R.id.widget_place, title(app, page));
      // Use the live saved page on tap, even if the launcher cached an earlier label.
      views.setOnClickPendingIntent(R.id.widget_main, launch(app, "daily", 605));
      views.setOnClickPendingIntent(R.id.widget_morning, launch(app, "morning", 606));
      views.setOnClickPendingIntent(R.id.widget_evening, launch(app, "evening", 607));
      manager.updateAppWidget(ids, views);
    } catch (RuntimeException unavailable) {
      // The launcher may be restarting or the storage may still be locked.
      android.util.Log.w("CompanionApp", "Widget update unavailable");
    }
  }
}
