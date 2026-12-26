package dev.swiftcompose.kt

import android.os.Bundle
import android.widget.EditText
import androidx.activity.ComponentActivity
import androidx.activity.enableEdgeToEdge
import androidx.activity.compose.setContent
import androidx.compose.animation.core.*
import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.*
import androidx.compose.foundation.shape.*
import androidx.compose.foundation.text.BasicText
import androidx.compose.runtime.*
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.*
import androidx.compose.ui.graphics.*
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.*
import androidx.compose.ui.viewinterop.AndroidView
import dev.swiftcompose.bench.Bench

data class Item(val id: Int, val title: String, val subtitle: String)
val items = List(500) { i ->
    Item(i, "Conversation $i", if (i % 3 == 0) "A longer message that needs a second line to show everything it has to say, so rows differ in height." else "Short message ${i * 7}")
}
var rowBodies = 0
val palette = listOf(Color(0xFF6650A4), Color(0xFF386A20), Color(0xFF006874), Color(0xFF984061), Color(0xFF8B5000))

@Composable
fun CounterButton(id: Int) {
    var count by rememberSaveable { mutableStateOf(0) }
    val scale by animateFloatAsState(if (count % 2 == 1) 1.15f else 1f)
    Box(Modifier.graphicsLayer { scaleX = scale; scaleY = scale }
        .size(64.dp, 40.dp).background(if (count > 0) Color(0xFFB3261E) else Color(0xFFE8DEF8), RoundedCornerShape(20.dp))
        .clickable(role = Role.Button) { count += 1 }, contentAlignment = Alignment.Center) {
        BasicText("$count", style = TextStyle(fontSize = 16.sp, fontWeight = FontWeight.SemiBold, color = if (count > 0) Color.White else Color.Black))
    }
}

@Composable
fun ContactRow(item: Item) {
    rowBodies += 1
    // One stop for a screen reader: the whole conversation. The button is clickable, so it stays a stop of its own.
    Row(Modifier.fillMaxWidth().semantics(mergeDescendants = true) {}.padding(horizontal = 16.dp, vertical = 10.dp), Arrangement.spacedBy(12.dp), Alignment.CenterVertically) {
        Box(Modifier.size(44.dp).background(palette[item.id % palette.size], CircleShape), contentAlignment = Alignment.Center) {
            BasicText("${item.id % 10}", style = TextStyle(fontSize = 18.sp, fontWeight = FontWeight.Bold, color = Color.White))
        }
        Column(Modifier.weight(1f), Arrangement.spacedBy(2.dp)) {
            BasicText(item.title, style = TextStyle(fontSize = 17.sp, fontWeight = FontWeight.SemiBold, color = Color(0xFF1D1B20)), maxLines = 1)
            BasicText(item.subtitle, style = TextStyle(fontSize = 14.sp, color = Color(0xFF49454F)), overflow = TextOverflow.Ellipsis, maxLines = 2)
        }
        CounterButton(item.id)
    }
}

@Composable
fun Header() {
    val t = rememberInfiniteTransition()
    val angle = t.animateFloat(0f, 360f, infiniteRepeatable(tween(3000, easing = LinearEasing)))
    Row(Modifier.fillMaxWidth().height(64.dp).background(Color(0xFFF3EDF7)).padding(horizontal = 16.dp), Arrangement.spacedBy(12.dp), Alignment.CenterVertically) {
        Box(Modifier.graphicsLayer { rotationZ = angle.value }.size(32.dp).background(Color(0xFF6650A4), RoundedCornerShape(8.dp)))
        BasicText("Swift Compose on Android", style = TextStyle(fontSize = 20.sp, fontWeight = FontWeight.SemiBold, color = Color.Black))
    }
}

@Composable
fun App() {
    Column(Modifier.fillMaxSize().background(Color.White)) {
        Header()
        LazyColumn(Modifier.fillMaxWidth().weight(1f)) {
            items(items.subList(0, 2), key = { it.id }, contentType = { "item" }) { ContactRow(it) }
            item(key = "native", contentType = "native") {
                AndroidView({ EditText(it).apply { hint = "Native EditText in LazyColumn" } },
                    Modifier.fillMaxWidth().padding(horizontal = 16.dp, vertical = 8.dp).height(56.dp))
            }
            items(items.subList(2, items.size), key = { it.id }, contentType = { "item" }) { ContactRow(it) }
        }
    }
}

class KtActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) { super.onCreate(savedInstanceState); enableEdgeToEdge(); window.addFlags(android.view.WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON); val screen = intent.getStringExtra("screen")
        if (screen == "markdown") blocks = parseMarkdown(assets.open("doc.md").readBytes().decodeToString())
        if (screen == "tv") dev.swiftcompose.bench.Remote(this).start()
        setContent { when (screen) { "tv" -> TvPage(); "feed" -> Feed(); "dashboard" -> DashboardScreen(60, true, false); "dashboardFull" -> DashboardScreen(60, true, true); "dashboardStill" -> DashboardScreen(300, false, false); "actions" -> ActionsScreen(); "toolbars" -> ToolbarsScreen(); "menus" -> MenusScreen(); "sliders" -> SlidersScreen(); "images" -> ImagesScreen(); "progress" -> ProgressScreen(); "markdown" -> Markdown(); "controls" -> Controls(); "fields" -> Fields(); "type" -> TypeScreen(); "material" -> MaterialScreen(); "shadow" -> ShadowScreen(); "expressive" -> ExpressiveScreen(); "icons" -> IconsScreen(); "bars" -> BarsScreen(); "tabs" -> TabsScreen(); "opening" -> OpeningScreen(); "chips" -> ChipsScreen(); "rows" -> RowsScreen(); "inputs" -> InputsScreen(); "groups" -> GroupsScreen(); "popup", "popupRtl", "dialog", "dialogWide" -> Windows(screen); else -> App() } } }
}
class KtBench : Bench() { override fun rows() = rowBodies }
class KtAccess : dev.swiftcompose.bench.Access() {
    override fun prepare(activity: android.app.Activity) {
        fun root(v: android.view.View): androidx.compose.ui.node.RootForTest? = v as? androidx.compose.ui.node.RootForTest
            ?: (v as? android.view.ViewGroup)?.let { g -> (0 until g.childCount).firstNotNullOfOrNull { root(g.getChildAt(it)) } }
        @OptIn(androidx.compose.ui.ExperimentalComposeUiApi::class)
        root(activity.window.decorView)!!.forceAccessibilityForTesting(true)
    }
}
class KtTyping : dev.swiftcompose.bench.Typing() { override fun activityName() = "dev.swiftcompose.kt.KtActivity" }
class KtHandles : dev.swiftcompose.bench.Handles() { override fun activityName() = "dev.swiftcompose.kt.KtActivity" }
