package dev.swiftmultiplatform.uitests.android;

import android.content.res.Configuration;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.view.ContextThemeWrapper;
import android.view.View;
import android.view.WindowManager;
import android.widget.FrameLayout;
import dev.swiftmultiplatform.ComposeView;
import java.util.ArrayList;

/**
 * Runs the tests, one per message of the main thread's Looper, so that a test can drain Swift's main queue itself.
 * Extras: "filter" (classes or Class.test, comma separated), "after" (start after this Class.test), "density" (dpi), "seconds"
 * (stop and say so after that long), "record" (write all golden pictures anew).
 */
public class TestActivity extends TestBase {         // generate.py writes TestBase
    private static TestActivity current;
    private final Handler handler = new Handler(Looper.getMainLooper());
    private final ArrayList<ComposeView> hosts = new ArrayList<>();
    private FrameLayout root;
    private int dpi;

    @Override protected void onCreate(Bundle saved) {
        super.onCreate(saved);
        current = this;
        // What Swift prints before it stops the app goes to a file that host.py reads: files/output.txt on the shared storage.
        try {
            java.io.FileOutputStream output = new java.io.FileOutputStream(new java.io.File(getExternalFilesDir(null), "output.txt"));
            android.system.Os.dup2(output.getFD(), 1);
            android.system.Os.dup2(output.getFD(), 2);
        } catch (java.io.IOException | android.system.ErrnoException e) { android.util.Log.w("MCTEST", "no output file: " + e); }
        goldenFolders();
        getWindow().addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
        root = new FrameLayout(this);
        setContentView(root);
        // The first ComposeView starts Swift (compose_main and the calls into Kotlin).
        ComposeView first = new ComposeView(this);
        root.addView(first, new FrameLayout.LayoutParams(1, 1));
        attachPlatform();
        String filter = getIntent().getStringExtra("filter"), after = getIntent().getStringExtra("after");
        dpi = getIntent().getIntExtra("density", 480);
        long seconds = getIntent().getIntExtra("seconds", 3600);
        root.postDelayed(() -> {
            plan(filter == null ? "" : filter, after == null ? "" : after);
            long end = android.os.SystemClock.uptimeMillis() + seconds * 1000;
            long focusBy = android.os.SystemClock.uptimeMillis() + 10_000;
            handler.post(new Runnable() {
                @Override public void run() {
                    // A test holds the main thread for seconds. While the window's focus event still waits for that
                    // thread, Android takes the app for stuck after 5 s and kills it, so the first test lets it in.
                    if (!hasWindowFocus() && android.os.SystemClock.uptimeMillis() < focusBy) { handler.postDelayed(this, 50); return; }
                    int state = runNext(android.os.SystemClock.uptimeMillis() < end);
                    if (state == 2) { handler.postDelayed(this, 1); return; }
                    removeHosts();
                    if (state == 1) handler.post(this);
                }
            });
        }, 500);
    }

    /**
     * For GoldenSnapshot.android.swift: the goldens come out of the assets into files/goldens, and what is written goes to
     * files/golden-results, which host.py empties before a run and reads after it.
     */
    private void goldenFolders() {
        java.io.File goldens = new java.io.File(getExternalFilesDir(null), "goldens"), results = new java.io.File(getExternalFilesDir(null), "golden-results");
        goldens.mkdirs();
        results.mkdirs();
        java.io.File[] old = goldens.listFiles();
        if (old != null) for (java.io.File f : old) f.delete();
        try {
            for (String name : getAssets().list("goldens")) {
                try (java.io.InputStream in = getAssets().open("goldens/" + name);
                     java.io.OutputStream out = new java.io.FileOutputStream(new java.io.File(goldens, name))) {
                    byte[] part = new byte[65536];
                    for (int n = in.read(part); n > 0; n = in.read(part)) out.write(part, 0, n);
                }
            }
            android.system.Os.setenv("MC_GOLDENS_DIR", goldens.getPath(), true);
            android.system.Os.setenv("MC_GOLDEN_RESULTS_DIR", results.getPath(), true);
            android.system.Os.setenv("MC_RECORD_GOLDENS", getIntent().getBooleanExtra("record", false) ? "1" : "0", true);
        } catch (java.io.IOException | android.system.ErrnoException e) { android.util.Log.e("MCTEST", "no goldens: " + e); }
    }

    /** A ComposeView of at most this size in dp, at the tests' density, showing the screen "uitest"; its number. */
    static int makeHost(float widthDp, float heightDp) {
        TestActivity a = current;
        a.removeHosts();
        int width = Math.round(widthDp * a.dpi / 160), height = Math.round(heightDp * a.dpi / 160);
        Configuration c = new Configuration(a.getResources().getConfiguration());
        c.densityDpi = a.dpi;
        c.fontScale = 1;
        c.uiMode = (c.uiMode & ~Configuration.UI_MODE_NIGHT_MASK) | Configuration.UI_MODE_NIGHT_NO;
        ContextThemeWrapper context = new ContextThemeWrapper(a, a.getTheme());
        context.applyOverrideConfiguration(c);
        ComposeView view = new ComposeView(context);
        view.setContent("uitest");
        a.hosts.add(view);
        // As the content of Compose's test activity: it wraps what it shows, within the size of the test.
        a.root.addView(view, new FrameLayout.LayoutParams(-2, -2));
        view.measure(View.MeasureSpec.makeMeasureSpec(width, View.MeasureSpec.AT_MOST), View.MeasureSpec.makeMeasureSpec(height, View.MeasureSpec.AT_MOST));
        return view.getNumber();
    }

    static void removeHost() { current.removeHosts(); }

    private void removeHosts() {
        for (ComposeView v : hosts) { v.disposeComposition(); root.removeView(v); }
        hosts.clear();
    }

    private native void plan(String filter, String after);
    /** Runs one test: 1. Or 0 when there is none left, or when [time] is up; 2 while an async one goes on. */
    private native int runNext(boolean time);
}
