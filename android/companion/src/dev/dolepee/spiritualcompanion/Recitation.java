package dev.dolepee.spiritualcompanion;

import android.content.Context;
import android.media.AudioAttributes;
import android.media.AudioFocusRequest;
import android.media.AudioManager;
import android.media.MediaPlayer;
import android.os.Handler;
import android.os.Looper;
import java.util.Locale;
import org.json.JSONObject;

/** Playback begins only on an explicit request, using the same reciters as the original app. */
final class Recitation {
  interface Updates {
    void accept(JSONObject status);
  }

  private static final String[] CDN = {
    "https://server8.mp3quran.net/afs", "https://server11.mp3quran.net/sds",
    "https://server12.mp3quran.net/maher", "https://server7.mp3quran.net/shur",
    "https://server10.mp3quran.net/minsh", "https://server13.mp3quran.net/husr"
  };
  private final Context context;
  private final Updates updates;
  private final AudioManager manager;
  private final Handler handler = new Handler(Looper.getMainLooper());
  private final AudioAttributes attributes =
      new AudioAttributes.Builder()
          .setUsage(AudioAttributes.USAGE_MEDIA)
          .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
          .build();
  private final AudioFocusRequest focus;
  private MediaPlayer player;
  private String state = "stopped";
  private int chapter, reciter;
  private final Runnable timeout =
      () -> {
        if ("loading".equals(state)) end("error");
      };
  private final Runnable report =
      new Runnable() {
        public void run() {
          if ("playing".equals(state)) {
            publish();
            handler.postDelayed(this, 1000);
          }
        }
      };

  Recitation(Context c, Updates u) {
    context = c.getApplicationContext();
    updates = u;
    manager = c.getSystemService(AudioManager.class);
    focus =
        new AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN)
            .setAudioAttributes(attributes)
            .setWillPauseWhenDucked(true)
            .setOnAudioFocusChangeListener(
                change -> {
                  if (change < 0) pause();
                },
                handler)
            .build();
  }

  private void publish() {
    try {
      boolean prepared = player != null && ("playing".equals(state) || "paused".equals(state));
      updates.accept(
          new JSONObject()
              .put("state", state)
              .put("chapter", chapter)
              .put("reciter", reciter)
              .put("position", prepared ? player.getCurrentPosition() : 0)
              .put("duration", prepared ? player.getDuration() : 0));
    } catch (Exception ignored) {
    }
  }

  private void end(String reason) {
    handler.removeCallbacks(timeout);
    handler.removeCallbacks(report);
    MediaPlayer old = player;
    player = null;
    state = reason;
    if (old != null) {
      try {
        old.setOnPreparedListener(null);
        old.setOnCompletionListener(null);
        old.release();
      } catch (RuntimeException ignored) {
      }
      try {
        manager.abandonAudioFocusRequest(focus);
      } catch (RuntimeException ignored) {
      }
    }
    publish();
  }

  void stop() {
    end("stopped");
  }

  void pause() {
    if ("loading".equals(state)) {
      stop();
      return;
    }
    if (player == null || !"playing".equals(state)) return;
    try {
      player.pause();
      state = "paused";
      handler.removeCallbacks(report);
      manager.abandonAudioFocusRequest(focus);
      publish();
    } catch (RuntimeException e) {
      end("error");
    }
  }

  private void play() {
    if (player == null) return;
    try {
      if (manager.requestAudioFocus(focus) != AudioManager.AUDIOFOCUS_REQUEST_GRANTED) {
        end("error");
        return;
      }
      player.start();
      state = "playing";
      handler.removeCallbacks(report);
      handler.post(report);
    } catch (RuntimeException e) {
      end("error");
    }
  }

  private void load(int ch, int who) {
    if (ch < 0 || ch > 114 || who < 0 || who >= CDN.length) return;
    stop();
    chapter = ch;
    reciter = who;
    state = "loading";
    publish();
    try {
      MediaPlayer p = new MediaPlayer();
      player = p;
      p.setAudioAttributes(attributes);
      p.setOnErrorListener(
          (source, what, extra) -> {
            if (player == source) end("error");
            return true;
          });
      p.setOnPreparedListener(
          source -> {
            if (player == source) {
              handler.removeCallbacks(timeout);
              play();
            }
          });
      p.setOnCompletionListener(
          source -> {
            if (player == source) stop();
          });
      if (ch == 0) {
        try (android.content.res.AssetFileDescriptor d =
            context.getResources().openRawResourceFd(R.raw.adhan)) {
          p.setDataSource(d.getFileDescriptor(), d.getStartOffset(), d.getLength());
        }
      } else p.setDataSource(CDN[who] + String.format(Locale.US, "/%03d.mp3", ch));
      handler.postDelayed(timeout, 30000);
      p.prepareAsync();
    } catch (Exception bad) {
      end("error");
    }
  }

  void act(String op, int ch, int who, int at) {
    switch (op) {
      case "adhansample":
        load(0, 0);
        break;
      case "stream":
        if (ch > 0) load(ch, who);
        break;
      case "pause":
        pause();
        break;
      case "play":
        if ("paused".equals(state)) play();
        break;
      case "seek":
        if (player != null && ("playing".equals(state) || "paused".equals(state)))
          try {
            player.seekTo(Math.max(0, Math.min(at, player.getDuration())));
          } catch (RuntimeException ignored) {
          }
        break;
      case "stop":
        stop();
        break;
    }
  }
}
