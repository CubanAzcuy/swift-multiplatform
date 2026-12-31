#if canImport(UIKit)
import UIKit
#endif
import SwiftMultiplatform
import SwiftMultiplatformCupertino
import SwiftMultiplatformMaterial3

/// Expected counts (status bar) after pressing a button once:
///  count +1    → SkippingScreen, ReadsCount, StateHolderReader +1; others unchanged
///  other +1    → SkippingScreen, ReadsOther +1; others unchanged
///  isolated +1 → only IsolatedReader +1 (the parent never reads that state)
@Composable
func SkippingScreen() {
    Recompositions.track("SkippingScreen")
    let count = remember { mutableStateOf(0) }
    let other = remember { mutableStateOf(0) }
    let isolated = remember { mutableStateOf(0) }

    Column(Modifier.fillMaxSize().padding(pagePadding), spacing: 12) {
        ScreenHeader(title: "Strong skipping",
                     subtitle: "Equal parameters skip; lambdas are memoized; state reads invalidate only the reading scope.")
        FlowRow(horizontalArrangement: .spacedBy(8), verticalArrangement: .spacedBy(8)) {
            Button("count +1") { count.value += 1 }
            Button("other +1") { other.value += 1 }
            Button("isolated +1") { isolated.value += 1 }
        }
        Text("parent read: count=\(count.value) other=\(other.value)", size: 14, role: .mono, color: .secondaryText)
        ReadsCount(count: count.value)
        ReadsOther(value: other.value)
        StaticChild(label: "constant parameter")
        LambdaChild(onClick: { count.value += 1 })
        StateHolderReader(state: count)
        IsolatedReader(state: isolated)
    }
}

@Composable
func ReadsCount(count: Int) {
    Recompositions.track("ReadsCount")
    Card(label: "ReadsCount(count:)", value: "\(count)", color: .blue)
}

@Composable
func ReadsOther(value: Int) {
    Recompositions.track("ReadsOther")
    Card(label: "ReadsOther(value:)", value: "\(value)", color: .green)
}

@Composable
func StaticChild(label: String) {
    Recompositions.track("StaticChild")
    Card(label: "StaticChild — should skip", value: label, color: .secondaryText)
}

@Composable
func LambdaChild(onClick: @escaping () -> Void) {
    Recompositions.track("LambdaChild")
    Row(Modifier.fillMaxWidth().background(.card, cornerRadius: 12).padding(14), spacing: 10) {
        Text("LambdaChild — skips; its button still calls the latest closure", modifier: Modifier.weight(1), size: 16)
        Button("count +1", onClick: onClick)
    }
}

/// Receives the MutableState object (same instance every time → skippable) and reads it itself.
@Composable
func StateHolderReader(state: MutableState<Int>) {
    Recompositions.track("StateHolderReader")
    Card(label: "StateHolderReader(state:) reads count", value: "\(state.value)", color: .blue)
}

@Composable
func IsolatedReader(state: MutableState<Int>) {
    Recompositions.track("IsolatedReader")
    Card(label: "IsolatedReader — only this scope recomposes", value: "\(state.value)", color: Color(0.9, 0.5, 0.2))
}
