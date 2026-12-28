package dev.swiftmultiplatform.uitests.android;

import android.content.ContentProvider;
import android.content.ContentValues;
import android.content.Context;
import android.content.pm.PackageManager;
import android.database.Cursor;
import android.database.MatrixCursor;
import android.net.Uri;

/** A provider of downloadable fonts that takes its time, has none, and remembers which thread asked it. */
public class SlowFonts extends ContentProvider {
    private static volatile String asked = "";
    private static Context context;

    /** The thread of the last question, or "". */
    public static String asked() { return asked; }
    public static void forget() { asked = ""; }
    /** What this app is signed with, in hex: a font provider is only asked if the app knows its certificate. */
    public static String certificate() throws PackageManager.NameNotFoundException {
        return context.getPackageManager().getPackageInfo(context.getPackageName(), PackageManager.GET_SIGNATURES).signatures[0].toCharsString();
    }

    @Override public boolean onCreate() { context = getContext(); return true; }
    @Override public Cursor query(Uri uri, String[] projection, String selection, String[] arguments, String order) {
        asked = Thread.currentThread().getName();
        try { Thread.sleep(300); } catch (InterruptedException e) { Thread.currentThread().interrupt(); }
        return new MatrixCursor(projection);
    }
    @Override public String getType(Uri uri) { return null; }
    @Override public Uri insert(Uri uri, ContentValues values) { return null; }
    @Override public int delete(Uri uri, String selection, String[] arguments) { return 0; }
    @Override public int update(Uri uri, ContentValues values, String selection, String[] arguments) { return 0; }
}
