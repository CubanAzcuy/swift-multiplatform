package dev.swiftcompose.bench

import android.app.Activity
import android.os.SystemClock
import android.view.KeyEvent

/** A remote control that never rests, for the page "tv": a key every 250 ms, eight to the right, one down, eight to the left, one down. Up again after 24 rows. */
class Remote(private val activity: Activity) : Runnable {
    private var step = 0
    fun start() { activity.window.decorView.postDelayed(this, 1500) }
    override fun run() {
        if (activity.isDestroyed) return
        val at = step++ % 432
        val row = at / 9; val place = at % 9
        val code = when {
            place == 8 -> if (row < 24) KeyEvent.KEYCODE_DPAD_DOWN else KeyEvent.KEYCODE_DPAD_UP
            row % 2 == 0 -> KeyEvent.KEYCODE_DPAD_RIGHT
            else -> KeyEvent.KEYCODE_DPAD_LEFT
        }
        android.util.Log.i("TVFOCUS", "key $step " + when (code) { KeyEvent.KEYCODE_DPAD_DOWN -> "down"; KeyEvent.KEYCODE_DPAD_UP -> "up"; KeyEvent.KEYCODE_DPAD_RIGHT -> "right"; else -> "left" })
        val now = SystemClock.uptimeMillis()
        activity.dispatchKeyEvent(KeyEvent(now, now, KeyEvent.ACTION_DOWN, code, 0))
        activity.dispatchKeyEvent(KeyEvent(now, now, KeyEvent.ACTION_UP, code, 0))
        activity.window.decorView.postDelayed(this, 250)
    }
}
