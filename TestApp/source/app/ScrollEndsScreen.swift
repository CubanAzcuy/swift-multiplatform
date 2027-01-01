import SwiftMultiplatformFoundation
import SwiftMultiplatform
import SwiftMultiplatformMaterial3
import SwiftMultiplatformRuntime

/// What a list does at its ends: the platform's own way, or another one for this part of the app.
@Composable
func ScrollEndsScreen() {
    let style = rememberSaveable { mutableStateOf(0) }
    let factories: [(any OverscrollFactory)?] = [defaultOverscrollFactory(), IOSOverscrollFactory(), nil]
    Column(Modifier.empty.fillMaxSize()) {
        Row(Modifier.empty.padding(horizontal: pagePadding, vertical: 8), spacing: 8) {
            for (i, name) in ["Platform", "iOS bounce", "None"].enumerated() {
                FilterChip(selected: style.value == i, onClick: { style.value = i }, label: { SwiftMultiplatformMaterial3.Text(name) })
            }
        }
        CompositionLocalProvider(LocalOverscrollFactory.provides(factories[style.value])) {
            LazyRow(Modifier.empty.fillMaxWidth().height(84), contentPadding: EdgeInsets(left: pagePadding, top: 6, right: pagePadding, bottom: 6), horizontalArrangement: .spacedBy(8)) {
                $0.items(count: 12) { i in tile("\(i + 1)", Modifier.empty.size(72)) }
            }
            Row(Modifier.empty.fillMaxSize().padding(horizontal: pagePadding), spacing: 12) {
                LazyColumn(Modifier.empty.weight(1).fillMaxHeight(), verticalArrangement: .spacedBy(8)) {
                    $0.items(count: 30) { i in tile("Lazy \(i + 1)", Modifier.empty.fillMaxWidth().height(64)) }
                }
                Column(Modifier.empty.weight(1).fillMaxHeight().verticalScroll(rememberScrollState()), spacing: 8) {
                    for i in 0..<20 { tile("Scroll \(i + 1)", Modifier.empty.fillMaxWidth().height(64)) }
                }
            }
        }
    }
}

@Composable
private func tile(_ text: String, _ modifier: Modifier) {
    Box(modifier.background(MaterialThemeValues.colorScheme.surfaceContainerHigh, shape: .rounded(12)), contentAlignment: .center) { SwiftMultiplatformMaterial3.Text(text) }
}
