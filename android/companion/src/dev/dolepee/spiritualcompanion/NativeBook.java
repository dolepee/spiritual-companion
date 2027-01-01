package dev.dolepee.spiritualcompanion;

import static dev.dolepee.spiritualcompanion.NativeCompanion.*;

import android.app.*;
import android.graphics.*;
import android.view.*;
import android.widget.*;
import android.widget.LinearLayout.LayoutParams;
import java.io.*;
import org.json.*;

/** Native single-page reader, backed by the same approved page index, text and SQLite journal. */
final class NativeBook {
  final NativeCompanion ui;
  final JSONArray chapters;
  final PageSurahs pageSurahs;
  final JSONObject index;
  JSONObject meanings, arabic, tafsir;
  int mode = -1, p = 0, chapter;
  String day, slot;
  boolean textMode;

  NativeBook(NativeCompanion owner) throws Exception {
    ui = owner;
    try (BufferedReader reader = ui.asset("content.js")) {
      chapters = new JSONArray(value(reader.readLine()));
      index = new JSONObject(value(reader.readLine()));
    }
    try (BufferedReader reader = ui.asset("page-surahs.json")) {
      pageSurahs = new PageSurahs(reader.readLine());
    }
  }

  String title(int n) {
    return index.optJSONArray(String.valueOf(n)).optString(0);
  }

  String range(int n) {
    return index.optJSONArray(String.valueOf(n)).optString(1);
  }

  String name(int n) {
    return chapters.optJSONArray(n - 1).optString(0);
  }

  int start(int n) {
    return chapters.optJSONArray(n - 1).optInt(1);
  }

  String status() {
    try {
      JSONObject v = ui.pages.status();
      return v.optBoolean("checking")
          ? "Checking " + v.optInt("progress") + " of 604"
          : v.optBoolean("repair") && !v.optBoolean("busy")
              ? "Check printed pages"
              : v.optBoolean("ready")
                  ? "604 printed pages saved"
                  : v.optBoolean("busy")
                      ? "Saving " + v.optInt("progress") + " of 604"
                      : v.optBoolean("available")
                          ? "Reading from the Test app"
                          : "Add printed pages";
    } catch (Exception e) {
      return "Add printed pages";
    }
  }

  void importSheet() {
    ui.begin(4, "Madinah Mushaf", "Hafs  ·  604 pages", ui::settings, false);
    int ticket = ui.generation;
    LinearLayout card = ui.panel(ui.body);
    ui.title(card, status());
    try {
      JSONObject v = ui.pages.status();
      if (v.optBoolean("ready")) {
        ui.sub(
            card,
            v.optBoolean("verified")
                ? "All 604 printed pages passed the check."
                : "Your printed pages are available offline.");
        ui.primary(
            card,
            "Check saved pages",
            () -> {
              ui.pages.verify();
              importSheet();
            });
      } else if (v.optBoolean("busy")) {
        ui.progress(card, v.optInt("progress"), 604);
        ui.sub(card, "You can read while the printed pages are being saved.");
        ui.handler.postDelayed(
            () -> {
              if (!ui.closed && ticket == ui.generation) importSheet();
            },
            1600);
      } else {
        String issue = v.optString("issue");
        if (!issue.isEmpty()) ui.sub(card, issue);
        ui.sub(
            card,
            "Select your downloaded Test APK in Downloads or WhatsApp Documents. Keep about 220 MB"
                + " free. This reads the printed pages locally.");
        ui.primary(card, "Choose original APK", () -> ui.pages.choose(ui.a));
      }
    } catch (Exception e) {
      ui.sub(card, "Please try again.");
    }
    ui.link(ui.foot, "Back to Settings", ui::settings);
  }

  void library() {
    ui.act("state");
    mode = -1;
    ui.begin(2, "Quran", "Madinah Mushaf  ·  Hafs", null, true);
    LinearLayout main = ui.panel(ui.body);
    ui.eyebrow(main, "Continue my reading");
    if (ui.page() != 0) {
      ui.title(main, title(ui.page()));
      ui.sub(main, "Page " + ui.page() + "  ·  " + range(ui.page()));
      ui.primary(main, "Continue on page " + ui.page(), () -> openMain(false));
    } else ui.primary(main, "Begin again", this::restart);
    ui.gap(ui.body, 14);
    ui.title(ui.body, "Free reading");
    ui.sub(
        ui.body,
        ui.page() == 0
            ? "Your completed reading stays saved."
            : "Your main reading stays on page " + ui.page() + ".");
    LinearLayout quick = ui.group(ui.body, true, 0, 0);
    ui.side(quick, "Al-Kahf", () -> surah(18), false);
    ui.side(quick, "Go to page", () -> ui.number("Go to page", 1, 1, 604, n -> free(n, 0)), false);
    JSONObject places = ui.state.optJSONObject("places");
    int saved = places.optInt("page");
    if (saved > 0)
      ui.row(
          ui.body,
          "Continue free reading",
          "Page " + saved,
          "›",
          () -> free(saved, places.optInt("chapter")));
    ui.link(
        ui.body,
        "Find a surah",
        () -> {
          String[] names = new String[114];
          for (int i = 0; i < 114; i++) names[i] = (i + 1) + "   " + name(i + 1);
          ui.find("Find a surah", "Name or surah number", names, null, i -> surah(i + 1));
        });
    LinearLayout list = ui.panel(ui.body);
    for (int j = 1; j <= 114; j++) {
      final int i = j;
      ui.row(list, i + "   " + name(i), "", "Page " + start(i) + "  ›", () -> surah(i));
    }
  }

  void surah(int n) {
    int saved = ui.state.optJSONObject("places").optInt("" + n, 0);
    if (saved != start(n) && pageSurahs.focus(saved, n) != 0) {
      ui.choose(
          name(n),
          new String[] {"Resume on page " + saved, "Begin on page " + start(n)},
          which -> free(which == 0 ? saved : start(n), n));
    } else free(start(n), n);
  }

  void free(int number, int c) {
    if (number < 1 || number > 604) return;
    c = pageSurahs.focus(number, c);
    if (!ui.act("browse", "page", number, "chapter", c)) return;
    chapter = c;
    p = number;
    mode = 2;
    textMode = ui.state.optJSONObject("options").optBoolean("textReader");
    reader();
  }

  void openMain(boolean prayer) {
    ui.act("state");
    p = ui.page();
    if (p == 0) {
      restart();
      return;
    }
    mode = prayer && !ui.complete() ? 0 : 1;
    chapter = 0;
    day = ui.state.optString("day");
    slot = ui.state.optString("slot");
    textMode = ui.state.optJSONObject("options").optBoolean("textReader");
    reader();
  }

  void restart() {
    ui.dialog()
        .setTitle("Start again on page 1?")
        .setMessage("Your reading history stays saved.")
        .setNegativeButton("Cancel", null)
        .setPositiveButton(
            "Start",
            (d, i) -> {
              if (ui.act("restart")) ui.home();
            })
        .show();
  }

  void returnTo() {
    if (mode < 0) library();
    else reader();
  }

  void reader() {
    final int number = p;
    final int readerMode = mode;
    final int focusSurah = readerMode == 2 ? chapter : 0;
    String line =
        mode == 0
            ? (ui.configured() ? "After " + Times.NAMES[ui.state.optInt("index")] : "After salah")
            : mode == 1 ? "My reading" : "Free reading";
    ui.begin(
        2,
        chapter > 0 ? name(chapter) : title(number),
        line + "  ·  Page " + number,
        mode == 0 ? ui::home : this::library,
        false);
    final int ticket = ui.generation;
    final LinearLayout body = ui.body, foot = ui.foot;
    ui.sub(body, "Opening page " + number + "…");
    boolean preferred = !textMode;
    try {
      preferred &= ui.pages.status().optBoolean("available");
    } catch (Exception e) {
      preferred = false;
    }
    final boolean print = preferred;
    ui.worker.post(
        () -> {
          Bitmap result = null;
          JSONArray lines = null;
          if (print) {
            try (InputStream in = ui.pages.page(number)) {
              BitmapFactory.Options opts = new BitmapFactory.Options();
              opts.inPreferredConfig = Bitmap.Config.RGB_565;
              result = BitmapFactory.decodeStream(in, null, opts);
            } catch (Exception ignored) {
            }
          }
          if (result == null) {
            try {
              if (arabic == null)
                try (BufferedReader r = ui.asset("study.js")) {
                  arabic = new JSONObject(value(r.readLine()));
                  tafsir = new JSONObject(value(r.readLine()));
                }
              if (meanings == null)
                try (BufferedReader r = ui.asset("meanings.js")) {
                  meanings = new JSONObject(value(r.readLine()));
                }
              lines = meanings.getJSONArray(String.valueOf(number));
            } catch (Exception ignored) {
            }
          }
          final Bitmap image = result;
          final JSONArray verses = lines;
          ui.handler.post(
              () -> {
                if (ui.closed || ticket != ui.generation) {
                  if (image != null) image.recycle();
                  return;
                }
                body.removeAllViews();
                if (image != null) {
                  ui.scroll.setVisibility(View.GONE);
                  LinearLayout tools = ui.group(foot, true, 0, 0);
                  TextView less = ui.link(tools, "−", () -> {});
                  less.setContentDescription("Zoom out");
                  less.setLayoutParams(ui.lp(44, 48));
                  less.setTextSize(22);
                  TextView value = ui.text(tools, "100%", 14, INK, ui.bold);
                  value.setGravity(Gravity.CENTER);
                  value.setLayoutParams(ui.lp(57, 48));
                  TextView more = ui.link(tools, "+", () -> {});
                  more.setContentDescription("Zoom in");
                  more.setLayoutParams(ui.lp(44, 48));
                  more.setTextSize(22);
                  String pref = ui.state.optJSONObject("options").optString("printFit", "frame");
                  ImagePage frame = new ImagePage(ui.a, image, number, pref, value, less, more);
                  frame.setContentDescription(
                      "Printed Madinah Mushaf, page "
                          + number
                          + ". Tap for Focus or pinch to zoom.");
                  ui.root.addView(frame, 1, new LayoutParams(MATCH, 0, 1));
                  ui.click(
                      less,
                      () ->
                          frame.scale(
                              frame.width / 1.2f, frame.getWidth() / 2f, frame.getHeight() / 2f));
                  ui.click(
                      more,
                      () ->
                          frame.scale(
                              frame.width * 1.2f, frame.getWidth() / 2f, frame.getHeight() / 2f));
                  ui.weighted(ui.link(tools, "Fit", () -> frame.fit("whole")), 0);
                  TextView focus = ui.link(tools, "Focus", () -> {});
                  ui.weighted(focus, 0);
                  focus.setPadding(0, 0, 0, 0);
                  final View header = ui.root.getChildAt(0);
                  Runnable exitPage = ui.previous;
                  Runnable switchMode =
                      () -> {
                        if (ticket != ui.generation) return;
                        boolean close = header.getVisibility() == View.VISIBLE;
                        header.setVisibility(close ? View.GONE : View.VISIBLE);
                        for (int i = 1; i < foot.getChildCount(); i++)
                          foot.getChildAt(i).setVisibility(close ? View.GONE : View.VISIBLE);
                        focus.setText(close ? "Exit" : "Focus");
                        focus.setContentDescription(
                            close ? "Exit full screen" : "Full-screen reading");
                        frame.fit(close ? "lines" : pref);
                      };
                  ui.previous =
                      () -> {
                        if (header.getVisibility() == View.GONE) switchMode.run();
                        else exitPage.run();
                      };
                  ui.click(frame, switchMode);
                  ui.click(focus, switchMode);
                } else if (verses != null) {
                  boolean available = false;
                  try {
                    available = ui.pages.status().optBoolean("available");
                  } catch (Exception ignored) {
                  }
                  if (!available || print) ui.link(body, "Add printed pages", this::importSheet);
                  for (int i = 0; i < verses.length(); i++) {
                    JSONArray item = verses.optJSONArray(i);
                    String ref = item.optString(0);
                    if (focusSurah != 0 && !ref.startsWith(focusSurah + ":")) continue;
                    ui.eyebrow(body, ref);
                    ui.arabic(body, arabic.optString(ref));
                    ui.disclosure(
                        body,
                        "English meaning",
                        item.optString(1),
                        ui.state.optJSONObject("options").optBoolean("showEnglish"));
                    if (tafsir != null && tafsir.has(ref)) {
                      TextView heading =
                          ui.text(body, "Tafsir al-Muyassar    +", 15, BASE, ui.bold);
                      heading.setMinHeight(ui.dp(44));
                      LinearLayout note = ui.group(body, false, 0, 0);
                      note.setVisibility(View.GONE);
                      ui.click(
                          heading,
                          () -> {
                            boolean show = note.getVisibility() != View.VISIBLE;
                            if (show && note.getChildCount() == 0)
                              ui.arabic(note, tafsir.optString(ref));
                            heading.setText("Tafsir al-Muyassar" + (show ? "    −" : "    +"));
                            note.setVisibility(show ? View.VISIBLE : View.GONE);
                          });
                    }
                  }
                } else {
                  ui.title(body, "Page unavailable");
                  ui.primary(body, "Try again", this::reader);
                  ui.link(body, "Check printed pages", this::importSheet);
                  return;
                }
                String notes =
                    readerMode == 2
                        ? (ui.page() > 0
                            ? "Page " + ui.page() + " stays saved"
                            : "Main reading complete")
                        : range(number);

                TextView caption = ui.text(foot, notes, 13, MUTED, ui.regular);
                caption.setGravity(Gravity.CENTER);
                if (readerMode == 2) {
                  LinearLayout nav = ui.group(foot, true, 0, 0);
                  if (number > 1)
                    ui.side(nav, "‹  " + (number - 1), () -> free(number - 1, chapter), false);
                  ui.side(nav, "Close", this::library, true);
                  if (number < 604)
                    ui.side(nav, (number + 1) + "  ›", () -> free(number + 1, chapter), false);
                } else {
                  ui.button(
                      foot,
                      (readerMode == 0
                          ? "Mark page " + number + " as read"
                          : "Finish page " + number),
                      () -> {
                        if (readerMode == 0) mark(number);
                        else advance(number);
                      },
                      BASE);
                }
                LinearLayout lower = ui.group(foot, true, 0, 0);
                if (image != null)
                  ui.weighted(
                      ui.link(
                          lower,
                          "Read by ayah",
                          () -> {
                            textMode = true;
                            reader();
                          }),
                      0);
                else
                  ui.weighted(
                      ui.link(
                          lower,
                          "Printed page",
                          () -> {
                            try {
                              if (!ui.pages.status().optBoolean("available")) {
                                importSheet();
                                return;
                              }
                            } catch (Exception e) {
                              return;
                            }
                            textMode = false;
                            reader();
                          }),
                      0);
                if (readerMode == 0)
                  ui.weighted(ui.link(lower, "Outside salah", () -> openMain(false)), 0);
                if (readerMode == 2
                    && number == ui.page()
                    && image == null
                    && pageSurahs.partial(number, focusSurah)) {
                  ui.weighted(ui.link(lower, "Read full page", () -> openMain(false)), 0);
                } else if (readerMode == 2 && number == ui.page()) {
                  ui.weighted(
                      ui.link(
                          lower,
                          "Count in main",
                          () -> {
                            ui.dialog()
                                .setTitle("Finish page " + number + "?")
                                .setMessage("This advances your main reading.")
                                .setNegativeButton("Cancel", null)
                                .setPositiveButton("Finish", (box, w) -> advance(number))
                                .show();
                          }),
                      0);
                }
                if (readerMode == 1 && !ui.complete())
                  ui.weighted(ui.link(lower, "After salah", () -> openMain(true)), 0);
              });
        });
  }

  void mark(int n) {
    if (ui.configured()) {
      commit(n, ui.state.optInt("index"), slot);
      return;
    }
    java.util.ArrayList<String> choices = new java.util.ArrayList<>();
    for (int i = 0; i < 5; i++) if (!ui.done(i)) choices.add(Times.NAMES[i]);
    if (choices.isEmpty()) {
      ui.home();
      return;
    }
    ui.choose(
        "Which prayer?",
        choices.toArray(new String[0]),
        i -> {
          String name = choices.get(i);
          commit(n, java.util.Arrays.asList(Times.NAMES).indexOf(name), day + "/" + name);
        });
  }

  void commit(int n, int index, String session) {
    if (ui.act("mark", "page", n, "index", index, "slot", session)) success(n);
    else ui.home();
  }

  void advance(int n) {
    if (ui.act("advance", "page", n)) success(n);
    else ui.home();
  }

  void success(int n) {
    ui.begin(0, "Reading saved", "", ui::home, false);
    LinearLayout panel = ui.panel(ui.body);
    ui.title(panel, "Page " + n + " read");
    ui.sub(
        panel,
        ui.page() > 0
            ? "Your next page is " + ui.page() + "."
            : "Alhamdulillah. You’ve reached the end of the Mushaf.");
    ui.primary(panel, "Back to Home", ui::home);
    if (ui.page() > 0) ui.link(panel, "Keep reading", () -> openMain(false));
    final String ticket = ui.state.optString("undoTicket");
    if (!ticket.isEmpty())
      ui.link(
          panel,
          "Undo reading",
          () ->
              ui.dialog()
                  .setTitle("Return to page " + n + "?")
                  .setMessage(
                      "Only this last reading will be removed. Prayer marks and Adhkar stay saved.")
                  .setNegativeButton("Cancel", null)
                  .setPositiveButton(
                      "Undo",
                      (box, which) -> {
                        if (ui.act("undoReading", "ticket", ticket)) ui.home();
                      })
                  .show());
  }

  // A page is drawn from the verified bitmap. Never resample or write back
  // the stored image. Each gesture keeps the point under the fingers stable.
  static final class ImagePage extends View {
    final Paint paint = new Paint(Paint.ANTI_ALIAS_FLAG | Paint.FILTER_BITMAP_FLAG);
    final Bitmap image;
    final GestureDetector taps;
    final ScaleGestureDetector pinch;
    final float middle, ratio;
    final boolean opening;
    final TextView percent, minus, plus;
    float width, offsetX, offsetY, focalX, focalY;
    String profile;
    boolean multi;

    ImagePage(
        Activity a,
        Bitmap bitmap,
        int number,
        String fit,
        TextView value,
        TextView smaller,
        TextView bigger) {
      super(a);
      image = bitmap;
      profile = fit;
      percent = value;
      minus = smaller;
      plus = bigger;
      ratio = (float) image.getHeight() / image.getWidth();
      opening = number <= 2;
      middle = opening ? (number == 2 ? .63f : .37f) : (number % 2 == 0 ? .561f : .439f);
      setBackgroundColor(Color.WHITE);
      setFocusable(true);
      setClickable(true);
      taps =
          new GestureDetector(
              a,
              new GestureDetector.SimpleOnGestureListener() {
                @Override
                public boolean onDown(MotionEvent e) {
                  return true;
                }

                @Override
                public boolean onSingleTapConfirmed(MotionEvent e) {
                  if (!multi) performClick();
                  return true;
                }

                @Override
                public boolean onDoubleTap(MotionEvent e) {
                  if (width > lineWidth() * 1.2f) fit("frame");
                  else scale(width * 1.6f, e.getX(), e.getY());
                  return true;
                }

                @Override
                public boolean onScroll(MotionEvent e, MotionEvent end, float dx, float dy) {
                  if (!pinch.isInProgress()) {
                    profile = "custom";
                    offsetX -= dx;
                    offsetY -= dy;
                    clamp();
                    invalidate();
                  }
                  return true;
                }
              });
      pinch =
          new ScaleGestureDetector(
              a,
              new ScaleGestureDetector.SimpleOnScaleGestureListener() {
                @Override
                public boolean onScaleBegin(ScaleGestureDetector d) {
                  focalX = d.getFocusX();
                  focalY = d.getFocusY();
                  return true;
                }

                @Override
                public boolean onScale(ScaleGestureDetector d) {
                  scale(width * d.getScaleFactor(), focalX, focalY);
                  offsetX += d.getFocusX() - focalX;
                  offsetY += d.getFocusY() - focalY;
                  focalX = d.getFocusX();
                  focalY = d.getFocusY();
                  clamp();
                  invalidate();
                  return true;
                }
              });
      pinch.setQuickScaleEnabled(false);
    }

    float minWidth() {
      return Math.min(getWidth(), getHeight() / ratio);
    }

    float lineWidth() {
      return getWidth() * (opening ? 2.12f : 1.415f);
    }

    void fit(String mode) {
      profile = mode;
      if (getWidth() == 0 || getHeight() == 0) return;
      if ("whole".equals(mode)) {
        width = minWidth();
        offsetX = offsetY = 0;
      } else if ("lines".equals(mode)) {
        width = lineWidth();
        offsetX = (.5f - middle) * width;
        float top = Math.max(0, (getHeight() - width * ratio * (opening ? .54f : .85f)) / 2f);
        offsetY = top - getHeight() * .5f + width * ratio * (.5f - (opening ? .23f : .075f));
      } else {
        width =
            Math.min(
                getWidth() / (opening ? .575f : .795f),
                getHeight() / (ratio * (opening ? .614f : .905f)));
        offsetX = (.5f - middle) * width;
        offsetY = .005f * width * ratio;
      }
      update();
    }

    void clamp() {
      float limitX = Math.max(0, (width - getWidth()) * .5f);
      float limitY = Math.max(0, (width * ratio - getHeight()) * .5f);
      offsetX = Math.max(-limitX, Math.min(limitX, offsetX));
      offsetY = Math.max(-limitY, Math.min(limitY, offsetY));
    }

    void update() {
      clamp();
      invalidate();
      String label = Math.round(100 * width / Math.max(minWidth(), 1)) + "%";
      if (!label.contentEquals(percent.getText())) percent.setText(label);
      minus.setEnabled(width > minWidth() + .2f);
      plus.setEnabled(width < getWidth() * 5f - .2f);
      minus.setAlpha(minus.isEnabled() ? 1f : .4f);
      plus.setAlpha(plus.isEnabled() ? 1f : .4f);
    }

    void scale(float wanted, float x, float y) {
      if (width == 0) return;
      profile = "custom";
      float next = Math.max(minWidth(), Math.min(getWidth() * 5f, wanted)), factor = next / width;
      offsetX = offsetX * factor + (x - getWidth() * .5f) * (1 - factor);
      offsetY = offsetY * factor + (y - getHeight() * .5f) * (1 - factor);
      width = next;
      update();
    }

    @Override
    protected void onSizeChanged(int w, int h, int oldW, int oldH) {
      if (w == 0 || h == 0) return;
      if (!"custom".equals(profile) || oldW == 0) {
        fit(profile);
        return;
      }
      float factor = (float) w / oldW;
      width *= factor;
      offsetX *= factor;
      offsetY *= factor;
      scale(width, w * .5f, h * .5f);
    }

    @Override
    public boolean onTouchEvent(MotionEvent e) {
      if (e.getActionMasked() == MotionEvent.ACTION_DOWN) multi = false;
      if (e.getPointerCount() > 1) multi = true;
      pinch.onTouchEvent(e);
      taps.onTouchEvent(e);
      return true;
    }

    @Override
    public boolean performClick() {
      return super.performClick();
    }

    @Override
    protected void onDraw(Canvas c) {
      float height = width * ratio;
      float x = (getWidth() - width) * .5f + offsetX, y = (getHeight() - height) * .5f + offsetY;
      c.drawBitmap(image, null, new RectF(x, y, x + width, y + height), paint);
    }
  }
}
