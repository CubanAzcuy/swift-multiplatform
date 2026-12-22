package dev.swiftcompose.bench

import android.app.Activity
import android.app.Instrumentation
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.Rect
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.view.KeyCharacterMap
import android.view.KeyEvent
import android.view.MotionEvent
import android.view.PixelCopy
import android.view.View
import android.view.ViewGroup
import android.view.WindowManager
import android.view.inputmethod.EditorInfo
import android.view.inputmethod.ExtractedTextRequest
import android.view.inputmethod.InputConnection
import java.io.File
import java.util.Random
import java.util.concurrent.CountDownLatch

/**
 * Edits the "fields" screen the way a keyboard app, a finger and a hardware keyboard do, and prints the field after every
 * step. Run in both apps, the two outputs should be the same. The window takes no real keyboard, so only the test types.
 */
abstract class Typing : Instrumentation() {
    override fun onCreate(a: Bundle?) { super.onCreate(a); steps = a?.getString("steps")?.toInt() ?: 400; start() }
    private var steps = 400
    private val out = StringBuilder("\n")
    private lateinit var activity: Activity
    private fun <T> main(f: () -> T): T { var r: T? = null; runOnMainSync { r = f() }; @Suppress("UNCHECKED_CAST") return r as T }
    private fun editor(v: View): View? = if (v.isFocused && v.onCheckIsTextEditor()) v else (v as? ViewGroup)?.let { g -> (0 until g.childCount).firstNotNullOfOrNull { editor(g.getChildAt(it)) } }

    private var ic: InputConnection? = null
    private fun esc(s: CharSequence) = s.toString().replace("\n", "\\n").replace("\t", "\\t").replace("\u0301", "\\u0301")
    private fun state(): String {
        val c = ic ?: return "no field"
        val e = c.getExtractedText(ExtractedTextRequest(), 0) ?: return "closed, before=${c.getTextBeforeCursor(5, 0)}"; val t = e.text.toString()
        val same = c.getTextBeforeCursor(10_000, 0).toString() + (c.getSelectedText(0) ?: "") + c.getTextAfterCursor(10_000, 0) == t
        return "${esc(t.substring(0, e.selectionStart))}[${esc(t.substring(e.selectionStart, e.selectionEnd))}]${esc(t.substring(e.selectionEnd))} caps=${c.getCursorCapsMode(0x7000)} flags=${e.flags}${if (same) "" else " (parts differ)"}"
    }
    private fun say(what: String, r: Any? = null) { out.append(what); if (r != null) out.append(" -> ").append(r); out.append(": ").append(main { state() }).append('\n') }

    private fun touch(action: Int, x: Float, y: Float, down: Long) { val e = MotionEvent.obtain(down, SystemClock.uptimeMillis(), action, x, y, 0); main { activity.window.decorView.dispatchTouchEvent(e) }; e.recycle() }
    private fun tap(x: Float, y: Float) { val t = SystemClock.uptimeMillis(); touch(MotionEvent.ACTION_DOWN, x, y, t); SystemClock.sleep(20); touch(MotionEvent.ACTION_UP, x, y, t) }
    /** Taps, then opens a connection as an input method would. */
    private fun focus(name: String, x: Float, y: Float) {
        tap(x, y); SystemClock.sleep(500)
        val i = EditorInfo()
        ic = main { editor(activity.window.decorView)?.onCreateInputConnection(i) }
        out.append("== $name inputType=${i.inputType.toString(16)} imeOptions=${i.imeOptions.toString(16)} selection=${i.initialSelStart}..${i.initialSelEnd} text=${esc(i.getInitialTextBeforeCursor(1000, 0) ?: "")}|${esc(i.getInitialTextAfterCursor(1000, 0) ?: "")}\n")
        say("start")
    }

    private val words = listOf("a", "the ", "Hello", " ", "x\ny", "👋", "é", "e\u0301", "👨‍👩‍👧", "12", "", "word word", "日本")
    private fun random(r: Random, i: Int) {
        val c = ic!!; val n = main { c.getExtractedText(ExtractedTextRequest(), 0)?.text?.length ?: 0 }
        fun pos(): Int { return r.nextInt(n + 5) - 2 }
        val w = words[r.nextInt(words.size)]; val at = r.nextInt(6) - 2; val a = r.nextInt(5); val b = r.nextInt(4)
        val p = pos(); val q = pos()
        when (r.nextInt(12)) {
            0, 1 -> say("$i commit '${esc(w)}' $at", main { c.commitText(w, at) })
            2, 3, 4 -> say("$i compose '${esc(w)}' $at", main { c.setComposingText(w, at) })
            5 -> say("$i region $p $q", main { c.setComposingRegion(p, q) })
            6 -> say("$i finish", main { c.finishComposingText() })
            7 -> say("$i codepoints $a $b", main { c.deleteSurroundingTextInCodePoints(a, b) })
            8 -> say("$i select $p $q", main { c.setSelection(p, q) })
            9 -> say("$i select $p", main { c.setSelection(p, p) })
            10 -> { say("$i batch", main { c.beginBatchEdit() }); say("  compose", main { c.setComposingText(w, 1) }); say("  delete", main { c.deleteSurroundingTextInCodePoints(a, 0) }); say("  commit", main { c.commitText("z", 1) }); say("  end", main { c.endBatchEdit() }) }
            else -> { say("$i refill", main { c.setSelection(0, minOf(n, 40)) }); say("  text", main { c.commitText("Some new words, ", 1) }) }
        }
    }
    private fun key(code: Int, meta: Int = 0) {
        val t = SystemClock.uptimeMillis()
        val r = main { val v = activity.window.decorView; val d = v.dispatchKeyEvent(KeyEvent(t, t, KeyEvent.ACTION_DOWN, code, 0, meta, KeyCharacterMap.VIRTUAL_KEYBOARD, 0)); v.dispatchKeyEvent(KeyEvent(t, t, KeyEvent.ACTION_UP, code, 0, meta, KeyCharacterMap.VIRTUAL_KEYBOARD, 0)); d }
        waitForIdleSync(); SystemClock.sleep(60); say("key ${KeyEvent.keyCodeToString(code).removePrefix("KEYCODE_")}${if (meta and 1 != 0) "+shift" else ""}${if (meta and 0x1000 != 0) "+ctrl" else ""}${if (meta and 2 != 0) "+alt" else ""}", r)
    }
    private fun shot(name: String) {
        SystemClock.sleep(120)      // the cursor is on for half a second after a change
        val v = activity.window.decorView; val b = Bitmap.createBitmap(v.width, v.height, Bitmap.Config.ARGB_8888); val l = CountDownLatch(1)
        PixelCopy.request(activity.window, Rect(0, 0, v.width, v.height), b, { l.countDown() }, Handler(Looper.getMainLooper())); l.await()
        File(targetContext.getExternalFilesDir(null), "typing-$name.png").outputStream().use { b.compress(Bitmap.CompressFormat.PNG, 100, it) }
    }

    override fun onStart() {
        super.onStart()
        val i = Intent().setClassName(targetContext.packageName, activityName()).putExtra("screen", "fields").addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TASK)
        activity = startActivitySync(i)
        main { activity.window.addFlags(WindowManager.LayoutParams.FLAG_ALT_FOCUSABLE_IM) }
        SystemClock.sleep(1200)
        val d = targetContext.resources.displayMetrics.density; val left = 30 * d
        shot("start")
        // Where the fields are, from the top: 16 dp padding, 12 dp inside each box, 18 sp lines.
        val nameY = 16 * d + 24 * d; val notesY = nameY + 48 * d + 24 * d
        focus("name", left + 60 * d, nameY); shot("name")
        for (x in 0..340 step 23) { tap(16 * d + x * d, nameY); SystemClock.sleep(420); say("tap $x") }
        for (x in listOf(20, 75, 130, 200)) { tap(16 * d + x * d, nameY); SystemClock.sleep(60); tap(16 * d + x * d, nameY); SystemClock.sleep(420); say("double tap $x"); if (x == 75) shot("word") }
        val t = SystemClock.uptimeMillis(); val x0 = 16 * d + 75 * d
        touch(MotionEvent.ACTION_DOWN, x0, nameY, t); SystemClock.sleep(600); say("long press")
        for (k in 1..12) { touch(MotionEvent.ACTION_MOVE, x0 + k * 9 * d, nameY, t); SystemClock.sleep(16); if (k % 3 == 0) say("  drag $k") }
        touch(MotionEvent.ACTION_UP, x0 + 108 * d, nameY, t); SystemClock.sleep(420); say("  up")
        val rnd = Random(7)
        repeat(steps) { random(rnd, it) }
        say("all", main { ic!!.setSelection(0, 10_000) }); say("long", main { ic!!.commitText("A single line that is much longer than the field is wide, so it scrolls", 1) }); shot("scrolled")
        say("composing", main { ic!!.setComposingText(" under", 1) }); shot("composing"); main { ic!!.finishComposingText() }
        say("editor action", main { ic!!.performEditorAction(EditorInfo.IME_ACTION_NEXT) }); SystemClock.sleep(300)

        focus("notes", left + 100 * d, notesY + 22 * d); shot("notes")
        for (y in 0..5) for (x in listOf(5, 90, 210, 330)) { tap(16 * d + x * d, notesY + y * 21 * d); SystemClock.sleep(420); say("tap $x,$y") }
        for (y in 0..3) { tap(100 * d, notesY + y * 21 * d); SystemClock.sleep(60); tap(100 * d, notesY + y * 21 * d); SystemClock.sleep(420); say("double tap $y") }
        main { ic!!.setSelection(4, 60) }; shot("lines"); main { ic!!.setSelection(30, 30) }
        val S = 1; val C = 0x1000
        for ((k, m) in listOf(KeyEvent.KEYCODE_DPAD_RIGHT to 0, KeyEvent.KEYCODE_DPAD_RIGHT to C, KeyEvent.KEYCODE_DPAD_RIGHT to C, KeyEvent.KEYCODE_DPAD_LEFT to 0, KeyEvent.KEYCODE_DPAD_LEFT to C,
            KeyEvent.KEYCODE_DPAD_UP to 0, KeyEvent.KEYCODE_DPAD_UP to 0, KeyEvent.KEYCODE_DPAD_DOWN to 0, KeyEvent.KEYCODE_DPAD_DOWN to 0, KeyEvent.KEYCODE_DPAD_DOWN to S,
            KeyEvent.KEYCODE_MOVE_HOME to S, KeyEvent.KEYCODE_MOVE_END to 0, KeyEvent.KEYCODE_MOVE_HOME to 0, KeyEvent.KEYCODE_DPAD_RIGHT to S, KeyEvent.KEYCODE_DPAD_RIGHT to S, KeyEvent.KEYCODE_DPAD_LEFT to 0,
            KeyEvent.KEYCODE_A to 0, KeyEvent.KEYCODE_B to S, KeyEvent.KEYCODE_SPACE to 0, KeyEvent.KEYCODE_ENTER to 0, KeyEvent.KEYCODE_TAB to 0, KeyEvent.KEYCODE_DEL to 0, KeyEvent.KEYCODE_DEL to 0, KeyEvent.KEYCODE_FORWARD_DEL to 0,
            KeyEvent.KEYCODE_DEL to C, KeyEvent.KEYCODE_FORWARD_DEL to C, KeyEvent.KEYCODE_A to C, KeyEvent.KEYCODE_C to C, KeyEvent.KEYCODE_DPAD_RIGHT to 0, KeyEvent.KEYCODE_V to C, KeyEvent.KEYCODE_DPAD_UP to S, KeyEvent.KEYCODE_X to C, KeyEvent.KEYCODE_V to C,
            KeyEvent.KEYCODE_PAGE_UP to 0, KeyEvent.KEYCODE_ESCAPE to 0)) key(k, m)
        for (s in listOf("e\u0301", "👋", "👨‍👩‍👧", "🇳🇱", "日")) { main { ic!!.commitText(s, 1) }; key(KeyEvent.KEYCODE_DEL) }
        main { ic!!.setSelection(9, 9) }; key(KeyEvent.KEYCODE_PAGE_UP); key(KeyEvent.KEYCODE_PAGE_DOWN); val r2 = Random(11); repeat(steps / 2) { random(r2, it) }
        main { ic!!.setSelection(0, 10_000); ic!!.commitText("One\nTwo", 1) }; say("reset"); SystemClock.sleep(300)

        val gap = 16 * d + 24 * d; val numberY = notesY - 12 * d - 12 * d + 24 * d + 2 * 21 * d + gap + 12 * d
        focus("number", left + 60 * d, numberY); shot("number")
        if (ic != null) { for (s in listOf("12", "345", "67", "6", "7", "ab")) say("commit $s", main { ic!!.commitText(s, 1) }); say("compose", main { ic!!.setComposingText("99", 1) }); say("delete", main { ic!!.deleteSurroundingText(3, 0) }); shot("typed") }
        focus("password", left + 60 * d, numberY + 60 * d); shot("password")
        if (ic != null) { say("commit", main { ic!!.commitText("x", 1) }); key(KeyEvent.KEYCODE_DPAD_UP); focus("name", left + 60 * d, nameY); key(KeyEvent.KEYCODE_DPAD_UP); key(KeyEvent.KEYCODE_DPAD_DOWN) }
        finish(0, Bundle().apply { putString(REPORT_KEY_STREAMRESULT, out.toString()) })
    }
    abstract fun activityName(): String
}
