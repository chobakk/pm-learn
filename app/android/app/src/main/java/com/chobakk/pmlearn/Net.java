package com.chobakk.pmlearn;

import java.io.ByteArrayOutputStream;
import java.io.File;
import java.io.FileOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.util.Locale;
import java.util.function.IntConsumer;

/** The parts of the update and the reports that need no Android. Checked by tools/UpTest.java. */
final class Net {
    static HttpURLConnection open(String url) throws IOException {
        HttpURLConnection c = (HttpURLConnection) new URL(url).openConnection();      // follows redirects, but never from https to http
        c.setConnectTimeout(10000); c.setReadTimeout(30000);
        c.setRequestProperty("User-Agent", "pm-learn-android");
        return c;
    }

    static String text(InputStream in) throws IOException {
        ByteArrayOutputStream o = new ByteArrayOutputStream();
        byte[] buf = new byte[8192];
        for (int n; (n = in.read(buf)) > 0; ) o.write(buf, 0, n);
        return o.toString("UTF-8");
    }

    /** Downloads into f and continues where an earlier try stopped. Returns only when f has exactly this size. */
    static void fetch(String url, File f, long size, IntConsumer percent) throws IOException {
        if (f.length() > size) f.delete();
        long done = f.length();
        if (done == size) return;
        HttpURLConnection c = open(url);
        try {
            c.setRequestProperty("Accept-Encoding", "identity");      // the range counts the bytes of the file, not of a compressed copy
            if (done > 0) c.setRequestProperty("Range", "bytes=" + done + "-");
            int code = c.getResponseCode();
            boolean more = code == 206 && String.valueOf(c.getHeaderField("Content-Range")).startsWith("bytes " + done + "-");
            if (code != 200 && !more) {
                if (code == 206 || code == 416) f.delete();      // what is here does not fit the file there: start again next time
                throw new IOException("GitHub " + code);
            }
            if (!more) done = 0;
            try (InputStream in = c.getInputStream(); OutputStream o = new FileOutputStream(f, more)) {
                byte[] buf = new byte[65536];
                int last = -1;
                for (int n; done <= size && (n = in.read(buf)) > 0; ) {
                    o.write(buf, 0, n);
                    done += n;
                    int p = (int) (done * 100 / size);
                    if (p != last) percent.accept(last = p);
                }
            }
        } finally { c.disconnect(); }
        if (done > size) f.delete();
        if (done != size) throw new IOException("incomplete download");
    }

    /** The device code of the reports: nobody can read the raw number back from it. */
    static String device(String kind, String raw) {
        try {
            StringBuilder s = new StringBuilder();
            for (byte b : MessageDigest.getInstance("SHA-256").digest(("chobakk-manager:" + kind + ":" + raw.trim().toLowerCase(Locale.ROOT)).getBytes(StandardCharsets.UTF_8))) s.append(String.format(Locale.ROOT, "%02x", b));
            return s.toString();
        } catch (NoSuchAlgorithmException e) { throw new IllegalStateException(e); }      // every Android has it
    }

    /** Where it crashed, without the messages: they can hold names of files and the like. */
    static String stack(Throwable e) {
        StringBuilder s = new StringBuilder();
        for (int i = 0; e != null && i < 5; i++, e = e.getCause()) {
            if (i > 0) s.append("Caused by: ").append(e.getClass().getName()).append('\n');
            for (StackTraceElement x : e.getStackTrace()) s.append("at ").append(x).append('\n');
        }
        return s.substring(0, Math.min(s.length(), 8000));
    }

    /** Is version a newer than b ("1.10.0" > "1.9")? */
    static boolean newer(String a, String b) {
        String[] x = a.split("\\."), y = b.split("\\.");
        for (int i = 0; i < Math.max(x.length, y.length); i++) {
            int p = i < x.length ? num(x[i]) : 0, q = i < y.length ? num(y[i]) : 0;
            if (p != q) return p > q;
        }
        return false;
    }
    private static int num(String s) { try { return Integer.parseInt(s.trim()); } catch (NumberFormatException e) { return 0; } }
}
