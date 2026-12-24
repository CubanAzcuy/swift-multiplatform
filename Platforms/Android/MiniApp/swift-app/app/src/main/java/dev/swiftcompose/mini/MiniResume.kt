package dev.swiftcompose.mini

import dev.swiftmultiplatform.*

import android.app.Activity
import android.app.Instrumentation
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.Rect
import android.os.Bundle
import android.os.Handler
import android.os.HandlerThread
import android.os.SystemClock
import android.view.PixelCopy
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit

/** The screen must look the same after the app was away. Android throws away what a RenderNode holds while the app is hidden. */
class MiniResume : Instrumentation() {
    private var screen: String? = null
    override fun onCreate(a: Bundle?) { super.onCreate(a); screen = a?.getString("screen") ?: "markdown"; start() }
    private val thread = HandlerThread("copy").apply { start() }
    private fun shot(a: MiniActivity): Bitmap {
        val r = Rect(); runOnMainSync { val p = IntArray(2); a.host.getLocationInWindow(p); val header = (64 * a.resources.displayMetrics.density).toInt(); r.set(p[0], p[1] + header /* something always spins in it */, p[0] + a.host.width, p[1] + a.host.height) }
        val b = Bitmap.createBitmap(r.width(), r.height(), Bitmap.Config.ARGB_8888); val done = CountDownLatch(1); var rc = -1
        PixelCopy.request(a.window, r, b, { rc = it; done.countDown() }, Handler(thread.looper)); done.await(3, TimeUnit.SECONDS)
        check(rc == PixelCopy.SUCCESS) { "copy failed: $rc" }
        return b
    }
    private fun different(a: Bitmap, b: Bitmap): Int {
        val x = IntArray(a.width * a.height); val y = IntArray(x.size)
        a.getPixels(x, 0, a.width, 0, 0, a.width, a.height); b.getPixels(y, 0, a.width, 0, 0, a.width, a.height)
        return x.indices.count { x[it] != y[it] }
    }
    private fun where(a: Bitmap, b: Bitmap): String {
        val r = Rect(a.width, a.height, 0, 0)
        for (y in 0 until a.height) for (x in 0 until a.width) if (a.getPixel(x, y) != b.getPixel(x, y)) { r.left = minOf(r.left, x); r.top = minOf(r.top, y); r.right = maxOf(r.right, x + 1); r.bottom = maxOf(r.bottom, y + 1) }
        return if (r.isEmpty) "" else " in $r"
    }
    private fun open() = Intent(targetContext, MiniActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK).putExtra("screen", screen)
    override fun onStart() {
        val out = StringBuilder("\n"); var ok = true
        try {
            var a = startActivitySync(open()) as MiniActivity; SystemClock.sleep(1500)
            val first = shot(a); val drawn = different(first, Bitmap.createBitmap(first.width, first.height, Bitmap.Config.ARGB_8888).apply { eraseColor(first.getPixel(2, first.height / 2)) })
            fun report(name: String, now: Bitmap) { val n = different(first, now); if (n != 0) ok = false; out.append("${if (n == 0) "pass" else "FAIL"}  $name: $n pixels differ${where(first, now)} (the screen has $drawn drawn pixels)\n") }
            if (drawn < 10000) { ok = false; out.append("FAIL  nothing on the first screen\n") }
            for (k in 1..2) {
                runOnMainSync { a.moveTaskToBack(true) }; SystemClock.sleep(1500)
                targetContext.startActivity(open().addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP)); SystemClock.sleep(1500)
                report("back from the background, time $k", shot(a))
            }
            runOnMainSync { a.host.visibility = android.view.View.GONE }; SystemClock.sleep(300); runOnMainSync { a.host.visibility = android.view.View.VISIBLE }; SystemClock.sleep(500)
            report("hidden and shown again", shot(a))
            runOnMainSync { a.finish() }; SystemClock.sleep(1000)
            a = startActivitySync(open()) as MiniActivity; SystemClock.sleep(1500)
            report("closed and opened again in the same process", shot(a))
        } catch (e: Throwable) { ok = false; out.append("FAIL  ${e.stackTraceToString().take(1500)}\n") }
        finish(if (ok) Activity.RESULT_OK else Activity.RESULT_CANCELED, Bundle().apply { putString("stream", out.append(if (ok) "ALL PASSED" else "FAILED").toString()) })
    }
}
