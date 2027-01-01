package dev.dolepee.spiritualcompanion;

import java.io.*;

public class BookChecks {
  public static void main(String[] args) throws Exception {
    File root = new File(args[0]);
    root.mkdirs();
    File apk = new File(args[1]);
    PrintedBook book = new PrintedBook(root, new FileInputStream("assets/printed.idx"));
    try {
      book.fromFile(new ByteArrayInputStream(new byte[100]));
      throw new AssertionError();
    } catch (IOException expected) {
    }
    if (book.complete()) throw new AssertionError();
    System.out.println("PASS Invalid file cannot replace the printed edition");
    if (book.get(293, apk).length < 30000) throw new AssertionError();
    if ("install".equals(args[2])) book.fromApp(apk);
    else book.fromFile(new FileInputStream(apk));
    if (!book.complete()) throw new AssertionError();
    PrintedBook reopened = new PrintedBook(root, new FileInputStream("assets/printed.idx"));
    reopened.verifySaved();
    for (int p = 1; p <= 604; p++) reopened.get(p, null);
    System.out.println(
        "PASS " + args[2] + " · 604 matching pages open again without the source APK");
    File folder = new File(root, "madinah-v1"), intact = new File(folder, "3.webp");
    long stamp = intact.lastModified();
    try (FileOutputStream damaged = new FileOutputStream(new File(folder, "2.webp"))) {
      damaged.write(0);
    }
    if (!new File(folder, "293.webp").delete()) throw new AssertionError();
    try {
      reopened.verifySaved();
      throw new AssertionError();
    } catch (IOException expected) {
    }
    PrintedBook repair = new PrintedBook(root, new FileInputStream("assets/printed.idx"));
    if (repair.complete() || !repair.needsRepair()) throw new AssertionError();
    repair.get(3, null);
    try {
      repair.fromFile(new ByteArrayInputStream(new byte[100]));
      throw new AssertionError();
    } catch (IOException expected) {
    }
    if (repair.complete() || new File(folder, "293.webp").isFile()) throw new AssertionError();
    if ("install".equals(args[2])) repair.fromApp(apk);
    else repair.fromFile(new FileInputStream(apk));
    repair.verifySaved();
    if (!repair.complete() || repair.needsRepair() || intact.lastModified() != stamp)
      throw new AssertionError();
    System.out.println(
        "PASS "
            + args[2]
            + " · Missing and damaged pages repaired offline, intact frames unchanged");
  }
}
