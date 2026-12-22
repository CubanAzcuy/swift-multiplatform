package dev.swiftcompose.mini

import android.app.Activity
import android.content.Context
import android.os.Build
import android.graphics.*
import android.os.Bundle
import android.text.Layout
import android.text.StaticLayout
import android.text.TextPaint
import android.text.TextUtils
import android.util.SparseArray
import android.view.MotionEvent
import android.view.View
import android.view.ViewGroup
import android.widget.EditText
import java.nio.ByteBuffer
import java.nio.ByteOrder
import kotlin.math.ceil

object Bridge {
    init { System.loadLibrary("Mini") }
    var host: MiniHostView? = null
    val text: ByteBuffer = ByteBuffer.allocateDirect(64 * 1024).order(ByteOrder.nativeOrder())
    private val words = text.asIntBuffer()
    val layouts = SparseArray<StaticLayout>()
    private var nextText = 1

    @JvmStatic external fun start(text: ByteBuffer, w: Int, h: Int, density: Float)
    @JvmStatic external fun rootLayer(): Int
    @JvmStatic external fun frame(buffer: ByteBuffer, nanos: Long): Int
    @JvmStatic external fun copy(buffer: ByteBuffer): Int
    @JvmStatic external fun touch(action: Int, x: Float, y: Float, uptime: Long)
    @JvmStatic external fun stat(i: Int): Int

    @JvmStatic fun requestFrame() { host?.swiftWantsFrame() }

    /** Swift asks for a paragraph; Android shapes and measures it. The result goes back through [text]. */
    @JvmStatic fun measureText(s: String, size: Float, weight: Int, italic: Boolean, width: Int, maxLines: Int, ellipsis: Boolean): Int {
        val p = TextPaint(Paint.ANTI_ALIAS_FLAG)
        p.textSize = size
        p.typeface = Typeface.create(Typeface.DEFAULT, weight, italic)
        val w = if (width >= 0) width else ceil(Layout.getDesiredWidth(s, p)).toInt() + 1
        val b = StaticLayout.Builder.obtain(s, 0, s.length, p, w).setIncludePad(false).setMaxLines(maxLines)
        if (ellipsis) b.setEllipsize(TextUtils.TruncateAt.END)
        val l = b.build()
        val n = l.lineCount
        var max = 0f
        words.put(0, n); words.put(2, if (n > 0 && l.getEllipsisCount(n - 1) > 0) 1 else 0)
        for (i in 0 until n) {
            val o = 3 + i * 7; val lw = l.getLineWidth(i); max = maxOf(max, lw)
            words.put(o, l.getLineLeft(i).toRawBits()); words.put(o + 1, lw.toRawBits()); words.put(o + 2, l.getLineTop(i).toFloat().toRawBits())
            words.put(o + 3, l.getLineBaseline(i).toFloat().toRawBits()); words.put(o + 4, l.getLineBottom(i).toFloat().toRawBits())
            words.put(o + 5, l.getLineStart(i)); words.put(o + 6, l.getLineEnd(i))
        }
        words.put(1, max.toRawBits())
        layouts.put(nextText, l)
        return nextText++
    }
}

class ViewHolder(context: Context, val view: View, private val host: MiniHostView) : ViewGroup(context) {
    val node = RenderNode("view")
    var dirty = true
    private var drawing = false
    init { clipChildren = false; addView(view) }
    fun recordIfNeeded() {
        if (!dirty && node.hasDisplayList()) return
        dirty = false
        node.setPosition(0, 0, width, height)
        val c = node.beginRecording()
        drawing = true
        try { draw(c) } finally { drawing = false; node.endRecording() }
    }
    override fun onMeasure(w: Int, h: Int) { view.measure(w, h); setMeasuredDimension(MeasureSpec.getSize(w), MeasureSpec.getSize(h)) }
    override fun onLayout(changed: Boolean, l: Int, t: Int, r: Int, b: Int) = view.layout(0, 0, r - l, b - t)
    override fun onDescendantInvalidated(child: View, target: View) {
        super.onDescendantInvalidated(child, target)
        if (drawing) postOnAnimation { dirty = true; host.invalidate() } else { dirty = true; host.invalidate() }
    }
}

class NativeViews(context: Context) : ViewGroup(context) {
    init { clipChildren = false }
    override fun dispatchDraw(canvas: Canvas) {}
    override fun onDescendantInvalidated(child: View, target: View) {}
    override fun onMeasure(w: Int, h: Int) = setMeasuredDimension(MeasureSpec.getSize(w), MeasureSpec.getSize(h))
    override fun onLayout(changed: Boolean, l: Int, t: Int, r: Int, b: Int) {}
    override fun requestLayout() {}
}

/** Android's side of Compose's AndroidComposeView: hosts, replays the list, forwards touch. No UI logic. */
class MiniHostView(context: Context) : ViewGroup(context) {
    private class Layer(id: Int) { val node = RenderNode("l$id"); val outline = Outline()
        /** Kept because Android discards a RenderNode's drawing once it leaves the tree; a reused row must be recorded again. */
        var commands = IntArray(0); val texts = SparseArray<StaticLayout>(); val children = ArrayList<Layer>()
    }
    private var buffer = ByteBuffer.allocateDirect(256 * 1024).order(ByteOrder.nativeOrder())
    private var w = buffer.asIntBuffer()
    private val layers = SparseArray<Layer>()
    val holders = SparseArray<ViewHolder>()
    private val natives = NativeViews(context)
    private val paint = Paint(Paint.ANTI_ALIAS_FLAG)
    private val path = Path()
    private val matrix = Matrix(); private val m9 = FloatArray(9)
    private var wanted = true
    private var started = false
    /**
     * The first frame is late while Android sets up the GPU. Asking for the second before the first is handed over
     * leaves the app one buffer ahead of the screen for as long as something animates ("buffer stuffing").
     */
    private var holding = false
    // For the checks.
    val swiftNs = ArrayList<Long>(); val replayNs = ArrayList<Long>(); val recorded = ArrayList<Int>(); val propsChanged = ArrayList<Int>()
    val stages = ArrayList<IntArray>()

    init { setWillNotDraw(false); clipChildren = false; addView(natives); Bridge.host = this }

    fun host(id: Int, v: View) { val h = ViewHolder(context, v, this); holders.put(id, h); natives.addView(h) }
    fun swiftWantsFrame() { if (!wanted) { wanted = true; if (!holding) postInvalidateOnAnimation() } }

    override fun onMeasure(ws: Int, hs: Int) { setMeasuredDimension(MeasureSpec.getSize(ws), MeasureSpec.getSize(hs)); natives.measure(ws, hs) }
    override fun onLayout(changed: Boolean, l: Int, t: Int, r: Int, b: Int) {
        natives.layout(0, 0, r - l, b - t)
        if (!started && r > l) { started = true; Bridge.start(Bridge.text, r - l, b - t, resources.displayMetrics.density); holdUntilCommitted(); invalidate() }
    }

    private fun holdUntilCommitted() {
        if (!holdFirstFrame || Build.VERSION.SDK_INT < 29) return
        holding = true
        viewTreeObserver.registerFrameCommitCallback { post { holding = false; if (wanted) postInvalidateOnAnimation() } }
    }

    private fun f(i: Int) = Float.fromBits(w.get(i))
    private fun layer(id: Int) = layers[id] ?: Layer(id).also { layers.put(id, it) }

    override fun dispatchDraw(canvas: Canvas) {
        if (!started) return
        if (wanted) {
            wanted = false
            val t0 = System.nanoTime()
            var n = Bridge.frame(buffer, t0)
            if (n < 0) { buffer = ByteBuffer.allocateDirect(-n * 8).order(ByteOrder.nativeOrder()); w = buffer.asIntBuffer(); n = Bridge.copy(buffer) }
            val t1 = System.nanoTime()
            anyRecorded = false
            if (n > 0) replay(n)
            if (anyRecorded) restore(layer(Bridge.rootLayer()))
            val t2 = System.nanoTime()
            swiftNs += t1 - t0; replayNs += t2 - t1; recorded += if (n > 0) Bridge.stat(2) else 0; propsChanged += if (n > 0) Bridge.stat(3) else 0
            stages += intArrayOf(Bridge.stat(4), Bridge.stat(5), Bridge.stat(6))
            if (wanted && !holding) { postInvalidateOnAnimation() }
        }
        for (i in 0 until holders.size()) holders.valueAt(i).recordIfNeeded()
        canvas.drawRenderNode(layer(Bridge.rootLayer()).node)
        drawChild(canvas, natives, drawingTime)
    }

    private var anyRecorded = false
    var restored = 0
    /** Records again whatever is back in the tree without its drawing (Compose does this in drawLayer). */
    private fun restore(l: Layer) {
        if (!l.node.hasDisplayList()) { record(l); restored++ }
        for (i in l.children.indices) restore(l.children[i])
    }
    private var c = IntArray(0)
    private fun g(i: Int) = Float.fromBits(c[i])
    private fun collect(l: Layer) {
        l.texts.clear(); l.children.clear(); c = l.commands
        var i = 0
        while (i < c.size) when (c[i]) {
            10 -> i += 9
            11 -> { l.children += layer(c[i + 1]); i += 2 }
            12 -> i += 4
            13 -> { l.texts.put(c[i + 1], Bridge.layouts[c[i + 1]] ?: error("no text ${c[i + 1]}")); i += 5 }
            14 -> i += 12
            15 -> i += 1
            17 -> i += 6 + c[i + 5]
            18 -> i += 3 + c[i + 2]
            19 -> i += 2
            else -> error("command ${c[i]}")
        }
    }

    private fun replay(count: Int) {
        var i = 0
        while (i < count) when (val op = w.get(i)) {
            1 -> {
                val l = layer(w.get(i + 1)); val n = l.node
                val x = f(i + 2).toInt(); val y = f(i + 3).toInt(); val ww = f(i + 4).toInt(); val hh = f(i + 5).toInt()
                n.setPosition(x, y, x + ww, y + hh)
                n.translationX = f(i + 6); n.translationY = f(i + 7); n.scaleX = f(i + 8); n.scaleY = f(i + 9); n.rotationZ = f(i + 10)
                n.pivotX = f(i + 11); n.pivotY = f(i + 12); n.alpha = f(i + 13); n.elevation = f(i + 15)
                val clip = f(i + 14)
                n.clipToBounds = clip == 0f
                if (clip > 0) { l.outline.setRoundRect(0, 0, ww, hh, clip); n.setOutline(l.outline) }
                n.clipToOutline = clip > 0
                i += 16
            }
            2 -> { val n = w.get(i + 2); val l = layer(w.get(i + 1)); val from = i + 3; l.commands = IntArray(n) { w.get(from + it) }; collect(l); record(l); anyRecorded = true; i += 3 + n }
            3 -> {
                holders[w.get(i + 1)]?.let { h ->
                    val x = f(i + 2).toInt(); val y = f(i + 3).toInt(); val ww = f(i + 4).toInt(); val hh = f(i + 5).toInt()
                    if (h.width != ww || h.height != hh) {
                        h.measure(MeasureSpec.makeMeasureSpec(ww, MeasureSpec.EXACTLY), MeasureSpec.makeMeasureSpec(hh, MeasureSpec.EXACTLY))
                        h.layout(x, y, x + ww, y + hh); h.dirty = true
                    } else { h.offsetLeftAndRight(x - h.left); h.offsetTopAndBottom(y - h.top) }
                }
                i += 6
            }
            4 -> { layers[w.get(i + 1)]?.node?.discardDisplayList(); layers.remove(w.get(i + 1)); i += 2 }
            5 -> { Bridge.layouts.remove(w.get(i + 1)); i += 2 }
            else -> error("op $op at $i of $count")
        }
    }

    private fun readPath(at: Int): Int {
        path.rewind()
        val end = at + 1 + c[at]; var i = at + 1
        while (i < end) when (c[i]) {
            0 -> { path.moveTo(g(i + 1), g(i + 2)); i += 3 }
            1 -> { path.lineTo(g(i + 1), g(i + 2)); i += 3 }
            2 -> { path.quadTo(g(i + 1), g(i + 2), g(i + 3), g(i + 4)); i += 5 }
            3 -> { path.cubicTo(g(i + 1), g(i + 2), g(i + 3), g(i + 4), g(i + 5), g(i + 6)); i += 7 }
            else -> { path.close(); i += 1 }
        }
        return end
    }

    private fun record(l0: Layer) {
        val cv = l0.node.beginRecording(); c = l0.commands
        var i = 0
        while (i < c.size) when (val op = c[i]) {
            10 -> {
                val r = g(i + 5); val stroke = g(i + 6)
                paint.color = c[i + 8]
                var l = g(i + 1); var t = g(i + 2); var rr = g(i + 3); var b = g(i + 4)
                if (stroke > 0) { paint.style = Paint.Style.STROKE; paint.strokeWidth = stroke; l += stroke / 2; t += stroke / 2; rr -= stroke / 2; b -= stroke / 2 } else paint.style = Paint.Style.FILL
                if (r > 0) cv.drawRoundRect(l, t, rr, b, r, r, paint) else cv.drawRect(l, t, rr, b, paint)
                i += 9
            }
            11 -> { cv.drawRenderNode(layer(c[i + 1]).node); i += 2 }
            12 -> {
                cv.save(); cv.translate(g(i + 2), g(i + 3)); holders[c[i + 1]]?.let { it.recordIfNeeded(); cv.drawRenderNode(it.node) }; cv.restore(); i += 4
            }
            13 -> {
                val l = l0.texts[c[i + 1]]
                l.paint.color = c[i + 4]
                cv.save(); cv.translate(g(i + 2), g(i + 3)); l.draw(cv); cv.restore(); i += 5
            }
            14 -> {
                cv.save()
                m9[0] = g(i + 1); m9[3] = g(i + 2); m9[1] = g(i + 3); m9[4] = g(i + 4); m9[2] = g(i + 5); m9[5] = g(i + 6); m9[8] = 1f
                if (c[i + 7] != 0) cv.clipRect(g(i + 8), g(i + 9), g(i + 10), g(i + 11))
                matrix.setValues(m9); cv.concat(matrix); i += 12
            }
            15 -> { cv.restore(); i += 1 }
            17 -> {
                paint.color = c[i + 1]; val s = g(i + 2)
                paint.style = if (s >= 0) Paint.Style.STROKE else Paint.Style.FILL; if (s >= 0) paint.strokeWidth = s
                paint.strokeCap = if (c[i + 4] != 0) Paint.Cap.ROUND else Paint.Cap.BUTT
                val even = c[i + 3] != 0; i = readPath(i + 5)
                path.fillType = if (even) Path.FillType.EVEN_ODD else Path.FillType.WINDING
                cv.drawPath(path, paint)
            }
            18 -> { val diff = c[i + 1] != 0; i = readPath(i + 2); cv.save(); if (diff) cv.clipOutPath(path) else cv.clipPath(path) }
            19 -> { cv.saveLayerAlpha(null, (g(i + 1) * 255).toInt()); i += 2 }
            else -> error("command $op at $i")
        }
        l0.node.endRecording()
    }

    private var native: ViewHolder? = null
    override fun onInterceptTouchEvent(e: MotionEvent) = true
    override fun onTouchEvent(e: MotionEvent): Boolean {
        if (e.actionMasked == MotionEvent.ACTION_DOWN) {
            native = null
            for (i in 0 until holders.size()) { val h = holders.valueAt(i); if (h.isShown && e.x >= h.left && e.x < h.right && e.y >= h.top && e.y < h.bottom && h.width > 0) native = h }
        }
        native?.let { h -> val c = MotionEvent.obtain(e); c.offsetLocation(-h.left.toFloat(), -h.top.toFloat()); h.dispatchTouchEvent(c); c.recycle() }
        val action = e.actionMasked
        if (action <= MotionEvent.ACTION_CANCEL) Bridge.touch(action, e.x, e.y, e.eventTime)
        return true
    }
}

class MiniActivity : Activity() {
    lateinit var host: MiniHostView
    lateinit var field: EditText
    override fun onCreate(b: Bundle?) {
        super.onCreate(b); window.addFlags(android.view.WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        host = MiniHostView(this)
        field = EditText(this).apply { setText("Native EditText in LazyColumn"); showSoftInputOnFocus = false }
        host.host(100, field)
        setContentView(host)
    }
}

/** Off only to measure what it does. */
var holdFirstFrame = true
