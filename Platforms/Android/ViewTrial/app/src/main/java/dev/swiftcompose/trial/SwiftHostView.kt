package dev.swiftcompose.trial

import android.content.Context
import android.graphics.Canvas
import android.graphics.Outline
import android.graphics.Paint
import android.graphics.Rect
import android.graphics.RenderNode
import android.os.Bundle
import android.util.SparseArray
import android.view.MotionEvent
import android.view.View
import android.view.ViewGroup
import android.view.accessibility.AccessibilityNodeInfo
import android.view.accessibility.AccessibilityNodeProvider
import java.nio.ByteBuffer
import java.nio.ByteOrder
import kotlin.math.abs

object Native {
    init { System.loadLibrary("Trial") }
    /** Writes one frame into [buffer] and returns its length in words. */
    @JvmStatic external fun frame(buffer: ByteBuffer, width: Float, height: Float, scroll: Float, full: Boolean): Int
    @JvmStatic external fun hitTest(x: Float, y: Float, scroll: Float): Int
}

/** Holds one native view. Reports the view's own invalidations to the host. */
class ViewHolder(context: Context, val viewId: Int, val view: View, private val host: SwiftHostView) : ViewGroup(context) {
    /** The view's own layer: when the view changes, only this is recorded again, not the layer around it. */
    val node = RenderNode("view$viewId")
    var dirty = true
    var recordings = 0
    private var drawing = false

    init { clipChildren = false; addView(view) }

    fun recordIfNeeded() {
        if (!dirty && node.hasDisplayList()) return
        dirty = false
        node.setPosition(0, 0, width, height)
        val canvas = node.beginRecording()
        drawing = true
        try { draw(canvas) } finally { drawing = false; node.endRecording() }
        recordings++
    }

    override fun onMeasure(w: Int, h: Int) {
        view.measure(w, h)
        setMeasuredDimension(MeasureSpec.getSize(w), MeasureSpec.getSize(h))
    }
    override fun onLayout(changed: Boolean, l: Int, t: Int, r: Int, b: Int) = view.layout(0, 0, r - l, b - t)

    override fun onDescendantInvalidated(child: View, target: View) {
        super.onDescendantInvalidated(child, target)
        if (drawing) postOnAnimation { host.viewInvalidated(viewId) } else host.viewInvalidated(viewId)
    }
}

/**
 * Parent of every native view. Android must never draw or lay them out by itself: the host does both.
 * The pattern is that of androidx.compose.ui's AndroidViewsHandler (Apache 2.0).
 */
class NativeViews(context: Context, private val host: SwiftHostView) : ViewGroup(context) {
    init { clipChildren = false; importantForAccessibility = IMPORTANT_FOR_ACCESSIBILITY_NO }

    override fun dispatchDraw(canvas: Canvas) {}
    override fun onDescendantInvalidated(child: View, target: View) {}
    override fun onMeasure(w: Int, h: Int) = setMeasuredDimension(MeasureSpec.getSize(w), MeasureSpec.getSize(h))
    override fun onLayout(changed: Boolean, l: Int, t: Int, r: Int, b: Int) {}
    override fun requestLayout() { @Suppress("UNNECESSARY_SAFE_CALL") host?.nativeLayoutRequested() }
}

class SwiftHostView(context: Context) : ViewGroup(context) {
    private class Layer(val id: Int) {
        var recordings = 0
        val node = RenderNode("layer$id")
        var commands = IntArray(0)
        var dirty = false
    }

    private val buffer = ByteBuffer.allocateDirect(64 * 1024).order(ByteOrder.nativeOrder())
    private val words = buffer.asIntBuffer()
    private val layers = SparseArray<Layer>()
    private val recordOrder = ArrayList<Layer>()
    private val holders = SparseArray<ViewHolder>()
    private val frames = SparseArray<Rect>()
    private val nativeViews = NativeViews(context, this)
    private val paint = Paint()

    var scroll = 0f; private set
    private var needsFull = true
    private var needsFrame = true

    // What the checks read.
    var swiftFrames = 0; private set
    var recordings = 0; private set
    var buttonTaps = 0; private set

    init {
        setWillNotDraw(false)
        clipChildren = false
        importantForAccessibility = IMPORTANT_FOR_ACCESSIBILITY_YES
        addView(nativeViews)
    }

    /** How often each layer was recorded, by id. */
    fun recordingsByLayer() = recordOrder.associate { it.id to it.recordings } +
        (0 until holders.size()).associate { holders.keyAt(it) to holders.valueAt(it).recordings }

    fun host(id: Int, view: View) {
        view.id = id          // Android saves and restores a view's state by it
        val h = ViewHolder(context, id, view, this)
        // The holder sits under a virtual node, between our own nodes.
        h.accessibilityDelegate = object : AccessibilityDelegate() {
            override fun onInitializeAccessibilityNodeInfo(v: View, info: AccessibilityNodeInfo) {
                super.onInitializeAccessibilityNodeInfo(v, info)
                info.setParent(this@SwiftHostView)
                if (id == FIELD) {
                    info.setTraversalAfter(this@SwiftHostView, TITLE)
                    info.setTraversalBefore(this@SwiftHostView, BUTTON_NODE)
                }
            }
        }
        holders.put(id, h)
        nativeViews.addView(h)
    }

    fun scrollTo(offset: Float) {
        scroll = offset.coerceIn(0f, 2000f)
        needsFrame = true
        invalidate()
    }

    override fun onMeasure(w: Int, h: Int) {
        setMeasuredDimension(MeasureSpec.getSize(w), MeasureSpec.getSize(h))
        nativeViews.measure(exactly(measuredWidth), exactly(measuredHeight))
    }

    override fun onLayout(changed: Boolean, l: Int, t: Int, r: Int, b: Int) {
        nativeViews.layout(0, 0, r - l, b - t)
        if (changed) { needsFull = true; needsFrame = true }
        updateFrame()
    }

    fun nativeLayoutRequested() {
        // A child asked for layout. Its place is Swift's decision, so only measure and place it again.
        post { layoutHolders(force = true) }
    }

    private fun layoutHolders(force: Boolean) {
        for (i in 0 until holders.size()) {
            val h = holders.valueAt(i)
            val f = frames[holders.keyAt(i)] ?: continue
            if (force && h.isLayoutRequested || h.width != f.width() || h.height != f.height()) {
                h.measure(exactly(f.width()), exactly(f.height()))
                h.layout(f.left, f.top, f.right, f.bottom)
                h.dirty = true
            } else if (h.left != f.left || h.top != f.top) {
                h.offsetLeftAndRight(f.left - h.left)
                h.offsetTopAndBottom(f.top - h.top)
            }
        }
    }

    private fun updateFrame() {
        if (!needsFrame || width == 0) return
        val n = Native.frame(buffer, width.toFloat(), height.toFloat(), scroll, needsFull)
        check(n > 0) { "Swift wrote no frame" }
        swiftFrames++
        needsFrame = false
        needsFull = false
        apply(n)
        layoutHolders(force = false)
    }

    private fun f(i: Int) = Float.fromBits(words.get(i))
    private fun layer(id: Int) = layers[id] ?: Layer(id).also { layers.put(id, it) }

    private fun apply(count: Int) {
        var i = 0
        while (i < count) when (val op = words.get(i)) {
            1 -> {
                val node = layer(words.get(i + 1)).node
                val x = f(i + 2).toInt(); val y = f(i + 3).toInt(); val w = f(i + 4).toInt(); val h = f(i + 5).toInt()
                node.setPosition(x, y, x + w, y + h)
                node.translationY = f(i + 6)
                node.alpha = f(i + 7)
                node.setRotationZ(f(i + 8))
                val clip = f(i + 9)
                node.setClipToBounds(false)
                if (clip >= 0) node.setOutline(Outline().apply { setRoundRect(0, 0, w, h, clip) })
                node.setClipToOutline(clip >= 0)
                i += 10
            }
            2 -> {
                val l = layer(words.get(i + 1))
                val n = words.get(i + 2)
                l.commands = IntArray(n) { words.get(i + 3 + it) }
                l.dirty = true
                recordOrder.remove(l); recordOrder.add(l)      // Swift sends children before parents
                i += 3 + n
            }
            3 -> {
                val x = f(i + 2).toInt(); val y = f(i + 3).toInt()
                frames.put(words.get(i + 1), Rect(x, y, x + f(i + 4).toInt(), y + f(i + 5).toInt()))
                i += 6
            }
            else -> error("unknown op $op at $i")
        }
    }

    /** A native view changed its own content. Neither Swift nor any of our layers is involved. */
    fun viewInvalidated(id: Int) {
        holders[id]?.dirty = true
        invalidate()
    }

    private fun record(l: Layer) {
        val c = l.commands
        val canvas = l.node.beginRecording()
        try {
            var i = 0
            while (i < c.size) when (c[i]) {
                10 -> {
                    paint.color = c[i + 5]
                    canvas.drawRect(Float.fromBits(c[i + 1]), Float.fromBits(c[i + 2]), Float.fromBits(c[i + 3]), Float.fromBits(c[i + 4]), paint)
                    i += 6
                }
                11 -> { canvas.drawRenderNode(layer(c[i + 1]).node); i += 2 }
                12 -> {
                    val h = holders[c[i + 1]]
                    val save = canvas.save()
                    canvas.translate(Float.fromBits(c[i + 2]), Float.fromBits(c[i + 3]))
                    canvas.drawRenderNode(h.node)
                    canvas.restoreToCount(save)
                    i += 4
                }
                else -> error("unknown command ${c[i]}")
            }
        } finally { l.node.endRecording() }
        l.dirty = false
        recordings++
        l.recordings++
    }

    override fun dispatchDraw(canvas: Canvas) {
        updateFrame()
        for (i in 0 until holders.size()) holders.valueAt(i).recordIfNeeded()
        for (l in recordOrder) if (l.dirty || !l.node.hasDisplayList()) record(l)
        canvas.drawRenderNode(layer(1).node)
        // Marks the native subtree clean. NativeViews.dispatchDraw is empty, so nothing appears.
        drawChild(canvas, nativeViews, drawingTime)
    }

    // Touch: Swift says what is on top, then the whole gesture goes there.
    private var target = 0
    private var downY = 0f
    private var lastY = 0f
    private var dragging = false

    override fun onInterceptTouchEvent(e: MotionEvent) = true

    override fun onTouchEvent(e: MotionEvent): Boolean {
        when (e.actionMasked) {
            MotionEvent.ACTION_DOWN -> {
                target = Native.hitTest(e.x, e.y, scroll)
                downY = e.y; lastY = e.y; dragging = false
                holders[target]?.let { send(it, e) }
            }
            MotionEvent.ACTION_MOVE -> {
                val inList = target == LIST || target == WEB || target == PLAIN
                if (!dragging && inList && abs(e.y - downY) > SLOP) {
                    dragging = true
                    holders[target]?.let { h ->
                        val cancel = MotionEvent.obtain(e).apply { action = MotionEvent.ACTION_CANCEL }
                        send(h, cancel); cancel.recycle()
                    }
                }
                if (dragging) scrollTo(scroll - (e.y - lastY)) else holders[target]?.let { send(it, e) }
                lastY = e.y
            }
            MotionEvent.ACTION_UP, MotionEvent.ACTION_CANCEL -> {
                if (!dragging) {
                    holders[target]?.let { send(it, e) }
                    if (target == BUTTON && e.actionMasked == MotionEvent.ACTION_UP) buttonTaps++
                }
                target = 0
            }
            // A second finger's down and up: the gesture goes on.
            else -> if (!dragging) holders[target]?.let { send(it, e) }
        }
        return true
    }

    private fun send(h: ViewHolder, e: MotionEvent) {
        val local = MotionEvent.obtain(e)
        local.offsetLocation(-h.left.toFloat(), -h.top.toFloat())
        h.dispatchTouchEvent(local)
        local.recycle()
    }

    // Accessibility: our own nodes are virtual, the native view keeps its own.
    private val provider = object : AccessibilityNodeProvider() {
        override fun createAccessibilityNodeInfo(id: Int): AccessibilityNodeInfo? {
            val host = this@SwiftHostView
            if (id == HOST_VIEW_ID) return AccessibilityNodeInfo.obtain(host).also {
                host.onInitializeAccessibilityNodeInfo(it)
                it.addChild(host, TITLE)
                it.addChild(holders[FIELD])
                it.addChild(host, BUTTON_NODE)
            }
            val info = AccessibilityNodeInfo.obtain(host, id)
            info.packageName = context.packageName
            info.setParent(host)
            info.isVisibleToUser = true
            info.isEnabled = true
            val at = IntArray(2); getLocationOnScreen(at)
            if (id == TITLE) {
                info.className = "android.widget.TextView"
                info.text = "Trial title"
                info.setBoundsInScreen(Rect(at[0] + 100, at[1] + 300, at[0] + 500, at[1] + 500))
            } else {
                info.className = "android.widget.Button"
                info.text = "Trial button"
                info.isClickable = true
                info.addAction(AccessibilityNodeInfo.AccessibilityAction.ACTION_CLICK)
                info.setBoundsInScreen(Rect(at[0] + 600, at[1] + 630, at[0] + 950, at[1] + 710))
            }
            return info
        }
        override fun performAction(id: Int, action: Int, args: Bundle?): Boolean {
            if (id == HOST_VIEW_ID) return performAccessibilityAction(action, args)
            if (id == BUTTON_NODE && action == AccessibilityNodeInfo.ACTION_CLICK) { buttonTaps++; return true }
            return false
        }
    }
    override fun getAccessibilityNodeProvider() = provider

    companion object {
        const val BUTTON = 3; const val LIST = 6
        const val GLASS = 100; const val FIELD = 101; const val ROTATED = 102; const val WEB = 103; const val PLAIN = 104
        const val TITLE = 1; const val BUTTON_NODE = 2
        const val SLOP = 24f
        private fun exactly(v: Int) = MeasureSpec.makeMeasureSpec(v, MeasureSpec.EXACTLY)
    }
}
