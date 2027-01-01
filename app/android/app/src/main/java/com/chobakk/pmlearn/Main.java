package com.chobakk.pmlearn;

import android.app.PendingIntent;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.content.pm.PackageInfo;
import android.content.pm.PackageInstaller;
import android.content.pm.PackageManager;
import android.net.Uri;
import android.os.Build;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.provider.Settings;

import io.flutter.embedding.android.FlutterActivity;
import io.flutter.embedding.engine.FlutterEngine;
import io.flutter.plugin.common.MethodChannel;

import org.json.JSONException;
import org.json.JSONObject;

import java.io.File;
import java.io.FileInputStream;
import java.io.FileOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;
import java.net.HttpURLConnection;
import java.util.HashMap;
import java.util.Locale;
import java.util.Map;
import java.util.UUID;
import java.util.concurrent.atomic.AtomicBoolean;

/** Runs the Flutter app and gives it the saved progress and the updates (lib/store.dart, channel "pm"). Here the internet is used only by Look, the self-update from the GitHub repository. The reports to the developer are sent by lib/report.dart; what they say about the phone is in report(). */
public class Main extends FlutterActivity {      // the name and the storage below are those of version 1.1.0: home screen icons and progress stay
    static final String REPO = "chobakk/pm-learn", RAW = "https://raw.githubusercontent.com/" + REPO + "/main/";
    static final AtomicBoolean installing = new AtomicBoolean();      // one install at a time, also across activity instances
    // Main is exported: only the system installer knows this random action, so no other app can fake its answer
    static final String INSTALL = "com.chobakk.pmlearn.INSTALLED." + UUID.randomUUID();
    private static volatile Main cur;      // gets the answers: a download goes on when Android replaces the activity
    private static volatile boolean asked, perm, catching;      // asked to install since the app was opened; the page for the install permission is open; Java crashes are kept
    private MethodChannel ch;
    private volatile boolean shown;

    @Override protected void onCreate(Bundle b) {
        // a rebuilt activity or an answer of the installer is not a new launch: asking again would be a loop
        if (b == null && !INSTALL.equals(getIntent().getAction())) asked = false;
        super.onCreate(b);
    }

    @Override public void configureFlutterEngine(FlutterEngine e) {
        super.configureFlutterEngine(e);
        ch = new MethodChannel(e.getDartExecutor().getBinaryMessenger(), "pm");
        cur = this;
        ch.setMethodCallHandler((c, r) -> {
            switch (c.method) {
                case "get": r.success(getSharedPreferences("progress", MODE_PRIVATE).getString("s", "")); return;
                case "put": getSharedPreferences("progress", MODE_PRIVATE).edit().putString("s", (String) c.arguments).apply(); break;
                case "version": r.success(version(this)); return;
                case "check": Look.start(getApplicationContext(), (Boolean) c.arguments); break;
                case "asked": asked = true; break;
                case "install": install(); break;
                case "report": r.success(report(getApplicationContext())); return;      // only called when the app has an address to report to
                // a Java crash now stands in this text too
                case "keep": getSharedPreferences("report", MODE_PRIVATE).edit().putString("s", (String) c.arguments).remove("crash").apply(); break;
                case "web": web(); break;
                default: r.notImplemented(); return;
            }
            r.success(null);
        });
    }

    /** The phone as the reports describe it, and what the reports have saved. From now on a crash in Java is kept for the next start. */
    private static Map<String, String> report(Context x) {
        SharedPreferences p = x.getSharedPreferences("report", MODE_PRIVATE);
        String raw = Settings.Secure.getString(x.getContentResolver(), Settings.Secure.ANDROID_ID), kind = "android";
        if (raw == null || raw.trim().isEmpty()) {
            kind = "random";
            raw = p.getString("id", null);
            if (raw == null) p.edit().putString("id", raw = UUID.randomUUID().toString()).apply();
        }
        if (!catching) {
            catching = true;
            Thread.UncaughtExceptionHandler old = Thread.getDefaultUncaughtExceptionHandler();
            Thread.setDefaultUncaughtExceptionHandler((t, e) -> {
                try { p.edit().putString("crash", new JSONObject().put("error", e.getClass().getName()).put("stack", Net.stack(e)).put("version", version(x)).toString()).commit(); } catch (Throwable again) { /* the crash itself matters more */ }
                if (old != null) old.uncaughtException(t, e);
            });
        }
        Map<String, String> m = new HashMap<>();
        m.put("device", Net.device(kind, raw)); m.put("name", Build.MANUFACTURER + " " + Build.MODEL); m.put("os", "Android " + Build.VERSION.RELEASE); m.put("version", version(x));
        m.put("s", p.getString("s", "")); m.put("crash", p.getString("crash", ""));
        return m;
    }

    static String version(Context x) {
        try { return x.getPackageManager().getPackageInfo(x.getPackageName(), 0).versionName; }
        catch (PackageManager.NameNotFoundException e) { return "0"; }
    }

    private void web() {
        try { startActivity(new Intent(Intent.ACTION_VIEW, Uri.parse("https://github.com/" + REPO))); }
        catch (Exception e) { fail(e); }
    }

    /** Looks for a new version and downloads it into the cache. Every answer goes to App.onUp({s: ...}); an automatic run answers only when the file is ready. */
    private static class Look {
        private static boolean running, ready;
        private static volatile boolean loud;      // the user pressed the button, maybe while an automatic run was busy
        static volatile JSONObject apk;      // the latest.json of the file that is ready

        static synchronized void start(Context x, boolean manual) {
            if (manual) loud = true;
            if (running || !manual && installing.get()) return;
            running = true;
            new Thread(() -> {
                Runnable say;
                try { say = find(x); } catch (Exception e) { say = () -> fail(e); }
                if (end() || ready) say.run();
            }).start();
        }
        private static synchronized boolean end() { boolean l = loud; running = loud = false; return l; }

        static File dir(Context x) { return new File(x.getCacheDir(), "update"); }
        static File file(Context x, JSONObject r) throws JSONException { return new File(dir(x), r.getString("v") + "-" + r.getLong("size") + ".apk"); }

        private static Runnable find(Context x) throws Exception {
            ready = false;
            File saved = new File(dir(x), "latest.json");
            JSONObject r;
            try {
                HttpURLConnection c = Net.open(RAW + "latest.json");      // {"v": "1.2.0", "apk": "PM-Learn-1.2.0.apk", "size": bytes, "notes": "text"}
                try {
                    int code = c.getResponseCode();
                    if (code == 404) return () -> send("none");
                    if (code != 200) throw new IOException("GitHub " + code);
                    r = new JSONObject(Net.text(c.getInputStream()));
                } finally { c.disconnect(); }
            } catch (Exception e) {      // no GitHub now: a file that an earlier open has completed can still be installed
                try (InputStream in = new FileInputStream(saved)) { r = new JSONObject(Net.text(in)); } catch (Exception none) { throw e; }
                if (!Net.newer(r.getString("v"), version(x)) || file(x, r).length() != r.getLong("size")) throw e;
            }
            String v = r.getString("v");
            if (!v.matches("\\d{1,9}(\\.\\d{1,9})*")) throw new IOException("bad version");
            boolean newer = Net.newer(v, version(x));
            if (newer && !r.getString("apk").matches("[\\w.-]+\\.apk")) throw new IOException("bad file name");
            File f = file(x, r);
            File[] old = dir(x).listFiles();
            if (old != null) for (File o : old) if (!newer || !o.equals(f)) o.delete();
            if (!newer) { apk = null; return () -> send("last", "v", version(x)); }
            dir(x).mkdirs();
            try (OutputStream o = new FileOutputStream(saved)) { o.write(r.toString().getBytes("UTF-8")); }
            Net.fetch(RAW + r.getString("apk"), f, r.getLong("size"), p -> { if (loud) send("dl", "p", p); });
            PackageInfo p = x.getPackageManager().getPackageArchiveInfo(f.getPath(), 0);
            if (p == null || !x.getPackageName().equals(p.packageName)) { f.delete(); throw new IOException("bad file"); }
            apk = r;
            ready = true;
            String mb = String.format(Locale.US, "%.1f MB", r.getLong("size") / 1048576.0), notes = r.optString("notes");
            boolean quiet = !loud;
            return () -> send("ready", "v", v, "mb", mb, "notes", notes, "ask", !asked, "quiet", quiet);
        }
    }

    private boolean allowed() { return Build.VERSION.SDK_INT < 26 || getPackageManager().canRequestPackageInstalls(); }

    private void install() {
        if (!installing.compareAndSet(false, true)) return;      // its answer is still coming
        asked = true;
        new Thread(() -> { try { session(); } catch (Exception e) { fail(e); } finally { installing.set(false); } }).start();
    }

    /** Hands the downloaded file to the system installer. */
    private void session() throws Exception {
        JSONObject a = Look.apk;
        if (a == null) throw new IOException("check for an update first");
        if (!allowed()) {
            startActivity(new Intent("android.settings.MANAGE_UNKNOWN_APP_SOURCES", Uri.parse("package:" + getPackageName())));
            perm = true;
            send("perm");
            return;
        }
        PackageInstaller pi = getPackageManager().getPackageInstaller();
        for (PackageInstaller.SessionInfo s : pi.getMySessions()) pi.abandonSession(s.getSessionId());      // copies that were never answered
        PackageInstaller.SessionParams sp = new PackageInstaller.SessionParams(PackageInstaller.SessionParams.MODE_FULL_INSTALL);
        sp.setAppPackageName("com.chobakk.pmlearn");      // Android refuses any other package
        int id = pi.createSession(sp);
        boolean ok = false;
        try (PackageInstaller.Session s = pi.openSession(id)) {
            long size = a.getLong("size"), done = 0;
            try (InputStream in = new FileInputStream(Look.file(this, a)); OutputStream o = s.openWrite("app", 0, size)) {
                byte[] buf = new byte[65536];
                for (int n; (n = in.read(buf)) > 0; done += n) o.write(buf, 0, n);
                if (done != size) throw new IOException("incomplete download");
                s.fsync(o);
            }
            // Android 10+ silently drops the install question of an app in the background: wait until the user is back
            while (!shown && !isDestroyed()) Thread.sleep(300);
            if (isDestroyed()) throw new IOException("closed");
            // CLEAR_TOP: the answer must reach this activity even while the install question is still on top of it
            Intent back = new Intent(Main.this, Main.class).setAction(INSTALL).addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP | Intent.FLAG_ACTIVITY_SINGLE_TOP);
            int mutable = Build.VERSION.SDK_INT >= 31 ? 1 << 25 : 0;      // FLAG_MUTABLE: the installer adds its status extras
            s.commit(PendingIntent.getActivity(Main.this, 0, back, PendingIntent.FLAG_UPDATE_CURRENT | mutable).getIntentSender());
            ok = true;
        } finally {
            if (!ok) pi.abandonSession(id);
        }
    }

    // the system installer reports back here
    @Override protected void onNewIntent(Intent i) {
        super.onNewIntent(i);
        if (!INSTALL.equals(i.getAction())) return;
        int st = i.getIntExtra(PackageInstaller.EXTRA_STATUS, PackageInstaller.STATUS_FAILURE);
        if (st == PackageInstaller.STATUS_PENDING_USER_ACTION) {
            try { startActivity((Intent) i.getParcelableExtra(Intent.EXTRA_INTENT)); send("wait"); } catch (Exception e) { fail(e); }
        } else if (st == PackageInstaller.STATUS_FAILURE_ABORTED) send("err", "m", "cancel");
        else if (st != PackageInstaller.STATUS_SUCCESS) {
            try { if (st == PackageInstaller.STATUS_FAILURE_INVALID) Look.file(this, Look.apk).delete(); } catch (Exception e) { /* nothing to delete */ }      // broken: download it again
            send("err", "m", String.valueOf(i.getStringExtra(PackageInstaller.EXTRA_STATUS_MESSAGE)));
        }
    }

    private static void fail(Exception e) { send("err", "m", e.getMessage() == null ? e.getClass().getSimpleName() : e.getMessage()); }

    private static void send(String s, Object... kv) {
        final JSONObject o = new JSONObject();
        try {
            o.put("s", s);
            for (int i = 0; i < kv.length; i += 2) o.put((String) kv[i], kv[i + 1]);
        } catch (JSONException e) { throw new IllegalArgumentException(e); }
        new Handler(Looper.getMainLooper()).post(() -> { Main m = cur; if (m != null) m.ch.invokeMethod("up", o.toString()); });
    }

    @Override public boolean popSystemNavigator() { return isTaskRoot() && moveTaskToBack(false); }      // Back on the first page keeps a running download alive
    @Override protected void onStart() {
        super.onStart(); shown = true;
        if (perm) { perm = false; if (allowed()) install(); else send("err", "m", "perm"); }      // back from the page for the install permission
    }
    @Override protected void onStop() { shown = false; super.onStop(); }
    @Override protected void onDestroy() { if (cur == this) cur = null; super.onDestroy(); }
}
