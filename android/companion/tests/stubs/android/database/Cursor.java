package android.database;

import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;

/** Only forward reads in the app's SQLite queries are needed here. */
public final class Cursor implements AutoCloseable {
  private final PreparedStatement statement;
  private final ResultSet rows;
  private boolean started;

  public Cursor(PreparedStatement statement, ResultSet rows) {
    this.statement = statement;
    this.rows = rows;
  }

  public boolean moveToFirst() {
    if (started) throw new UnsupportedOperationException("Only forward reading supported");
    return moveToNext();
  }

  public boolean moveToNext() {
    started = true;
    try {
      return rows.next();
    } catch (SQLException e) {
      throw new IllegalStateException(e);
    }
  }

  public int getInt(int i) {
    try {
      return rows.getInt(i + 1);
    } catch (SQLException e) {
      throw new IllegalStateException(e);
    }
  }

  public String getString(int i) {
    try {
      return rows.getString(i + 1);
    } catch (SQLException e) {
      throw new IllegalStateException(e);
    }
  }

  public void close() {
    try {
      rows.close();
      statement.close();
    } catch (SQLException e) {
      throw new IllegalStateException(e);
    }
  }
}
