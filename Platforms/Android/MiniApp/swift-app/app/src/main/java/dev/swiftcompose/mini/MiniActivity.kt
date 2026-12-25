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
        when (intent.getStringExtra("screen")) {
            "feed" -> MiniBridge.screen(1)
            "markdown" -> { MiniBridge.document(assets.open("doc.md").readBytes().decodeToString()); MiniBridge.screen(2) }
            "controls" -> MiniBridge.screen(3)
            "fields" -> MiniBridge.screen(4)
            "popup" -> MiniBridge.screen(5)
            "popupRtl" -> MiniBridge.screen(6)
            "dialog" -> MiniBridge.screen(7)
            "dialogWide" -> MiniBridge.screen(8)
            "type" -> MiniBridge.screen(9)
            "material" -> MiniBridge.screen(10)
            "shadow" -> MiniBridge.screen(11)
            "expressive" -> MiniBridge.screen(12)
            "icons" -> MiniBridge.screen(13)
            "bars" -> MiniBridge.screen(14)
            "tabs" -> MiniBridge.screen(15)
            "opening" -> MiniBridge.screen(26)
            "chips" -> MiniBridge.screen(16)
            "rows" -> MiniBridge.screen(17)
            "inputs" -> MiniBridge.screen(18)
            "groups" -> MiniBridge.screen(19)
            "progress" -> MiniBridge.screen(20)
            "actions" -> MiniBridge.screen(21)
            "toolbars" -> MiniBridge.screen(22)
            "menus" -> MiniBridge.screen(23)
            "sliders" -> MiniBridge.screen(24)
            "images" -> MiniBridge.screen(25)
            "dashboard" -> MiniBridge.screen(27)
            "dashboardFull" -> MiniBridge.screen(28)
            "dashboardStill" -> MiniBridge.screen(29)
            else -> MiniBridge.screen(0)
        }
        super.onCreate(b)
        field = EditText(this).apply { hint = "Native EditText in LazyColumn" }
        host.host(100, field)
    }
}
