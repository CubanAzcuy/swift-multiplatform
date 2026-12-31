import SwiftMultiplatform
import SwiftMultiplatformCupertino
import SwiftMultiplatformMaterial3
import SwiftMultiplatformRuntime
import SwiftMultiplatformFoundation

/// One of everything accessibility cares about. Controls.kt is the same screen in Jetpack Compose.
@Composable
func Label(_ s: String) { BasicText(s, style: TextStyle(size: 16).copy(color: ink)) }

@Composable
func Mark(_ on: Bool) { Box(Modifier.empty.size(24).background(on ? Color(0xFF6650A4) : Color(0xFFCAC4D0), shape: .circle)) }

@Composable
func Controls() {
    let clicks = remember { mutableStateOf(0) }, wifi = remember { mutableStateOf(false) }, agree = remember { mutableStateOf(true) }
    let choice = remember { mutableStateOf(0) }, held = remember { mutableStateOf(0) }, volume = remember { mutableStateOf(Float(0.5)) }
    let archived = remember { mutableStateOf(false) }, open = remember { mutableStateOf(false) }
    let row = Modifier.empty.fillMaxWidth().height(40).padding(horizontal: 16)
    Column(Modifier.empty.fillMaxSize().background(.white)) {
        BasicText("Settings", modifier: row.semantics { $0.heading() }, style: TextStyle(size: 22, role: .bold).copy(color: ink))
        Box(row.clickable(onClickLabel: "add one") { clicks.value += 1 }, contentAlignment: .centerStart) { Label("Clicks \(clicks.value)") }
        Row(row.toggleable(value: wifi.value, role: .switch) { wifi.value = $0 }, spacing: 12, verticalAlignment: .center) { Label("Wi-Fi"); Mark(wifi.value) }
        Row(row.toggleable(value: agree.value, role: .checkbox) { agree.value = $0 }, spacing: 12, verticalAlignment: .center) { Mark(agree.value); Label("I agree") }
        Row(row.triStateToggleable(state: .indeterminate, role: .checkbox) {}, spacing: 12, verticalAlignment: .center) { Mark(false); Label("Some of them") }
        Column(Modifier.empty.selectableGroup()) {
            for (i, n) in ["First", "Second"].enumerated() {
                Row(row.selectable(selected: choice.value == i, role: .radioButton) { choice.value = i }, spacing: 12, verticalAlignment: .center) { Mark(choice.value == i); Label(n) }
            }
        }
        Box(row.combinedClickable(onLongClickLabel: "hold", onLongClick: { held.value += 1 }) {}, contentAlignment: .centerStart) { Label("Hold me") }
        Box(row.clickable(enabled: false) {}, contentAlignment: .centerStart) { Label("Not now") }
        Box(row.semantics(mergeDescendants: true) { s in s.contentDescription = "Volume"; s.setProgress { volume.value = $0; return true } }.progressSemantics(volume.value, valueRange: 0...1, steps: 9))
        Box(row.semantics { $0.contentDescription = "Loading" }.progressSemantics())
        Box(row.semantics { $0.liveRegion = .polite; $0.stateDescription = archived.value ? "archived" : "in inbox" }) { Label("Held \(held.value), volume \(Int(volume.value * 100 + 0.5))") }
        Column(row.semantics(mergeDescendants: true) { $0.customActions = [CustomAccessibilityAction(label: "Archive") { archived.value = true; return true }, CustomAccessibilityAction(label: "Delete") { true }] }) { Label("Message") }
        Box(row.semantics { s in if open.value { s.collapse(label: "Show less") { open.value = false; return true } } else { s.expand(label: "Show more") { open.value = true; return true } } }) { Label(open.value ? "Section open" : "Section") }
        Box(row.clearAndSetSemantics { $0.contentDescription = "Four stars" }) { Label("****") }
        Box(row.semantics { $0.hideFromAccessibility() }) { Label("Decoration") }
        Box(row.semantics { $0.error = "Too short" }.testTag("field")) { Label("ab") }
        Row(Modifier.empty.padding(horizontal: 16).height(20), spacing: 40) {
            Box(Modifier.empty.graphicsLayer { $0.rotationZ = 30 }.size(20).background(soft).semantics { $0.contentDescription = "Turned" })
            Box(Modifier.empty.graphicsLayer { $0.scaleX = 0.5; $0.translationX = 10 }.size(20).background(soft).semantics { $0.contentDescription = "Narrow" })
            Box(Modifier.empty.alpha(0).size(20).semantics { $0.contentDescription = "Clear" }) { Label("x") }
            Box(Modifier.empty.graphicsLayer { $0.scaleX = 0.5; $0.scaleY = 0.5; $0.clip = true }.size(20)) { Box(Modifier.empty.size(20).clickable {}.semantics { $0.contentDescription = "Small button" }) }
        }
        LazyRow(Modifier.empty.fillMaxWidth().height(40)) { scope in scope.items(Array(0..<12)) { i in Box(Modifier.empty.width(100)) { Label("Side \(i)") } } }
        LazyColumn(Modifier.empty.fillMaxWidth().weight(1)) { scope in scope.items(Array(0..<50)) { i in Box(row.clickable {}) { Label("Row \(i)") } } }
    }
}
