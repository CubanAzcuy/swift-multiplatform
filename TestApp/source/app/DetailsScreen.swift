import SwiftMultiplatformFoundation
import SwiftMultiplatform
import SwiftMultiplatformCupertino
import SwiftMultiplatformMaterial3
import SwiftMultiplatformRuntime

private let cases = [["Type", "Badges", "Surfaces"], ["Refresh", "Tooltips", "Focus"]]

/// The smaller things of material3: emphasized type, badge bounds, surfaces that select, ripples, refresh and tooltips.
@Composable
func DetailsScreen() {
    let shown = rememberSaveable { mutableStateOf("Type") }
    Column(Modifier.empty.fillMaxSize().padding(horizontal: pagePadding, vertical: 8), spacing: 4) {
        for (r, names) in cases.enumerated() {
            key(r) {
                Row(spacing: 8) {
                    for name in names {
                        key(name) { FilterChip(selected: shown.value == name, onClick: { shown.value = name }, label: { SwiftMultiplatformMaterial3.Text(name) }) }
                    }
                }
            }
        }
        Box(Modifier.empty.fillMaxWidth().weight(1)) {
            switch shown.value {
            case "Type": TypeCase()
            case "Badges": BadgesCase()
            case "Surfaces": SurfacesCase()
            case "Refresh": RefreshCase()
            case "Tooltips": TooltipsCase()
            default: FocusCase()
            }
        }
    }
}

@Composable
private func TypeCase() {
    let t = MaterialThemeValues.typography
    let styles: [(String, TextStyle, TextStyle)] = [
        ("Display large", t.displayLarge, t.displayLargeEmphasized), ("Display medium", t.displayMedium, t.displayMediumEmphasized), ("Display small", t.displaySmall, t.displaySmallEmphasized),
        ("Headline large", t.headlineLarge, t.headlineLargeEmphasized), ("Headline medium", t.headlineMedium, t.headlineMediumEmphasized), ("Headline small", t.headlineSmall, t.headlineSmallEmphasized),
        ("Title large", t.titleLarge, t.titleLargeEmphasized), ("Title medium", t.titleMedium, t.titleMediumEmphasized), ("Title small", t.titleSmall, t.titleSmallEmphasized),
        ("Body large", t.bodyLarge, t.bodyLargeEmphasized), ("Body medium", t.bodyMedium, t.bodyMediumEmphasized), ("Body small", t.bodySmall, t.bodySmallEmphasized),
        ("Label large", t.labelLarge, t.labelLargeEmphasized), ("Label medium", t.labelMedium, t.labelMediumEmphasized), ("Label small", t.labelSmall, t.labelSmallEmphasized),
    ]
    Column(Modifier.empty.fillMaxSize().verticalScroll(rememberScrollState()), spacing: 8) {
        for (name, plain, strong) in styles {
            key(name) {
                Column {
                    SwiftMultiplatformMaterial3.Text(name, style: plain)
                    SwiftMultiplatformMaterial3.Text(name, style: strong)
                }
            }
        }
    }
}

@Composable
private func BadgesCase() {
    let selected = rememberSaveable { mutableStateOf(0) }, names = ["Home", "Likes", "Done"], icons = [LabIcons.home, LabIcons.heart, LabIcons.check]
    let long = "99999+"
    Column(Modifier.empty.fillMaxSize(), spacing: 16) {
        SwiftMultiplatformMaterial3.Text("A long badge stays inside its tab or item.")
        PrimaryTabRow(selectedTabIndex: selected.value) {
            for i in 0..<3 {
                key(i) {
                    Tab(selected: selected.value == i, onClick: { selected.value = i }, text: { SwiftMultiplatformMaterial3.Text(names[i]) },
                        icon: { BadgedBox(badge: { Badge { SwiftMultiplatformMaterial3.Text(long) } }) { Icon(imageVector: icons[i], contentDescription: nil) } })
                }
            }
        }
        NavigationBar(windowInsets: .zero) {
            for i in 0..<3 {
                key(i) {
                    NavigationBarItem(selected: selected.value == i, onClick: { selected.value = i },
                                      icon: { BadgedBox(badge: { Badge { SwiftMultiplatformMaterial3.Text(long) } }) { Icon(imageVector: icons[i], contentDescription: names[i]) } },
                                      label: { SwiftMultiplatformMaterial3.Text(names[i]) })
                }
            }
        }
    }
}

@Composable
private func SurfacesCase() {
    let picked = rememberSaveable { mutableStateOf(0) }, on = rememberSaveable { mutableStateOf(false) }
    Column(Modifier.empty.fillMaxSize(), spacing: 8) {
        SwiftMultiplatformMaterial3.Text("Selectable surfaces")
        for i in 0..<2 {
            key(i) {
                Surface(selected: picked.value == i, onClick: { picked.value = i }, modifier: Modifier.empty.fillMaxWidth(), shape: .rounded(12),
                        color: picked.value == i ? MaterialThemeValues.colorScheme.secondaryContainer : MaterialThemeValues.colorScheme.surfaceContainer) {
                    SwiftMultiplatformMaterial3.Text("Choice \(i + 1)", modifier: Modifier.empty.padding(16))
                }
            }
        }
        SwiftMultiplatformMaterial3.Text("Toggleable surface")
        Surface(checked: on.value, onCheckedChange: { on.value = $0 }, modifier: Modifier.empty.fillMaxWidth(), shape: .rounded(12),
                color: on.value ? MaterialThemeValues.colorScheme.primaryContainer : MaterialThemeValues.colorScheme.surfaceContainer) {
            SwiftMultiplatformMaterial3.Text(on.value ? "On" : "Off", modifier: Modifier.empty.padding(16))
        }
        SwiftMultiplatformMaterial3.Text("Drawer rows ripple")
        for i in 0..<2 {
            key(i + 10) {
                NavigationDrawerItem(label: { SwiftMultiplatformMaterial3.Text("Row \(i + 1)") }, selected: picked.value == i, onClick: { picked.value = i },
                                     icon: { Icon(imageVector: LabIcons.heart, contentDescription: nil) })
            }
        }
    }
}

@Composable
private func RefreshCase() {
    let refreshing = remember { mutableStateOf(false) }, state = rememberPullToRefreshState(), scope = rememberCoroutineScope()
    let refresh = {
        refreshing.value = true
        _ = scope.launch {
            try? await Task.sleep(nanoseconds: 3_000_000_000)
            refreshing.value = false
        }
    }
    PullToRefreshBox(isRefreshing: refreshing.value, onRefresh: refresh, Modifier.empty.fillMaxSize(), state: state, contentAlignment: .topCenter, indicator: { state, isRefreshing in
        PullToRefreshDefaults.LoadingIndicator(state, isRefreshing: isRefreshing)
    }) {
        LazyColumn(Modifier.empty.fillMaxSize()) { l in
            #if os(Linux)
            // A mouse drag doesn't scroll on a desktop, so it can't pull either.
            l.item { SwiftMultiplatformMaterial3.TextButton(onClick: refresh) { SwiftMultiplatformMaterial3.Text("Refresh") } }
            #endif
            l.items(count: 40) { i in SwiftMultiplatformMaterial3.Text("Pull down, row \(i + 1)", modifier: Modifier.empty.fillMaxWidth().padding(vertical: 12)) }
        }
    }
}

@Composable
private func TooltipsCase() {
    let host = remember { SnackbarHostState() }, scope = rememberCoroutineScope()
    Column(Modifier.empty.fillMaxSize(), spacing: 16) {
        SwiftMultiplatformMaterial3.Text("Hold the dismiss button or the overflow button.")
        SwiftMultiplatformMaterial3.Button(onClick: { _ = scope.launch { _ = await host.showSnackbar("Saved", withDismissAction: true, duration: .indefinite) } }) { SwiftMultiplatformMaterial3.Text("Show snackbar") }
        ButtonGroup(overflowIndicator: { ButtonGroupDefaults.OverflowIndicator($0) }) { s in
            for i in 1...8 {
                s.clickableItem(onClick: {}, label: "Button \(i)")
            }
        }
        Spacer(Modifier.empty.weight(1))
        SnackbarHost(host)
    }
}

@Composable
private func FocusCase() {
    let source = remember { MutableInteractionSource() }, requester = remember { FocusRequester() }
    Column(Modifier.empty.fillMaxSize(), spacing: 16) {
        SwiftMultiplatformMaterial3.Text("Keyboard focus shows the ripple's state layer.")
        Surface(Modifier.empty.fillMaxWidth().focusRequester(requester).focusable(interactionSource: source).indication(source, ripple()), shape: .rounded(12),
                color: MaterialThemeValues.colorScheme.surfaceContainer) {
            SwiftMultiplatformMaterial3.Text("Focusable", modifier: Modifier.empty.padding(16))
        }
        SwiftMultiplatformMaterial3.Button(onClick: { requester.requestFocus() }) { SwiftMultiplatformMaterial3.Text("Focus it") }
    }
}
