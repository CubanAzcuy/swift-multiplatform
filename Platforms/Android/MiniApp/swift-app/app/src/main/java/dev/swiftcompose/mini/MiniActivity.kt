package dev.swiftcompose.mini

import android.os.Bundle
import android.widget.EditText
import dev.swiftmultiplatform.Bridge
import dev.swiftmultiplatform.ComposeActivity
import dev.swiftmultiplatform.ComposeView

/** What only this test app asks its Swift code. */
object MiniBridge {
    init { Bridge.load() }
    @JvmStatic external fun screen(s: Int)
    @JvmStatic external fun document(s: String)
    /** Row bodies run so far. */
    @JvmStatic external fun rows(): Int
}

class MiniActivity : ComposeActivity() {
    val host: ComposeView get() = composeView
    lateinit var field: EditText
    override fun onCreate(b: Bundle?) {
        window.addFlags(android.view.WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        var list = false
        when (intent.getStringExtra("screen")) {
            "feed" -> MiniBridge.screen(1)
            "markdown" -> { MiniBridge.document(assets.open("doc.md").readBytes().decodeToString()); MiniBridge.screen(2) }
            "controls" -> MiniBridge.screen(3)
            "fields" -> MiniBridge.screen(4)
            "opening" -> MiniBridge.screen(26)
            "dashboard" -> MiniBridge.screen(27)
            "dashboardFull" -> MiniBridge.screen(28)
            "dashboardStill" -> MiniBridge.screen(29)
            "tv" -> { MiniBridge.screen(30); dev.swiftcompose.bench.Remote(this).start() }
            else -> { MiniBridge.screen(0); list = true }
        }
        super.onCreate(b)
        // Only the screen that shows it: elsewhere the twin builds none, and it would count at start.
        if (list) {
            field = EditText(this).apply { hint = "Native EditText in LazyColumn" }
            host.host(100, field)
        }
    }
}
