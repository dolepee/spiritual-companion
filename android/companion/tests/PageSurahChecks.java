package dev.dolepee.spiritualcompanion;

import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Paths;
import java.util.HashSet;
import java.util.Set;
import org.json.JSONArray;
import org.json.JSONObject;

public final class PageSurahChecks {
  private static String asset(String path) throws Exception {
    return new String(Files.readAllBytes(Paths.get("../assets", path)), StandardCharsets.UTF_8)
        .trim();
  }

  public static void main(String[] args) throws Exception {
    PageSurahs membership = new PageSurahs(asset("page-surahs.json"));
    String source = asset("meanings.js");
    JSONObject meanings =
        new JSONObject(source.substring(source.indexOf('=') + 1, source.lastIndexOf(';')));
    int shared = 0;
    for (int page = 1; page <= 604; page++) {
      JSONArray lines = meanings.getJSONArray(Integer.toString(page));
      Set<Integer> chapters = new HashSet<>();
      for (int i = 0; i < lines.length(); i++) {
        String ref = lines.getJSONArray(i).getString(0);
        chapters.add(Integer.parseInt(ref.split(":")[0]));
      }
      if (chapters.size() > 1) shared++;
      for (int surah = 1; surah <= 114; surah++) {
        int expected = chapters.contains(surah) ? surah : 0;
        if (membership.partial(page, surah) != (expected != 0 && chapters.size() > 1))
          throw new AssertionError("Partial page " + page + ", surah " + surah);
        if (membership.focus(page, surah) != expected)
          throw new AssertionError("Page " + page + ", surah " + surah);
      }
    }
    if (shared != 54
        || membership.partial(293, 0)
        || !membership.partial(293, 18)
        || membership.partial(294, 18)
        || membership.focus(603, 111) != 111
        || membership.focus(604, 111) != 0
        || membership.focus(293, 17) != 17
        || membership.focus(293, 18) != 18
        || membership.focus(0, 1) != 0
        || membership.focus(605, 114) != 0
        || membership.focus(604, 115) != 0)
      throw new AssertionError("Shared or adjacent boundary failed");
    System.out.println(
        "PASS 68,856 native page and surah pairs, 54 shared pages and Al-Masad boundary");
  }
}
