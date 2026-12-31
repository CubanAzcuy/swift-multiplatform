import SwiftMultiplatformFoundation
import SwiftMultiplatform
import SwiftMultiplatformCupertino
import SwiftMultiplatformMaterial3
import SwiftMultiplatformRuntime

/// The pages' names, for a host that opens one of them directly.
public let pageNames = LabScreen.listed.map(\.rawValue)

/// The Mac test app's layout: the list of screens beside the page. In a window wide enough it is always there; in a narrower
/// one it slides out from the left, opened by the menu button or a swipe. Light or dark as the system is, until the button
/// says otherwise.
@Composable
public func App(_ first: String = "basics") {
    let name = rememberSaveable { mutableStateOf(first) }, light = rememberSaveable { mutableStateOf(false) }
    let screen = LabScreen(rawValue: name.value) ?? .basics
    let drawer = rememberDrawerState(.closed)
    let chosen = rememberSaveable { mutableStateOf(false) }
    let isLight = chosen.value ? light.value : !isSystemInDarkTheme()
    let toggle = { light.value = !isLight; chosen.value = true }
    // Material's standard drawer beside the page where there is room, else the modal one: a rail holds only a handful of places.
    let window = currentWindowAdaptiveInfoV2().windowSizeClass
    let expanded = window.isWidthAtLeastBreakpoint(WindowSizeClass.WIDTH_DP_EXPANDED_LOWER_BOUND)
#if os(Android)
    // Touch: from the expanded width. A phone on its side is wide but low, and keeps the modal drawer.
    let permanent = expanded && window.isHeightAtLeastBreakpoint(WindowSizeClass.HEIGHT_DP_MEDIUM_LOWER_BOUND)
#else
    // A desktop window: the list stays from the medium width, at any height, and is narrower until the window is expanded.
    let permanent = window.isWidthAtLeastBreakpoint(WindowSizeClass.WIDTH_DP_MEDIUM_LOWER_BOUND)
#endif
    // The page and the list move from one layout to the other with all they remember.
    let pageContent = remember { movableContentOf { (content: () -> Void) in content() } }
    let menuContent = remember { movableContentOf { (content: () -> Void) in content() } }
    LaunchedEffect(isLight) { _ in ComposeView.current?.setDarkSystemBarIcons(isLight) }
    LaunchedEffect(permanent) { _ in if permanent { drawer.snapTo(.closed) } }
    MaterialTheme(colorScheme: isLight ? lightColorScheme() : darkColorScheme()) {
        // The pages shared with the Mac app read these colours, not Material's.
        CompositionLocalProvider(LocalColorScheme.provides(isLight ? .light : .dark)) {
            let menu = { menuContent { Menu(selected: screen, drawer: permanent ? nil : drawer) { name.value = $0.rawValue } } }
            let page = { pageContent { Page(screen: screen, toggle: toggle, drawer: permanent ? nil : drawer) } }
            if permanent {
                PermanentNavigationDrawer(drawerContent: { PermanentDrawerSheet(modifier: Modifier.empty.width(expanded ? 280 : 220)) { menu() } }) {
                    // The drawer has taken the window's left edge.
                    Box(Modifier.empty.consumeWindowInsets(DrawerDefaults.windowInsets)) { page() }
                }
            } else {
                ModalNavigationDrawer(drawerContent: { ModalDrawerSheet(drawer) { menu() } }, drawerState: drawer) { page() }
            }
        }
    }
}

/// The bar, the page and the frame panel. `drawer` is nil when the list is always there.
@Composable
private func Page(screen: LabScreen, toggle: @escaping () -> Void, drawer: DrawerState?) {
    // Pages with something that scrolls inside them keep their bar: one that hides with every scroll takes a part of a wheel's or an
    // Android list's, its last step to a number too, and moves the list away under the finger. As in Compose.
    let bar = TopAppBarDefaults.enterAlwaysScrollBehavior(canScroll: { screen != .pickers && screen != .nativeviews })
    Surface(Modifier.empty.fillMaxSize()) { Column(Modifier.empty.fillMaxSize().windowInsetsPadding(WindowInsets.safeDrawing.only(.horizontal)).windowInsetsPadding(.ime)) {
        let whole = videoFillsWindow.value
        if !whole { TopBar(title: screen.title, toggle: toggle, drawer: drawer, bar: bar) }
        Box(Modifier.empty.fillMaxWidth().weight(1).clipToBounds().nestedScroll(bar.nestedScrollConnection)) {
            key(screen.rawValue) { screen.content() }        // a new page each time: also exercises disposal
        }
        if !whole { FramePanel() }
    } }
}

/// Goes away while you scroll down, comes back as you scroll up.
@Composable
func TopBar(title: String, toggle: @escaping () -> Void, drawer: DrawerState?, bar: TopAppBarScrollBehavior) {
    let c = MaterialThemeValues.colorScheme, light = !LocalColorScheme.current.isDark
    LaunchedEffect(title) { _ in bar.state.heightOffset = 0; bar.state.contentOffset = 0 }        // another screen: show it again
    TopAppBar(title: { Text(title, modifier: Modifier.empty.semantics { $0.heading() }, maxLines: 1) }, navigationIcon: {
        if let drawer {
            IconButton("Open navigation menu", onClick: { Task { @MainActor in await drawer.open() } }) { d in
                for y in [6.0, 11, 16] as [CGFloat] { d.drawRect(c.onSurface, topLeft: CGPoint(x: 3, y: y), size: CGSize(width: 18, height: 2)) }
            }
        }
    }, actions: {
        IconButton("Light or dark", onClick: toggle) { d in
            d.drawCircle(c.onSurface, radius: 9, center: CGPoint(x: 12, y: 12))
            d.drawCircle(c.surface, radius: 7, center: CGPoint(x: light ? 12 : 15, y: light ? 12 : 10))
        }
    }, scrollBehavior: bar)
}

@Composable
func IconButton(_ label: String, onClick: @escaping () -> Void, draw: @escaping (DrawScope) -> Void) {
    Box(Modifier.empty.size(48).clip(.circle).clickable(role: .button, onClick).semantics { $0.contentDescription = label }, contentAlignment: .center) {
        Canvas(Modifier.empty.size(24), onDraw: draw)
    }
}

@Composable
func Menu(selected: LabScreen, drawer: DrawerState?, onSelect: @escaping (LabScreen) -> Void) {
    let c = MaterialThemeValues.colorScheme
    Column {
        Text("Compose Lab", modifier: Modifier.empty.padding(horizontal: 28, vertical: 16), size: 14, role: .medium, color: c.onSurfaceVariant)
        LazyColumn(Modifier.empty.fillMaxWidth().weight(1)) { scope in
            scope.items(LabScreen.listed, key: { $0.rawValue }) { s in
                NavigationDrawerItem(label: { Text(s.title, size: 14, role: .medium) }, selected: s == selected, onClick: {
                    onSelect(s)
                    if let drawer { Task { @MainActor in await drawer.close() } }
                }, modifier: Modifier.empty.padding(NavigationDrawerItemDefaults.ItemPadding))
            }
        }
    }
}
