import SwiftMultiplatform
import SwiftMultiplatformCupertino
import SwiftMultiplatformMaterial3
import SwiftMultiplatformGlass
import SwiftMultiplatformRuntime

/// Haze: a list that scrolls under blurred bars, the ready-made looks, a blur that grows, a mask, and content that is blurred itself.
@Composable
func HazeScreen() {
    let state = rememberHazeState(), look = remember { mutableStateOf(1) }, radius = remember { mutableStateOf(Float(24)) }, sharp = remember { mutableStateOf(false) }
    let looks: [(String, HazeBlurStyle)] = [("Ultra thin", HazeMaterials.ultraThin()), ("Thin", HazeMaterials.thin()), ("Regular", HazeMaterials.regular()), ("iOS thin", CupertinoMaterials.thin()), ("iOS regular", CupertinoMaterials.regular())]
    let clear = HazeBlurStyle { $0.blurRadius(CGFloat(radius.value)); $0.noiseFactor(0) }
    Box(Modifier.empty.fillMaxSize()) {
        LazyColumn(Modifier.empty.fillMaxSize().hazeSource(state).padding(horizontal: 16), contentPadding: EdgeInsets(top: 120, bottom: 150), verticalArrangement: .spacedBy(10)) { list in
            list.item {
                Column(Modifier.empty.fillMaxWidth(), spacing: 6) {
                    SwiftMultiplatformMaterial3.Text("Blurs itself (Haze, then Modifier.blur)")
                    Row(spacing: 12) {
                        Stripes(Modifier.empty.size(100).hazeBlur(.content, style: HazeBlurStyle { $0.blurRadius(sharp.value ? 0 : 8); $0.noiseFactor(0) }))
                        Stripes(Modifier.empty.size(100).blur(sharp.value ? 0 : 8))
                        SwiftMultiplatformMaterial3.Button(onClick: { sharp.value.toggle() }) { SwiftMultiplatformMaterial3.Text(sharp.value ? "Blur" : "Sharp") }
                    }
                }
            }
            list.items(count: 40) { i in
                let c = [Color(0xFFFF7043), Color(0xFF26A69A), Color(0xFFFFCA28), Color(0xFF5C6BC0), Color(0xFFEC407A), Color(0xFF66BB6A)][i % 6]
                Row(Modifier.empty.fillMaxWidth().height(72).clip(.rounded(16)).background(c).padding(16), spacing: 12, verticalAlignment: .center) {
                    Box(Modifier.empty.size(40).background(.white, in: .circle)) {}
                    Text("Row \(i + 1) under the bars", size: 18, color: .black)
                }
            }
        }
        Column(Modifier.empty.align(.topCenter).fillMaxWidth().hazeBlur(state, style: looks[look.value].1).padding(12), spacing: 8) {
            SwiftMultiplatformMaterial3.Text(looks[look.value].0)
            Row(Modifier.empty.horizontalScroll(rememberScrollState()), spacing: 8) {
                for (i, l) in looks.enumerated() { key(i) { SwiftMultiplatformMaterial3.Button(onClick: { look.value = i }) { SwiftMultiplatformMaterial3.Text(l.0) } } }
            }
        }
        Row(Modifier.empty.align(.center).padding(16), spacing: 16) {
            Box(Modifier.empty.size(100).clip(.circle).hazeBlur(state, style: clear), contentAlignment: .center) { Text("Circle", size: 16) }
            Box(Modifier.empty.size(100).hazeBlur(state, style: clear.then { $0.mask(Brush.verticalGradient([Color(0, 0, 0, 1), Color(0, 0, 0, 0)])) }), contentAlignment: .center) { Text("Mask", size: 16) }
            Box(Modifier.empty.size(100).hazeBlur(state, style: clear.then { $0.progressive(.radialGradient()) }), contentAlignment: .center) { Text("Radial", size: 16) }
        }
        Column(Modifier.empty.align(.bottomCenter).fillMaxWidth().height(140).hazeBlur(state, style: clear.then { $0.progressive(.verticalGradient()) }).padding(16), verticalArrangement: .bottom) {
            SwiftMultiplatformMaterial3.Text("Grows downwards, radius \(Int(radius.value))",      // on rows of any colour
                              modifier: Modifier.empty.background(Color(0, 0, 0, 0.6), shape: .rounded(8)).padding(horizontal: 8, vertical: 2), color: .white)
            SwiftMultiplatformMaterial3.Slider(value: radius.value, onValueChange: { radius.value = $0 }, valueRange: 0...60)
        }
    }
}

@Composable
private func Stripes(_ modifier: Modifier) {
    Column(modifier) { for i in 0..<5 { key(i) { Box(Modifier.empty.fillMaxWidth().height(20).background(i % 2 == 0 ? Color(0xFFFF7043) : Color(0xFF26A69A))) {} } } }
}
