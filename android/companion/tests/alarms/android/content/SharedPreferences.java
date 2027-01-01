package android.content;

import java.util.*;

public class SharedPreferences {
  private final Map<String, Object> values = new HashMap<>();

  public long getLong(String key, long d) {
    return (Long) values.getOrDefault(key, d);
  }

  public int getInt(String key, int d) {
    return (Integer) values.getOrDefault(key, d);
  }

  public String getString(String key, String d) {
    return (String) values.getOrDefault(key, d);
  }

  @SuppressWarnings("unchecked")
  public Set<String> getStringSet(String key, Set<String> d) {
    return new HashSet<>((Set<String>) values.getOrDefault(key, d));
  }

  public Editor edit() {
    return new Editor();
  }

  public class Editor {
    private final Set<String> remove = new HashSet<>();
    private final Map<String, Object> update = new HashMap<>();

    public Editor remove(String key) {
      remove.add(key);
      return this;
    }

    public Editor putLong(String k, long v) {
      update.put(k, v);
      return this;
    }

    public Editor putInt(String k, int v) {
      update.put(k, v);
      return this;
    }

    public Editor putString(String k, String v) {
      update.put(k, v);
      return this;
    }

    public Editor putStringSet(String k, Set<String> v) {
      update.put(k, new HashSet<>(v));
      return this;
    }

    public void apply() {
      remove.forEach(values::remove);
      values.putAll(update);
    }
  }
}
