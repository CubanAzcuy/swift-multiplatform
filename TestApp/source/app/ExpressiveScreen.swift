import SwiftMultiplatformFoundation
import SwiftMultiplatform
import SwiftMultiplatformCupertino
import SwiftMultiplatformMaterial3
import SwiftMultiplatformRuntime

/// Material 3 Expressive: the same components with livelier springs, and buttons that change shape while pressed.
@Composable
func ExpressiveScreen() {
    let lively = rememberSaveable { mutableStateOf(true) }, on = remember { mutableStateOf(true) }, choice = remember { mutableStateOf(0) }, far = remember { mutableStateOf(false) }
    MaterialTheme(motionScheme: lively.value ? .expressive() : .standard()) {
        Column(Modifier.empty.fillMaxSize().verticalScroll(rememberScrollState()).padding(pagePadding), spacing: 12) {
            SwitchRow("Expressive motion", lively)
            Section("Springs", "Tap: the same move with each of the theme's three spatial springs")
            Surface(onClick: { far.value.toggle() }, modifier: Modifier.empty.fillMaxWidth(), shape: .rounded(16), color: MaterialThemeValues.colorScheme.surfaceContainerHigh) {
                Column(Modifier.empty.padding(16), spacing: 12) {
                    let m = MaterialThemeValues.motionScheme
                    Mover("fast", far.value, m.fastSpatialSpec); Mover("default", far.value, m.defaultSpatialSpec); Mover("slow", far.value, m.slowSpatialSpec)
                }
            }
            Section("Press and hold", "Round corners become square ones")
            Row(spacing: 8) {
                Button(onClick: {}, shapes: ButtonDefaults.shapes()) { SwiftMultiplatformMaterial3.Text("Filled") }
                FilledTonalButton(onClick: {}, shapes: ButtonDefaults.shapes()) { SwiftMultiplatformMaterial3.Text("Tonal") }
                OutlinedButton(onClick: {}, shapes: ButtonDefaults.shapes()) { SwiftMultiplatformMaterial3.Text("Outlined") }
            }
            Row(spacing: 8) {
                ElevatedButton(onClick: {}, shapes: ButtonDefaults.shapes()) { SwiftMultiplatformMaterial3.Text("Elevated") }
                Button(onClick: {}, shapes: ButtonDefaults.shapes(shape: ButtonDefaults.squareShape)) { SwiftMultiplatformMaterial3.Text("Square") }
            }
            Section("Five sizes")
            for (name, h) in [("Extra small", ButtonDefaults.ExtraSmallContainerHeight), ("Small", ButtonDefaults.MinHeight), ("Medium", ButtonDefaults.MediumContainerHeight), ("Large", ButtonDefaults.LargeContainerHeight), ("XL", ButtonDefaults.ExtraLargeContainerHeight)] {
                Button(onClick: {}, shapes: ButtonDefaults.shapesFor(h), modifier: Modifier.empty.heightIn(min: h), contentPadding: ButtonDefaults.contentPaddingFor(h)) {
                    SwiftMultiplatformMaterial3.Text(name, style: ButtonDefaults.textStyleFor(h))
                }
            }
            Section("With these springs")
            Row(spacing: 8, verticalAlignment: .center) {
                Switch(checked: on.value, onCheckedChange: { on.value = $0 }); Checkbox(checked: on.value, onCheckedChange: { on.value = $0 })
                for i in 0..<3 { RadioButton(selected: choice.value == i, onClick: { choice.value = i }) }
            }
        }
    }
}

@Composable
func Mover(_ name: String, _ far: Bool, _ spec: AnimationSpec) {
    let x = animateFloatState(far ? 1 : 0, animationSpec: spec), c = MaterialThemeValues.colorScheme
    Row(Modifier.empty.fillMaxWidth(), verticalAlignment: .center) {
        Text(name, modifier: Modifier.empty.width(64), size: 14)
        Box(Modifier.empty.weight(1).height(32)) { Box(Modifier.empty.graphicsLayer { $0.translationX = CGFloat(x.value) * 170 }.size(32).background(c.primary, shape: .rounded(10))) }
    }
}
