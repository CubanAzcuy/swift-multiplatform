package dev.swiftcompose.trial

import android.app.Activity
import android.os.Bundle
import android.view.MotionEvent
import android.view.View
import android.view.ViewGroup
import android.webkit.WebView
import android.webkit.WebViewClient
import android.widget.EditText

class TrialActivity : Activity() {
    lateinit var host: SwiftHostView
    lateinit var field: EditText
    lateinit var web: WebView
    var webReady = false
    val fieldTouches = ArrayList<Int>()
    val plainTouches = ArrayList<Int>()

    override fun onCreate(state: Bundle?) {
        super.onCreate(state)
        host = SwiftHostView(this)
        host.host(SwiftHostView.GLASS, View(this).apply { setBackgroundColor(0x80FFFFFF.toInt()) })
        field = EditText(this).apply {
            setText("native"); setSelection(6); setBackgroundColor(0xFFDDDDDD.toInt()); showSoftInputOnFocus = false
            setOnTouchListener { _, e -> fieldTouches += e.actionMasked; false }
        }
        host.host(SwiftHostView.FIELD, field)
        host.host(SwiftHostView.ROTATED, View(this).apply { setBackgroundColor(0xFF00FF00.toInt()) })
        host.host(SwiftHostView.PLAIN, View(this).apply {
            setBackgroundColor(0xFF800080.toInt())
            setOnTouchListener { _, e -> plainTouches += e.actionMasked; true }
        })
        web = WebView(this).apply {
            isVerticalScrollBarEnabled = false
            webViewClient = object : WebViewClient() { override fun onPageFinished(v: WebView, url: String?) { webReady = true } }
            loadData("<body style='margin:0'><div style='height:300px;background:%23008080'></div>" +
                "<div style='height:3000px;background:%23404040'></div></body>", "text/html", "utf-8")
        }
        host.host(SwiftHostView.WEB, web)
        setContentView(host)
        state?.let { host.scrollTo(it.getFloat("scroll")) }
    }

    // The list's place is ours to keep; the hosted views keep theirs by their ids.
    override fun onSaveInstanceState(out: Bundle) { super.onSaveInstanceState(out); out.putFloat("scroll", host.scroll) }

    override fun onDestroy() { (web.parent as? ViewGroup)?.removeView(web); web.destroy(); super.onDestroy() }
}
