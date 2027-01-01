package dev.dolepee.spiritualcompanion;

import org.json.JSONArray;
import org.json.JSONException;

/** Compact membership index for the printed page, including every shared boundary. */
final class PageSurahs {
  private final JSONArray entries;

  PageSurahs(String data) throws JSONException {
    entries = new JSONArray(data);
    if (entries.length() != 604) throw new IllegalArgumentException("Incomplete page index");
  }

  boolean partial(int page, int chapter) {
    return focus(page, chapter) != 0 && entries.optJSONArray(page - 1).length() > 1;
  }

  // A turn beyond the focused surah still saves the last free page, but must
  // leave the final valid place for that surah intact.
  int focus(int page, int requested) {
    if (requested < 1 || requested > 114 || page < 1 || page > 604) return 0;
    JSONArray present = entries.optJSONArray(page - 1);
    if (present != null) {
      for (int i = 0; i < present.length(); i++) {
        if (present.optInt(i) == requested) return requested;
      }
    }
    return 0;
  }
}
