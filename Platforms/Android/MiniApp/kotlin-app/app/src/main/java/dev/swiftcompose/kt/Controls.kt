package dev.swiftcompose.kt

import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.*
import androidx.compose.foundation.selection.*
import androidx.compose.foundation.shape.*
import androidx.compose.foundation.text.BasicText
import androidx.compose.runtime.*
import androidx.compose.ui.*
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.*
import androidx.compose.ui.state.ToggleableState
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.*

/** One of everything accessibility cares about. Controls.swift is the same screen in Swift. */
@Composable
fun Label(s: String) = BasicText(s, style = TextStyle(fontSize = 16.sp, color = ink))

@Composable
fun Mark(on: Boolean) = Box(Modifier.size(24.dp).background(if (on) Color(0xFF6650A4) else Color(0xFFCAC4D0), CircleShape))

@OptIn(ExperimentalFoundationApi::class)
@Composable
fun Controls() {
    var clicks by remember { mutableStateOf(0) }; var wifi by remember { mutableStateOf(false) }; var agree by remember { mutableStateOf(true) }
    var choice by remember { mutableStateOf(0) }; var held by remember { mutableStateOf(0) }; var volume by remember { mutableStateOf(0.5f) }
    var archived by remember { mutableStateOf(false) }; var open by remember { mutableStateOf(false) }
    val row = Modifier.fillMaxWidth().height(40.dp).padding(horizontal = 16.dp)
    Column(Modifier.fillMaxSize().background(Color.White)) {
        BasicText("Settings", row.semantics { heading() }, TextStyle(fontSize = 22.sp, fontWeight = FontWeight.Bold, color = ink))
        Box(row.clickable(onClickLabel = "add one") { clicks += 1 }, Alignment.CenterStart) { Label("Clicks $clicks") }
        Row(row.toggleable(wifi, role = Role.Switch) { wifi = it }, Arrangement.spacedBy(12.dp), Alignment.CenterVertically) { Label("Wi-Fi"); Mark(wifi) }
        Row(row.toggleable(agree, role = Role.Checkbox) { agree = it }, Arrangement.spacedBy(12.dp), Alignment.CenterVertically) { Mark(agree); Label("I agree") }
        Row(row.triStateToggleable(ToggleableState.Indeterminate, role = Role.Checkbox) {}, Arrangement.spacedBy(12.dp), Alignment.CenterVertically) { Mark(false); Label("Some of them") }
        Column(Modifier.selectableGroup()) {
            for ((i, n) in listOf("First", "Second").withIndex())
                Row(row.selectable(choice == i, role = Role.RadioButton) { choice = i }, Arrangement.spacedBy(12.dp), Alignment.CenterVertically) { Mark(choice == i); Label(n) }
        }
        Box(row.combinedClickable(onLongClickLabel = "hold", onLongClick = { held += 1 }) {}, Alignment.CenterStart) { Label("Hold me") }
        Box(row.clickable(enabled = false) {}, Alignment.CenterStart) { Label("Not now") }
        Box(row.semantics(mergeDescendants = true) { contentDescription = "Volume"; setProgress { volume = it; true } }.progressSemantics(volume, 0f..1f, 9))
        Box(row.semantics { contentDescription = "Loading" }.progressSemantics())
        Box(row.semantics { liveRegion = LiveRegionMode.Polite; stateDescription = if (archived) "archived" else "in inbox" }) { Label("Held $held, volume ${(volume * 100 + 0.5f).toInt()}") }
        Column(row.semantics(mergeDescendants = true) { customActions = listOf(CustomAccessibilityAction("Archive") { archived = true; true }, CustomAccessibilityAction("Delete") { true }) }) { Label("Message") }
        Box(row.semantics { if (open) collapse("Show less") { open = false; true } else expand("Show more") { open = true; true } }) { Label(if (open) "Section open" else "Section") }
        Box(row.clearAndSetSemantics { contentDescription = "Four stars" }) { Label("****") }
        Box(row.semantics { hideFromAccessibility() }) { Label("Decoration") }
        Box(row.semantics { error("Too short") }.testTag("field")) { Label("ab") }
        val dp = androidx.compose.ui.platform.LocalDensity.current.density
        Row(Modifier.padding(horizontal = 16.dp).height(20.dp), Arrangement.spacedBy(40.dp)) {
            Box(Modifier.graphicsLayer { rotationZ = 30f }.size(20.dp).background(soft).semantics { contentDescription = "Turned" })
            Box(Modifier.graphicsLayer { scaleX = 0.5f; translationX = 10 * dp }.size(20.dp).background(soft).semantics { contentDescription = "Narrow" })
            Box(Modifier.alpha(0f).size(20.dp).semantics { contentDescription = "Clear" }) { Label("x") }
            Box(Modifier.graphicsLayer { scaleX = 0.5f; scaleY = 0.5f; clip = true }.size(20.dp)) { Box(Modifier.size(20.dp).clickable {}.semantics { contentDescription = "Small button" }) }
        }
        LazyRow(Modifier.fillMaxWidth().height(40.dp)) { items(12) { Box(Modifier.width(100.dp)) { Label("Side $it") } } }
        LazyColumn(Modifier.fillMaxWidth().weight(1f)) { items(50) { Box(row.clickable {}) { Label("Row $it") } } }
    }
}
