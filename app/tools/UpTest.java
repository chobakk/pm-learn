package com.chobakk.pmlearn;

import com.sun.net.httpserver.HttpServer;

import java.io.File;
import java.io.IOException;
import java.net.InetSocketAddress;
import java.nio.file.Files;
import java.util.Arrays;
import java.util.Random;

/** Checks Net.java on a computer, against a small server; the command is in app/README.md. */
public class UpTest {
    static byte[] data = new byte[300000];
    static String range;      // what the last request asked for
    static int hits;
    static boolean ranges = true;
    static int cut;           // the server breaks off after this many bytes

    static void ok(boolean b, String what) { if (!b) throw new AssertionError(what); }
    static boolean fails(String url, File f, long size) { try { Net.fetch(url, f, size, p -> {}); return false; } catch (IOException e) { return true; } }

    public static void main(String[] a) throws Exception {
        ok(Net.newer("1.10.0", "1.9") && Net.newer("2.0.1", "2.0") && !Net.newer("2.0.0", "2.0.0") && !Net.newer("1.9.9", "2"), "newer");

        ok(Net.device("windows", " 4C4C4544-0042-3510-8056-b4c04f4d3132").equals("51b9b45bad1766ecfda704a6d084377a580f02fc1daf128109fff6f26271592c"), "device 1");
        ok(Net.device("android", "9774d56d682e549c").equals("ab3bab36fedf3e99585057a189e0421cc0725530d45b9f6a5128e2764453f1e5"), "device 2");
        String st = Net.stack(new IllegalStateException("secret", new IOException("/data/x")));
        ok(st.startsWith("at com.chobakk.pmlearn.UpTest.main(") && st.contains("Caused by: java.io.IOException\n") && !st.contains("secret") && !st.contains("/data"), "stack");

        new Random(1).nextBytes(data);
        HttpServer s = HttpServer.create(new InetSocketAddress("127.0.0.1", 0), 0);
        s.createContext("/a.apk", x -> {
            if (!x.getRequestURI().getPath().equals("/a.apk")) { x.sendResponseHeaders(404, -1); x.close(); return; }
            hits++;
            range = x.getRequestHeaders().getFirst("Range");
            int from = range != null && ranges ? Integer.parseInt(range.replaceAll("\\D", "")) : 0;
            if (from >= data.length) { x.sendResponseHeaders(416, -1); x.close(); return; }
            if (from > 0) x.getResponseHeaders().set("Content-Range", "bytes " + from + "-" + (data.length - 1) + "/" + data.length);
            x.sendResponseHeaders(from > 0 ? 206 : 200, data.length - from);
            x.getResponseBody().write(data, from, cut > 0 ? cut : data.length - from);
            x.close();
        });
        s.start();
        try { check(s); } finally { s.stop(0); }
        System.out.println("UpTest: all right");
    }

    static void check(HttpServer s) throws Exception {
        String url = "http://127.0.0.1:" + s.getAddress().getPort() + "/a.apk";
        File f = File.createTempFile("uptest", ".apk");

        cut = 100000; ok(fails(url, f, data.length), "broken off"); ok(f.length() == 100000, "the first part is kept");
        cut = 0; Net.fetch(url, f, data.length, p -> {});
        ok("bytes=100000-".equals(range) && Arrays.equals(data, Files.readAllBytes(f.toPath())), "resume");
        int n = hits; Net.fetch(url, f, data.length, p -> {}); ok(hits == n, "a complete file is not downloaded again");

        Files.write(f.toPath(), new byte[50]); ranges = false; Net.fetch(url, f, data.length, p -> {});
        ok(Arrays.equals(data, Files.readAllBytes(f.toPath())), "a server without ranges: from the start"); ranges = true;
        Files.write(f.toPath(), new byte[data.length + 9]); Net.fetch(url, f, data.length, p -> {}); ok(Arrays.equals(data, Files.readAllBytes(f.toPath())), "too long here");
        f.delete(); ok(fails(url, f, data.length - 1) && !f.exists(), "too long there");
        ok(fails(url, f, data.length + 1) && f.length() == data.length, "too short there"); ok(fails(url, f, data.length + 1) && !f.exists(), "416 starts again");
        ok(fails(url + "x", f, 5) && !f.exists(), "404");
        s.stop(0);
        ok(fails(url, f, data.length), "no server");
    }
}
