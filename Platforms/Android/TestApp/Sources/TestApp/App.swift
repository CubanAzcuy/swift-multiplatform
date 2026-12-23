import ComposeFoundation
import MetalCompose
import MetalComposeRuntime

/// Android calls this when the app starts.
@_cdecl("compose_main")
public func composeMain() {
    ComposeApp.setContent { App() }
}

/// The Mac test app's layout for a phone: the list of screens slides out from the left, opened by the menu button or
/// a swipe. Dark to begin with, as the Mac app: the shared screens are drawn for it.
@Composable
func App() {
    let name = rememberSaveable { mutableStateOf(LabScreen.basics.rawValue) }, light = rememberSaveable { mutableStateOf(false) }
    let screen = LabScreen(rawValue: name.value) ?? .basics
    let drawer = rememberDrawerState(.closed)
    MaterialTheme(colorScheme: light.value ? lightColorScheme() : darkColorScheme()) {
        let c = MaterialThemeValues.colorScheme
        ModalNavigationDrawer(drawerContent: { Menu(selected: screen, drawer: drawer) { name.value = $0.rawValue } }, drawerState: drawer) {
            Column(Modifier.empty.fillMaxSize().background(c.surface).safeDrawingPadding()) {
                TopBar(title: screen.title, light: light, drawer: drawer)
                Box(Modifier.empty.fillMaxWidth().weight(1).clipToBounds()) {
                    key(screen.rawValue) { screen.content() }        // a new page each time: also exercises disposal
                }
            }
        }
    }
}

@Composable
func TopBar(title: String, light: MutableState<Bool>, drawer: DrawerState) {
    let c = MaterialThemeValues.colorScheme
    Row(Modifier.empty.fillMaxWidth().height(64).padding(horizontal: 4), verticalAlignment: .center) {
        IconButton("Open navigation menu", onClick: { Task { @MainActor in await drawer.open() } }) { d in
            for y in [6.0, 11, 16] as [CGFloat] { d.drawRect(c.onSurface, topLeft: CGPoint(x: 3, y: y), size: CGSize(width: 18, height: 2)) }
        }
        Text(title, modifier: Modifier.empty.padding(horizontal: 4).weight(1).semantics { $0.heading() }, size: 22, color: c.onSurface, maxLines: 1)
        IconButton("Light or dark", onClick: { light.value.toggle() }) { d in
            d.drawCircle(c.onSurface, radius: 9, center: CGPoint(x: 12, y: 12))
            d.drawCircle(c.surface, radius: 7, center: CGPoint(x: light.value ? 12 : 15, y: light.value ? 12 : 10))
        }
    }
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
            scope.items(LabScreen.allCases, key: { $0.rawValue }) { s in
                NavigationDrawerItem(label: { Text(s.title, size: 14, role: .medium) }, selected: s == selected, onClick: {
                    onSelect(s)
                    Task { @MainActor in await drawer.close() }
                }, modifier: Modifier.empty.padding(NavigationDrawerItemDefaults.ItemPadding))
            }
        }
    }
}
