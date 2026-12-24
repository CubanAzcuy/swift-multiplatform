import ComposeFoundation
import MetalCompose
import MetalComposeRuntime

/// The pages' names, for a host that opens one of them directly.
public let pageNames = LabScreen.listed.map(\.rawValue)

/// The Mac test app's layout for a phone: the list of screens slides out from the left, opened by the menu button or
/// a swipe. Dark to begin with, as the Mac app: the shared screens are drawn for it.
@Composable
public func App(_ first: String = "basics") {
    let name = rememberSaveable { mutableStateOf(first) }, light = rememberSaveable { mutableStateOf(false) }
    let screen = LabScreen(rawValue: name.value) ?? .basics
    let drawer = rememberDrawerState(.closed)
    LaunchedEffect(light.value) { _ in ComposeView.current?.setDarkSystemBarIcons(light.value) }
    MaterialTheme(colorScheme: light.value ? lightColorScheme() : darkColorScheme()) {
        // The pages shared with the Mac app read these colours, not Material's.
        CompositionLocalProvider(LocalColorScheme.provides(light.value ? .light : .dark)) {
            ModalNavigationDrawer(drawerContent: { Menu(selected: screen, drawer: drawer) { name.value = $0.rawValue } }, drawerState: drawer) {
                let bar = TopAppBarDefaults.enterAlwaysScrollBehavior()
                Surface(Modifier.empty.fillMaxSize()) { Column(Modifier.empty.fillMaxSize().windowInsetsPadding(WindowInsets.safeDrawing.only(.horizontal)).windowInsetsPadding(.ime)) {
                    let whole = videoFillsWindow.value
                    if !whole { TopBar(title: screen.title, light: light, drawer: drawer, bar: bar) }
                    Box(Modifier.empty.fillMaxWidth().weight(1).clipToBounds().nestedScroll(bar.nestedScrollConnection)) {
                        key(screen.rawValue) { screen.content() }        // a new page each time: also exercises disposal
                    }
                    if !whole { FramePanel() }
                } }
            }
        }
    }
}

/// Goes away while you scroll down, comes back as you scroll up.
@Composable
func TopBar(title: String, light: MutableState<Bool>, drawer: DrawerState, bar: TopAppBarScrollBehavior) {
    let c = MaterialThemeValues.colorScheme
    LaunchedEffect(title) { _ in bar.state.heightOffset = 0; bar.state.contentOffset = 0 }        // another screen: show it again
    TopAppBar(title: { Text(title, modifier: Modifier.empty.semantics { $0.heading() }, maxLines: 1) }, navigationIcon: {
        IconButton("Open navigation menu", onClick: { Task { @MainActor in await drawer.open() } }) { d in
            for y in [6.0, 11, 16] as [CGFloat] { d.drawRect(c.onSurface, topLeft: CGPoint(x: 3, y: y), size: CGSize(width: 18, height: 2)) }
        }
    }, actions: {
        IconButton("Light or dark", onClick: { light.value.toggle() }) { d in
            d.drawCircle(c.onSurface, radius: 9, center: CGPoint(x: 12, y: 12))
            d.drawCircle(c.surface, radius: 7, center: CGPoint(x: light.value ? 12 : 15, y: light.value ? 12 : 10))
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
func Menu(selected: LabScreen, drawer: DrawerState, onSelect: @escaping (LabScreen) -> Void) {
    let c = MaterialThemeValues.colorScheme
    ModalDrawerSheet(drawer) {
        Text("Compose Lab", modifier: Modifier.empty.padding(horizontal: 28, vertical: 16), size: 14, role: .medium, color: c.onSurfaceVariant)
        LazyColumn(Modifier.empty.fillMaxWidth().weight(1)) { scope in
            scope.items(LabScreen.listed, key: { $0.rawValue }) { s in
                NavigationDrawerItem(label: { Text(s.title, size: 14, role: .medium) }, selected: s == selected, onClick: {
                    onSelect(s)
                    Task { @MainActor in await drawer.close() }
                }, modifier: Modifier.empty.padding(NavigationDrawerItemDefaults.ItemPadding))
            }
        }
    }
}
