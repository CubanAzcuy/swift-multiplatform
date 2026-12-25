package dev.swiftcompose.mini

import dev.swiftmultiplatform.*

import android.app.Activity
import android.app.Instrumentation
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.Color
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.HandlerThread
import android.os.SystemClock
import android.view.FrameMetrics
import android.view.InputDevice
import android.view.MotionEvent
import android.view.Window
import java.io.File
import kotlin.math.abs

/** adb shell am instrument -w dev.swiftcompose.mini/.MiniChecks */
class MiniChecks : Instrumentation() {
    private val out = StringBuilder("\n"); private var failed = 0
    override fun onCreate(a: Bundle?) { super.onCreate(a); ComposeView.measures = true; start() }
    private fun check(n: String, ok: Boolean, d: String = "") { if (!ok) failed++; out.append(if (ok) "PASS " else "FAIL ").append("$n  [$d]\n") }
    private lateinit var app: Activity
    /** Only this app's own window, never the rest of the screen. */
    private fun shot(): Bitmap {
        val v = app.window.decorView; val b = Bitmap.createBitmap(v.width, v.height, Bitmap.Config.ARGB_8888)
        val done = java.util.concurrent.CountDownLatch(1); val t = HandlerThread("shot").apply { start() }
        android.view.PixelCopy.request(app.window, b, { done.countDown() }, Handler(t.looper)); done.await(); t.quit()
        return b
    }
    private fun near(p: Int, c: Int, tol: Int = 14) = abs(Color.red(p) - Color.red(c)) <= tol && abs(Color.green(p) - Color.green(c)) <= tol && abs(Color.blue(p) - Color.blue(c)) <= tol
    private fun hex(p: Int) = "%06X".format(p and 0xFFFFFF)
    private fun <T> main(b: () -> T): T { var r: T? = null; runOnMainSync { r = b() }; @Suppress("UNCHECKED_CAST") return r as T }
    private fun send(down: Long, action: Int, x: Float, y: Float) {
        check(app.hasWindowFocus()) { "something is in front of the app; not sending touches" }
        val e = MotionEvent.obtain(down, SystemClock.uptimeMillis(), action, x, y, 0); e.source = InputDevice.SOURCE_TOUCHSCREEN
        uiAutomation.injectInputEvent(e, true); e.recycle()
    }
    private fun tap(x: Float, y: Float) { val d = SystemClock.uptimeMillis(); send(d, 0, x, y); SystemClock.sleep(40); send(d, 1, x, y) }
    private fun fling(x: Float, y0: Float, y1: Float) {
        val d = SystemClock.uptimeMillis(); send(d, 0, x, y0)
        for (i in 1..8) { SystemClock.sleep(8); send(d, 2, x, y0 + (y1 - y0) * i / 8) }
        send(d, 1, x, y1)
    }
    override fun onStart() {
        try { run() } catch (e: Throwable) { check("no exception", false, e.stackTraceToString().take(1200)) }
        out.append(if (failed == 0) "ALL PASSED" else "$failed FAILED")
        finish(if (failed == 0) Activity.RESULT_OK else Activity.RESULT_CANCELED, Bundle().apply { putString("stream", out.toString()) })
    }
    private fun ms(v: Double) = "%.2f".format(v)
    private fun stat(l: List<Long>): String { if (l.isEmpty()) return "none"; val s = l.sorted(); return "median ${ms(s[s.size / 2] / 1e6)}, p95 ${ms(s[s.size * 95 / 100] / 1e6)}, max ${ms(s.last() / 1e6)} ms" }

    private fun run() {
        val a = startActivitySync(Intent(targetContext, MiniActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)) as MiniActivity
        app = a
        SystemClock.sleep(1500)
        val h = a.host; val at = IntArray(2); main { h.getLocationOnScreen(at) }
        val dp = a.resources.displayMetrics.density; val w = h.width
        val rate = @Suppress("DEPRECATION") a.windowManager.defaultDisplay.refreshRate
        out.append("${Build.MODEL}, Android ${Build.VERSION.RELEASE}, ${w}x${h.height}, density $dp, $rate Hz, first frame: Swift ${ms(h.swiftNs[0] / 1e6)} ms, replay ${ms(h.replayNs[0] / 1e6)} ms\n")
        val ox = at[0].toFloat(); val oy = at[1].toFloat()
        var s = shot()
        fun save(n: String, b: Bitmap) = File(a.filesDir, n).outputStream().use { b.compress(Bitmap.CompressFormat.PNG, 90, it) }
        save("start.png", s)
        val bx = w - 16 * dp - 57 * dp; val by = 64 * dp + 38 * dp
        fun px(x: Float, y: Float) = s.getPixel((ox + x).toInt(), (oy + y).toInt())
        check("header and list are drawn", near(px(w - 10 * dp, 30 * dp), 0xFFF3EDF7.toInt()) && near(px(w - 4 * dp, 80 * dp), 0xFFFFFFFF.toInt()) && near(px(bx, by), 0xFFE8DEF8.toInt()), "${hex(px(w - 10 * dp, 30 * dp))} ${hex(px(bx, by))}")

        // Animation only: properties, no recording, no recomposition
        main { h.recorded.clear(); h.propsChanged.clear(); h.swiftNs.clear(); h.replayNs.clear() }
        val b0 = main { Bridge.stat(1) }; val c0 = main { MiniBridge.rows() }
        SystemClock.sleep(1000)
        val rec = main { h.recorded.sum() }; val frames = main { h.recorded.size }; val props = main { h.propsChanged.sum() }
        check("the graphicsLayer animation only changes properties", frames > 20 && rec == 0 && props in frames - 3..frames + 3 && main { Bridge.stat(1) } == b0, "$frames frames, $rec layers recorded, $props property sets, ${main { Bridge.stat(1) } - b0} recomposed")
        out.append("  animation: Swift ${stat(main { h.swiftNs.toList() })}\n")

        // A counter changes: only that button recomposes
        main { h.recorded.clear() }
        tap(ox + w - 48 * dp, oy + by); SystemClock.sleep(900); s = shot(); save("tapped.png", s)
        check("tapping a counter updates it", near(px(bx, by), 0xFFB3261E.toInt()), hex(px(bx, by)))
        check("only the button recomposed, not the rows", main { MiniBridge.rows() } == c0, "${main { MiniBridge.rows() } - c0} rows, ${main { Bridge.stat(1) } - b0} bodies, ${main { h.recorded.sum() }} layers recorded")

        // Fling
        val metrics = ArrayList<Long>(); val thread = HandlerThread("m").apply { start() }
        val listener = Window.OnFrameMetricsAvailableListener { _, m, _ -> synchronized(metrics) { metrics += m.getMetric(FrameMetrics.TOTAL_DURATION) } }
        val rows0 = main { MiniBridge.rows() }; val texts0 = main { Bridge.stat(7) }
        main { a.window.addOnFrameMetricsAvailableListener(listener, Handler(thread.looper)); h.swiftNs.clear(); h.replayNs.clear(); h.recorded.clear(); h.stages.clear() }
        repeat(6) { fling(ox + w / 3f, oy + h.height * .8f, oy + h.height * .25f); SystemClock.sleep(700) }
        val sw = main { h.swiftNs.toList() }; val rp = main { h.replayNs.toList() }; val st = main { h.stages.toList() }
        main { a.window.removeOnFrameMetricsAvailableListener(listener) }
        val total = synchronized(metrics) { metrics.toList() }
        s = shot(); save("scrolled.png", s)
        fun runs(x: Float, hit: (Int) -> Boolean): Int { var n = 0; var on = false; for (y in (oy + 70 * dp).toInt() until (oy + h.height - 30 * dp).toInt()) { val k = hit(s.getPixel((ox + x).toInt(), y)); if (k && !on) n++; on = k }; return n }
        fun buttons() = runs(w - 73 * dp) { near(it, 0xFFE8DEF8.toInt()) || near(it, 0xFFB3261E.toInt()) }
        fun avatars() = runs(20 * dp) { Color.red(it) + Color.green(it) + Color.blue(it) < 520 }
        check("every row still has its button after scrolling", avatars() > 0 && abs(avatars() - buttons()) <= 1, "${avatars()} rows, ${buttons()} buttons, ${main { h.restored }} layers restored")
        val made = main { MiniBridge.rows() } - rows0
        check("flinging scrolls the list and composes new rows", made > 20, "$made rows composed, ${main { Bridge.stat(7) } - texts0} texts measured")
        val budget = 1e9 / rate
        out.append("  fling, ${sw.size} frames: Swift ${stat(sw)}\n  replay ${stat(rp)}\n  whole frame (Android's FrameMetrics) ${stat(total)}; over ${ms(budget / 1e6)} ms: ${total.count { it > budget }} of ${total.size}\n")
        val worst = st.sortedByDescending { it.sum() }.take(5).joinToString { "${it[0]}/${it[1]}/${it[2]}" }
        out.append("  slowest Swift frames, recompose/layout/record us: $worst\n")
        for (i in 0..2) out.append("  ${listOf("recompose", "layout", "record")[i]}: ${stat(st.map { it[i] * 1000L })}\n")

        // Back to the top: the native view is in its place in the list
        repeat(9) { fling(ox + w / 3f, oy + h.height * .25f, oy + h.height * .85f); SystemClock.sleep(250) }
        SystemClock.sleep(1500); s = shot(); save("top.png", s)
        val v = main { IntArray(4).also { val x = h.holders[100]; it[0] = x.left; it[1] = x.top; it[2] = x.width; it[3] = x.height } }
        check("the counter kept its value after scrolling away", near(px(bx, by), 0xFFB3261E.toInt()), hex(px(bx, by)))
        val dark = (v[0] until v[0] + v[2]).count { x -> (v[1] until v[1] + v[3] step 3).any { y -> Color.green(s.getPixel(ox.toInt() + x, oy.toInt() + y)) < 170 } }
        check("the native EditText is drawn in the list", (abs(v[3] - 56 * dp) < 2).let { it && dark > 50 }, "at ${v.toList()}, $dark dark columns")
    }
}
