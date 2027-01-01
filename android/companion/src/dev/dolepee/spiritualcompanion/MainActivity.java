package dev.dolepee.spiritualcompanion;

import android.app.Activity;
import android.content.*;
import android.net.Uri;
import android.os.*;
import android.provider.Settings;
import android.view.*;
import android.webkit.*;
import android.widget.*;
import java.io.*;
import java.util.*;
import org.json.*;

public final class MainActivity extends Activity {
  private WebView web;
  private NativeCompanion fallback;
  private FrameLayout shell;
  private TextView starting;
  private boolean basicRendering;

  private String displayKey() {
    try {
      android.content.pm.PackageInfo installed = WebView.getCurrentWebViewPackage();
      return installed == null ? "missing" : installed.packageName + "/" + installed.versionName;
    } catch (Exception ignored) {
      return "missing";
    }
  }

  private SharedPreferences rendering() {
    return getSharedPreferences("display_engine", MODE_PRIVATE);
  }

  private void retryInterface() {
    rendering().edit().remove("fallback_for").apply();
    getIntent().removeExtra("nativeReading");
    getIntent().putExtra("basicRendering", true);
    recreate();
  }

  private void recover() {
    if (isFinishing() || isDestroyed() || fallback != null) return;
    ready = false;
    if (web != null) {
      WebView old = web;
      web = null;
      shell.removeView(old);
      try {
        old.destroy();
      } catch (RuntimeException ignored) {
      }
    }
    try {
      fallback =
          new NativeCompanion(
              this, shell, pages, this::retryInterface, this::refreshReminders, this::ask);
      if (!getIntent().getBooleanExtra("nativeReading", false))
        rendering().edit().putString("fallback_for", displayKey()).apply();
      android.util.Log.i("CompanionApp", "Android reading interface ready");
      notifyUi();
    } catch (Exception unavailable) {
      android.util.Log.w("CompanionApp", "Android reader unavailable", unavailable);
      TextView t = new TextView(this);
      t.setTextColor(0xffffffff);
      t.setGravity(Gravity.CENTER);
      t.setTextSize(17);
      t.setText("Spiritual Companion\nTap to try again.");
      t.setOnClickListener(v -> retryInterface());
      shell.removeAllViews();
      shell.addView(t);
    }
  }

  private Pages pages;
  private Recitation audio;
  private Locate location;
  private boolean ready;
  private String pending, pendingAction;
  private static final String BASE = "https://appassets.androidplatform.net/";
  private static final String HOME = BASE + "index.html";

  private void capture(Intent intent) {
    if (intent != null
        && Arrays.asList("daily", "prayer", "morning", "evening", "friday")
            .contains(intent.getStringExtra("open"))) {
      pendingAction = intent.getStringExtra("open");
      intent.removeExtra("open");
      pending = null;
    }
    if (intent != null && "read".equals(intent.getStringExtra("open"))) {
      pendingAction = null;
      String slot = intent.getStringExtra("slot");
      if (slot != null && slot.matches("[0-9]{4}-[0-9]{2}-[0-9]{2}/[A-Za-z]{3,8}")) pending = slot;
      intent.removeExtra("open");
      intent.removeExtra("slot");
    }
  }

  private void notifyUi() {
    if (fallback != null) {
      fallback.resume(pending, pendingAction);
      pending = null;
      pendingAction = null;
      return;
    }
    if (!ready || web == null) return;
    String slot = pending;
    pending = null;
    if (pendingAction != null) {
      String action = pendingAction;
      pendingAction = null;
      web.evaluateJavascript(
          "if(window.openWorship)openWorship(" + JSONObject.quote(action) + ")", null);
      return;
    }
    web.evaluateJavascript(
        "if(window.resumeApp)resumeApp(" + JSONObject.quote(slot == null ? "" : slot) + ")", null);
  }

  private static WebResourceResponse empty() {
    return new WebResourceResponse(
        "text/plain",
        "UTF-8",
        404,
        "Not Found",
        Collections.emptyMap(),
        new ByteArrayInputStream(new byte[0]));
  }

  @Override
  public void onCreate(Bundle state) {
    super.onCreate(state);
    capture(getIntent());
    shell = new FrameLayout(this);
    shell.setBackgroundColor(0xff103e38);
    if (Build.VERSION.SDK_INT >= 30) {
      getWindow().setDecorFitsSystemWindows(false);
      shell.setOnApplyWindowInsetsListener(
          (v, w) -> {
            android.graphics.Insets i =
                w.getInsets(
                    WindowInsets.Type.systemBars()
                        | WindowInsets.Type.displayCutout()
                        | WindowInsets.Type.ime());
            v.setPadding(i.left, i.top, i.right, i.bottom);
            return WindowInsets.CONSUMED;
          });
    }
    location =
        new Locate(
            this,
            result -> {
              if (ready && web != null)
                web.evaluateJavascript(
                    "if(window.located)located(" + result.toString() + ")", null);
            });
    pages = Pages.forApp(this);
    audio =
        new Recitation(
            this,
            status -> {
              if (ready && web != null)
                web.evaluateJavascript(
                    "if(window.audioUpdate)audioUpdate(" + status.toString() + ")", null);
            });
    setContentView(shell);
    starting = new TextView(this);
    starting.setGravity(Gravity.CENTER);
    starting.setTextColor(0xfffff0d5);
    starting.setBackgroundColor(0xff103e38);
    starting.setTextSize(26);
    starting.setTypeface(android.graphics.Typeface.SERIF);
    starting.setText("Spiritual Companion");
    shell.addView(starting, new FrameLayout.LayoutParams(-1, -1));
    if (getIntent().getBooleanExtra("nativeReading", false)
        || displayKey().equals(rendering().getString("fallback_for", ""))) {
      recover();
      return;
    }
    try {
      loadInterface();
      shell.postDelayed(
          () -> {
            if (ready || web == null || isFinishing() || isDestroyed()) return;
            starting.setText("Spiritual Companion\n\nTap to open the offline reader");
            starting.setTextSize(21);
            starting.setOnClickListener(view -> recover());
          },
          2800);
      shell.postDelayed(
          () -> {
            if (!ready && web != null && !isFinishing() && !isDestroyed()) recover();
          },
          14500);
    } catch (RuntimeException fatal) {
      recover();
    }
  }

  private void loadInterface() {
    basicRendering = getIntent().getBooleanExtra("basicRendering", false);
    web = new WebView(this);
    if (basicRendering) web.setLayerType(View.LAYER_TYPE_SOFTWARE, null);
    web.setBackgroundColor(0xff103e38);
    shell.addView(web, 0, new FrameLayout.LayoutParams(-1, -1));
    WebSettings w = web.getSettings();
    w.setAllowContentAccess(false);
    w.setAllowFileAccess(false);
    w.setJavaScriptEnabled(true);
    w.setMixedContentMode(WebSettings.MIXED_CONTENT_NEVER_ALLOW);
    w.setBlockNetworkLoads(true);
    web.setWebViewClient(
        new WebViewClient() {
          @Override
          public boolean shouldOverrideUrlLoading(WebView v, WebResourceRequest r) {
            return true;
          }

          @Override
          public WebResourceResponse shouldInterceptRequest(WebView v, WebResourceRequest r) {
            String url = r.getUrl().toString();
            if (!url.startsWith(BASE)) return empty();
            String path = url.substring(BASE.length());
            if (!path.matches("index[.]html|[a-z]+[.]ttf|pages/[0-9]{1,3}[.]webp|[a-z]+[.]js"))
              return empty();
            String mime =
                path.endsWith("webp")
                    ? "image/webp"
                    : path.endsWith("ttf")
                        ? "font/ttf"
                        : path.endsWith("js") ? "application/javascript" : "text/html";
            try {
              InputStream in =
                  path.startsWith("pages/")
                      ? pages.page(Integer.parseInt(path.substring(6, path.length() - 5)))
                      : getAssets().open(path);
              return new WebResourceResponse(
                  mime,
                  (path.endsWith("js") || path.endsWith("html")) ? "UTF-8" : null,
                  200,
                  "OK",
                  Collections.singletonMap("Cache-Control", "no-store"),
                  in);
            } catch (Exception ex) {
              return empty();
            }
          }

          @Override
          public boolean onRenderProcessGone(WebView v, RenderProcessGoneDetail d) {
            android.util.Log.w("CompanionApp", "Android WebView renderer stopped.");
            if (v == web) recover();
            return true;
          }

          @Override
          public void onReceivedError(
              WebView v, WebResourceRequest request, WebResourceError error) {
            if (request.isForMainFrame() && v == web) {
              android.util.Log.w(
                  "CompanionApp", "Main document unavailable: " + error.getErrorCode());
              shell.post(
                  () -> {
                    if (v == web) recover();
                  });
            }
          }

          @Override
          public void onPageFinished(WebView v, String url) {
            if (!HOME.equals(url) || v != web) return;
            v.evaluateJavascript(
                "typeof window.resumeApp==='function' && !!document.querySelector('#screen>*')",
                loaded -> {
                  if (v != web || isFinishing() || isDestroyed()) return;
                  if (!"true".equals(loaded)) {
                    android.util.Log.w("CompanionApp", "Unable to open the main screen.");
                    recover();
                    return;
                  }
                  shell.removeView(starting);
                  ready = true;
                  notifyUi();
                  pages.startIfAvailable();
                  android.util.Log.i("CompanionApp", "Interface ready");
                });
          }
        });
    web.setWebChromeClient(
        new WebChromeClient() {
          @Override
          public boolean onConsoleMessage(ConsoleMessage e) {
            if (e.messageLevel() == ConsoleMessage.MessageLevel.ERROR) {
              String path = e.sourceId();
              if (path != null && path.startsWith(BASE))
                android.util.Log.w(
                    "CompanionApp",
                    "Display error on "
                        + path.substring(BASE.length())
                        + " line "
                        + e.lineNumber());
            }
            return true;
          }
        });
    web.addJavascriptInterface(new LocalApi(), "Companion");
    web.loadUrl(HOME);
  }

  @Override
  protected void onNewIntent(Intent i) {
    super.onNewIntent(i);
    setIntent(i);
    capture(i);
    notifyUi();
  }

  private void refreshReminders() {
    Context app = getApplicationContext();
    new Thread(() -> Alarms.refresh(app), "LocalReminders").start();
  }

  @Override
  protected void onResume() {
    super.onResume();
    if (web != null) web.onResume();
    refreshReminders();
    notifyUi();
  }

  @Override
  protected void onPause() {
    location.cancel();
    if (audio != null) audio.stop();
    if (web != null) web.onPause();
    super.onPause();
  }

  @Override
  protected void onDestroy() {
    ready = false;
    if (fallback != null) fallback.dispose();
    if (audio != null) audio.stop();
    if (web != null) {
      web.removeJavascriptInterface("Companion");
      web.destroy();
      web = null;
    }
    super.onDestroy();
  }

  @Override
  public void onBackPressed() {
    if (fallback != null && fallback.back()) return;
    if (!ready) {
      finish();
      return;
    }
    web.evaluateJavascript(
        "window.handleBack&&handleBack()",
        r -> {
          if (!"true".equals(r)) moveTaskToBack(true);
        });
  }

  @Override
  protected void onActivityResult(int code, int result, Intent data) {
    super.onActivityResult(code, result, data);
    if (code == Pages.CHOOSE && result == RESULT_OK && data != null && data.getData() != null) {
      Uri uri = data.getData();
      if ("content".equals(uri.getScheme())) {
        pages.copy(uri);
        if (fallback != null) fallback.book.importSheet();
      }
    }
    notifyUi();
  }

  @Override
  public void onRequestPermissionsResult(int id, String[] permissions, int[] granted) {
    super.onRequestPermissionsResult(id, permissions, granted);
    if (id == Locate.REQUEST) {
      location.onPermissionResult();
      return;
    }
    refreshReminders();
    notifyUi();
  }

  private void ask(String op) {
    try {
      Uri me = Uri.parse("package:" + getPackageName());
      if (op.equals("precise") && Build.VERSION.SDK_INT >= 31) {
        startActivity(new Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM, me));
      } else if (op.equals("permission") && Build.VERSION.SDK_INT >= 33 && !Alarms.allowed(this)) {
        requestPermissions(new String[] {android.Manifest.permission.POST_NOTIFICATIONS}, 81);
      } else {
        startActivity(
            new Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                .putExtra(Settings.EXTRA_APP_PACKAGE, getPackageName()));
      }
    } catch (Exception ex) {
      Toast.makeText(this, "Open this app in Android Settings to change access.", Toast.LENGTH_LONG)
          .show();
    }
  }

  public final class LocalApi {
    // The view flag is automatically ignored when the Activity is in the
    // background. No wake-lock permission or service is necessary.
    @JavascriptInterface
    public void readingScreen(boolean active) {
      runOnUiThread(
          () -> {
            if (web != null) web.setKeepScreenOn(active);
          });
    }

    @JavascriptInterface
    public String request(String input) {
      try {
        JSONObject req = new JSONObject(input);
        String op = req.getString("op");
        Context c = getApplicationContext();
        if (op.equals("checkPages")) {
          pages.verify();
          return pages.status().toString();
        }
        if (op.equals("pageStatus")) return pages.status().toString();
        if (op.equals("choosePages")) {
          runOnUiThread(() -> pages.choose(MainActivity.this));
          return "{}";
        }
        if (op.equals("audio")) {
          String command = req.optString("command", "");
          int chapter = req.optInt("chapter", 0),
              reciter = req.optInt("reciter", 0),
              position = req.optInt("position", 0);
          runOnUiThread(
              () -> {
                if (audio != null && ready) audio.act(command, chapter, reciter, position);
              });
          return "{}";
        }
        if (op.equals("copy")) {
          String text = req.getString("text");
          if (text.length() <= 24000)
            runOnUiThread(
                () ->
                    ((ClipboardManager) getSystemService(CLIPBOARD_SERVICE))
                        .setPrimaryClip(ClipData.newPlainText("Spiritual Companion", text)));
          return "{}";
        }
        if (op.equals("buzz")) {
          runOnUiThread(
              () -> {
                if (web != null) web.performHapticFeedback(HapticFeedbackConstants.KEYBOARD_TAP);
              });
          return "{}";
        }
        if (op.equals("locate")) {
          runOnUiThread(() -> location.start());
          return "{}";
        }
        if (op.equals("precise") || op.equals("permission") || op.equals("notifications")) {
          runOnUiThread(() -> ask(op));
          return "{}";
        }
        if (op.equals("test")) return new JSONObject().put("posted", Alarms.test(c)).toString();
        JSONObject result = Routine.execute(c, req, System.currentTimeMillis());
        ReadingWidget.changed(c, op);
        if (Arrays.asList(
                    "start",
                    "advance",
                    "undoReading",
                    "mark",
                    "restart",
                    "delay",
                    "setup",
                    "alerts")
                .contains(op)
            || req.optBoolean("schedule", false)) refreshReminders();
        return result
            .put("allowed", Alarms.allowed(c))
            .put("precise", Alarms.precise(c))
            .toString();
      } catch (IllegalArgumentException ex) {
        return "{\"error\":" + JSONObject.quote(ex.getMessage()) + "}";
      } catch (Exception ex) {
        return "{\"error\":\"Could not save that change. Please check your settings and try"
                   + " again.\"}";
      }
    }
  }
}
