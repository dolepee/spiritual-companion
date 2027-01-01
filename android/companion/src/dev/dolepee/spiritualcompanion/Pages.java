package dev.dolepee.spiritualcompanion;

import android.app.Activity;
import android.content.*;
import android.net.Uri;
import java.io.*;
import org.json.*;

final class Pages {
  static final int CHOOSE = 901;
  private static Pages shared;

  static synchronized Pages forApp(Context context) {
    if (shared == null) shared = new Pages(context.getApplicationContext());
    return shared;
  }

  private final Context app;
  private PrintedBook printed;
  private File donor;
  private volatile boolean busy, checking, verified;
  private static final String REPAIR =
      "A printed page needs repair. Choose the original Test APK saved on this phone.";
  private volatile String issue = "";

  private Pages(Context c) {
    app = c;
    try {
      printed = new PrintedBook(app.getFilesDir(), app.getAssets().open("printed.idx"));
      if (!printed.complete()) {
        donor =
            new File(
                app.getPackageManager()
                    .getApplicationInfo("dev.dolepee.spiritual.test", 0)
                    .sourceDir);
        if (!donor.isFile()) donor = null;
      }
    } catch (Exception missing) {
      donor = null;
    }
  }

  void startIfAvailable() {
    if (donor != null && printed != null && !printed.complete() && issue.isEmpty()) copy(null);
  }

  InputStream page(int p) throws Exception {
    try {
      return new ByteArrayInputStream(printed.get(p, donor));
    } catch (Exception error) {
      if (printed != null && printed.needsRepair()) {
        issue = REPAIR;
        verified = false;
      }
      throw error;
    }
  }

  synchronized void verify() {
    if (busy || printed == null || !printed.stored()) return;
    verified = false;
    issue = "";
    checking = true;
    busy = true;
    new Thread(
            () -> {
              android.os.Process.setThreadPriority(android.os.Process.THREAD_PRIORITY_BACKGROUND);
              try {
                printed.verifySaved();
                verified = true;
              } catch (Exception failure) {
                issue = REPAIR;
              } finally {
                checking = false;
                busy = false;
              }
            },
            "CheckPrintedPages")
        .start();
  }

  synchronized void copy(Uri uri) {
    if (busy || printed == null || printed.complete()) return;
    busy = true;
    issue = "";
    new Thread(
            () -> {
              android.os.Process.setThreadPriority(android.os.Process.THREAD_PRIORITY_BACKGROUND);
              try {
                if (uri == null) printed.fromApp(donor);
                else {
                  try (InputStream in = app.getContentResolver().openInputStream(uri)) {
                    if (in == null) throw new IOException("File unavailable");
                    printed.fromFile(in);
                  }
                }
              } catch (Exception fail) {
                issue =
                    printed.needsRepair()
                        ? "Repair paused. Choose the original Test APK and check free space."
                        : "Space".equals(fail.getMessage())
                            ? "Keep about 200 MB free to save the printed pages."
                            : "Choose the original Spiritual Companion 0.1 or 0.2 APK from this"
                                  + " phone.";
              } finally {
                busy = false;
              }
            },
            "SavePrintedPages")
        .start();
  }

  void choose(Activity a) {
    try {
      a.startActivityForResult(
          new Intent(Intent.ACTION_OPEN_DOCUMENT)
              .addCategory(Intent.CATEGORY_OPENABLE)
              .setType("*/*")
              .putExtra(Intent.EXTRA_LOCAL_ONLY, true),
          CHOOSE);
    } catch (Exception e) {
      issue = "A local file picker is unavailable on this phone.";
    }
  }

  JSONObject status() throws JSONException {
    boolean complete = printed != null && printed.complete();
    boolean repair = printed != null && printed.needsRepair();
    boolean active = busy;
    return new JSONObject()
        .put("ready", complete && !active)
        .put("available", complete || repair || (donor != null && donor.isFile()))
        .put("busy", active)
        .put("checking", checking)
        .put("verified", verified && complete)
        .put("repair", repair)
        .put("progress", complete && !active ? 604 : printed == null ? 0 : printed.progress)
        .put("issue", repair && issue.isEmpty() && !active ? REPAIR : issue);
  }
}
