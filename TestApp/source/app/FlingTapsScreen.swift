import SwiftMultiplatformFoundation
import SwiftMultiplatform
import SwiftMultiplatformMaterial3
import SwiftMultiplatformRuntime

/// A list that grows, is flung to its end and then tapped: every tap has to count (ticket T-115).
@Composable
func FlingTapsScreen() {
    let rows = remember { mutableStateOf(Array(0..<30)) }, taps = remember { mutableStateOf(0) }, last = remember { mutableStateOf(-1) }
    let follows = remember { mutableStateOf(false) }, list = rememberLazyListState()
    Column(Modifier.empty.fillMaxSize()) {
        Row(Modifier.empty.padding(horizontal: pagePadding, vertical: 8), spacing: 8, verticalAlignment: .center) {
            FilterChip(selected: false, onClick: { rows.value.insert(rows.value.count, at: 0) }, label: { SwiftMultiplatformMaterial3.Text("Add on top") })
            FilterChip(selected: false, onClick: { rows.value.append(rows.value.count) }, label: { SwiftMultiplatformMaterial3.Text("Add below") })
            FilterChip(selected: follows.value, onClick: { follows.value.toggle() }, label: { SwiftMultiplatformMaterial3.Text("Follow") })
        }
        SwiftMultiplatformMaterial3.Text("taps \(taps.value), row \(last.value), of \(rows.value.count), \(list.isScrollInProgress ? "moving" : "still")",
                                modifier: Modifier.empty.padding(horizontal: pagePadding))
        LazyColumn(Modifier.empty.width(320).weight(1), state: list) {
            $0.items(rows.value, key: { AnyHashable($0) }) { n in
                Box(Modifier.empty.fillMaxWidth().height(64).clickable { taps.value += 1; last.value = n }.padding(horizontal: 16), contentAlignment: .centerStart) {
                    SwiftMultiplatformMaterial3.Text("Row \(n)")
                }
            }
        }
    }
    // An app that scrolls to what was added, also in the middle of a fling.
    LaunchedEffect(rows.value.count) { _ in if follows.value { await list.animateScrollToItem(rows.value.count - 1) } }
}
