package android.content;

import android.net.Uri;
import java.util.*;

public final class Intent {
  public static final int FLAG_ACTIVITY_CLEAR_TOP = 1, FLAG_ACTIVITY_SINGLE_TOP = 2;
  private String action;
  private Uri uri;
  public Class<?> target;
  public Map<String, Object> extras = new HashMap<>();

  public Intent(Context c, Class<?> cls) {
    target = cls;
  }

  public Intent(String a) {
    action = a;
  }

  public Intent setAction(String a) {
    action = a;
    return this;
  }

  public String getAction() {
    return action;
  }

  public Intent setData(Uri u) {
    uri = u;
    return this;
  }

  public Uri getData() {
    return uri;
  }

  public Intent addFlags(int flags) {
    return this;
  }

  public Intent putExtra(String k, Object v) {
    extras.put(k, v);
    return this;
  }

  public String getStringExtra(String k) {
    return (String) extras.get(k);
  }

  public long getLongExtra(String k, long d) {
    return (long) extras.getOrDefault(k, d);
  }
}
