package android.media;

public class AudioAttributes {
  public static final int CONTENT_TYPE_SPEECH = 1, USAGE_NOTIFICATION = 5;

  public static class Builder {
    public Builder setContentType(int i) {
      return this;
    }

    public Builder setUsage(int i) {
      return this;
    }

    public AudioAttributes build() {
      return new AudioAttributes();
    }
  }
}
