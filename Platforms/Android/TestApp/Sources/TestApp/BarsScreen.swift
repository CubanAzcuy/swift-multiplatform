import ComposeFoundation
import MetalCompose
import MetalComposeRuntime

/// Material's frame for a screen: a navigation bar, a floating button that folds up while scrolling down, icon buttons and a dialog.
@Composable
func BarsScreen() {
    let place = rememberSaveable { mutableStateOf(0) }, shown = rememberSaveable { mutableStateOf(true) }, asking = remember { mutableStateOf(false) }, liked = remember { mutableStateOf(false) }
    let labels = rememberSaveable { mutableStateOf(true) }, list = rememberLazyListState()
    let expanded = remember { derivedStateOf { list.firstVisibleItemIndex == 0 } }
    let places = [("Home", LabIcons.home), ("Liked", LabIcons.heart), ("New", LabIcons.add)]
    Scaffold(bottomBar: {
        NavigationBar(windowInsets: .zero) {
            for i in places.indices {
                NavigationBarItem(selected: place.value == i, onClick: { place.value = i }, icon: { Icon(imageVector: places[i].1, contentDescription: nil) }, label: { MetalCompose.Text(places[i].0) }, alwaysShowLabel: labels.value)
            }
        }
    }, floatingActionButton: {
        ExtendedFloatingActionButton(text: { MetalCompose.Text("Ask") }, icon: { Icon(imageVector: LabIcons.add, contentDescription: "Ask") }, onClick: { asking.value = true },
                                     modifier: Modifier.empty.animateFloatingActionButton(visible: shown.value, alignment: .bottomEnd), expanded: expanded.value)
    }, contentWindowInsets: .zero) { padding in
        LazyColumn(Modifier.empty.fillMaxSize(), state: list, contentPadding: EdgeInsets(left: pagePadding, top: 8, right: pagePadding, bottom: padding.bottom + 88)) { l in
            l.item { SwitchRow("Floating button", shown) }
            l.item { SwitchRow("Always show the labels", labels) }
            l.item {
                Row {
                    IconToggleButton(checked: liked.value, onCheckedChange: { liked.value = $0 }) { Icon(imageVector: LabIcons.heart, contentDescription: "Like") }
                    FilledIconButton(onClick: {}, shapes: IconButtonDefaults.shapes()) { Icon(imageVector: LabIcons.add, contentDescription: "Add") }
                    FilledTonalIconToggleButton(checked: liked.value, onCheckedChange: { liked.value = $0 }, shapes: IconButtonDefaults.toggleableShapes(checkedShape: IconButtonDefaults.smallSquareShape)) { Icon(imageVector: LabIcons.heart, contentDescription: "Like") }
                    OutlinedIconButton(onClick: {}, shapes: IconButtonDefaults.shapes()) { Icon(imageVector: LabIcons.home, contentDescription: "Home") }
                }
            }
            l.items(count: 40) { i in Text("\(places[place.value].0), row \(i + 1)", modifier: Modifier.empty.fillMaxWidth().padding(vertical: 12)) }
        }
    }
    if asking.value {
        AlertDialog(onDismissRequest: { asking.value = false }, confirmButton: { TextButton(onClick: { liked.value = true; asking.value = false }) { MetalCompose.Text("Like it") } },
                    dismissButton: { TextButton(onClick: { asking.value = false }) { MetalCompose.Text("Not now") } }, icon: { Icon(imageVector: LabIcons.heart, contentDescription: nil) },
                    title: { MetalCompose.Text("Like this page?") }, text: { MetalCompose.Text("The hearts at the top turn on. Back and a tap outside close this too.") })
    }
}

/// Icons for the screens, from Material's own drawings.
enum LabIcons {
    static let heart = icon("M12 21.35l-1.45-1.32C5.4 15.36 2 12.28 2 8.5 2 5.42 4.42 3 7.5 3c1.74 0 3.41.81 4.5 2.09C13.09 3.81 14.76 3 16.5 3 19.58 3 22 5.42 22 8.5c0 3.78-3.4 6.86-8.55 11.54L12 21.35z")
    static let home = icon("M10 20v-6h4v6h5v-8h3L12 3 2 12h3v8z")
    static let add = icon("M19 13h-6v6h-2v-6H5v-2h6V5h2v6h6v2z")
    static let check = icon("M9 16.17L4.83 12l-1.42 1.41L9 19 21 7l-1.41-1.41z")
    static let down = icon("M7.41 8.59L12 13.17l4.59-4.58L18 10l-6 6-6-6z")
    private static func icon(_ d: String) -> ImageVector { ImageVector.Builder(defaultWidth: 24, defaultHeight: 24, viewportWidth: 24, viewportHeight: 24).addPath(addPathNodes(d), fill: SolidColor(.black)).build() }
}
