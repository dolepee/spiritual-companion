package dev.dolepee.spiritualcompanion;

import java.io.*;
import java.nio.file.Files;
import java.nio.file.StandardCopyOption;
import java.security.MessageDigest;
import java.util.zip.*;

// Imports only the exact framed book. The donor APK is read as a ZIP, never executed.
final class PrintedBook {
  static final int COUNT = 604;
  private final File home, stage;
  private final String[] hashes = new String[COUNT + 1];
  private final int[] lengths = new int[COUNT + 1];
  private static final String PREFIX = "assets/pages/";
  private static final long MIN_SPACE = 201000000;
  volatile int progress;
  private volatile boolean repair;
  private final File incomplete;

  PrintedBook(File files, InputStream index) throws Exception {
    home = new File(files, "madinah-v1");
    stage = new File(files, "madinah-installing");
    incomplete = new File(home, "check-needed");
    repair = incomplete.isFile();
    BufferedReader b = new BufferedReader(new InputStreamReader(index, "UTF-8"));
    for (int i = 1; i <= COUNT; i++) {
      String[] pair = b.readLine().split(" ");
      lengths[i] = Integer.parseInt(pair[0]);
      hashes[i] = pair[1];
    }
    b.close();
  }

  boolean stored() {
    return new File(home, "complete").isFile();
  }

  boolean complete() {
    return stored() && !repair;
  }

  boolean needsRepair() {
    return stored() && repair;
  }

  private void damaged() {
    repair = true;
    try {
      incomplete.createNewFile();
    } catch (IOException ignored) {
    }
  }

  private void healthy() throws IOException {
    if (incomplete.exists() && !incomplete.delete()) throw new IOException("Storage unavailable");
    repair = false;
  }

  private byte[] saved(int page) throws Exception {
    try (InputStream in = new FileInputStream(new File(home, page + ".webp"))) {
      return read(in, page);
    }
  }

  synchronized void verifySaved() throws Exception {
    progress = 0;
    if (!stored()) throw new FileNotFoundException();
    try {
      for (int p = 1; p <= COUNT; p++) {
        saved(p);
        progress = p;
      }
      healthy();
    } catch (Exception failure) {
      damaged();
      throw failure;
    }
  }

  static String hex(byte[] bytes) {
    final String chars = "0123456789abcdef";
    StringBuilder sb = new StringBuilder();
    for (byte v : bytes) sb.append(chars.charAt((v & 255) >>> 4)).append(chars.charAt(v & 15));
    return sb.toString();
  }

  private byte[] read(InputStream in, int page) throws Exception {
    byte[] bytes = new byte[lengths[page]];
    for (int off = 0; off < bytes.length; ) {
      int n = in.read(bytes, off, bytes.length - off);
      if (n <= 0) throw new EOFException();
      off += n;
    }
    if (in.read() != -1
        || !hex(MessageDigest.getInstance("SHA-256").digest(bytes)).equals(hashes[page]))
      throw new IOException("Page did not match this edition.");
    return bytes;
  }

  byte[] get(int page, File donor) throws Exception {
    if (page < 1 || page > COUNT) throw new IOException();
    if (stored()) {
      try {
        return saved(page);
      } catch (IOException failure) {
        damaged();
        if (donor == null) throw failure;
      }
    }
    if (donor == null) throw new FileNotFoundException();
    try (ZipFile z = new ZipFile(donor)) {
      ZipEntry e = z.getEntry(PREFIX + page + ".webp");
      if (e == null || e.getSize() != lengths[page]) throw new IOException();
      try (InputStream in = z.getInputStream(e)) {
        return read(in, page);
      }
    }
  }

  private void begin() throws IOException {
    progress = 0;
    if (!stage.isDirectory() && !stage.mkdir()) throw new IOException("Storage unavailable");
    for (int i = 1; i <= COUNT; i++) {
      File f = new File(stage, i + ".webp");
      if (f.exists() && !f.delete()) throw new IOException("Storage unavailable");
    }
    if (!stored() && stage.getUsableSpace() < MIN_SPACE) throw new IOException("Space");
  }

  private void write(int page, byte[] bytes) throws IOException {
    // A repair stages only missing or corrupt frames. An intact book can
    // stay on the phone without needing space for a second full copy.
    if (stored()) {
      try {
        saved(page);
        progress++;
        return;
      } catch (IOException damagedFile) {
        /* Replace only after the whole input verifies. */
      } catch (Exception invalid) {
        throw new IOException(invalid);
      }
    }
    try (FileOutputStream f = new FileOutputStream(new File(stage, page + ".webp"))) {
      f.write(bytes);
    }
    progress++;
  }

  private void commit() throws IOException {
    if (progress != COUNT) throw new IOException("Select a complete Spiritual Companion test APK.");
    if (stored()) {
      // Each replacement is atomic on app-private storage. A stopped repair
      // leaves unaffected pages readable and can resume from the same source.
      for (int i = 1; i <= COUNT; i++) {
        File patch = new File(stage, i + ".webp");
        if (patch.isFile())
          Files.move(
              patch.toPath(),
              new File(home, i + ".webp").toPath(),
              StandardCopyOption.REPLACE_EXISTING,
              StandardCopyOption.ATOMIC_MOVE);
      }
      healthy();
      return;
    }
    try (FileOutputStream f = new FileOutputStream(new File(stage, "complete"))) {
      f.write(1);
    }
    if (!stage.renameTo(home)) throw new IOException("Storage unavailable");
  }

  private void cleanup() {
    if (!stage.exists()) return;
    for (int i = 1; i <= COUNT; i++) new File(stage, i + ".webp").delete();
    new File(stage, "complete").delete();
    stage.delete();
    progress = 0;
  }

  synchronized void fromApp(File donor) throws Exception {
    if (complete()) return;
    try {
      begin();
      try (ZipFile z = new ZipFile(donor)) {
        for (int p = 1; p <= COUNT; p++) {
          ZipEntry e = z.getEntry(PREFIX + p + ".webp");
          if (e == null || e.getSize() != lengths[p]) throw new IOException();
          try (InputStream in = z.getInputStream(e)) {
            write(p, read(in, p));
          }
        }
      }
      commit();
    } finally {
      cleanup();
    }
  }

  synchronized void fromFile(InputStream stream) throws Exception {
    try (ZipInputStream in = new ZipInputStream(new BufferedInputStream(stream, 65536))) {
      if (complete()) return;
      begin();
      try {
        ZipEntry e;
        boolean[] seen = new boolean[COUNT + 1];
        long other = 0;
        int items = 0;
        byte[] buf = new byte[32768];
        while ((e = in.getNextEntry()) != null) {
          if (++items > 4096) throw new IOException();
          String path = e.getName();
          if (!path.matches("assets/pages/[1-9][0-9]{0,2}[.]webp")) {
            for (int n; (n = in.read(buf)) >= 0; )
              if ((other += n) > 25000000L) throw new IOException();
            continue;
          }
          int p = Integer.parseInt(path.substring(PREFIX.length(), path.length() - 5));
          if (p > COUNT || seen[p]) throw new IOException();
          seen[p] = true;
          write(p, read(in, p));
          if (progress == COUNT) break;
        }
        commit();
      } finally {
        cleanup();
      }
    }
  }
}
