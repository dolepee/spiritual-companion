package android.database.sqlite;

import android.content.Context;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.Paths;

public abstract class SQLiteOpenHelper {
  private final Path path;
  private SQLiteDatabase db;

  public SQLiteOpenHelper(Context ctx, String name, Object factory, int version) {
    Path root = Paths.get(System.getProperty("tests.db")).toAbsolutePath().normalize();
    path = root.resolve(name).normalize();
    if (!path.startsWith(root)) throw new IllegalArgumentException("Invalid database path");
  }

  public synchronized SQLiteDatabase getWritableDatabase() {
    if (db == null) {
      boolean create = !Files.exists(path);
      db = new SQLiteDatabase(path.toString());
      if (create) onCreate(db);
    }
    return db;
  }

  public SQLiteDatabase getReadableDatabase() {
    return getWritableDatabase();
  }

  public synchronized void close() {
    if (db != null) db.close();
    db = null;
  }

  public abstract void onCreate(SQLiteDatabase db);

  public abstract void onUpgrade(SQLiteDatabase db, int from, int to);
}
