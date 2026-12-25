package dev.swiftcompose.bench

import android.app.Activity
import android.app.Instrumentation
import android.content.Intent
import android.os.*
import android.view.FrameMetrics
import android.view.InputDevice
import android.view.MotionEvent
import android.view.Window
import java.io.File

/** The same gestures and measurements for both apps. Prints one line per phase. */
abstract class Bench : Instrumentation() {
    abstract fun rows(): Int
    private var shot = false
    private var quick = false
    private var screen: String? = null
    override fun onCreate(a: Bundle?) { super.onCreate(a); shot = a?.getString("shot") != null; quick = a?.getString("quick") != null; screen = a?.getString("screen"); start() }
    private val out = StringBuilder("\n")
    private fun <T> main(b: () -> T): T { var r: T? = null; runOnMainSync { r = b() }; @Suppress("UNCHECKED_CAST") return r as T }
    private var down = 0L
    private lateinit var app: Activity
    private fun send(action: Int, x: Float, y: Float) {
        check(app.hasWindowFocus()) { "something is in front of the app; not sending touches" }
        val e = MotionEvent.obtain(down, SystemClock.uptimeMillis(), action, x, y, 0); e.source = InputDevice.SOURCE_TOUCHSCREEN
        uiAutomation.injectInputEvent(e, false); e.recycle()
    }
    private fun move(x: Float, y0: Float, y1: Float, steps: Int) {
        down = SystemClock.uptimeMillis(); send(0, x, y0)
        for (i in 1..steps) { SystemClock.sleep(maxOf(0, down + i * 8L - SystemClock.uptimeMillis())); send(2, x, y0 + (y1 - y0) * i / steps) }
        send(1, x, y1)
    }
    private fun swipe(y: Float, x0: Float, x1: Float, steps: Int) {
        down = SystemClock.uptimeMillis(); send(0, x0, y)
        for (i in 1..steps) { SystemClock.sleep(maxOf(0, down + i * 8L - SystemClock.uptimeMillis())); send(2, x0 + (x1 - x0) * i / steps, y) }
        send(1, x1, y)
    }
    /** CPU nanoseconds used so far by the main thread and the render thread. */
    private fun cpu(): LongArray {
        val r = LongArray(2)
        File("/proc/self/task").listFiles()!!.forEach { t ->
            val k = if (t.name == Process.myPid().toString()) 0 else if (runCatching { File(t, "comm").readText().trim() }.getOrNull() == "RenderThread") 1 else -1
            if (k >= 0) r[k] += File(t, "schedstat").readText().split(" ")[0].toLong()
        }
        return r
    }
    private fun p(l: List<Long>, q: Int) = "%.2f".format(l.sorted()[minOf(l.size - 1, l.size * q / 100)] / 1e6)

    override fun onStart() {
        val a = startActivitySync(targetContext.packageManager.getLaunchIntentForPackage(targetContext.packageName)!!.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK).putExtra("screen", screen))     // -e screen feed: the harder screen
        app = a
        val frames = ArrayList<LongArray>()
        val ht = HandlerThread("m").apply { start() }
        val l = Window.OnFrameMetricsAvailableListener { _, m, _ ->
            fun g(i: Int) = m.getMetric(i)
            val ui = g(FrameMetrics.INPUT_HANDLING_DURATION) + g(FrameMetrics.ANIMATION_DURATION) + g(FrameMetrics.LAYOUT_MEASURE_DURATION) + g(FrameMetrics.DRAW_DURATION)
            val render = g(FrameMetrics.SYNC_DURATION) + g(FrameMetrics.COMMAND_ISSUE_DURATION) + g(FrameMetrics.SWAP_BUFFERS_DURATION)
            synchronized(frames) { frames += longArrayOf(ui, render, g(FrameMetrics.TOTAL_DURATION), if (Build.VERSION.SDK_INT >= 31) g(FrameMetrics.GPU_DURATION) else 0, if (Build.VERSION.SDK_INT >= 31) g(FrameMetrics.DEADLINE) else 0) }
        }
        main { a.window.addOnFrameMetricsAvailableListener(l, Handler(ht.looper)) }
        SystemClock.sleep(1500)
        if (shot) {     // -e shot 1: only this app's own window, to compare the two apps' pixels
            val b = android.graphics.Bitmap.createBitmap(a.window.decorView.width, a.window.decorView.height, android.graphics.Bitmap.Config.ARGB_8888)
            val done = java.util.concurrent.CountDownLatch(1)
            android.view.PixelCopy.request(a.window, b, { done.countDown() }, Handler(ht.looper)); done.await()
            File(targetContext.getExternalFilesDir(null), "shot.png").outputStream().use { b.compress(android.graphics.Bitmap.CompressFormat.PNG, 90, it) }
            finish(Activity.RESULT_OK, Bundle()); return
        }
        check(main { rows() } > 0) { "$screen did not load" }
        val h = a.window.decorView.height; val x = a.window.decorView.width / 3f
        fun phase(name: String, b: () -> Unit) {
            SystemClock.sleep(300); synchronized(frames) { frames.clear() }
            val r0 = main { rows() }; val gc0 = Debug.getRuntimeStat("art.gc.gc-count").toInt(); val c0 = cpu(); val p0 = Process.getElapsedCpuTime(); val t0 = SystemClock.uptimeMillis()
            b()
            val t = SystemClock.uptimeMillis() - t0; val c1 = cpu(); val p1 = Process.getElapsedCpuTime(); val f = synchronized(frames) { frames.toList() }; val r = main { rows() } - r0
            check(f.isNotEmpty()) { "$name: no frames" }
            check(r > 0 || name != "drag" && name != "fling") { "$name: the list did not move" }
            @Suppress("DEPRECATION") val hz = a.windowManager.defaultDisplay.refreshRate; val budget = 1e9 / hz
            fun c(i: Int) = f.map { it[i] }
            out.append("$name hz=${hz.toInt()} ms=$t frames=${f.size} rows=$r ui50=${p(c(0), 50)} ui95=${p(c(0), 95)} ui99=${p(c(0), 99)} uimax=${p(c(0), 100)} render50=${p(c(1), 50)} render95=${p(c(1), 95)} gpu50=${p(c(3), 50)} total50=${p(c(2), 50)} total95=${p(c(2), 95)} uiover=${f.count { it[0] > budget }} missed=${f.count { it[4] > 0 && it[2] > it[4] }} maincpu=${"%.2f".format((c1[0] - c0[0]) / 1e6 / f.size)} rendercpu=${"%.2f".format((c1[1] - c0[1]) / 1e6 / f.size)} allcpu=${"%.2f".format((p1 - p0).toDouble() / f.size)} gc=${Debug.getRuntimeStat("art.gc.gc-count").toInt() - gc0}\n")
        }
        phase("animation") { SystemClock.sleep(if (quick) 700 else 2000) }
        if (quick) { finish(Activity.RESULT_OK, Bundle().apply { putString("stream", out.toString()) }); return }     // -e quick 1: only the start
        if (screen == "feed") {
            val w = a.window.decorView.width; val y = 140 * a.resources.displayMetrics.density
            fun row() = android.graphics.Bitmap.createBitmap(w, 60, android.graphics.Bitmap.Config.ARGB_8888).also { b ->
                val done = java.util.concurrent.CountDownLatch(1)
                android.view.PixelCopy.request(a.window, android.graphics.Rect(0, y.toInt() - 30, w, y.toInt() + 30), b, { done.countDown() }, Handler(ht.looper)); done.await()
            }
            val before = row()
            phase("sideways") { repeat(4) { swipe(y, w * .85f, w * .15f, 12); SystemClock.sleep(400) } }
            val after = row(); val changed = (0 until w).count { before.getPixel(it, 30) != after.getPixel(it, 30) }
            check(changed > w / 10) { "the row did not move sideways: $changed of $w pixels changed" }
        }
        // One drag that isn't counted, so first composition and first GPU use aren't in the numbers.
        move(x, h * .85f, h * .25f, 110); move(x, h * .25f, h * .85f, 110)
        // A hot phone lowers its clocks, and the two apps' times stop being comparable.
        val heat = if (Build.VERSION.SDK_INT >= 29) (targetContext.getSystemService(android.content.Context.POWER_SERVICE) as android.os.PowerManager).currentThermalStatus else 0
        check(heat <= android.os.PowerManager.THERMAL_STATUS_LIGHT) { "the phone is hot (thermal status $heat)" }
        phase("drag") { repeat(4) { move(x, h * .85f, h * .25f, 110) } }
        phase("fling") { repeat(8) { move(x, h * .8f, h * .25f, 8); SystemClock.sleep(650) } }
        val mi = Debug.MemoryInfo(); Debug.getMemoryInfo(mi); out.append("memory pssMB=${mi.totalPss / 1024}\n")
        finish(Activity.RESULT_OK, Bundle().apply { putString("stream", out.toString()) })
    }
}
