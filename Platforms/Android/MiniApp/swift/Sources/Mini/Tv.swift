import SwiftMultiplatformTvMaterial
import SwiftMultiplatformCupertino
import SwiftMultiplatformRuntime
import SwiftMultiplatformFoundation
import Android

/// A television's home page: tabs, and rows of cards that grow and glow with the focus. Remote.kt presses the keys. Tv.kt is the same page in
/// Jetpack Compose with androidx.tv:tv-material.
private let shelves = Array(0..<40), films = Array(0..<30), sections = ["Home", "Films", "Series", "Live", "Sport", "Library"]

@Composable
func TvPage() {
    MaterialTheme(colorScheme: darkColorScheme()) {
        Surface(Modifier.empty.fillMaxSize(), shape: .rectangle) {
            Column {
                Sections()
                LazyColumn(Modifier.empty.fillMaxSize(), spacing: 20, contentPadding: EdgeInsets(vertical: 16)) { scope in
                    scope.items(shelves, key: { $0 }) { Shelf($0) }
                }
            }
        }
    }
}

@Composable
private func Sections() {
    let selected = remember { mutableStateOf(0) }, first = remember { FocusRequester() }
    TabRow(selectedTabIndex: selected.value, modifier: Modifier.empty.padding(horizontal: 32, vertical: 16)) { row in
        for (i, name) in sections.enumerated() {
            key(i) {
                row.Tab(selected: i == selected.value, onFocus: { selected.value = i; __android_log_write(4, "TVFOCUS", name) }, modifier: i == 0 ? Modifier.empty.focusRequester(first) : .empty) {
                    Text(name, modifier: Modifier.empty.padding(horizontal: 16, vertical: 6), style: MaterialThemeValues.typography.labelLarge)
                }
            }
        }
    }
    LaunchedEffect(0) { _ in _ = first.requestFocus() }
}

@Composable
private func Shelf(_ shelf: Int) {
    Column(spacing: 8) {
        Text("Shelf \(shelf)", modifier: Modifier.empty.padding(horizontal: 32), style: MaterialThemeValues.typography.titleLarge)
        LazyRow(Modifier.empty.fillMaxWidth(), contentPadding: EdgeInsets(horizontal: 32, vertical: 12), horizontalArrangement: .spacedBy(20)) { scope in
            scope.items(films, key: { $0 }) { Film(shelf, $0) }
        }
    }
}

@Composable
private func Film(_ shelf: Int, _ film: Int) {
    let colors = gradients[(shelf + film) % 4]
    rowBodies += 1
    StandardCardContainer(imageCard: { source in
        Card(onClick: {}, modifier: Modifier.empty.onFocusChanged { if $0.isFocused { __android_log_write(4, "TVFOCUS", "shelf \(shelf) film \(film)") } }, glow: CardDefaults.glow(focusedGlow: Glow(elevationColor: colors[0], elevation: 12)), interactionSource: source) {
            Box(Modifier.empty.size(160, 90).background(.linearGradient(colors)))
        }
    }, title: { Text("Film \(film)", modifier: Modifier.empty.padding(top: 8), maxLines: 1) },
       modifier: Modifier.empty.width(160), subtitle: { Text("\(1980 + film) · \(80 + shelf + film) min", maxLines: 1) })
}
