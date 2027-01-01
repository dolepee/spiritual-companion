package dev.dolepee.spiritualcompanion;

import static dev.dolepee.spiritualcompanion.NativeCompanion.*;

import android.content.*;
import android.view.*;
import android.widget.*;
import java.io.*;
import java.util.*;
import org.json.*;

/** Native cards and counters for the same two collections used by the WebView. */
final class SimpleAdhkar {
  final NativeCompanion ui;
  final JSONArray sets;
  int period, position = -1;
  String[] names = {"Morning", "Evening"};

  SimpleAdhkar(NativeCompanion host) throws Exception {
    ui = host;
    try (BufferedReader r = ui.asset("adhkar.json")) {
      sets = new JSONArray(r.readLine());
    }
    period = java.time.LocalTime.now().getHour() >= 15 ? 1 : 0;
  }

  boolean extra(int t) {
    return t == 1 && ui.state.optJSONObject("options").optBoolean("plusTasbeeh");
  }

  int total(int t) {
    return sets.optJSONArray(t).length() + (extra(t) ? 1 : 0);
  }

  JSONObject entry(int t, int index) {
    if (extra(t) && index == 16) return sets.optJSONArray(0).optJSONObject(16);
    return sets.optJSONArray(t).optJSONObject(extra(t) && index > 16 ? index - 1 : index);
  }

  int goal(int t, JSONObject item) {
    return t == 0
            && item.optInt("id") == 92
            && ui.state.optJSONObject("options").optBoolean("longTahleel")
        ? 100
        : item.optInt("total", 1);
  }

  int count(int t, JSONObject item) {
    return ui.state
        .optJSONArray("counts")
        .optJSONObject(t)
        .optInt(String.valueOf(item.optInt("id")), 0);
  }

  int completed(int t) {
    int done = 0;
    for (int i = 0; i < total(t); i++) {
      JSONObject d = entry(t, i);
      if (count(t, d) >= goal(t, d)) done++;
    }
    return done;
  }

  int first(int t) {
    for (int i = 0; i < total(t); i++) {
      JSONObject d = entry(t, i);
      if (count(t, d) < goal(t, d)) return i;
    }
    return 0;
  }

  String shortTitle(JSONObject item) {
    switch (item.optInt("id")) {
      case 75:
        return "Ayatul Kursi";
      case 76:
        return "The three Quls";
      case 77:
        return "Allah’s sovereignty";
      case 78:
        return period == 0 ? "Entering the morning" : "Entering the evening";
      case 79:
        return "Sayyid al-Istighfar";
      case 81:
        return "Gratitude for blessings";
      case 91:
        return "Tasbeeh";
      case 92:
        return "Tahleel";
      case 94:
        return "Morning Tasbeeh";
      case 95:
        return "Beneficial knowledge";
      case 96:
        return "Istighfar";
      case 97:
        return "Refuge in Allah’s perfect words";
      default:
        return item.optString("title");
    }
  }

  void returnTo() {
    if (position < 0) list(period);
    else show(period, position);
  }

  void resume(int t) {
    ui.act("state");
    show(t, first(t));
  }

  void list(int t) {
    ui.act("state");
    period = t;
    position = -1;
    ui.begin(3, "Adhkar", "Fortress of the Muslim", null, true);
    LinearLayout tabs = ui.group(ui.body, true, 0, 0);
    for (int j = 0; j < 2; j++) {
      final int p = j;
      ui.side(tabs, names[j] + "  " + total(j), () -> list(p), j == t);
    }
    int n = total(t), done = completed(t);
    ui.gap(ui.body, 12);
    LinearLayout card = ui.group(ui.body, false, t == 0 ? GOLD : BLUE, 16);
    LinearLayout heading = ui.group(card, true, 0, 0);
    LinearLayout summary = ui.group(heading, false, 0, 0);
    ui.weighted(summary, 0);
    ui.eyebrow(summary, names[t] + " Adhkar");
    ui.title(summary, done + " of " + n + " complete");
    ui.image(heading, t == 0 ? R.drawable.companion_day : R.drawable.companion_night, 57, 57);
    ui.progress(card, done, n);
    ui.primary(
        card,
        done == n
            ? "Review all"
            : done == 0
                ? "Begin " + names[t].toLowerCase(Locale.ENGLISH) + " Adhkar"
                : "Resume at " + (first(t) + 1),
        () -> resume(t));
    ui.gap(ui.body, 12);
    LinearLayout head = ui.group(ui.body, true, 0, 0);
    ui.weighted(ui.title(head, "All remembrances"), 0);
    ImageView search = ui.image(head, R.drawable.tab_search, 44, 44);
    int padding = ui.dp(10);
    search.setPadding(padding, padding, padding, padding);
    search.setContentDescription("Search Adhkar");
    ui.click(
        search,
        () -> {
          String[] labels = new String[n], content = new String[n];
          for (int i = 0; i < n; i++) {
            JSONObject item = entry(t, i);
            labels[i] = (i + 1) + "   " + shortTitle(item);
            content[i] =
                item.optString("title")
                    + " "
                    + item.optString("duaId")
                    + " "
                    + item.optString("arabic")
                    + " "
                    + item.optString("english")
                    + " "
                    + item.optString("transcription");
          }
          ui.find(
              "Search " + names[t] + " Adhkar",
              "Title, Arabic or English",
              labels,
              content,
              i -> show(t, i));
        });
    LinearLayout rows = ui.panel(ui.body);
    for (int i = 0; i < n; i++) {
      final int index = i;
      JSONObject item = entry(t, i);
      int actual = count(t, item), g = goal(t, item);
      ui.row(
          rows,
          (i + 1) + "   " + shortTitle(item),
          item.optString("duaId") + "  ·  " + (item.optInt("id") == 76 ? "3 times each" : g + "×"),
          actual >= g ? "Done" : actual == 0 ? "›" : actual + " / " + g,
          () -> show(t, index));
    }
    if (t == 1) {
      LinearLayout add = ui.panel(ui.body);
      ui.eyebrow(add, "Also from Fortress");
      ui.row(
          add,
          "Evening Tasbeeh",
          "100 times  ·  Hisn 91",
          extra(t) ? "On" : "Off",
          () -> {
            toggle("plusTasbeeh", !extra(t));
            list(1);
          });
      ui.sub(add, "Optional addition to your original 19. See Sahih Muslim 2692.");
    }
  }

  void toggle(String key, boolean yes) {
    try {
      JSONObject prefs = ui.state.optJSONObject("options");
      prefs.put(key, yes);
      ui.act("options", "data", prefs);
    } catch (Exception e) {
      ui.announce("Please try again.");
    }
  }

  void show(int t, int index) {
    if (index < 0 || index >= total(t)) {
      list(t);
      return;
    }
    period = t;
    position = index;
    final int n = total(t);
    final JSONObject item = entry(t, index);
    final int id = item.optInt("id"), g = goal(t, item);
    ui.begin(
        3,
        names[t] + " Adhkar",
        (index + 1) + " of " + n + "  ·  " + item.optString("duaId"),
        () -> list(t),
        false);
    ProgressBar meter = ui.progress(ui.body, completed(t), n);
    LinearLayout card = ui.group(ui.body, false, 0, 0);
    ui.gap(card, 12);
    ui.eyebrow(card, id == 76 ? "Three times each" : g == 1 ? "Once" : g + " times")
        .setGravity(Gravity.CENTER);
    ui.title(card, shortTitle(item)).setGravity(Gravity.CENTER);
    if (id == 76)
      ui.sub(card, "Read Al-Ikhlas, Al-Falaq and An-Nas. Tap once after each complete set.");
    if (id == 92 && t == 0) {
      LinearLayout choice = ui.group(card, true, 0, 0);
      ui.side(
          choice,
          "10 times",
          () -> {
            if (count(t, item) > 10) {
              ui.announce("Your count already exceeds 10.");
              return;
            }
            toggle("longTahleel", false);
            show(t, index);
          },
          g == 10);
      ui.side(
          choice,
          "100 times",
          () -> {
            toggle("longTahleel", true);
            show(t, index);
          },
          g == 100);
    }
    String[] parts = item.optString("arabic").split("\\n\\n");
    for (int i = 0; i < parts.length; i++) {
      if (id == 76 && i < 3)
        ui.eyebrow(card, new String[] {"Al-Ikhlas", "Al-Falaq", "An-Nas"}[i])
            .setGravity(Gravity.CENTER);
      ui.arabic(card, parts[i]);
    }
    JSONObject opt = ui.state.optJSONObject("options");
    if (!opt.optBoolean("quietAd")) {
      ui.disclosure(
          card, "Transliteration", item.optString("transcription"), opt.optBoolean("latin"));
      ui.disclosure(card, "English meaning", item.optString("english"), opt.optBoolean("meaning"));
      ui.disclosure(card, "Source & notes", item.optString("reference"), opt.optBoolean("source"));
      ui.link(
          card,
          "Copy remembrance",
          () -> {
            ClipboardManager cb = ui.a.getSystemService(ClipboardManager.class);
            if (cb != null)
              cb.setPrimaryClip(
                  ClipData.newPlainText("Spiritual Companion", item.optString("arabic")));
            ui.announce("Copied");
          });
    }
    LinearLayout options = ui.group(ui.foot, true, 0, 0);
    TextView prev = ui.link(options, "‹  Prev", () -> show(t, index - 1));
    ui.weighted(prev, 0);
    if (index == 0) {
      prev.setEnabled(false);
      prev.setAlpha(.35f);
    }
    ui.weighted(ui.link(options, "All " + n, () -> list(t)), 0);
    TextView next = ui.link(options, "Next  ›", () -> show(t, index + 1));
    ui.weighted(next, 0);
    if (index == n - 1) {
      next.setEnabled(false);
      next.setAlpha(.35f);
    }
    LinearLayout counter = ui.group(ui.foot, true, 0, 0);
    TextView tally = ui.text(counter, "", 15, BASE, ui.bold);
    tally.setGravity(Gravity.CENTER);
    tally.setLayoutParams(ui.lp(65, WRAP));
    tally.setAccessibilityLiveRegion(View.ACCESSIBILITY_LIVE_REGION_POLITE);
    TextView add = ui.button(counter, "", () -> {}, BASE);
    ui.weighted(add, 0);
    TextView undo = ui.link(counter, "Undo", () -> {});
    undo.setLayoutParams(ui.lp(68, WRAP));
    Runnable update =
        () -> {
          int c = count(t, item);
          boolean complete = c >= g;
          meter.setProgress(completed(t));
          meter.setContentDescription(completed(t) + " of " + n + " complete");
          undo.setEnabled(c > 0);
          undo.setAlpha(c > 0 ? 1f : .35f);
          tally.setText(c + " / " + g);
          add.setText(
              complete
                  ? (index == n - 1 ? "Finish" : "Continue") + "   ✓"
                  : g == 1 ? "Mark recited" : (id == 76 ? "Count set" : "Count recitation"));
        };
    Runnable lost =
        () -> {
          ui.act("state");
          list(t);
        };
    ui.click(
        add,
        () -> {
          if (count(t, item) >= g) {
            if (index + 1 < n) {
              show(t, index + 1);
              return;
            }
            int left = n - completed(t);
            if (left == 0) {
              ui.announce("Alhamdulillah. All " + n + " complete.");
              ui.home();
            } else {
              ui.announce(left + " remaining");
              resume(t);
            }
            return;
          }
          if (!ui.act(
              "count",
              "period",
              t,
              "day",
              ui.state.optString("day"),
              "id",
              id,
              "total",
              g,
              "by",
              1)) {
            lost.run();
            return;
          }
          if (ui.state.optJSONObject("options").optBoolean("haptic"))
            add.performHapticFeedback(HapticFeedbackConstants.KEYBOARD_TAP);
          update.run();
          if (id == 76 && count(t, item) < g) ui.scroll.smoothScrollTo(0, 0);
        });
    ui.click(
        undo,
        () -> {
          if (ui.act(
              "count",
              "period",
              t,
              "day",
              ui.state.optString("day"),
              "id",
              id,
              "total",
              g,
              "by",
              -1)) update.run();
          else lost.run();
        });
    update.run();
  }
}
