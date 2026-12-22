package dev.swiftcompose.trial

import android.app.Activity
import android.app.Instrumentation
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.Color
import android.os.Bundle
import android.os.SystemClock
import android.view.InputDevice
import android.view.MotionEvent
import android.view.accessibility.AccessibilityNodeInfo
import kotlin.math.abs

/** adb shell am instrument -w dev.swiftcompose.trial/.TrialChecks */
class TrialChecks : Instrumentation() {
    private val out = StringBuilder("\n")
    private var failed = 0

    override fun onCreate(args: Bundle?) { super.onCreate(args); start() }

    private fun check(name: String, ok: Boolean, detail: String = "") {
        if (!ok) failed++
        out.append(if (ok) "PASS " else "FAIL ").append(name).append(if (detail.isEmpty()) "" else "  [$detail]").append('\n')
    }
    private fun shot(): Bitmap = uiAutomation.takeScreenshot().copy(Bitmap.Config.ARGB_8888, false)
    private fun near(p: Int, r: Int, g: Int, b: Int, tol: Int = 12) =
        abs(Color.red(p) - r) <= tol && abs(Color.green(p) - g) <= tol && abs(Color.blue(p) - b) <= tol
    private fun hex(p: Int) = "%06X".format(p and 0xFFFFFF)
    private fun <T> onMain(body: () -> T): T { var r: T? = null; runOnMainSync { r = body() }; @Suppress("UNCHECKED_CAST") return r as T }

    private fun touch(vararg points: Pair<Float, Float>) {
        val down = SystemClock.uptimeMillis()
        fun send(action: Int, p: Pair<Float, Float>) {
            val e = MotionEvent.obtain(down, SystemClock.uptimeMillis(), action, p.first, p.second, 0)
            e.source = InputDevice.SOURCE_TOUCHSCREEN
            uiAutomation.injectInputEvent(e, true); e.recycle()
        }
        send(MotionEvent.ACTION_DOWN, points.first())
        for (p in points.drop(1)) { SystemClock.sleep(16); send(MotionEvent.ACTION_MOVE, p) }
        send(MotionEvent.ACTION_UP, points.last())
        waitForIdleSync()
    }

    override fun onStart() {
        try { run() } catch (e: Throwable) { check("no exception", false, e.stackTraceToString().take(900)) }
        out.append(if (failed == 0) "ALL PASSED" else "$failed FAILED")
        finish(if (failed == 0) Activity.RESULT_OK else Activity.RESULT_CANCELED, Bundle().apply { putString("stream", out.toString()) })
    }

    private fun run() {
        val a = startActivitySync(Intent(targetContext, TrialActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)) as TrialActivity
        val until = SystemClock.uptimeMillis() + 15000
        while (!a.webReady && SystemClock.uptimeMillis() < until) SystemClock.sleep(50)
        SystemClock.sleep(1200)
        val at = IntArray(2); onMain { a.host.getLocationOnScreen(at) }
        check("host fills the screen", at[0] == 0 && at[1] == 0, "${at[0]},${at[1]} ${a.host.width}x${a.host.height}")

        // 1. Order in both directions
        var s = shot()
        check("1a our button is above the EditText", near(s.getPixel(700, 670), 255, 0, 0), hex(s.getPixel(700, 670)))
        check("1b the EditText is above our background", near(s.getPixel(500, 740), 0xDD, 0xDD, 0xDD), hex(s.getPixel(500, 740)))
        check("1c our blue shows through the see-through view", near(s.getPixel(300, 400), 128, 128, 255), hex(s.getPixel(300, 400)))

        // 4. The parent layer's alpha, rotation and rounded clip apply to the native view
        val inside = s.getPixel(540, 1050); val rotated = s.getPixel(540 + 185, 1050)
        check("4a alpha", near(inside, 128, 255, 128), hex(inside))
        check("4b rotation", near(rotated, 128, 255, 128) && near(s.getPixel(680, 1190), 255, 255, 255), "${hex(rotated)} ${hex(s.getPixel(680, 1190))}")
        check("4c rounded clip", near(s.getPixel(540 + 205, 1050), 255, 255, 255), hex(s.getPixel(540 + 205, 1050)))

        // 3. Touch follows the drawing order
        touch(700f to 670f)
        check("3a a tap on our button never reaches the EditText", onMain { a.host.buttonTaps } == 1 && a.fieldTouches.isEmpty(), "taps ${a.host.buttonTaps}, field ${a.fieldTouches}")
        touch(300f to 670f)
        check("3b a tap beside it does", a.fieldTouches.contains(MotionEvent.ACTION_DOWN) && onMain { a.field.isFocused }, "field ${a.fieldTouches}, focused ${a.field.isFocused}")

        // 2. Native views update themselves without Swift
        onMain { a.field.requestFocus() }
        val frames = a.host.swiftFrames; val recordings = a.host.recordings
        val seen = HashSet<Int>()
        repeat(14) {
            val b = Bitmap.createBitmap(shot(), 100, 600, 480, 150)
            val px = IntArray(480 * 150); b.getPixels(px, 0, 480, 0, 0, 480, 150); seen += px.contentHashCode()
            SystemClock.sleep(110)
        }
        check("2a the EditText cursor blinks", seen.size >= 2, "${seen.size} different pictures")
        s = shot(); val before = s.getPixel(700, 2000)
        onMain { a.web.scrollBy(0, 1000) }
        SystemClock.sleep(500); s = shot(); val after = s.getPixel(700, 2000)
        check("2b the WebView scrolls", before != after && near(after, 0x40, 0x40, 0x40), "${hex(before)} -> ${hex(after)}")
        check("2c Swift was not called for either", a.host.swiftFrames == frames, "${a.host.swiftFrames - frames} frames, ${a.host.recordings - recordings} recordings")
        onMain { a.web.scrollTo(0, 0) }; SystemClock.sleep(300)

        // 5. No drift between our marker and the native views under it while the list moves
        val r0 = onMain { a.host.recordingsByLayer() }; val f0 = a.host.swiftFrames; var worst = 0; var shots = 0; val offsets = HashSet<Int>()
        val stop = java.util.concurrent.atomic.AtomicBoolean(false)
        runOnMainSync {
            var step = 0
            fun tick() { if (stop.get()) return; a.host.scrollTo(abs((step++ * 7) % 600 - 300).toFloat()); a.host.postOnAnimation { tick() } }
            tick()
        }
        repeat(30) {
            val b = shot()
            for ((x, native) in listOf(200 to intArrayOf(0x80, 0, 0x80), 700 to intArrayOf(0, 0x80, 0x80))) {
                var top = -1; var gap = 0; var y = 1350
                while (y < 2049) {
                    val p = b.getPixel(x, y)
                    if (top < 0) { if (near(p, 255, 128, 0)) top = y }
                    else if (near(p, native[0], native[1], native[2])) break
                    else if (!near(p, 255, 128, 0)) gap++
                    y++
                }
                if (top >= 0 && y < 2049) { worst = maxOf(worst, gap + abs((y - top) - 40)); shots++; offsets += top }
            }
        }
        stop.set(true); SystemClock.sleep(200)
        val rate = @Suppress("DEPRECATION") a.windowManager.defaultDisplay.refreshRate
        check("5a no gap or overlap while scrolling", shots >= 30 && offsets.size > 5 && worst == 0, "$shots samples, ${offsets.size} positions, worst $worst px, $rate Hz")
val r1 = onMain { a.host.recordingsByLayer() }
        val moved = a.host.swiftFrames - f0
        val again = r1.mapValues { it.value - (r0[it.key] ?: 0) }
        // Ids from 100 are the native views' own layers: they may change by themselves.
        check("5b scrolling does not record layers again", moved > 20 && again.filterKeys { it < 100 }.values.all { it == 0 }, "$moved scroll frames, recordings by layer $again")

        // A list drag takes the gesture away from the native view
        onMain { a.host.scrollTo(0f) }; SystemClock.sleep(200); a.plainTouches.clear()
        touch(200f to 1900f, 200f to 1890f, 200f to 1850f, 200f to 1800f, 200f to 1750f)
        check("7 the list takes over and the native view gets a cancel", a.plainTouches.lastOrNull() == MotionEvent.ACTION_CANCEL && a.host.scroll > 0, "${a.plainTouches}, scroll ${a.host.scroll}")

        // 6. Reading order across our nodes and the native one
        onMain { a.host.scrollTo(0f) }; SystemClock.sleep(200)
        val order = ArrayList<String>()
        fun visit(n: AccessibilityNodeInfo?) {
            n ?: return
            n.text?.let { order += "${n.className.toString().substringAfterLast('.')}:$it" }
            for (i in 0 until n.childCount) visit(n.getChild(i))
        }
        visit(uiAutomation.rootInActiveWindow)
        check("6a accessibility order goes in and out of the native view", order == listOf("TextView:Trial title", "EditText:native", "Button:Trial button"), order.toString())
        val taps = a.host.buttonTaps
        fun find(n: AccessibilityNodeInfo?): AccessibilityNodeInfo? { n ?: return null; if (n.text == "Trial button") return n; for (i in 0 until n.childCount) find(n.getChild(i))?.let { return it }; return null }
        find(uiAutomation.rootInActiveWindow)?.performAction(AccessibilityNodeInfo.ACTION_CLICK); waitForIdleSync()
        check("6b an accessibility click reaches our button", a.host.buttonTaps == taps + 1)
    }
}
