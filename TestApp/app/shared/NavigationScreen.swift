import ComposeFoundation
import MetalCompose
import MetalComposeRuntime

private let cases = [["Rail", "Short bar", "Wide rail"], ["Modal rail", "Dismissible", "Permanent"]]
private let places = ["Home", "Likes", "Done", "Off"]
private func placeIcon(_ i: Int) -> ImageVector { [LabIcons.home, LabIcons.heart, LabIcons.check, LabIcons.add][i] }

/// Rails, the short bar and the drawers. Pick one above; it stays inside the frame.
@Composable
func NavigationScreen() {
    let shown = rememberSaveable { mutableStateOf("Rail") }, selected = rememberSaveable { mutableStateOf(0) }
    Column(Modifier.empty.fillMaxSize().padding(horizontal: pagePadding, vertical: 8), spacing: 4) {
        for (r, names) in cases.enumerated() {
            key(r) {
                Row(spacing: 8) {
                    for name in names {
                        key(name) { FilterChip(selected: shown.value == name, onClick: { shown.value = name }, label: { MetalCompose.Text(name) }) }
                    }
                }
            }
        }
        Box(Modifier.empty.fillMaxWidth().weight(1).border(1, MaterialThemeValues.colorScheme.outlineVariant).padding(1).clipToBounds()) {
            switch shown.value {
            case "Rail": RailCase(selected)
            case "Short bar": ShortBarCase(selected)
            case "Wide rail": WideRailCase(selected)
            case "Modal rail": ModalRailCase(selected)
            case "Dismissible": DismissibleCase(selected)
            default: PermanentCase(selected)
            }
        }
    }
}

@Composable
private func RailCase(_ selected: MutableState<Int>) {
    let labels = rememberSaveable { mutableStateOf(0) }
    Row(Modifier.empty.fillMaxSize()) {
        NavigationRail(header: { MetalCompose.FloatingActionButton(onClick: {}) { Icon(imageVector: LabIcons.add, contentDescription: "New") } }, windowInsets: .zero) {
            for i in places.indices {
                key(i) {
                    NavigationRailItem(selected: selected.value == i, onClick: { selected.value = i }, icon: { Icon(imageVector: placeIcon(i), contentDescription: places[i]) },
                                       enabled: i != 3, label: labels.value == 2 ? nil : { MetalCompose.Text(places[i]) }, alwaysShowLabel: labels.value == 0)
                }
            }
        }
        Column(Modifier.empty.padding(16), spacing: 12) {
            MetalCompose.Text("Labels: \(["always", "when selected", "none"][labels.value])")
            MetalCompose.Button(onClick: { labels.value = (labels.value + 1) % 3 }) { MetalCompose.Text("Change") }
        }
    }
}

@Composable
private func ShortItems(_ selected: MutableState<Int>, _ position: NavigationItemIconPosition) {
    for i in 0..<3 {
        key(i) {
            ShortNavigationBarItem(selected: selected.value == i, onClick: { selected.value = i }, icon: { Icon(imageVector: placeIcon(i), contentDescription: nil) },
                                   label: { MetalCompose.Text(places[i]) }, iconPosition: position)
        }
    }
}

@Composable
private func ShortBarCase(_ selected: MutableState<Int>) {
    Column(Modifier.empty.fillMaxSize(), spacing: 8) {
        MetalCompose.Text("Equal widths, icon on top", modifier: Modifier.empty.padding(8))
        ShortNavigationBar(windowInsets: .zero) { ShortItems(selected, .top) }
        MetalCompose.Text("Centred, icon on top", modifier: Modifier.empty.padding(8))
        ShortNavigationBar(windowInsets: .zero, arrangement: .centered) { ShortItems(selected, .top) }
        MetalCompose.Text("Equal widths, icon at the start", modifier: Modifier.empty.padding(8))
        ShortNavigationBar(windowInsets: .zero) { ShortItems(selected, .start) }
        MetalCompose.Text("Centred, icon at the start", modifier: Modifier.empty.padding(8))
        ShortNavigationBar(windowInsets: .zero, arrangement: .centered) { ShortItems(selected, .start) }
    }
}

@Composable
private func WideItems(_ selected: MutableState<Int>, _ expanded: Bool) {
    for i in places.indices {
        key(i) {
            WideNavigationRailItem(selected: selected.value == i, onClick: { selected.value = i }, icon: { Icon(imageVector: placeIcon(i), contentDescription: nil) },
                                   label: { MetalCompose.Text(places[i]) }, railExpanded: expanded, enabled: i != 3)
        }
    }
}

@Composable
private func WideRailCase(_ selected: MutableState<Int>) {
    let state = rememberWideNavigationRailState(), centred = rememberSaveable { mutableStateOf(false) }
    let scope = rememberCoroutineScope()
    let expanded = state.targetValue == .expanded
    Row(Modifier.empty.fillMaxSize()) {
        WideNavigationRail(state: state, header: {
            IconButton(onClick: { scope.launch { await state.toggle() } }, modifier: Modifier.empty.padding(start: 24)) {
                Icon(imageVector: LabIcons.down, contentDescription: expanded ? "Collapse rail" : "Expand rail")
            }
        }, windowInsets: .zero, arrangement: centred.value ? .center : .top) { WideItems(selected, expanded) }
        Column(Modifier.empty.padding(12), spacing: 12) {
            MetalCompose.Button(onClick: { scope.launch { await state.toggle() } }) { MetalCompose.Text(expanded ? "Collapse" : "Expand") }
            MetalCompose.Button(onClick: { scope.launch { await state.snapTo(expanded ? .collapsed : .expanded) } }) { MetalCompose.Text("Snap") }
            MetalCompose.Button(onClick: { centred.value.toggle() }) { MetalCompose.Text(centred.value ? "Items at top" : "Items centred") }
        }
    }
}

@Composable
private func ModalRailCase(_ selected: MutableState<Int>) {
    let state = rememberWideNavigationRailState(), hide = rememberSaveable { mutableStateOf(false) }
    let scope = rememberCoroutineScope()
    let expanded = state.targetValue == .expanded
    Row(Modifier.empty.fillMaxSize()) {
        ModalWideNavigationRail(state: state, hideOnCollapse: hide.value, header: {
            IconButton(onClick: { scope.launch { await state.toggle() } }, modifier: Modifier.empty.padding(start: 24)) {
                Icon(imageVector: LabIcons.down, contentDescription: expanded ? "Collapse rail" : "Expand rail")
            }
        }) { WideItems(selected, expanded) }
        Column(Modifier.empty.padding(12), spacing: 12) {
            MetalCompose.Button(onClick: { scope.launch { await state.expand() } }) { MetalCompose.Text("Open") }
            MetalCompose.Button(onClick: { hide.value.toggle() }) { MetalCompose.Text(hide.value ? "Hides when closed" : "Stays when closed") }
            MetalCompose.Text(hide.value ? "Swipe the open rail to the side to close it." : "Tap outside or go back to close it.")
        }
    }
}

@Composable
private func DrawerRows(_ selected: MutableState<Int>) {
    for i in 0..<3 {
        key(i) {
            NavigationDrawerItem(label: { MetalCompose.Text(places[i]) }, selected: selected.value == i, onClick: { selected.value = i },
                                 modifier: Modifier.empty.padding(NavigationDrawerItemDefaults.ItemPadding), icon: { Icon(imageVector: placeIcon(i), contentDescription: nil) })
        }
    }
}

@Composable
private func DismissibleCase(_ selected: MutableState<Int>) {
    let drawer = rememberDrawerState(.closed)
    let scope = rememberCoroutineScope()
    DismissibleNavigationDrawer(drawerContent: {
        DismissibleDrawerSheet(drawer, modifier: Modifier.empty.width(240), windowInsets: .zero) { DrawerRows(selected) }
    }, drawerState: drawer) {
        Column(Modifier.empty.fillMaxSize().padding(16), spacing: 12) {
            MetalCompose.Text("Swipe from left to right, or:")
            MetalCompose.Button(onClick: { scope.launch { if drawer.isOpen { await drawer.close() } else { await drawer.open() } } }) { MetalCompose.Text("Open or close") }
        }
    }
}

@Composable
private func PermanentCase(_ selected: MutableState<Int>) {
    PermanentNavigationDrawer(drawerContent: {
        PermanentDrawerSheet(modifier: Modifier.empty.width(240), windowInsets: .zero) { DrawerRows(selected) }
    }) {
        MetalCompose.Text("Always there: \(places[selected.value])", modifier: Modifier.empty.padding(12))
    }
}
