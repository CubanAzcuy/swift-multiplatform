import SwiftMultiplatformFoundation
import SwiftMultiplatform
import SwiftMultiplatformCupertino
import SwiftMultiplatformMaterial3
import SwiftMultiplatformRuntime

private let drawerCases = ["Modal", "Dismissible"]

/// Predictive back: the page's own handler as numbers and a moving card, then the components that follow the swipe.
/// Swipe from either edge, hold, then let go or finish.
@Composable
func BackScreen() {
    let drawer = rememberDrawerState(.closed), pushed = rememberDrawerState(.closed), rail = rememberWideNavigationRailState()
    let search = rememberSearchBarState(), contained = rememberContainedSearchBarState(), text = rememberTextFieldState()
    let sheet = remember { mutableStateOf(false) }, old = remember { mutableStateOf(false) }, query = rememberTextFieldState()
    let scope = rememberCoroutineScope()
    ModalNavigationDrawer(drawerContent: {
        ModalDrawerSheet(drawer) { DrawerRows("Modal drawer") { _ = scope.launch { await drawer.close() } } }
    }, drawerState: drawer, gesturesEnabled: drawer.isOpen) {
        Box(Modifier.empty.fillMaxSize()) {
            DismissibleNavigationDrawer(drawerContent: {
                DismissibleDrawerSheet(pushed) { DrawerRows("Dismissible drawer") { _ = scope.launch { await pushed.close() } } }
            }, drawerState: pushed, gesturesEnabled: pushed.isOpen) {
                Column(Modifier.empty.fillMaxSize().verticalScroll(rememberScrollState()).padding(16), spacing: 12) {
                    // First, so that whatever opens below takes Back before the page does.
                    PageHandler()
                    SwiftMultiplatform.Button(onClick: { sheet.value = true }) { SwiftMultiplatform.Text("Open sheet") }
                    Row(spacing: 8) {
                        for i in 0..<drawerCases.count {
                            SwiftMultiplatform.Button(onClick: { _ = scope.launch { await (i == 0 ? drawer : pushed).open() } }) { SwiftMultiplatform.Text("\(drawerCases[i]) drawer") }
                        }
                    }
                    SwiftMultiplatform.Button(onClick: { _ = scope.launch { await rail.expand() } }) { SwiftMultiplatform.Text("Open rail") }
                    let field = { SearchBarDefaults.InputField(textFieldState: text, searchBarState: search, onSearch: { _ in }, placeholder: { SwiftMultiplatform.Text("Full screen") }) }
                    SearchBar(state: search, inputField: field)
                    ExpandedFullScreenSearchBar(state: search, inputField: field) { Results() }
                    let inner = { SearchBarDefaults.InputField(textFieldState: text, searchBarState: contained, onSearch: { _ in }, placeholder: { SwiftMultiplatform.Text("Full screen, contained") }) }
                    SearchBar(state: contained, inputField: inner)
                    ExpandedFullScreenContainedSearchBar(state: contained, inputField: inner) { Results() }
                    SwiftMultiplatform.Text("The old SearchBar with expanded:")
                    Box(Modifier.empty.fillMaxWidth().height(360), contentAlignment: .topCenter) {
                        SearchBar(inputField: {
                            SearchBarDefaults.InputField(state: query, onSearch: { _ in old.value = false }, expanded: old.value, onExpandedChange: { old.value = $0 }, placeholder: { SwiftMultiplatform.Text("Old search bar") })
                        }, expanded: old.value, onExpandedChange: { old.value = $0 }) { Results() }
                    }
                }
            }
            ModalWideNavigationRail(state: rail, hideOnCollapse: true) {
                for i in 0..<3 {
                    key(i) {
                        WideNavigationRailItem(selected: i == 0, onClick: { _ = scope.launch { await rail.collapse() } },
                                               icon: { Icon(imageVector: LabIcons.home, contentDescription: nil) }, label: { SwiftMultiplatform.Text("Place \(i)") }, railExpanded: true)
                    }
                }
            }
        }
    }
    if sheet.value {
        ModalBottomSheet(onDismissRequest: { sheet.value = false }) {
            Column(Modifier.empty.fillMaxWidth().padding(24), spacing: 12) {
                SwiftMultiplatform.Text("Swipe back: the sheet shrinks towards the bottom.")
                for i in 0..<8 { key(i) { SwiftMultiplatform.Text("Row \(i)") } }
            }
        }
    }
}

@Composable
private func PageHandler() {
    let on = rememberSaveable { mutableStateOf(true) }
    let progress = remember { mutableStateOf(Float(0)) }, edge = remember { mutableStateOf("none") }, last = remember { mutableStateOf("waiting") }
    let done = remember { mutableStateOf(0) }, cancelled = remember { mutableStateOf(0) }
    PredictiveBackHandler(enabled: on.value) { events in
        last.value = "started"
        for await event in events {
            progress.value = event.progress
            edge.value = event.swipeEdge == BackEventCompat.EDGE_LEFT ? "left" : event.swipeEdge == BackEventCompat.EDGE_RIGHT ? "right" : "none"
        }
        if Task.isCancelled { cancelled.value += 1; last.value = "cancelled" } else { done.value += 1; last.value = "done" }
        progress.value = 0
    }
    Row(spacing: 12) {
        Switch(checked: on.value, onCheckedChange: { on.value = $0 })
        SwiftMultiplatform.Text("This page catches Back")
    }
    #if os(Linux)
    SwiftMultiplatform.Text("On Linux Escape is Back. There is no swipe, so no progress.")
    #endif
    SwiftMultiplatform.Text("progress \(Int((progress.value * 100).rounded()))  edge \(edge.value)")
    SwiftMultiplatform.Text("\(last.value)  done \(done.value)  cancelled \(cancelled.value)")
    Box(Modifier.empty.width(200).height(80).graphicsLayer { g in g.translationX = CGFloat(progress.value) * (edge.value == "right" ? -120 : 120) }
        .background(MaterialThemeValues.colorScheme.primaryContainer, shape: .rounded(16))) {}
}

@Composable
private func DrawerRows(_ title: String, _ close: @escaping () -> Void) {
    Column(Modifier.empty.padding(horizontal: 12), spacing: 4) {
        SwiftMultiplatform.Text(title, modifier: Modifier.empty.padding(16))
        for i in 0..<4 { key(i) { NavigationDrawerItem(label: { SwiftMultiplatform.Text("Item \(i)") }, selected: i == 0, onClick: close) } }
    }
}

@Composable
private func Results() {
    Column(Modifier.empty.fillMaxWidth().padding(16), spacing: 12) {
        for i in 0..<6 { key(i) { SwiftMultiplatform.Text("Result \(i)") } }
    }
}
