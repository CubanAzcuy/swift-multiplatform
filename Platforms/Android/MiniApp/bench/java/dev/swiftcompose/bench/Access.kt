package dev.swiftcompose.bench

import android.app.Activity
import android.app.Instrumentation
import android.app.UiAutomation
import android.accessibilityservice.AccessibilityServiceInfo
import android.content.Intent
import android.graphics.Rect
import android.os.Bundle
import android.os.SystemClock
import android.view.accessibility.AccessibilityNodeInfo
import android.view.accessibility.AccessibilityNodeInfo.AccessibilityAction

/**
 * Prints everything an accessibility service such as TalkBack can read on one screen, then performs actions the way a
 * service does and prints what changed. Run in both apps, the two outputs should be the same.
 */
abstract class Access : Instrumentation() {
    private var screen: String? = null
    override fun onCreate(a: Bundle?) { super.onCreate(a); screen = a?.getString("screen"); start() }
    private val out = StringBuilder("\n")
    /** Before the first look. Compose sends events and the reading order only when a service is installed and on, or when told to. */
    open fun prepare(activity: Activity) {}
    private lateinit var ui: UiAutomation

    private val names = AccessibilityAction::class.java.fields.filter { it.name.startsWith("ACTION_") && it.type == AccessibilityAction::class.java }
        .associate { (it.get(null) as AccessibilityAction).id to it.name.removePrefix("ACTION_").lowercase() }

    private fun line(n: AccessibilityNodeInfo): String {
        val b = Rect(); n.getBoundsInScreen(b); val p = ArrayList<String>()
        p += n.className.toString().let { if (it.startsWith("android.") && it != "android.view.ViewGroup") it.substringAfterLast('.') else "(native view holder)" }
        n.text?.let { p += "text=\"${it.toString().replace("\n", "\\n").take(60)}\"" }; n.contentDescription?.let { p += "desc=\"$it\"" }; n.stateDescription?.let { p += "state=\"$it\"" }
        n.extras.getCharSequence("AccessibilityNodeInfo.roleDescription")?.let { p += "role=\"$it\"" }
        n.error?.let { p += "error=\"$it\"" }; n.paneTitle?.let { p += "pane=\"$it\"" }; n.hintText?.let { p += "hint=\"$it\"" }
        if (n.isCheckable) p += if (n.isChecked) "checked" else "unchecked"
        if (n.isSelected) p += "selected"; if (n.isHeading) p += "heading"; if (n.isClickable) p += "clickable"; if (n.isLongClickable) p += "longClickable"
        if (n.isFocusable) p += "focusable"; if (n.isFocused) p += "focused"; if (n.isScrollable) p += "scrollable"; if (!n.isEnabled) p += "disabled"
        if (n.isPassword) p += "password"; if (n.isEditable) p += "editable"; if (n.isScreenReaderFocusable) p += "readerFocusable"
        if (!n.isImportantForAccessibility) p += "notImportant"; if (!n.isVisibleToUser) p += "invisible"
        if (n.liveRegion != 0) p += "live=${n.liveRegion}"; if (n.isContentInvalid) p += "invalid"
        n.rangeInfo?.let { p += "range=${it.current}/${it.min}..${it.max}" }
        n.collectionInfo?.let { p += "collection=${it.rowCount}x${it.columnCount}" }
        n.collectionItemInfo?.let { p += "item=${it.rowIndex}+${it.rowSpan},${it.columnIndex}+${it.columnSpan}" }
        if (n.textSelectionStart >= 0) p += "selection=${n.textSelectionStart}..${n.textSelectionEnd}"
        if (n.movementGranularities != 0) p += "moves=${n.movementGranularities}"
        n.traversalBefore?.let { p += "next=\"${name(it)}\"" }
        p += "[${b.left},${b.top} ${b.width()}x${b.height()}]"
        val acts = n.actionList.filter { it.id != AccessibilityNodeInfo.ACTION_ACCESSIBILITY_FOCUS && it.id != AccessibilityNodeInfo.ACTION_CLEAR_ACCESSIBILITY_FOCUS }
            .map { (names[it.id] ?: "custom") + (it.label?.let { l -> ":$l" } ?: "") }.sorted()
        if (acts.isNotEmpty()) p += "actions=" + acts.joinToString(",")
        return p.joinToString(" ")
    }
    private fun name(n: AccessibilityNodeInfo): String = (n.text ?: n.contentDescription)?.toString()?.take(20) ?: (0 until n.childCount).firstNotNullOfOrNull { i -> n.getChild(i)?.let { name(it) }?.takeIf { it != "" } } ?: ""

    /** What the app told services since the last call: each kind of event once, without the order they came in. */
    private val events = java.util.TreeSet<String>()
    private fun heard() { synchronized(events) { events.forEach { out.append("  event: ").append(it).append('\n') }; events.clear() } }
    private fun listen() = ui.setOnAccessibilityEventListener { e ->
        if (e.packageName == targetContext.packageName) {
            val type = android.view.accessibility.AccessibilityEvent.eventTypeToString(e.eventType).removePrefix("TYPE_").lowercase()
            val who = e.source?.let { it.refresh(); name(it) + " " + it.className.toString().substringAfterLast('.') }
            var s = "$type change=${e.contentChangeTypes} on $who"
            if (e.text.isNotEmpty()) s += " text=${e.text.map { it.toString().take(30) }}"
            if (e.fromIndex >= 0 || e.toIndex >= 0) s += " from=${e.fromIndex} to=${e.toIndex} added=${e.addedCount} removed=${e.removedCount}"
            synchronized(events) { events += s }
        }
    }
    private fun dump(n: AccessibilityNodeInfo, depth: Int) {
        out.append("  ".repeat(depth)).append(line(n)).append('\n')
        for (i in 0 until n.childCount) n.getChild(i)?.let { dump(it, depth + 1) } ?: out.append("  ".repeat(depth + 1)).append("(missing child)\n")
    }
    /** The app's own content, without the window frame around it. */
    private fun root(): AccessibilityNodeInfo {
        SystemClock.sleep(600)
        if (android.os.Build.VERSION.SDK_INT >= 34) ui.clearCache()       // read the app, not what an earlier look remembered
        val r = ui.rootInActiveWindow ?: error("no window")
        check(r.packageName == targetContext.packageName) { "another window is in front" }
        return r.findAccessibilityNodeInfosByViewId("android:id/content").firstOrNull()?.let { deepest(it) } ?: r
    }
    private fun deepest(n: AccessibilityNodeInfo): AccessibilityNodeInfo {
        // Skips FrameLayout wrappers whose only job is to hold one view.
        var c = n; while (c.childCount == 1 && c.getChild(0) != null && c.text == null) c = c.getChild(0); return c
    }
    private fun find(n: AccessibilityNodeInfo, f: (AccessibilityNodeInfo) -> Boolean): AccessibilityNodeInfo? {
        if (f(n)) return n
        for (i in 0 until n.childCount) n.getChild(i)?.let { c -> find(c, f)?.let { return it } }
        return null
    }
    /** The nearest node with `action` at or above the one whose text or description is `label`. */
    private fun act(label: String, action: Int, args: Bundle? = null) {
        var n = find(root()) { it.text?.toString() == label || it.contentDescription?.toString() == label }
        if (n == null) { out.append("> $label: not found\n"); return }
        while (n != null && n.actionList.none { it.id == action }) n = n.parent
        val ok = n?.performAction(action, args)
        out.append("> $label ${names[action] ?: "custom"}: ${ok ?: "no such action"}\n")
        SystemClock.sleep(500)
        n?.let { it.refresh(); dumpAfter(label, it) }; heard()
    }
    private fun dumpAfter(label: String, n: AccessibilityNodeInfo) { out.append("  after: ").append(line(n)).append('\n') }
    private fun custom(label: String, name: String) {
        val n = find(root()) { it.actionList.any { a -> a.label == name } }
        out.append("> $label custom $name: ${n?.performAction(n.actionList.first { it.label == name }.id) ?: "not found"}\n"); SystemClock.sleep(400); heard()
    }

    override fun onStart() {
        ui = uiAutomation
        ui.serviceInfo = ui.serviceInfo.apply { flags = flags or AccessibilityServiceInfo.FLAG_RETRIEVE_INTERACTIVE_WINDOWS or AccessibilityServiceInfo.FLAG_INCLUDE_NOT_IMPORTANT_VIEWS or AccessibilityServiceInfo.FLAG_REPORT_VIEW_IDS }
        val activity = startActivitySync(targetContext.packageManager.getLaunchIntentForPackage(targetContext.packageName)!!.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK).putExtra("screen", screen))
        SystemClock.sleep(800); runOnMainSync { prepare(activity) }; SystemClock.sleep(400)
        dump(root(), 0)
        if (screen == "controls") repeat(2) { act("Wi-Fi", AccessibilityNodeInfo.ACTION_CLICK) }      // both now know what "before" looked like
        listen()
        if (screen == "controls") {
            for (g in listOf(1, 2, 8, 4)) act("Second", AccessibilityNodeInfo.ACTION_NEXT_AT_MOVEMENT_GRANULARITY, Bundle().apply { putInt(AccessibilityNodeInfo.ACTION_ARGUMENT_MOVEMENT_GRANULARITY_INT, g) })
            act("Clicks 0", AccessibilityNodeInfo.ACTION_CLICK)
            act("Wi-Fi", AccessibilityNodeInfo.ACTION_CLICK)
            act("Second", AccessibilityNodeInfo.ACTION_CLICK)
            act("Hold me", AccessibilityNodeInfo.ACTION_LONG_CLICK)
            act("Volume", AccessibilityNodeInfo.ACTION_SCROLL_FORWARD)
            act("Volume", android.R.id.accessibilityActionSetProgress, Bundle().apply { putFloat(AccessibilityNodeInfo.ACTION_ARGUMENT_PROGRESS_VALUE, 0.9f) })
            act("Not now", AccessibilityNodeInfo.ACTION_CLICK)
            custom("Message", "Archive")
            custom("Section", "Show more")
            dump(root(), 0)
        }
        val list = find(root()) { it.collectionInfo != null && it.isScrollable && it.collectionInfo.columnCount == 1 }
        out.append("> list forward: ${list?.performAction(AccessibilityNodeInfo.ACTION_SCROLL_FORWARD)}\n"); SystemClock.sleep(900); if (screen == "controls") heard()
        if (list != null) dump(root(), 0)
        if (screen == "list") {
            list?.performAction(AccessibilityNodeInfo.ACTION_SCROLL_BACKWARD); SystemClock.sleep(900)
            fun keyboard() = ui.windows.any { it.type == android.view.accessibility.AccessibilityWindowInfo.TYPE_INPUT_METHOD }
            out.append("> keyboard before: ${keyboard()}\n")
            act("Native EditText in LazyColumn", AccessibilityNodeInfo.ACTION_CLICK); SystemClock.sleep(1200)
            out.append("> keyboard after a double tap on the native field: ${keyboard()}\n")
        }
        finish(Activity.RESULT_OK, Bundle().apply { putString("stream", out.toString()) })
    }
}
