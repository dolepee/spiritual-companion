package dev.dolepee.spiritualcompanion;

import android.content.Context;
import java.io.*;
import java.util.*;
import org.json.*;

public class CompanionBridge {
  public static void main(String... args) throws Exception {
    TimeZone.setDefault(TimeZone.getTimeZone("Africa/Lagos"));
    Context app = new Context();
    BufferedReader input = new BufferedReader(new InputStreamReader(System.in));
    for (String line; (line = input.readLine()) != null; ) {
      try {
        JSONObject req = new JSONObject(line);
        JSONObject r = Routine.execute(app, req, req.getLong("now"));
        System.out.println(r.put("allowed", true).put("precise", false).put("posted", true));
      } catch (Exception e) {
        System.out.println(new JSONObject().put("error", e.toString()));
      }
    }
  }
}
