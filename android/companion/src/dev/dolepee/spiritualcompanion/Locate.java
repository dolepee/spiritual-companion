package dev.dolepee.spiritualcompanion;

import android.Manifest;
import android.app.Activity;
import android.content.pm.PackageManager;
import android.location.Location;
import android.location.LocationListener;
import android.location.LocationManager;
import android.os.Build;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.os.SystemClock;
import java.util.function.Consumer;
import org.json.JSONException;
import org.json.JSONObject;

/** One explicitly requested approximate fix. All lifecycle calls run on the main thread. */
final class Locate {
  static final int REQUEST = 82;
  private static final long TIMEOUT_MS = 15000L;
  private static final long MAX_AGE_NS = 120000000000L;
  private static final String UNAVAILABLE =
      "No recent location found. Turn on Location or choose a nearby city.";
  private static final String DENIED =
      "Location access is off. Choose a nearby city or enter your mosque’s times.";
  private final Activity activity;
  private final LocationManager manager;
  private final Consumer<JSONObject> reply;
  private final Handler main = new Handler(Looper.getMainLooper());
  private boolean asking;
  private Fix pending;

  Locate(Activity activity, Consumer<JSONObject> reply) {
    this.activity = activity;
    this.reply = reply;
    manager = activity.getSystemService(LocationManager.class);
  }

  private boolean granted() {
    return activity.checkSelfPermission(Manifest.permission.ACCESS_COARSE_LOCATION)
        == PackageManager.PERMISSION_GRANTED;
  }

  void start() {
    if (asking || pending != null || activity.isFinishing() || activity.isDestroyed()) return;
    if (!granted()) {
      asking = true;
      try {
        activity.requestPermissions(
            new String[] {Manifest.permission.ACCESS_COARSE_LOCATION}, REQUEST);
      } catch (RuntimeException e) {
        asking = false;
        error(DENIED);
      }
      return;
    }
    lookup();
  }

  void onPermissionResult() {
    if (!asking) return;
    asking = false;
    if (activity.isFinishing() || activity.isDestroyed()) return;
    if (granted()) lookup();
    else error(DENIED);
  }

  private void lookup() {
    if (manager == null) {
      error(UNAVAILABLE);
      return;
    }
    Fix fix = new Fix();
    pending = fix;
    // Only use Android's providers. No geocoding, app network access or background service.
    String[] providers =
        Build.VERSION.SDK_INT >= 31
            ? new String[] {LocationManager.FUSED_PROVIDER, LocationManager.NETWORK_PROVIDER}
            : new String[] {LocationManager.NETWORK_PROVIDER};
    boolean registered = false;
    for (String provider : providers) {
      try {
        if (!manager.isProviderEnabled(provider)) continue;
        Location recent = manager.getLastKnownLocation(provider);
        if (usable(recent)) {
          fix.onLocationChanged(recent);
          return;
        }
        if (!registered) {
          manager.requestLocationUpdates(provider, 0L, 0f, fix, Looper.getMainLooper());
          registered = true;
        }
      } catch (RuntimeException e) {
        /* A provider may disappear or lose access during this request. */
      }
    }
    if (!registered) {
      stop();
      error(UNAVAILABLE);
      return;
    }
    main.postDelayed(fix, TIMEOUT_MS);
  }

  private static boolean usable(Location l) {
    if (l == null || !l.hasAccuracy() || !(l.getAccuracy() > 0f && l.getAccuracy() <= 15000f))
      return false;
    long age = SystemClock.elapsedRealtimeNanos() - l.getElapsedRealtimeNanos();
    return age >= 0
        && age <= MAX_AGE_NS
        && Math.abs(l.getLatitude()) <= 90
        && Math.abs(l.getLongitude()) <= 180;
  }

  private void error(String message) {
    try {
      reply.accept(new JSONObject().put("error", message));
    } catch (JSONException impossible) {
      throw new AssertionError(impossible);
    }
  }

  private void stop() {
    Fix fix = pending;
    pending = null;
    if (fix == null) return;
    main.removeCallbacks(fix);
    try {
      manager.removeUpdates(fix);
    } catch (RuntimeException ignored) {
    }
  }

  void cancel() {
    // The system permission dialog can itself pause the activity before a fix starts.
    if (pending == null) return;
    stop();
    if (!activity.isFinishing() && !activity.isDestroyed())
      error("Location lookup paused. Tap again to retry.");
  }

  private final class Fix implements LocationListener, Runnable {
    @Override
    public void run() {
      if (pending != this) return;
      stop();
      error(UNAVAILABLE);
    }

    @Override
    public void onLocationChanged(Location l) {
      if (pending != this || !usable(l)) return;
      stop();
      if (!granted()) {
        error(DENIED);
        return;
      }
      try {
        reply.accept(
            new JSONObject()
                .put("lat", Math.round(l.getLatitude() * 1000d) / 1000d)
                .put("lon", Math.round(l.getLongitude() * 1000d) / 1000d)
                .put("accuracy", Math.ceil(l.getAccuracy())));
      } catch (JSONException e) {
        error(UNAVAILABLE);
      }
    }

    @Override
    public void onStatusChanged(String provider, int status, Bundle extras) {}

    @Override
    public void onProviderDisabled(String provider) {}

    @Override
    public void onProviderEnabled(String provider) {}
  }
}
