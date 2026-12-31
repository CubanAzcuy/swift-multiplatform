#if canImport(UIKit)
import UIKit
#endif
import SwiftMultiplatform
import SwiftMultiplatformCupertino
import SwiftMultiplatformMaterial3

/// 10,000 items with three content types (separate reuse pools), jumps, and inserts above the
/// viewport (scroll position is anchored to the first visible item's key, so it shouldn't jump).
@Composable
func LazyStressScreen() {
    Recompositions.track("LazyStressScreen")
    let items = remember { mutableStateOf(Array(0..<10_000)) }
    let next = remember { mutableStateOf(-1) }
    let state = rememberLazyListState()
    ScrollStress(state)

    Column(Modifier.fillMaxSize().padding(pagePadding), spacing: 12) {
        ScreenHeader(title: "LazyColumn stress",
                     subtitle: "Scroll with the trackpad or drag. Fling, jump, and insert above the viewport.")
        FlowRow(horizontalArrangement: .spacedBy(8), verticalArrangement: .spacedBy(8)) {
            Button("Top") { state.scrollToItem(0) }
            Button("Middle") { state.scrollToItem(items.value.count / 2) }
            Button("End") { state.scrollToItem(max(0, items.value.count - 1)) }
            Button("Insert above") { items.value.insert(next.value, at: 0); next.value -= 1 }
            Button("Shuffle") { items.value.shuffle() }
            LazyPosition(state: state, total: items.value.count)
        }
        LazyColumn(Modifier.fillMaxWidth().weight(1), state: state, spacing: 6) { scope in
            scope.items(items.value, key: { $0 }, contentType: { kind(of: $0) }) { id in
                switch kind(of: id) {
                case "header": StressHeader(id: id)
                case "tall": StressTall(id: id)
                default: StressRow(id: id)
                }
            }
        }
    }
}

private func kind(of id: Int) -> String {
    if id < 0 { return "row" }
    return id % 25 == 0 ? "header" : (id % 7 == 0 ? "tall" : "row")
}

@Composable
func LazyPosition(state: LazyListState, total: Int) {
    Recompositions.track("LazyPosition")
    Text("first \(state.firstVisibleItemIndex) / \(total)", size: 14, role: .mono, color: .secondaryText)
}

@Composable
func StressHeader(id: Int) {
    Text("Section \(id / 25)", modifier: Modifier.fillMaxWidth().padding(horizontal: 4, vertical: 8),
         size: 20, role: .semibold)
}

@Composable
func StressRow(id: Int) {
    // rememberSaveable: survives scrolling off screen (LazyColumn's SaveableStateHolder), like Compose.
    let selected = rememberSaveable { mutableStateOf(false) }
    Row(Modifier.fillMaxWidth().background(selected.value ? .blue : .card, cornerRadius: 10)
            .clickable { selected.value.toggle() }.padding(12), spacing: 10) {
        Text(id < 0 ? "inserted \(-id)" : "row \(id)", modifier: Modifier.weight(1), size: 16)
        Text(selected.value ? "✓ #\(id)" : "#\(id)", size: 13, role: .mono, color: .secondaryText)
    }
}

@Composable
func StressTall(id: Int) {
    Column(Modifier.fillMaxWidth().background(.cardHigh, cornerRadius: 12).padding(16), spacing: 8) {
        Text("tall item \(id)", size: 18, role: .medium)
        Box(Modifier.fillMaxWidth().height(36).background(Color(0.2, 0.25, 0.35), cornerRadius: 8))
        Text("contentType \"tall\" has its own reuse pool", size: 13, color: .secondaryText)
    }
}
