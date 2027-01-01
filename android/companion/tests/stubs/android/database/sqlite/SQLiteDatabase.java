package android.database.sqlite;

import android.database.Cursor;
import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.PreparedStatement;
import java.sql.SQLException;

public final class SQLiteDatabase {
  private final Connection conn;
  private boolean success;

  SQLiteDatabase(String dbPath) {
    try {
      conn = DriverManager.getConnection("jdbc:sqlite:" + dbPath);
    } catch (SQLException e) {
      throw new IllegalStateException(e);
    }
  }

  private PreparedStatement prepare(String sql, Object[] args) throws SQLException {
    PreparedStatement statement = conn.prepareStatement(sql);
    if (args != null) {
      for (int i = 0; i < args.length; i++) statement.setObject(i + 1, args[i]);
    }
    return statement;
  }

  public void execSQL(String sql) {
    execSQL(sql, null);
  }

  public void execSQL(String sql, Object[] args) {
    try (PreparedStatement s = prepare(sql, args)) {
      s.execute();
    } catch (SQLException e) {
      throw new IllegalStateException(e);
    }
  }

  public Cursor rawQuery(String sql, String[] args) {
    try {
      PreparedStatement statement = prepare(sql, args);
      return new Cursor(statement, statement.executeQuery());
    } catch (SQLException e) {
      throw new IllegalStateException(e);
    }
  }

  public void beginTransaction() {
    try {
      conn.setAutoCommit(false);
      success = false;
    } catch (SQLException e) {
      throw new IllegalStateException(e);
    }
  }

  public void setTransactionSuccessful() {
    success = true;
  }

  public void endTransaction() {
    try {
      if (success) conn.commit();
      else conn.rollback();
      conn.setAutoCommit(true);
    } catch (SQLException e) {
      throw new IllegalStateException(e);
    }
  }

  public void close() {
    try {
      conn.close();
    } catch (SQLException e) {
      throw new IllegalStateException(e);
    }
  }
}
