package com.chobakk.pmlearn;

import android.app.PendingIntent;
import android.content.Intent;
import android.content.pm.PackageInstaller;
import android.content.pm.PackageManager;
import android.net.Uri;
import android.os.Build;

import io.flutter.embedding.android.FlutterActivity;
import io.flutter.embedding.engine.FlutterEngine;
import io.flutter.plugin.common.MethodChannel;

import org.json.JSONException;
import org.json.JSONObject;

import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import java.util.Locale;
import java.util.UUID;
import java.util.concurrent.atomic.AtomicBoolean;

/** Runs the Flutter app and gives it the saved progress and the updates (lib/store.dart, channel "pm"). The internet is used only by Up, the self-update from the GitHub repository. */
public class Main extends FlutterActivity {      // the name and the storage below are those of version 1.1.0: home screen icons and progress stay
    static final String REPO = "chobakk/pm-learn", RAW = "https://raw.githubusercontent.com/" + REPO + "/main/";
    static final AtomicBoolean busy = new AtomicBoolean();      // one download at a time, also across activity instances
    // Main is exported: only the system installer knows this random action, so no other app can fake its answer
    static final String INSTALL = "com.chobakk.pmlearn.INSTALLED." + UUID.randomUUID();
    private MethodChannel ch;
    private final Up up = new Up();
    private volatile boolean shown;

    @Override public void configureFlutterEngine(FlutterEngine e) {
        super.configureFlutterEngine(e);
        ch = new MethodChannel(e.getDartExecutor().getBinaryMessenger(), "pm");
        ch.setMethodCallHandler((c, r) -> {
            switch (c.method) {
                case "get": r.success(getSharedPreferences("progress", MODE_PRIVATE).getString("s", "")); return;
                case "put": getSharedPreferences("progress", MODE_PRIVATE).edit().putString("s", (String) c.arguments).apply(); break;
                case "version": r.success(up.version()); return;
                case "check": up.check(); break;
                case "install": up.install(); break;
                case "web": up.web(); break;
                default: r.notImplemented(); return;
            }
            r.success(null);
        });
    }

    /** Self-update; every answer goes to App.onUp({s: ...}). */
    private class Up {
        private volatile JSONObject apk;      // latest.json as found by check()

        String version() {
            try { return getPackageManager().getPackageInfo(getPackageName(), 0).versionName; }
            catch (PackageManager.NameNotFoundException e) { return "0"; }
        }

        void web() {
            try { startActivity(new Intent(Intent.ACTION_VIEW, Uri.parse("https://github.com/" + REPO))); }
            catch (Exception e) { fail(e); }
        }

        void check() {
            new Thread() { @Override public void run() {
                try { find(); } catch (Exception e) { fail(e); }
            } }.start();
        }

        void install() {
            if (!busy.compareAndSet(false, true)) { fail(new IOException("the previous download is still stopping, try again")); return; }
            new Thread() { @Override public void run() {
                try { download(); } catch (Exception e) { fail(e); } finally { busy.set(false); }
            } }.start();
        }

        private void find() throws Exception {
            HttpURLConnection c = open(RAW + "latest.json");      // {"v": "1.2.0", "apk": "PM-Learn-1.2.0.apk", "size": bytes, "notes": "text"}
            JSONObject r;
            try {
                int code = c.getResponseCode();
                if (code == 404) { send("none"); return; }
                if (code != 200) throw new IOException("GitHub " + code);
                r = new JSONObject(text(c.getInputStream()));
            } finally { c.disconnect(); }
            String v = r.getString("v");
            if (!v.matches("\\d{1,9}(\\.\\d{1,9})*")) throw new IOException("bad version");
            if (!newer(v, version())) { send("last", "v", version()); return; }
            if (!r.getString("apk").matches("[\\w.-]+\\.apk")) throw new IOException("bad file name");
            apk = r;
            send("new", "v", v, "mb", String.format(Locale.US, "%.1f MB", r.getLong("size") / 1048576.0), "notes", r.optString("notes"));
        }

        private void download() throws Exception {
            JSONObject a = apk;
            if (a == null) throw new IOException("check for an update first");
            // API 26+, not in the API 23 jar
            if (Build.VERSION.SDK_INT >= 26 && !(Boolean) PackageManager.class.getMethod("canRequestPackageInstalls").invoke(getPackageManager())) {
                startActivity(new Intent("android.settings.MANAGE_UNKNOWN_APP_SOURCES", Uri.parse("package:" + getPackageName())));
                send("perm");
                return;
            }
            long size = a.getLong("size"), done = 0;
            PackageInstaller pi = getPackageManager().getPackageInstaller();
            PackageInstaller.SessionParams sp = new PackageInstaller.SessionParams(PackageInstaller.SessionParams.MODE_FULL_INSTALL);
            sp.setAppPackageName("com.chobakk.pmlearn");      // Android refuses any other package
            int id = pi.createSession(sp);
            boolean ok = false;
            HttpURLConnection c = null;
            try (PackageInstaller.Session s = pi.openSession(id)) {
                c = open(RAW + a.getString("apk"));
                if (c.getResponseCode() != 200) throw new IOException("GitHub " + c.getResponseCode());
                try (InputStream in = c.getInputStream(); OutputStream o = s.openWrite("app", 0, size)) {
                    byte[] buf = new byte[65536];
                    int last = -1;
                    for (int n; (n = in.read(buf)) > 0; ) {
                        done += n;
                        if (done > size || isDestroyed()) break;
                        o.write(buf, 0, n);
                        int p = (int) (done * 100 / size);
                        if (p != last) send("dl", "p", last = p);
                    }
                    if (done != size || isDestroyed()) throw new IOException("incomplete download");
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
                if (c != null) c.disconnect();
                if (!ok) pi.abandonSession(id);
            }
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
        else if (st != PackageInstaller.STATUS_SUCCESS) send("err", "m", String.valueOf(i.getStringExtra(PackageInstaller.EXTRA_STATUS_MESSAGE)));
    }

    private void fail(Exception e) { send("err", "m", e.getMessage() == null ? e.getClass().getSimpleName() : e.getMessage()); }

    private void send(String s, Object... kv) {
        final JSONObject o = new JSONObject();
        try {
            o.put("s", s);
            for (int i = 0; i < kv.length; i += 2) o.put((String) kv[i], kv[i + 1]);
        } catch (JSONException e) { throw new IllegalArgumentException(e); }
        runOnUiThread(new Runnable() { @Override public void run() {
            if (!isDestroyed() && ch != null) ch.invokeMethod("up", o.toString());
        } });
    }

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

    /** Is version a newer than b ("1.10.0" > "1.9")? Checked by tools/UpTest.java. */
    public static boolean newer(String a, String b) {
        String[] x = a.split("\\."), y = b.split("\\.");
        for (int i = 0; i < Math.max(x.length, y.length); i++) {
            int p = i < x.length ? num(x[i]) : 0, q = i < y.length ? num(y[i]) : 0;
            if (p != q) return p > q;
        }
        return false;
    }
    private static int num(String s) { try { return Integer.parseInt(s.trim()); } catch (NumberFormatException e) { return 0; } }

    @Override public boolean popSystemNavigator() { return isTaskRoot() && moveTaskToBack(false); }      // Back on the first page keeps a running download alive
    @Override protected void onStart() { super.onStart(); shown = true; }
    @Override protected void onStop() { shown = false; super.onStop(); }
}
