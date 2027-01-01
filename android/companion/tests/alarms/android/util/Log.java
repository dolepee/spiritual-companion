package android.util;

public class Log {
  public static int w(String tag, String text) {
    throw new AssertionError(tag + " " + text);
  }

  public static int w(String tag, String text, Throwable reason) {
    throw new AssertionError(text, reason);
  }
}
