import SwiftMultiplatformFoundation
import SwiftMultiplatform
import SwiftMultiplatformCupertino
import SwiftMultiplatformMaterial3
import SwiftMultiplatformRuntime

/// Every kind of app bar over the same list: scroll it to see the bar fold up and change its colour.
@Composable
func AppBarsScreen() {
    let kinds = ["Small", "Subtitle", "Centred", "Medium", "Medium flexible", "Large", "Large flexible"]
    let kind = rememberSaveable { mutableStateOf(3) }, fixed = rememberSaveable { mutableStateOf(false) }, flexible = rememberSaveable { mutableStateOf(false) }
    key(kind.value) {
        let state = rememberTopAppBarState(), folding = TopAppBarDefaults.exitUntilCollapsedScrollBehavior(state), leaving = TopAppBarDefaults.enterAlwaysScrollBehavior(state)
        let pinned = TopAppBarDefaults.pinnedScrollBehavior(state), bottom = BottomAppBarDefaults.exitAlwaysScrollBehavior()
        let top = fixed.value ? pinned : kind.value < 3 ? leaving : folding
        Scaffold(modifier: Modifier.empty.nestedScroll(top.nestedScrollConnection).nestedScroll(bottom.nestedScrollConnection), topBar: { AppBarSample(kind: kind.value, name: kinds[kind.value], behavior: top) }, bottomBar: {
            if flexible.value {
                FlexibleBottomAppBar(windowInsets: .zero, scrollBehavior: bottom) { BarIcons() }
            } else {
                BottomAppBar(actions: { BarIcons() }, floatingActionButton: {
                    SwiftMultiplatformMaterial3.FloatingActionButton(onClick: {}, containerColor: BottomAppBarDefaults.bottomAppBarFabColor, elevation: FloatingActionButtonDefaults.bottomAppBarFabElevation()) { Icon(imageVector: LabIcons.add, contentDescription: "Add") }
                }, windowInsets: .zero, scrollBehavior: bottom)
            }
        }, contentWindowInsets: .zero) { padding in
            LazyColumn(Modifier.empty.fillMaxSize(), contentPadding: EdgeInsets(left: pagePadding, top: padding.top + 8, right: pagePadding, bottom: padding.bottom + 8)) { l in
                l.items(count: kinds.count) { i in
                    Row(Modifier.empty.fillMaxWidth().clickable { kind.value = i }, verticalAlignment: .center) {
                        SwiftMultiplatformMaterial3.RadioButton(selected: kind.value == i, onClick: { kind.value = i })
                        SwiftMultiplatformMaterial3.Text(kinds[i])
                    }
                }
                l.item { SwitchRow("Top bar stays", fixed) }
                l.item { SwitchRow("Flexible bottom bar", flexible) }
                l.items(count: 40) { i in SwiftMultiplatformMaterial3.Text("Row \(i + 1)", modifier: Modifier.empty.fillMaxWidth().padding(vertical: 12)) }
            }
        }
    }
}

@Composable
private func BarIcons() {
    IconButton(onClick: {}) { Icon(imageVector: LabIcons.home, contentDescription: "Home") }
    IconButton(onClick: {}) { Icon(imageVector: LabIcons.heart, contentDescription: "Like") }
    IconButton(onClick: {}) { Icon(imageVector: LabIcons.check, contentDescription: "Done") }
}

@Composable
private func AppBarSample(kind: Int, name: String, behavior: TopAppBarScrollBehavior) {
    let liked = remember { mutableStateOf(false) }
    let title: () -> Void = { SwiftMultiplatformMaterial3.Text(name, maxLines: 1) }, under: () -> Void = { SwiftMultiplatformMaterial3.Text("With a line below", maxLines: 1) }
    let icon: () -> Void = { IconButton(onClick: {}) { Icon(imageVector: LabIcons.home, contentDescription: "Home") } }
    // Four items with room for two: the others are in the menu.
    let actions: () -> Void = {
        AppBarRow(maxItemCount: 3) { r in
            r.toggleableItem(checked: liked.value, onCheckedChange: { liked.value = $0 }, icon: { Icon(imageVector: LabIcons.heart, contentDescription: nil) }, label: "Like")
            r.clickableItem(onClick: {}, icon: { Icon(imageVector: LabIcons.add, contentDescription: nil) }, label: "Add")
            r.clickableItem(onClick: {}, icon: { Icon(imageVector: LabIcons.check, contentDescription: nil) }, label: "Done")
            r.clickableItem(onClick: {}, icon: { Icon(imageVector: LabIcons.home, contentDescription: nil) }, label: "Go home")
        }
    }
    switch kind {
    case 0: TopAppBar(title: title, navigationIcon: icon, actions: actions, windowInsets: .zero, scrollBehavior: behavior)
    case 1: TopAppBar(title: title, subtitle: under, navigationIcon: icon, actions: actions, windowInsets: .zero, scrollBehavior: behavior)
    case 2: CenterAlignedTopAppBar(title: title, navigationIcon: icon, actions: actions, windowInsets: .zero, scrollBehavior: behavior)
    case 3: MediumTopAppBar(title: title, navigationIcon: icon, actions: actions, windowInsets: .zero, scrollBehavior: behavior)
    case 4: MediumFlexibleTopAppBar(title: title, subtitle: under, navigationIcon: icon, actions: actions, windowInsets: .zero, scrollBehavior: behavior)
    case 5: LargeTopAppBar(title: title, navigationIcon: icon, actions: actions, windowInsets: .zero, scrollBehavior: behavior)
    default: LargeFlexibleTopAppBar(title: title, subtitle: under, navigationIcon: icon, actions: actions, titleHorizontalAlignment: .center, windowInsets: .zero, scrollBehavior: behavior)
    }
}
