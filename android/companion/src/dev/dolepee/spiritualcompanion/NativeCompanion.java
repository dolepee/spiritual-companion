package dev.dolepee.spiritualcompanion;

import android.app.*;
import android.content.*;
import android.graphics.*;
import android.graphics.drawable.GradientDrawable;
import android.text.*;
import android.view.*;
import android.widget.*;
import android.widget.LinearLayout.LayoutParams;
import java.io.*;
import java.nio.charset.StandardCharsets;
import java.time.*;
import java.time.format.DateTimeFormatter;
import java.util.*;
import org.json.*;

/**
 * Local Android interface for unavailable or incompatible WebView versions. Its page positions,
 * counts, times and permissions use the same services as the main interface.
 */
final class NativeCompanion {
  static final int INK = 0xff143b34, BASE = 0xff0f5144, MUTED = 0xff516b60, BRONZE = 0xff895822;
  static final int PAPER = 0xfffaf8f1,
      CARD = 0xfffffef9,
      PALE = 0xffe5eee4,
      GOLD = 0xfff6e8c7,
      BLUE = 0xffdcebee;
  static final int MATCH = -1, WRAP = -2;
  static final String[] DEST = {"Home", "Prayer", "Quran", "Adhkar", "Settings"};
  final Activity a;
  final FrameLayout shell;
  final Runnable retry, refresh;
  final android.os.Handler handler = new android.os.Handler(android.os.Looper.getMainLooper());
  final android.os.HandlerThread bookThread =
      new android.os.HandlerThread("NativePages", android.os.Process.THREAD_PRIORITY_BACKGROUND);
  final android.os.Handler worker;
  final Pages pages;
  final SimpleAdhkar adhkar;
  final NativeBook book;
  final Typeface arabic, amiri, regular, bold, display;
  private final java.util.function.Consumer<String> request;
  JSONObject state;
  LinearLayout root, body, foot;
  ScrollView scroll;
  int destination;
  int generation;
  Runnable previous;
  boolean closed = false;
  String latestAction, latestSlot;

  NativeCompanion(
      Activity activity,
      FrameLayout frame,
      Pages source,
      Runnable retryFull,
      Runnable update,
      java.util.function.Consumer<String> permissions)
      throws Exception {
    a = activity;
    shell = frame;
    retry = retryFull;
    refresh = update;
    pages = source;
    request = permissions;
    regular = font("reg.ttf", Typeface.DEFAULT);
    bold = font("bold.ttf", Typeface.DEFAULT_BOLD);
    display = font("serif.ttf", Typeface.SERIF);
    arabic = font("arabic.ttf", Typeface.DEFAULT);
    amiri = font("amiri.ttf", arabic);
    bookThread.start();
    worker = new android.os.Handler(bookThread.getLooper());
    state =
        Routine.execute(
            a, new JSONObject().put("op", "state"), java.lang.System.currentTimeMillis());
    adhkar = new SimpleAdhkar(this);
    book = new NativeBook(this);
    pages.startIfAvailable();
    home();
  }

  Typeface font(String filename, Typeface other) {
    try {
      return Typeface.createFromAsset(a.getAssets(), filename);
    } catch (Exception e) {
      return other;
    }
  }

  Typeface arabicFace() {
    return state.optJSONObject("options").optBoolean("amiri") ? amiri : arabic;
  }

  BufferedReader asset(String file) throws IOException {
    return new BufferedReader(
        new InputStreamReader(a.getAssets().open(file), StandardCharsets.UTF_8), 32768);
  }

  static String value(String raw) {
    return raw.substring(raw.indexOf('=') + 1, raw.lastIndexOf(';'));
  }

  void dispose() {
    closed = true;
    generation++;
    handler.removeCallbacksAndMessages(null);
    worker.removeCallbacksAndMessages(null);
    bookThread.quitSafely();
  }

  void announce(String message) {
    Toast.makeText(a, message, Toast.LENGTH_SHORT).show();
  }

  boolean act(String op, Object... entries) {
    try {
      JSONObject input = new JSONObject().put("op", op);
      for (int i = 0; i < entries.length; i += 2) input.put((String) entries[i], entries[i + 1]);
      state = Routine.execute(a, input, java.lang.System.currentTimeMillis());
      ReadingWidget.changed(a, op);
      if (Arrays.asList(
              "alerts",
              "delay",
              "setup",
              "start",
              "undoReading",
              "mark",
              "advance",
              "restart",
              "options")
          .contains(op)) refresh.run();
      return true;
    } catch (Exception e) {
      announce(
          e instanceof IllegalArgumentException
              ? e.getMessage()
              : "Please check your settings and try again.");
      return false;
    }
  }

  boolean dark() {
    return state != null && state.optBoolean("dark");
  }

  int tone(int color) {
    if (!dark()) return color;
    switch (color) {
      case INK:
        return 0xfff7f4e6;
      case MUTED:
        return 0xffbfd0c6;
      case BRONZE:
        return 0xffe9c18a;
      case BASE:
        return 0xffa8dfc6;
      default:
        return color;
    }
  }

  int surface(int color) {
    if (!dark()) return color;
    switch (color) {
      case PAPER:
        return 0xff101f1c;
      case CARD:
        return 0xff1b312d;
      case PALE:
        return 0xff24473e;
      case GOLD:
        return 0xff423b29;
      case BLUE:
        return 0xff23414b;
      case BASE:
        return 0xff236856;
      default:
        return color;
    }
  }

  AlertDialog.Builder dialog() {
    return new AlertDialog.Builder(
        a,
        dark()
            ? android.R.style.Theme_Material_Dialog_Alert
            : android.R.style.Theme_Material_Light_Dialog_Alert);
  }

  void editColors(EditText t) {
    t.setTextColor(tone(INK));
    t.setHintTextColor(tone(MUTED));
    t.setBackgroundTintList(android.content.res.ColorStateList.valueOf(tone(BASE)));
  }

  int page() {
    return state.optInt("page", 2);
  }

  boolean configured() {
    return state.optBoolean("configured");
  }

  boolean done(int index) {
    return state.optJSONObject("read").has(String.valueOf(index));
  }

  boolean complete() {
    return configured() ? done(state.optInt("index")) : state.optJSONObject("read").length() == 5;
  }

  int dp(int n) {
    return Math.round(n * a.getResources().getDisplayMetrics().density);
  }

  LayoutParams lp(int width, int height) {
    return new LayoutParams(width > 0 ? dp(width) : width, height > 0 ? dp(height) : height);
  }

  void gap(LinearLayout where, int n) {
    where.addView(new View(a), lp(MATCH, n));
  }

  GradientDrawable background(int color, int radius) {
    GradientDrawable g = new GradientDrawable();
    g.setColor(surface(color));
    g.setCornerRadius(dp(radius));
    if (color == CARD) g.setStroke(dp(1), dark() ? 0xff344841 : 0xffe3e4d9);
    return g;
  }

  LinearLayout group(LinearLayout parent, boolean horizontal, int color, int padding) {
    LinearLayout l = new LinearLayout(a);
    l.setOrientation(horizontal ? LinearLayout.HORIZONTAL : LinearLayout.VERTICAL);
    l.setGravity(horizontal ? Gravity.CENTER_VERTICAL : Gravity.START);
    l.setPadding(dp(padding), dp(padding), dp(padding), dp(padding));
    if (color != 0) l.setBackground(background(color, 18));
    if (parent != null) parent.addView(l, lp(MATCH, WRAP));
    return l;
  }

  LinearLayout panel(LinearLayout parent) {
    gap(parent, 12);
    return group(parent, false, CARD, 16);
  }

  void weighted(View v, int width) {
    LayoutParams l = lp(width, WRAP);
    l.weight = 1;
    v.setLayoutParams(l);
  }

  TextView text(LinearLayout where, String label, int size, int color, Typeface font) {
    TextView t = new TextView(a);
    t.setTextColor(tone(color));
    t.setTypeface(font);
    t.setTextSize(size);
    t.setText(label);
    t.setPadding(0, dp(3), 0, dp(3));
    t.setLineSpacing(dp(1), 1.06f);
    where.addView(t, lp(MATCH, WRAP));
    return t;
  }

  TextView sub(LinearLayout l, String s) {
    return text(l, s, 14, MUTED, regular);
  }

  TextView title(LinearLayout l, String s) {
    return text(l, s, 23, INK, display);
  }

  TextView eyebrow(LinearLayout l, String s) {
    TextView t = text(l, s.toUpperCase(Locale.ENGLISH), 11, BRONZE, bold);
    t.setLetterSpacing(.11f);
    return t;
  }

  void click(View v, Runnable r) {
    v.setOnClickListener(
        item -> {
          if (!closed) r.run();
        });
    v.setFocusable(true);
    v.setClickable(true);
  }

  TextView button(LinearLayout l, String name, Runnable on, int color) {
    TextView t = text(l, name, 15, color == BASE ? CARD : BASE, bold);
    t.setMinHeight(dp(48));
    t.setGravity(Gravity.CENTER);
    t.setPadding(dp(10), dp(9), dp(10), dp(9));
    if (color != 0) t.setBackground(background(color, 14));
    click(t, on);
    return t;
  }

  TextView primary(LinearLayout l, String name, Runnable on) {
    gap(l, 10);
    return button(l, name, on, BASE);
  }

  TextView link(LinearLayout l, String name, Runnable on) {
    return button(l, name, on, 0);
  }

  void side(LinearLayout row, String name, Runnable action, boolean selected) {
    if (row.getChildCount() > 0) row.addView(new View(a), lp(7, 1));
    TextView t = button(row, name, action, selected ? BASE : PALE);
    weighted(t, 0);
    t.setSelected(selected);
  }

  LinearLayout row(
      LinearLayout container, String label, String detail, String tail, Runnable action) {
    LinearLayout outer = group(container, true, 0, 0);
    outer.setPadding(0, dp(6), 0, dp(6));
    outer.setMinimumHeight(dp(53));
    LinearLayout left = group(outer, false, 0, 0);
    weighted(left, 0);
    text(left, label, 15, INK, bold);
    if (detail != null && !detail.isEmpty()) text(left, detail, 13, MUTED, regular);
    TextView marker = text(outer, tail, 15, BASE, bold);
    marker.setLayoutParams(lp(WRAP, WRAP));
    marker.setPadding(dp(8), dp(3), dp(3), dp(3));
    click(outer, action);
    return outer;
  }

  ProgressBar progress(LinearLayout l, int count, int total) {
    ProgressBar b = new ProgressBar(a, null, android.R.attr.progressBarStyleHorizontal);
    b.setProgressTintList(android.content.res.ColorStateList.valueOf(tone(BASE)));
    b.setMax(total);
    b.setProgress(count);
    b.setContentDescription(count + " of " + total + " complete");
    l.addView(b, lp(MATCH, 12));
    return b;
  }

  void arabic(LinearLayout l, String s) {
    TextView t = text(l, s, state.optInt("size", 30), INK, arabicFace());
    t.setTextDirection(View.TEXT_DIRECTION_RTL);
    t.setGravity(s.length() > 115 ? Gravity.RIGHT : Gravity.CENTER);
    t.setTextLocale(new Locale("ar"));
    t.setLineSpacing(dp(7), 1.22f);
    t.setTextIsSelectable(true);
    t.setPadding(0, dp(10), 0, dp(12));
  }

  void disclosure(LinearLayout box, String label, String s, boolean open) {
    TextView heading = text(box, "", 15, BASE, bold);
    heading.setGravity(Gravity.CENTER_VERTICAL);
    heading.setMinHeight(dp(46));
    TextView detail = text(box, s, 16, INK, regular);
    detail.setTextIsSelectable(true);
    detail.setVisibility(open ? View.VISIBLE : View.GONE);
    Runnable render =
        () -> heading.setText(label + (detail.getVisibility() == View.VISIBLE ? "    −" : "    +"));
    click(
        heading,
        () -> {
          detail.setVisibility(detail.getVisibility() == View.VISIBLE ? View.GONE : View.VISIBLE);
          render.run();
        });
    render.run();
  }

  void begin(int target, String heading, String cap, Runnable back, boolean nav) {
    destination = target;
    generation++;
    previous = back;
    shell.removeAllViews();
    root = group(null, false, 0, 0);
    root.setBackgroundColor(surface(PAPER));
    root.setKeepScreenOn(
        !nav
            && (target == 2 || target == 3)
            && state.optJSONObject("options").optBoolean("keepAwake"));
    shell.addView(root, new FrameLayout.LayoutParams(MATCH, MATCH));
    if (heading != null) {
      LinearLayout line = group(root, true, 0, 0);
      line.setPadding(dp(10), dp(8), dp(10), dp(8));
      if (back != null) {
        ImageView up = image(line, R.drawable.tab_back, 45, 48);
        up.setPadding(dp(9), dp(9), dp(11), dp(9));
        up.setColorFilter(tone(BASE));
        up.setContentDescription("Back");
        click(up, back);
      }
      LinearLayout names = group(line, false, 0, 0);
      weighted(names, 0);
      text(names, heading, back == null ? 30 : 21, INK, display);
      if (cap != null) text(names, cap, 13, MUTED, regular);
      if (target == 3 || target == 2) {
        TextView type =
            button(line, "Aa", () -> size(target == 2 ? book::returnTo : adhkar::returnTo), PALE);
        type.setLayoutParams(lp(48, 46));
        type.setContentDescription("Reading options");
      }
    }
    scroll = new ScrollView(a);
    scroll.setFillViewport(true);
    scroll.setVerticalScrollBarEnabled(false);
    root.addView(scroll, new LayoutParams(MATCH, 0, 1));
    body = group(null, false, 0, 0);
    body.setPadding(dp(16), 0, dp(16), dp(22));
    scroll.addView(body, new FrameLayout.LayoutParams(MATCH, WRAP));
    foot = group(root, false, 0, 0);
    foot.setBackgroundColor(surface(CARD));
    if (nav) {
      LinearLayout menu = group(foot, true, 0, 0);
      menu.setPadding(dp(4), dp(6), dp(4), dp(8));
      int[] icons = {
        R.drawable.tab_home,
        R.drawable.tab_mosque,
        R.drawable.tab_book,
        R.drawable.tab_beads,
        R.drawable.tab_settings
      };
      for (int i = 0; i < DEST.length; i++) {
        final int tab = i;
        LinearLayout column = group(menu, false, 0, 0);
        column.setGravity(Gravity.CENTER_HORIZONTAL);
        weighted(column, 0);
        column.setSelected(tab == target);
        click(column, () -> show(tab));
        column.setMinimumHeight(dp(51));
        ImageView icon = image(column, icons[i], 53, 29);
        icon.setPadding(0, dp(4), 0, dp(4));
        icon.setColorFilter(tab == target ? CARD : tone(MUTED));
        if (tab == target) icon.setBackground(background(BASE, 14));
        TextView item =
            text(column, DEST[i], 12, tab == target ? BASE : MUTED, tab == target ? bold : regular);
        item.setGravity(Gravity.CENTER);
        item.setSelected(i == target);
      }
    } else foot.setPadding(dp(14), dp(4), dp(14), dp(12));
    scroll.post(
        () -> {
          if (scroll != null) scroll.scrollTo(0, 0);
        });
  }

  void show(int d) {
    act("state");
    switch (d) {
      case 1:
        prayer();
        break;
      case 2:
        book.library();
        break;
      case 3:
        adhkar.list(adhkar.period);
        break;
      case 4:
        settings();
        break;
      default:
        home();
    }
  }

  boolean back() {
    if (previous != null) {
      previous.run();
      return true;
    }
    if (destination != 0) {
      home();
      return true;
    }
    return false;
  }

  void resume(String slot, String action) {
    if (closed) return;
    String old = state.optString("day");
    String oldSlot = state.optString("slot");
    act("state");
    if ("morning".equals(action) || "evening".equals(action)) {
      adhkar.resume("evening".equals(action) ? 1 : 0);
      return;
    }
    if ("daily".equals(action)) {
      book.openMain(true);
      return;
    }
    if ("friday".equals(action)) {
      book.surah(18);
      return;
    }
    if ("prayer".equals(action)) {
      prayer();
      return;
    }
    if (slot != null && !slot.isEmpty()) {
      if (slot.equals(state.optString("slot")) && !complete() && page() != 0) book.openMain(true);
      else home();
      return;
    }
    if (!old.equals(state.optString("day"))) {
      show(destination);
      return;
    }
    if (previous == null
        && (destination == 1 || destination == 4 || !oldSlot.equals(state.optString("slot"))))
      show(destination);
  }

  void home() {
    act("state");
    begin(0, null, null, null, true);
    body.setPadding(0, 0, 0, dp(20));
    int hour = java.time.LocalTime.now().getHour();
    boolean night = configured() ? state.optInt("index") >= 3 : hour < 5 || hour >= 18;
    final android.graphics.drawable.Drawable landscape =
        a.getDrawable(night ? R.drawable.companion_dusk : R.drawable.companion_dawn);
    FrameLayout hero =
        new FrameLayout(a) {
          @Override
          protected void onDraw(Canvas c) {
            super.onDraw(c);
            landscape.setBounds(0, 0, getWidth(), getHeight());
            landscape.draw(c);
          }
        };
    // Let the greeting set the height. Artwork resolution must never push Adhkar below the fold.
    hero.setWillNotDraw(false);
    hero.setBackgroundColor(BASE);
    hero.setMinimumHeight(dp(205));
    body.addView(hero, lp(MATCH, WRAP));
    LinearLayout copy = group(null, false, 0, 0);
    copy.setPadding(dp(18), dp(10), dp(14), dp(41));
    hero.addView(copy, new FrameLayout.LayoutParams(MATCH, WRAP));
    LinearLayout brand = group(copy, true, 0, 0);
    image(brand, R.drawable.companion_rose, 28, 28);
    brand.addView(new View(a), lp(8, 2));
    TextView label = text(brand, "Spiritual Companion", 18, CARD, display);
    weighted(label, 0);
    ImageView bell = image(brand, R.drawable.tab_bell, 45, 45);
    bell.setPadding(dp(12), dp(12), dp(12), dp(12));
    bell.setBackground(background(0x77203e38, 32));
    bell.setColorFilter(CARD);
    bell.setContentDescription("Reading reminders");
    click(bell, this::prayer);
    gap(copy, 4);
    String when =
        LocalDate.now()
            .format(DateTimeFormatter.ofPattern("EEEE  d MMM", Locale.ENGLISH))
            .toUpperCase(Locale.ENGLISH);
    TextView date = text(copy, configured() ? "NEXT PRAYER" : when, 11, 0xffffd590, bold);
    date.setLetterSpacing(.08f);
    String welcome =
        configured() ? Times.NAMES[(state.optInt("index") + 1) % 5] : "As-salāmu\nʿalaykum";
    TextView greeting = text(copy, welcome, 30, CARD, display);
    greeting.setPadding(0, 0, 0, 0);
    greeting.setLineSpacing(0, .94f);
    if (configured()) {
      text(copy, clock(state.optInt("nextTime")), 17, CARD, bold);
      click(greeting, this::prayer);
    }
    LinearLayout inside = group(body, false, 0, 0);
    inside.setPadding(dp(17), 0, dp(17), dp(12));
    ((LayoutParams) inside.getLayoutParams()).topMargin = -dp(31);
    LinearLayout box = group(inside, false, CARD, 16);
    LinearLayout strip = group(box, true, 0, 0);
    LinearLayout summary = group(strip, false, 0, 0);
    weighted(summary, 0);
    eyebrow(
        summary,
        complete()
            ? "Keep reading"
            : configured() ? "After " + Times.NAMES[state.optInt("index")] : "Your next page");
    int n = page();
    if (n > 0) {
      title(summary, book.title(n));
      sub(summary, "Page " + n + "  ·  " + book.range(n));
      image(strip, R.drawable.companion_quran, 63, 74);
      primary(
          box,
          (complete() ? "Continue on" : "Read") + " page " + n + "   →",
          () -> book.openMain(!complete()));
    } else {
      title(summary, "Mushaf complete");
      sub(summary, "Alhamdulillah");
      primary(box, "Begin again", book::restart);
    }
    int total = state.optJSONObject("read").length();
    gap(box, 10);
    LinearLayout tally = group(box, true, 0, 0);
    weighted(text(tally, "After salah", 13, INK, bold), 0);
    TextView record = text(tally, total + " of 5 pages", 13, MUTED, regular);
    record.setLayoutParams(lp(WRAP, WRAP));
    click(tally, this::history);
    gap(box, 6);
    int available = a.getResources().getConfiguration().screenWidthDp;
    boolean compact = available < 350 || a.getResources().getConfiguration().fontScale > 1.13f;
    LinearLayout prayers = group(box, true, 0, 0);
    for (int i = 0; i < 5; i++) {
      if (compact && i == 3) prayers = group(box, true, 0, 0);
      if (prayers.getChildCount() > 0) prayers.addView(new View(a), lp(3, 1));
      LinearLayout column = group(prayers, false, 0, 0);
      weighted(column, 0);
      column.setGravity(Gravity.CENTER_HORIZONTAL);
      column.setMinimumHeight(dp(48));
      boolean active = state.optInt("index") == i;
      boolean read = done(i);
      int symbol =
          read
              ? R.drawable.tab_check
              : i == 0
                  ? R.drawable.tab_sunrise
                  : i == 4 ? R.drawable.tab_moon : R.drawable.tab_mosque;
      ImageView status = image(column, symbol, 30, 30);
      status.setPadding(dp(6), dp(6), dp(6), dp(6));
      status.setBackground(background(read ? BASE : active ? GOLD : PALE, 22));
      status.setColorFilter(read ? CARD : tone(active ? BRONZE : BASE));
      TextView name =
          text(
              column,
              Times.NAMES[i],
              12,
              read ? BASE : active ? BRONZE : MUTED,
              read || active ? bold : regular);
      name.setGravity(Gravity.CENTER);
      final int knownPage = state.optJSONObject("read").optInt("" + i);
      column.setContentDescription(
          Times.NAMES[i] + (read ? ", page " + knownPage + " read" : ", unread"));
      click(
          column,
          () -> {
            if (knownPage != 0) book.free(knownPage, 0);
            else if (active || !configured()) book.openMain(true);
            else history();
          });
    }
    gap(inside, 8);
    LinearLayout adHeader = group(inside, true, 0, 0);
    weighted(title(adHeader, "Daily Adhkar"), 0);
    TextView all = link(adHeader, "View all  ›", () -> adhkar.list(adhkar.period));
    all.setTextSize(14);
    all.setLayoutParams(lp(WRAP, WRAP));
    LinearLayout sitting = group(inside, true, 0, 0);
    for (int t = 0; t < 2; t++) {
      if (t == 1) sitting.addView(new View(a), lp(12, 1));
      final int index = t;
      LinearLayout period = group(sitting, false, t == 0 ? GOLD : BLUE, 13);
      weighted(period, 0);
      LinearLayout badge = group(period, true, 0, 0);
      image(badge, t == 0 ? R.drawable.companion_day : R.drawable.companion_night, 46, 46);
      weighted(newSpacer(badge), 0);
      image(badge, R.drawable.tab_right, 17, 17);
      text(period, t == 0 ? "Morning" : "Evening", 20, INK, display);
      int count = adhkar.total(t), past = adhkar.completed(t);
      text(
          period,
          past == 0 ? count + " remembrances" : past + " of " + count + " complete",
          13,
          INK,
          regular);
      gap(period, 5);
      progress(period, past, count);
      click(period, () -> adhkar.resume(index));
    }
    gap(inside, 12);
    LinearLayout shortcuts = group(inside, true, 0, 0);
    String[] names = {"Tasbih", "Qibla", "Reminders", "Progress"};
    int[] images = {
      R.drawable.tab_beads, R.drawable.tab_compass, R.drawable.tab_bell, R.drawable.tab_stats
    };
    Runnable[] actions = {this::tasbih, this::qibla, this::prayer, this::history};
    for (int i = 0; i < actions.length; i++) {
      LinearLayout cell = group(shortcuts, false, 0, 0);
      cell.setGravity(Gravity.CENTER_HORIZONTAL);
      weighted(cell, 0);
      ImageView icon = image(cell, images[i], 42, 42);
      icon.setPadding(dp(11), dp(11), dp(11), dp(11));
      icon.setBackground(background(PALE, 24));
      TextView key = text(cell, names[i], 12, INK, regular);
      key.setGravity(Gravity.CENTER);
      click(cell, actions[i]);
    }
    LinearLayout other = panel(inside);
    final JSONObject places = state.optJSONObject("places");
    int lastFree = places.optInt("page");
    if (lastFree > 0)
      row(
          other,
          "Continue " + book.title(lastFree),
          "Free reading  ·  Page " + lastFree,
          "›",
          () -> book.free(lastFree, places.optInt("chapter")));
    row(other, "Surah Al-Kahf", "Open in Free reading", "›", () -> book.surah(18));
    if (!configured())
      row(
          other,
          "Set prayer times",
          state.optBoolean("reviewSchedule")
              ? "Check your current time zone"
              : "Get a reminder after each salah",
          "›",
          this::prayer);
    gap(inside, 9);
    sub(inside, "Offline reading mode  ·  Your progress stays on this phone.");
  }

  View newSpacer(LinearLayout group) {
    View space = new View(a);
    group.addView(space);
    return space;
  }

  ImageView image(LinearLayout row, int id, int w, int h) {
    ImageView image = new ImageView(a);
    image.setScaleType(ImageView.ScaleType.FIT_CENTER);
    image.setImageResource(id);
    if (dark() && w <= 45) image.setColorFilter(tone(BASE));
    row.addView(image, lp(w, h));
    return image;
  }

  void history() {
    if (!act("history")) return;
    begin(0, "Daily progress", state.optString("day"), this::home, false);
    LinearLayout now = panel(body);
    title(now, state.optJSONObject("read").length() + " of 5 after salah");
    sub(now, page() == 0 ? "Mushaf complete" : "Next unread  ·  Page " + page());
    progress(now, state.optJSONObject("read").length(), 5);
    for (int i = 0; i < 2; i++) {
      final int t = i;
      row(
          now,
          adhkar.names[t] + " Adhkar",
          "",
          adhkar.completed(t) + " of " + adhkar.total(t),
          () -> adhkar.list(t));
    }
    gap(body, 12);
    title(body, "Last 7 days");
    LinearLayout week = panel(body);
    JSONObject h = state.optJSONObject("history"), more = state.optJSONObject("more");
    LocalDate day = LocalDate.parse(state.optString("day"));
    for (int n = 0; n < 7; n++) {
      LocalDate date = day.minusDays(n);
      String key = date.toString();
      JSONObject read = h.optJSONObject(key);
      JSONArray extra = more.optJSONArray(key);
      int count = read.length() + extra.length();
      String when = date.format(DateTimeFormatter.ofPattern("EEE  d MMM", Locale.ENGLISH));
      row(
          week,
          when,
          read.length() + " after salah   ·   " + extra.length() + " other",
          count == 1 ? "1 page" : count + " pages",
          () -> {
            ArrayList<String> items = new ArrayList<>();
            ArrayList<Integer> numbers = new ArrayList<>();
            for (String prayer : Times.NAMES)
              if (read.has(prayer)) {
                int number = read.optInt(prayer);
                items.add(prayer + "   ·   Page " + number);
                numbers.add(number);
              }
            for (int i = 0; i < extra.length(); i++) {
              int number = extra.optInt(i);
              items.add("Continued reading   ·   Page " + number);
              numbers.add(number);
            }
            if (items.isEmpty()) {
              announce("No pages recorded on this day.");
              return;
            }
            choose(when, items.toArray(new String[0]), i -> book.free(numbers.get(i), 0));
          });
    }
    link(foot, "Back to Home", this::home);
  }

  void tasbih() {
    begin(0, "Tasbih", "Personal counter", this::home, false);
    String[] names = {
      "SubhanAllah", "Alhamdulillah", "Allahu Akbar", "Astaghfirullah", "Personal dhikr"
    };
    String[] phrases = {
      "سُبْحَانَ اللَّهِ", "الْحَمْدُ لِلَّهِ", "اللَّهُ أَكْبَرُ", "أَسْتَغْفِرُ اللَّهَ", ""
    };
    int[] defaults = {33, 33, 34, 100, 100};
    JSONObject data = state.optJSONObject("tasbih");
    final int i = Math.max(0, Math.min(4, data.optInt("current", 0)));
    JSONArray goals = new JSONArray(), counts = new JSONArray();
    JSONArray g = data.optJSONArray("goals"), c = data.optJSONArray("counts");
    for (int n = 0; n < 5; n++) {
      int goal = g == null ? defaults[n] : g.optInt(n, defaults[n]);
      int count = c == null ? 0 : c.optInt(n, 0);
      goal = Math.max(1, Math.min(999, goal));
      goals.put(goal);
      counts.put(Math.max(0, Math.min(goal, count)));
    }
    try {
      data.put("current", i).put("goals", goals).put("counts", counts);
    } catch (JSONException e) {
      return;
    }
    int goal = goals.optInt(i);
    LinearLayout card = panel(body);
    row(
        card,
        names[i],
        "Tap to change",
        "›",
        () ->
            choose(
                "Choose dhikr",
                names,
                target -> {
                  try {
                    data.put("current", target);
                    if (act("tasbih", "data", data)) tasbih();
                  } catch (JSONException ignored) {
                  }
                }));
    if (!phrases[i].isEmpty()) arabic(card, phrases[i]);
    TextView counter = button(card, "", () -> {}, BASE);
    counter.setTextSize(38);
    counter.setMinHeight(dp(150));
    counter.setTypeface(display);
    TextView message = sub(card, "");
    message.setGravity(Gravity.CENTER);
    gap(card, 6);
    ProgressBar bar = progress(card, counts.optInt(i), goal);
    gap(card, 10);
    LinearLayout tools = group(card, true, 0, 0);
    TextView undo = button(tools, "Undo", () -> {}, PALE);
    weighted(undo, 0);
    TextView reset = link(tools, "Reset", () -> {});
    weighted(reset, 0);
    Runnable refreshCounter =
        () -> {
          int number = counts.optInt(i);
          counter.setText(number + " / " + goal);
          counter.setEnabled(number < goal);
          bar.setProgress(number);
          message.setText(
              number == goal
                  ? "Alhamdulillah  ·  Goal reached"
                  : "Tap the counter after each recitation.");
          undo.setEnabled(number > 0);
          undo.setAlpha(number > 0 ? 1f : .4f);
          reset.setEnabled(number > 0);
          reset.setAlpha(number > 0 ? 1f : .4f);
        };
    java.util.function.IntConsumer change =
        value -> {
          int prior = counts.optInt(i);
          try {
            counts.put(i, Math.max(0, Math.min(goal, value)));
            if (!act("tasbih", "data", data)) counts.put(i, prior);
          } catch (JSONException ignored) {
          }
          refreshCounter.run();
        };
    click(counter, () -> change.accept(counts.optInt(i) + 1));
    click(undo, () -> change.accept(counts.optInt(i) - 1));
    click(
        reset,
        () ->
            dialog()
                .setTitle("Reset " + names[i] + "?")
                .setMessage("Your other counts stay saved.")
                .setNegativeButton("Cancel", null)
                .setPositiveButton("Reset", (d, w) -> change.accept(0))
                .show());
    refreshCounter.run();
    row(
        card,
        "Set your goal",
        "Each dhikr has a separate count.",
        String.valueOf(goal),
        () ->
            number(
                "Set goal",
                goal,
                Math.max(1, counts.optInt(i)),
                999,
                n -> {
                  try {
                    goals.put(i, n);
                    if (act("tasbih", "data", data)) tasbih();
                  } catch (JSONException ignored) {
                  }
                }));
    link(foot, "Back to Home", this::home);
  }

  void qibla() {
    begin(0, "Qibla", "Bearing from true north", this::home, false);
    JSONObject schedule = state.optJSONObject("schedule");
    LinearLayout card = panel(body);
    if (schedule == null || schedule.optBoolean("fixed")) {
      title(card, "Choose a nearby city");
      sub(card, "You can view the direction without changing your prayer timetable.");
    } else {
      bearing(card, schedule.optDouble("lat"), schedule.optDouble("lon"), "Prayer location");
    }
    primary(
        body,
        "Choose a city",
        () ->
            choose(
                "Qibla from",
                cities,
                i -> {
                  if (body.getChildCount() > 0) {
                    card.removeAllViews();
                    bearing(card, points[i][0], points[i][1], cities[i]);
                  }
                }));
    link(foot, "Back to Home", this::home);
  }

  void bearing(LinearLayout card, double lat, double lon, String label) {
    double rad = Math.PI / 180, p = lat * rad, k = 21.4225 * rad, d = (39.8262 - lon) * rad;
    double y = Math.sin(d) * Math.cos(k),
        x = Math.cos(p) * Math.sin(k) - Math.sin(p) * Math.cos(k) * Math.cos(d);
    double z = Math.sin(p) * Math.sin(k) + Math.cos(p) * Math.cos(k) * Math.cos(d);
    double distance = 6371.0088 * Math.atan2(Math.hypot(x, y), z);
    eyebrow(card, label);
    if (distance < 0.1) {
      title(card, "At the Kaaba");
      sub(card, "Follow the local prayer rows.");
      return;
    }
    if (Math.abs(lat) == 90 || Math.hypot(x, y) < 1e-8) {
      sub(card, "A bearing is unavailable at this location.");
      return;
    }
    double degrees = (Math.atan2(y, x) / rad + 360) % 360;
    TextView arrow = text(card, "↑", 60, BASE, regular);
    arrow.setGravity(Gravity.CENTER);
    arrow.setLayoutParams(lp(MATCH, 110));
    arrow.setRotation((float) degrees);
    TextView result = title(card, String.format(Locale.ENGLISH, "%.1f° clockwise", degrees));
    result.setGravity(Gravity.CENTER);
    sub(card, String.format(Locale.ENGLISH, "%.0f km to the Kaaba", distance))
        .setGravity(Gravity.CENTER);
    gap(card, 8);
    sub(
        card,
        "Align the top of your phone with true north. The arrow shows the direction from your"
            + " chosen city and stays fixed as you turn the phone.");
  }

  String clean(String input) {
    return java.text.Normalizer.normalize(
            input.toLowerCase(Locale.ROOT), java.text.Normalizer.Form.NFKD)
        .replaceAll("[\\p{M}\\u0640\\u06d6-\\u06ed]", "")
        .replace('ٱ', 'ا')
        .replaceAll("[\\s’'\\-]", "");
  }

  void find(
      String title,
      String hint,
      String[] labels,
      String[] extra,
      java.util.function.IntConsumer choose) {
    LinearLayout panel = group(null, false, 0, 15);
    EditText query = new EditText(a);
    editColors(query);
    query.setSingleLine();
    query.setHint(hint);
    query.setTextDirection(View.TEXT_DIRECTION_FIRST_STRONG);
    panel.addView(query, lp(MATCH, WRAP));
    ListView list = new ListView(a);
    panel.addView(list, lp(MATCH, 320));
    TextView empty = sub(panel, "No matches. Try a shorter name.");
    list.setEmptyView(empty);
    AlertDialog box =
        dialog().setTitle(title).setView(panel).setNegativeButton("Cancel", null).create();
    final ArrayList<Integer> matches = new ArrayList<>();
    String[] terms = new String[labels.length];
    for (int n = 0; n < labels.length; n++)
      terms[n] = clean(labels[n] + (extra == null ? "" : " " + extra[n]));
    Runnable filter =
        () -> {
          String word = clean(query.getText().toString());
          matches.clear();
          ArrayList<String> active = new ArrayList<>();
          for (int j = 0; j < terms.length; j++)
            if (terms[j].contains(word)) {
              matches.add(j);
              active.add(labels[j]);
            }
          list.setAdapter(
              new ArrayAdapter<String>(
                  box.getContext(), android.R.layout.simple_list_item_1, active));
        };
    query.addTextChangedListener(
        new TextWatcher() {
          public void beforeTextChanged(CharSequence t, int i, int n, int k) {}

          public void onTextChanged(CharSequence t, int i, int n, int k) {}

          public void afterTextChanged(Editable text) {
            filter.run();
          }
        });
    list.setOnItemClickListener(
        (x, y, idx, id) -> {
          int which = matches.get(idx);
          box.dismiss();
          choose.accept(which);
        });
    filter.run();
    box.show();
  }

  void choose(String title, String[] options, java.util.function.IntConsumer select) {
    dialog()
        .setTitle(title)
        .setItems(options, (d, pos) -> select.accept(pos))
        .setNegativeButton("Cancel", null)
        .show();
  }

  void number(String title, int current, int low, int high, java.util.function.IntConsumer accept) {
    EditText field = new EditText(a);
    editColors(field);
    field.setInputType(InputType.TYPE_CLASS_NUMBER);
    field.setText(String.valueOf(current));
    field.selectAll();
    field.setSingleLine();
    LinearLayout pad = group(null, false, 0, 18);
    pad.addView(field, lp(MATCH, WRAP));
    AlertDialog d =
        dialog()
            .setTitle(title)
            .setView(pad)
            .setPositiveButton("Save", null)
            .setNegativeButton("Cancel", null)
            .create();
    d.setOnShowListener(
        event ->
            d.getButton(AlertDialog.BUTTON_POSITIVE)
                .setOnClickListener(
                    v -> {
                      try {
                        int n = Integer.parseInt(field.getText().toString().trim());
                        if (n < low || n > high) throw new NumberFormatException();
                        d.dismiss();
                        accept.accept(n);
                      } catch (NumberFormatException e) {
                        field.setError("Choose a number from " + low + " to " + high + ".");
                      }
                    }));
    d.show();
  }

  void size(Runnable done) {
    JSONObject prefs = state.optJSONObject("options");
    ScrollView viewport = new ScrollView(a);
    LinearLayout page = group(null, false, 0, 16);
    viewport.addView(page);
    final int[] setting = {state.optInt("size", 30)};
    final boolean[] useAmiri = {prefs.optBoolean("amiri", true)};
    LinearLayout sizes = group(page, true, 0, 0);
    TextView less = button(sizes, "−", () -> {}, PALE);
    less.setLayoutParams(lp(48, 48));
    less.setContentDescription("Smaller text");
    TextView current = text(sizes, "", 15, INK, bold);
    weighted(current, 0);
    current.setGravity(Gravity.CENTER);
    TextView more = button(sizes, "+", () -> {}, PALE);
    more.setLayoutParams(lp(48, 48));
    more.setContentDescription("Larger text");
    String sample = adhkar.entry(0, 16).optString("arabic");
    LinearLayout[] choices = new LinearLayout[2];
    TextView[] samples = new TextView[2], titles = new TextView[2];
    for (int i = 0; i < 2; i++) {
      gap(page, 10);
      LinearLayout block = group(page, false, CARD, 11);
      choices[i] = block;
      titles[i] = text(block, "", 15, BASE, bold);
      samples[i] = text(block, sample, setting[0], INK, i == 0 ? amiri : arabic);
      samples[i].setGravity(Gravity.CENTER);
      samples[i].setTextDirection(View.TEXT_DIRECTION_RTL);
      samples[i].setTextLocale(new Locale("ar"));
      samples[i].setLineSpacing(dp(6), 1.18f);
    }
    Runnable preview =
        () -> {
          current.setText("Arabic size  ·  " + setting[0]);
          less.setEnabled(setting[0] > 24);
          more.setEnabled(setting[0] < 46);
          for (int i = 0; i < 2; i++) {
            boolean selected = useAmiri[0] == (i == 0);
            titles[i].setText((i == 0 ? "Amiri" : "Noto Naskh Arabic") + (selected ? "   ✓" : ""));
            choices[i].setSelected(selected);
            choices[i].setBackground(background(selected ? PALE : CARD, 15));
            samples[i].setTextSize(setting[0]);
          }
        };
    click(
        choices[0],
        () -> {
          useAmiri[0] = true;
          preview.run();
        });
    click(
        choices[1],
        () -> {
          useAmiri[0] = false;
          preview.run();
        });
    click(
        less,
        () -> {
          setting[0] = Math.max(24, setting[0] - 2);
          preview.run();
        });
    click(
        more,
        () -> {
          setting[0] = Math.min(46, setting[0] + 2);
          preview.run();
        });
    preview.run();
    String[] flags = {"quietAd", "latin", "meaning", "source", "haptic"};
    String[] labels = {
      "Focus on the Arabic",
      "Transliteration",
      "English meaning",
      "Source and notes",
      "Counter feedback"
    };
    CheckBox[] checks = new CheckBox[flags.length];
    gap(page, 8);
    for (int n = 0; n < flags.length; n++) {
      CheckBox box = new CheckBox(a);
      checks[n] = box;
      box.setText(labels[n]);
      box.setTextColor(tone(INK));
      box.setTypeface(regular);
      box.setButtonTintList(android.content.res.ColorStateList.valueOf(tone(BASE)));
      box.setMinHeight(dp(48));
      box.setChecked(prefs.optBoolean(flags[n]));
      page.addView(box, lp(MATCH, WRAP));
    }
    dialog()
        .setTitle("Reading options")
        .setView(viewport)
        .setNegativeButton("Cancel", null)
        .setPositiveButton(
            "Save",
            (d, which) -> {
              try {
                JSONObject updated =
                    new JSONObject(state.getJSONObject("options").toString())
                        .put("amiri", useAmiri[0]);
                for (int i = 0; i < flags.length; i++) updated.put(flags[i], checks[i].isChecked());
                int oldY = scroll.getScrollY();
                float ratio = (float) oldY / Math.max(1, body.getHeight());
                if (act("size", "size", setting[0]) && act("options", "data", updated)) {
                  done.run();
                  final ScrollView v = scroll;
                  final LinearLayout content = body;
                  if (oldY > 0)
                    v.post(() -> v.scrollTo(0, Math.round(content.getHeight() * ratio)));
                }
              } catch (Exception e) {
                announce("Could not save the reading options.");
              }
            })
        .show();
  }

  void settings() {
    act("state");
    begin(4, "Settings", "Reading and prayer", null, true);
    LinearLayout box = panel(body);
    JSONObject preferences = state.optJSONObject("options");
    row(
        box,
        "Arabic & reading",
        (preferences.optBoolean("amiri") ? "Amiri" : "Noto Naskh Arabic")
            + "  ·  "
            + state.optInt("size")
            + " px",
        "Aa",
        () -> size(this::settings));
    row(
        box,
        "Dark mode",
        "Keep the printed page in color",
        dark() ? "On" : "Off",
        () -> {
          if (act("dark", "on", !dark())) settings();
        });
    boolean awake = preferences.optBoolean("keepAwake");
    row(
        box,
        "Keep screen on",
        "While reading Quran or Adhkar",
        awake ? "On" : "Off",
        () -> {
          adhkar.toggle("keepAwake", !awake);
          settings();
        });
    row(
        box,
        "Main reading",
        page() == 0 ? "Mushaf complete" : "Next unread  ·  Page " + page(),
        "›",
        () ->
            number(
                "Next unread page",
                Math.max(1, page()),
                1,
                604,
                n -> {
                  if (act("start", "previous", page(), "page", n)) settings();
                }));
    row(box, "Madinah Mushaf", book.status(), "›", book::importSheet);
    String profile = preferences.optString("printFit", "frame");
    String[] labels = {"Framed page", "Larger text", "Whole sheet"};
    row(
        box,
        "Open printed pages at",
        labels["whole".equals(profile) ? 2 : "lines".equals(profile) ? 1 : 0],
        "›",
        () ->
            choose(
                "Madinah Mushaf",
                labels,
                choice -> {
                  try {
                    preferences.put("printFit", new String[] {"frame", "lines", "whole"}[choice]);
                    if (act("options", "data", preferences)) settings();
                  } catch (Exception invalid) {
                    announce("Please try again.");
                  }
                }));
    row(
        box,
        "Prayer timetable",
        configured() ? "Review your prayer times" : "Choose your local timetable",
        "›",
        this::prayer);
    row(box, "Daily progress", "See your last seven days", "›", this::history);
    row(box, "Other reminders", "Morning, evening and Friday", "›", this::extras);
    LinearLayout note = panel(body);
    title(note, "Offline reading mode");
    sub(
        note,
        "The full interface needs Android System WebView. You can keep reading here. Both views"
            + " share your progress.");
    primary(note, "Try the full interface", retry);
    sub(note, "If needed, update Android System WebView or Chrome over Wi-Fi.");
    gap(body, 10);
    sub(
        body,
        "Spiritual Companion  ·  "
            + version()
            + "\n"
            + "Madinah Mushaf  ·  Hafs, standard39-2\n"
            + "Adhkar  ·  Your saved Fortress of the Muslim collection");
  }

  String version() {
    try {
      return a.getPackageManager().getPackageInfo(a.getPackageName(), 0).versionName;
    } catch (Exception e) {
      return "";
    }
  }

  String clock(int n) {
    int h = n / 60;
    return String.format(
        Locale.ENGLISH, "%d:%02d %s", h % 12 == 0 ? 12 : h % 12, n % 60, h < 12 ? "AM" : "PM");
  }

  void extras() {
    begin(4, "Other reminders", "Local time", this::settings, false);
    String[] keys = {"morning", "evening", "friday"};
    String[] names = {"Morning Adhkar", "Evening Adhkar", "Friday Al-Kahf"};
    int[] defaults = {390, 1050, 480};
    JSONObject opts = state.optJSONObject("options");
    LinearLayout box = panel(body);
    for (int i = 0; i < 3; i++) {
      final String k = keys[i], name = names[i];
      final int time = opts.optInt(k + "Time", defaults[i]);
      boolean on = opts.optBoolean(k + "On");
      row(
          box,
          name,
          on ? clock(time) : "Off",
          "›",
          () ->
              choose(
                  name,
                  new String[] {"Choose a time", "Off"},
                  ix -> {
                    if (ix == 1) {
                      setExtra(k, false, time);
                      return;
                    }
                    new TimePickerDialog(
                            a,
                            (picker, h, m) -> setExtra(k, true, h * 60 + m),
                            time / 60,
                            time % 60,
                            false)
                        .show();
                  }));
    }
    if (!Alarms.allowed(a))
      primary(body, "Allow notifications", () -> request.accept("permission"));
    sub(body, "These reminders are independent of your prayer reading.");
  }

  void setExtra(String key, boolean enabled, int minute) {
    JSONObject o = state.optJSONObject("options");
    try {
      o.put(key + "On", enabled).put(key + "Time", minute);
    } catch (Exception e) {
      return;
    }
    if (act("options", "data", o)) extras();
    if (enabled && !Alarms.allowed(a)) request.accept("permission");
  }

  void prayer() {
    act("state");
    begin(1, "Prayer", state.optString("zone"), null, true);
    LinearLayout times = panel(body);
    title(times, "Your salah");
    for (int i = 0; i < 5; i++) {
      final int index = i;
      final boolean marked = (state.optInt("prayed") & (1 << i)) != 0;
      String time = configured() ? clock(state.optJSONArray("minutes").optInt(i)) : "";
      row(
          times,
          Times.NAMES[i] + (marked ? "   ✓" : ""),
          done(i)
              ? "Page " + state.optJSONObject("read").optInt("" + i) + " read"
              : marked ? "Prayed" : "Tap when prayed",
          time,
          () -> {
            if (act("prayed", "index", index, "day", state.optString("day"), "on", !marked))
              prayer();
          });
    }
    primary(
        body,
        configured() ? "Edit prayer times" : "Set prayer times",
        () ->
            choose(
                "Prayer times",
                new String[] {"Calculate by city", "Use my mosque’s fixed times"},
                i -> {
                  if (i == 0) city();
                  else manual();
                }));
    if (!configured()) {
      sub(
          body,
          state.optBoolean("reviewSchedule")
              ? "Check your time zone and update your city or mosque times. You can still read and"
                    + " choose each prayer manually."
              : "You can still read and select each prayer manually. Set local times to enable"
                    + " reminders.");
      return;
    }
    LinearLayout reading = panel(body);
    title(reading, "Reading reminders");
    final boolean enabled = state.optBoolean("alerts");
    row(
        reading,
        "After salah",
        "Tap a prayer to set its delay",
        enabled ? "On" : "Off",
        () -> {
          if (act("alerts", "on", !enabled)) prayer();
          if (!enabled && !Alarms.allowed(a)) request.accept("permission");
        });
    for (int i = 0; i < 5; i++) {
      final int x = i;
      final int delay = state.optJSONArray("delays").optInt(i);
      final int at = state.optJSONArray("remind").optInt(i, -1);
      row(
          reading,
          Times.NAMES[i],
          at < 0 ? "Off or outside window" : clock(at),
          state.optJSONArray("enabled").optBoolean(i) ? "+" + delay + " min" : "Off",
          () ->
              choose(
                  Times.NAMES[x],
                  new String[] {"Set delay in minutes", "Turn off this prayer"},
                  j -> {
                    if (j == 1) {
                      if (act("delay", "index", x, "delay", delay, "on", false)) prayer();
                      return;
                    }
                    number(
                        "Minutes after " + Times.NAMES[x],
                        delay,
                        0,
                        60,
                        n -> {
                          if (act("delay", "index", x, "delay", n, "on", true)) prayer();
                        });
                  }));
    }
    if (!Alarms.allowed(a))
      primary(body, "Allow notifications", () -> request.accept("permission"));
    else
      link(
          body,
          "Send a test reminder",
          () ->
              announce(
                  Alarms.test(a)
                      ? "Test reminder sent"
                      : "Check the current prayer and notification settings."));
    if (!Alarms.precise(a)) link(body, "Allow precise timing", () -> request.accept("precise"));
    sub(
        body,
        "Verify your times against the local mosque. Android may delay alerts to save battery.");
  }

  final String[] cities = {
    "Abeokuta",
    "Abuja",
    "Accra",
    "Akure",
    "Benin City",
    "Dubai",
    "Ibadan",
    "Ilorin",
    "Jos",
    "Kaduna",
    "Kano",
    "Katsina",
    "Lagos",
    "London",
    "Madinah",
    "Maiduguri",
    "Makkah",
    "Minna",
    "New York",
    "Ogbomoso",
    "Osogbo",
    "Port Harcourt",
    "Sokoto",
    "Zaria"
  };
  final double[][] points = {
    {7.1475, 3.3619},
    {9.0765, 7.3986},
    {5.60, -.187},
    {7.2526, 5.1931},
    {6.335, 5.6037},
    {25.2048, 55.2708},
    {7.3775, 3.947},
    {8.4966, 4.5421},
    {9.93, 8.89},
    {10.51, 7.4167},
    {12.0022, 8.592},
    {12.99, 7.6},
    {6.5244, 3.3792},
    {51.5072, -.1276},
    {24.47, 39.6111},
    {11.831, 13.151},
    {21.4225, 39.8262},
    {9.61, 6.55},
    {40.7128, -74.006},
    {8.133, 4.25},
    {7.77, 4.56},
    {4.8156, 7.0498},
    {13.06, 5.24},
    {11.08, 7.71}
  };

  void city() {
    String[] names = cities;
    double[][] coords = points;
    String[] methods = {
      "Muslim World League",
      "Egyptian General Authority",
      "Karachi",
      "North America",
      "Moonsighting Committee",
      "Singapore"
    };
    choose(
        "Choose a nearby city",
        names,
        i ->
            choose(
                "Calculation method",
                methods,
                m ->
                    choose(
                        "Asr",
                        new String[] {"Standard", "Hanafi"},
                        asr -> {
                          confirmTimes(
                              "fixed",
                              false,
                              "lat",
                              coords[i][0],
                              "lon",
                              coords[i][1],
                              "method",
                              m,
                              "hanafi",
                              asr == 1,
                              "page",
                              Math.max(1, page()));
                        })));
  }

  void manual() {
    int[] mins = {300, 780, 960, 1125, 1200};
    begin(1, "Prayer times", "Fixed times repeat daily", this::prayer, false);
    LinearLayout box = panel(body);
    for (int i = 0; i < 5; i++) {
      final int ix = i;
      if (configured()) mins[i] = state.optJSONArray("minutes").optInt(i, mins[i]);
      TextView time = button(box, Times.NAMES[i] + "    " + clock(mins[i]), () -> {}, PALE);
      click(
          time,
          () ->
              new TimePickerDialog(
                      a,
                      (v, h, m) -> {
                        mins[ix] = h * 60 + m;
                        time.setText(Times.NAMES[ix] + "    " + clock(mins[ix]));
                      },
                      mins[ix] / 60,
                      mins[ix] % 60,
                      false)
                  .show());
      gap(box, 8);
    }
    sub(
        body,
        "Tap each time to match your local mosque. These values repeat until you change them.");
    primary(
        body,
        "Review timetable",
        () -> {
          JSONArray array = new JSONArray();
          for (int n : mins) array.put(n);
          confirmTimes("fixed", true, "manual", array, "page", Math.max(1, page()));
        });
  }

  void confirmTimes(Object... fields) {
    JSONObject old = state;
    if (!act("preview", fields)) return;
    JSONArray list = state.optJSONArray("minutes");
    StringBuilder info = new StringBuilder();
    for (int i = 0; i < 5; i++)
      info.append(Times.NAMES[i]).append("     ").append(clock(list.optInt(i))).append("\n");
    state = old;
    dialog()
        .setTitle("Review local times")
        .setMessage(info.toString())
        .setNegativeButton("Cancel", null)
        .setPositiveButton(
            "Save",
            (d, w) -> {
              if (act("setup", fields)) prayer();
            })
        .show();
  }
}
