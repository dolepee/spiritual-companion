package android.net;

public final class Uri {
  final String path;

  private Uri(String s) {
    path = s;
  }

  public static Uri parse(String s) {
    return new Uri(s);
  }

  public String toString() {
    return path;
  }

  public int hashCode() {
    return path.hashCode();
  }

  public boolean equals(Object v) {
    return v instanceof Uri && path.equals(((Uri) v).path);
  }

  public static class Builder {
    String value = "";

    public Builder scheme(String s) {
      value = s + "://";
      return this;
    }

    public Builder authority(String a) {
      value += a;
      return this;
    }

    public Builder appendPath(String p) {
      value += "/" + p.replace("/", "%2F");
      return this;
    }

    public Uri build() {
      return parse(value);
    }
  }
}
