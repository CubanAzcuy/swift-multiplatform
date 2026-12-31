#if canImport(UIKit)
import UIKit
#endif
import SwiftMultiplatform
import SwiftMultiplatformCupertino
import SwiftMultiplatformMaterial3

/// Each row remembers its own tap counter. In the keyed column the counter must follow the item
/// through shuffles/inserts/removes; in the positional column it stays with the slot position.
@Composable
func KeysScreen() {
    Recompositions.track("KeysScreen")
    let ids = remember { mutableStateOf(Array(1...6)) }
    let next = remember { mutableStateOf(7) }

    Column(Modifier.fillMaxSize().padding(pagePadding), spacing: 12) {
        ScreenHeader(title: "Keys & moves",
                     subtitle: "Tap rows to bump their remembered counter, then reorder. Keyed state follows the item.")
        FlowRow(horizontalArrangement: .spacedBy(8), verticalArrangement: .spacedBy(8)) {
            Button("Shuffle") { ids.value.shuffle() }
            Button("Reverse") { ids.value.reverse() }
            Button("Insert top") { ids.value.insert(next.value, at: 0); next.value += 1 }
            Button("Remove first", enabled: !ids.value.isEmpty) { if !ids.value.isEmpty { ids.value.removeFirst() } }
        }
        Row(Modifier.fillMaxWidth().weight(1), spacing: 16, verticalAlignment: .top) {
            Column(Modifier.weight(1), spacing: 8) {
                Text("key(id) { … }", size: 15, role: .semibold, color: .ink(.green))
                for id in ids.value {
                    key(id) { TapRow(id: id) }
                }
            }
            Column(Modifier.weight(1), spacing: 8) {
                Text("positional (no key)", size: 15, role: .semibold, color: Color(0.9, 0.5, 0.2))
                for id in ids.value {
                    TapRow(id: id)
                }
            }
        }
    }
}

@Composable
func TapRow(id: Int) {
    let taps = remember { mutableStateOf(0) }
    Row(Modifier.fillMaxWidth().background(.card, cornerRadius: 10).clickable { taps.value += 1 }.padding(12),
        spacing: 8) {
        Text("item \(id)", modifier: Modifier.weight(1), size: 16)
        Text("taps \(taps.value)", size: 15, role: .mono, color: taps.value > 0 ? .blue : .gray)
    }
}
