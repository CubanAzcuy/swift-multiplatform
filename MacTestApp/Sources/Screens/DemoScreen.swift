#if canImport(UIKit)
import UIKit
#endif
import SwiftMultiplatform
import SwiftMultiplatformCupertino
import SwiftMultiplatformMaterial3

// After the package's Example/DemoApp.swift, with recomposition tracking and a few changes for the lab.

struct Message: Equatable {
    let id: Int
    let text: String
    let isMine: Bool
}

@Composable
func DemoScreen() {
    Recompositions.track("DemoScreen")
    let count = remember { mutableStateOf(0) }
    let messages = remember { mutableStateOf((0..<1_000).map { Message(id: $0, text: "Message #\($0)", isMine: $0 % 3 == 0) }) }
    let listState = rememberLazyListState()
    ScrollStress(listState)

    Column(Modifier.fillMaxSize().padding(horizontal: pagePadding, vertical: min(20, pagePadding)), spacing: 12) {
        Text("SwiftMultiplatform", size: 28, role: .semibold)
        CounterCard(count: count.value, onIncrement: { count.value += 1 })
        FlowRow(horizontalArrangement: .spacedBy(8), verticalArrangement: .spacedBy(8)) {
            Button("Shuffle") { messages.value.shuffle() }
            Button("Top") { listState.scrollToItem(0) }
            FirstVisibleLabel(state: listState)
        }
        LazyColumn(Modifier.fillMaxWidth().weight(1), state: listState, spacing: 8) { scope in
            scope.items(messages.value, key: { $0.id }, contentType: { $0.isMine ? "mine" : "theirs" }) { message in
                MessageRow(message: message)
            }
        }
    }
}

@Composable
func CounterCard(count: Int, onIncrement: @escaping () -> Void) {
    Recompositions.track("CounterCard")
    let progress = animateFloatState(Float(count % 10) / 9)
    Column(Modifier.fillMaxWidth().background(.card, cornerRadius: 14).padding(16), spacing: 10) {
        Row(Modifier.fillMaxWidth()) {
            Text("Count: \(count)", modifier: Modifier.weight(1), size: 20)
            Button("+1", onClick: onIncrement)
        }
        Box(Modifier.fillMaxWidth().height(6).background(.cardHigh, cornerRadius: 3)) {
            // Read while drawing: the spring runs without recomposing the card.
            Box(Modifier.width(300).height(6).graphicsLayer { $0.scaleX = CGFloat(progress.value); $0.transformOrigin = TransformOrigin(0, 0.5) }.background(.blue, cornerRadius: 3))
        }
    }
}

@Composable
func FirstVisibleLabel(state: LazyListState) {
    Recompositions.track("FirstVisibleLabel")
    Text("first: \(state.firstVisibleItemIndex)", size: 15, color: .secondaryText)
}

@Composable
func MessageRow(message: Message) {
    let expanded = rememberSaveable { mutableStateOf(false) }
    let bubble: Color = message.isMine ? .blue : .cardHigh
    Column(Modifier.fillMaxWidth().background(bubble, cornerRadius: 12)
            .clickable { expanded.value.toggle() }
            .padding(12), spacing: 4) {
        Text(message.text, size: 17)
        if expanded.value {
            Text("id \(message.id) · tap to collapse", size: 13, color: Color(0.85, 0.85, 0.9))
        }
    }
}
