package dev.swiftcompose.bench

import android.accessibilityservice.AccessibilityServiceInfo
import android.app.Activity
import android.app.Instrumentation
import android.content.ClipData
import android.content.ClipboardManager
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.Rect
import android.os.Bundle
import android.os.SystemClock
import android.view.InputDevice
import android.view.KeyEvent
import android.view.MotionEvent
import android.view.View
import android.view.ViewGroup
import android.view.WindowManager
import android.view.accessibility.AccessibilityNodeInfo
import android.view.accessibility.AccessibilityWindowInfo
import android.view.inputmethod.EditorInfo
import android.view.inputmethod.ExtractedTextRequest
import android.view.inputmethod.InputConnection
import android.view.inspector.WindowInspector
import java.io.File
import java.util.Random

/** Real touches on the "fields" screen's selection handles and menu. Run in both apps, the two outputs should be the same. */
abstract class Handles : Instrumentation() {
    override fun onCreate(a: Bundle?) { super.onCreate(a); drags = a?.getString("steps")?.toInt() ?: 10; start() }
    abstract fun activityName(): String
    private var drags = 10
    private val out = StringBuilder("\n")
    private lateinit var activity: Activity
    private var ic: InputConnection? = null
    private val d by lazy { targetContext.resources.displayMetrics.density }
    private val auto by lazy { uiAutomation }
    private fun <T> main(f: () -> T): T { var r: T? = null; runOnMainSync { r = f() }; @Suppress("UNCHECKED_CAST") return r as T }
    private fun editor(v: View): View? = if (v.isFocused && v.onCheckIsTextEditor()) v else (v as? ViewGroup)?.let { g -> (0 until g.childCount).firstNotNullOfOrNull { editor(g.getChildAt(it)) } }

    private fun state(): String {
        val e = main { ic?.getExtractedText(ExtractedTextRequest(), 0) } ?: return "closed"; val t = e.text.toString().replace("\n", "\\n")
        val x = e.text.toString().substring(0, e.selectionStart).count { it == '\n' }; val y = e.text.toString().substring(0, e.selectionEnd).count { it == '\n' }
        return t.substring(0, e.selectionStart + x) + "[" + t.substring(e.selectionStart + x, e.selectionEnd + y) + "]" + t.substring(e.selectionEnd + y)
    }
    /** The handles' windows on the screen, left to right. */
    private fun handles(): List<Rect> = main {
        val s = (40 * d + 0.5f).toInt()
        WindowInspector.getGlobalWindowViews().filter { it.width == s && it.height == s }.map { v -> val p = IntArray(2); v.getLocationOnScreen(p); Rect(p[0], p[1], p[0] + s, p[1] + s) }.sortedBy { it.left * 10_000 + it.top }
    }
    private fun menu(): List<AccessibilityNodeInfo> {
        val found = ArrayList<AccessibilityNodeInfo>()
        fun walk(n: AccessibilityNodeInfo?) { n ?: return; if (!(n.text ?: n.contentDescription).isNullOrEmpty()) found += n; for (i in 0 until n.childCount) walk(n.getChild(i)) }
        auto.windows.filter { it.type != AccessibilityWindowInfo.TYPE_SYSTEM && it.type != AccessibilityWindowInfo.TYPE_INPUT_METHOD && it.type != AccessibilityWindowInfo.TYPE_ACCESSIBILITY_OVERLAY }
            .forEach { w -> val r = w.root; if (r != null && main { activity.window.decorView.createAccessibilityNodeInfo().windowId } != r.windowId) walk(r) }
        return found
    }
    private fun say(what: String) {
        val m = menu()
        out.append("$what: ${state()} handles=${handles().joinToString(" ") { "${it.left},${it.top}" }} menu=${m.map { it.text ?: it.contentDescription }.filter { it.toString() != "Autofill" }}\n")
    }

    private fun touch(action: Int, x: Float, y: Float, down: Long) {
        val e = MotionEvent.obtain(down, SystemClock.uptimeMillis(), action, x, y, 0); e.source = InputDevice.SOURCE_TOUCHSCREEN; auto.injectInputEvent(e, true); e.recycle()
    }
    private fun tap(x: Float, y: Float) { val t = SystemClock.uptimeMillis(); touch(0, x, y, t); SystemClock.sleep(20); touch(1, x, y, t) }
    private val rest = 650L       // Android's menu waits for, and then fades in and out
    private fun press(item: String) { val n = menu().firstOrNull { it.text?.toString() == item }; if (n == null) { out.append("no $item\n"); return }; val r = Rect(); n.getBoundsInScreen(r); tap(r.exactCenterX(), r.exactCenterY()); SystemClock.sleep(rest); say(item) }
    /** Drags handle [i] over [path] (dp, from where it was taken) and tells the selection on the way. */
    private fun drag(name: String, i: Int, path: List<Pair<Float, Float>>, during: String? = null) {
        val h = handles().getOrNull(i) ?: run { out.append("$name: no handle $i\n"); return }
        val x = h.exactCenterX(); val y = h.top + 12 * d; val t = SystemClock.uptimeMillis()
        touch(0, x, y, t)
        for ((k, p) in path.withIndex()) { touch(2, x + p.first * d, y + p.second * d, t); SystemClock.sleep(34); out.append("  $name $k ${state()}\n"); if (during != null && k == path.size / 2) { SystemClock.sleep(300); say("  held"); shot(during) } }
        touch(1, x + path.last().first * d, y + path.last().second * d, t); SystemClock.sleep(rest); say(name)
    }
    private fun line(dx: Float, dy: Float, n: Int = 8) = (1..n).map { dx * it / n to dy * it / n }
    private fun shot(name: String) {
        val b = auto.takeScreenshot()?.copy(Bitmap.Config.ARGB_8888, false) ?: return
        File(targetContext.getExternalFilesDir(null), "handles-$name.png").outputStream().use { b.compress(Bitmap.CompressFormat.PNG, 100, it) }
    }
    private fun connect() { ic = main { editor(activity.window.decorView)?.onCreateInputConnection(EditorInfo()) } }

    override fun onStart() {
        super.onStart()
        auto.serviceInfo = auto.serviceInfo.apply { flags = flags or AccessibilityServiceInfo.FLAG_RETRIEVE_INTERACTIVE_WINDOWS }
        main { targetContext.getSystemService(ClipboardManager::class.java).setPrimaryClip(ClipData.newPlainText("", "clip")) }
        activity = startActivitySync(Intent().setClassName(targetContext.packageName, activityName()).putExtra("screen", "fields").addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TASK))
        SystemClock.sleep(1000)
        val top = main { val p = IntArray(2); activity.window.decorView.findViewById<View>(android.R.id.content).getLocationOnScreen(p); p[1] }
        val nameY = top + 40 * d; val notesY = nameY + 72 * d; fun x(v: Int) = 28 * d + v * d

        tap(x(70), nameY); SystemClock.sleep(rest); connect(); say("tap"); shot("cursor")
        handles().firstOrNull()?.let { tap(it.exactCenterX(), it.top + 12 * d) }; SystemClock.sleep(rest); say("tap handle"); shot("cursormenu")
        handles().firstOrNull()?.let { tap(it.exactCenterX(), it.top + 12 * d) }; SystemClock.sleep(rest); say("tap handle again")
        drag("cursor right", 0, line(90f, 0f), "cursordrag"); drag("cursor left", 0, line(-140f, 4f)); drag("cursor down", 0, line(20f, 60f))
        main { ic!!.commitText("x", 1) }; SystemClock.sleep(rest); say("typed")
        tap(x(75), nameY); SystemClock.sleep(60); tap(x(75), nameY); SystemClock.sleep(rest); say("double tap"); shot("word")
        drag("end right", 1, line(80f, 0f, 14), "enddrag"); drag("end left", 1, line(-30f, 0f, 14)); drag("end over start", 1, line(-150f, 0f, 14)); drag("start right", 1, line(100f, 0f, 14)); shot("after")
        press("Copy"); tap(x(150), nameY); SystemClock.sleep(rest); handles().firstOrNull()?.let { tap(it.exactCenterX(), it.top + 12 * d) }; SystemClock.sleep(rest); press("Paste")
        tap(x(20), nameY); SystemClock.sleep(rest); handles().firstOrNull()?.let { tap(it.exactCenterX(), it.top + 12 * d) }; SystemClock.sleep(rest); press("Select all"); shot("all"); press("Cut")
        tap(x(20), nameY); SystemClock.sleep(rest); say("tap empty")

        val t = SystemClock.uptimeMillis(); touch(0, x(60), notesY, t); SystemClock.sleep(600); connect(); say("hold"); shot("hold"); touch(1, x(60), notesY, t); SystemClock.sleep(rest); say("held"); shot("lines")
        val r = Random(3)
        repeat(drags) { k ->
            val n = handles().size; if (n == 0) { out.append("$k no handles\n"); return@repeat }
            var a = 0f; var b = 0f; val sx = r.nextFloat() * 24 - 12; val sy = r.nextFloat() * 14 - 7
            drag("random $k", r.nextInt(2) % n, (1..12).map { a += sx + r.nextFloat() * 8 - 4; b += sy + r.nextFloat() * 4 - 2; a to b })
        }
        shot("random")
        val back = SystemClock.uptimeMillis()
        for (a in 0..1) auto.injectInputEvent(KeyEvent(back, back, a, KeyEvent.KEYCODE_BACK, 0, 0, 0, 0, 0, InputDevice.SOURCE_KEYBOARD), true)
        SystemClock.sleep(rest); say("back"); shot("back")
        val t2 = SystemClock.uptimeMillis(); touch(0, x(200), notesY, t2); SystemClock.sleep(600); touch(1, x(200), notesY, t2); SystemClock.sleep(rest); say("hold after the line"); shot("end")
        finish(0, Bundle().apply { putString(REPORT_KEY_STREAMRESULT, out.toString()) })
    }
}
