import SwiftMultiplatform
import SwiftMultiplatformMaterial3
import SwiftMultiplatformRuntime
import SwiftMultiplatformFoundation

struct Item: Hashable { let id: Int; let title: String; let subtitle: String }
let items = (0..<500).map { i in
    Item(id: i, title: "Conversation \(i)", subtitle: i % 3 == 0 ? "A longer message that needs a second line to show everything it has to say, so rows differ in height." : "Short message \(i * 7)")
}
nonisolated(unsafe) var rowBodies = 0
let palette = [Color(0xFF6650A4), Color(0xFF386A20), Color(0xFF006874), Color(0xFF984061), Color(0xFF8B5000)]

@Composable
func CounterButton(_ id: Int) {
    let count = rememberSaveable { mutableStateOf(0) }
    // Read in the layer, as the twin does: the spring doesn't recompose the button.
    let scale = animateFloatState(count.value % 2 == 1 ? 1.15 : 1)
    Box(Modifier.empty.graphicsLayer { $0.scaleX = CGFloat(scale.value); $0.scaleY = CGFloat(scale.value) }
            .size(64, 40).background(count.value > 0 ? Color(0xFFB3261E) : Color(0xFFE8DEF8), shape: .rounded(20))
            .clickable(role: .button) { count.value += 1 }, contentAlignment: .center) {
        BasicText("\(count.value)", style: TextStyle(size: 16, role: .semibold).copy(color: count.value > 0 ? .white : .black))
    }
}

@Composable
func ContactRow(_ item: Item) {
    rowBodies += 1
    // One stop for a screen reader: the whole conversation. The button is clickable, so it stays a stop of its own.
    Row(Modifier.empty.fillMaxWidth().semantics(mergeDescendants: true) { _ in }.padding(horizontal: 16, vertical: 10), spacing: 12, verticalAlignment: .center) {
        Box(Modifier.empty.size(44).background(palette[item.id % palette.count], shape: .circle), contentAlignment: .center) {
            BasicText("\(item.id % 10)", style: TextStyle(size: 18, role: .bold).copy(color: .white))
        }
        Column(Modifier.empty.weight(1), spacing: 2) {
            BasicText(item.title, style: TextStyle(size: 17, role: .semibold).copy(color: Color(0xFF1D1B20)), maxLines: 1)
            BasicText(item.subtitle, style: TextStyle(size: 14).copy(color: Color(0xFF49454F)), overflow: .ellipsis, maxLines: 2)
        }
        CounterButton(item.id)
    }
}

@Composable
func Header() {
    let t = rememberInfiniteTransition()
    let angle = t.animateFloat(initialValue: 0, targetValue: 360, animationSpec: infiniteRepeatable(.tween(durationMillis: 3000, easing: .linear)))
    Row(Modifier.empty.fillMaxWidth().height(64).background(Color(0xFFF3EDF7)).padding(horizontal: 16), spacing: 12, verticalAlignment: .center) {
        Box(Modifier.empty.graphicsLayer { $0.rotationZ = CGFloat(angle.value) }.size(32).background(Color(0xFF6650A4), shape: .rounded(8)))
        BasicText("Swift Compose on Android", style: TextStyle(size: 20, role: .semibold).copy(color: .black))
    }
}

@Composable
func App() {
    Column(Modifier.empty.fillMaxSize().background(Color(0xFFFFFFFF))) {
        Header()
        LazyColumn(Modifier.empty.fillMaxWidth().weight(1)) { scope in
            scope.items(Array(items[0..<2]), key: { $0.id }) { ContactRow($0) }
            scope.item(key: "native", contentType: "native") {
                AndroidView(id: 100, modifier: Modifier.empty.fillMaxWidth().padding(horizontal: 16, vertical: 8).height(56))
            }
            scope.items(Array(items[2...]), key: { $0.id }) { ContactRow($0) }
        }
    }
}
