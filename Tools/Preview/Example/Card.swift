// A sample for the preview tool: `preview once Example/Card.swift --out <folder>`.
import SwiftMultiplatform
import SwiftMultiplatformCupertino
import SwiftMultiplatformMaterial3

@Composable
private func CounterCard(_ title: String) {
    let count = remember { mutableStateOf(0) }
    let made = remember { Int.random(in: 1000...9999) }
    LaunchedEffect(true) { _ in count.value += 3 }
    Column(Modifier.padding(16), verticalArrangement: .spacedBy(8)) {
        Text(title)
        Text("Count: \(count.value)")
        Text("Made with \(made)")
        Button(action: { count.value += 1 }) { Text("Add one") }
    }
}

@Preview(name: "Light", showBackground: true)
@Preview(name: "Dark", showBackground: true, uiMode: .UI_MODE_NIGHT_YES)
@Composable
private func CounterCardPreview() {
    CounterCard("Shopping list")
}

@Preview(name: "Large text", widthDp: 280, fontScale: 1.5, showBackground: true, backgroundColor: 0xFFFFF3C4)
@Composable
func CounterCardLargePreview() {
    CounterCard("A title long enough to wrap onto a second line")
}
