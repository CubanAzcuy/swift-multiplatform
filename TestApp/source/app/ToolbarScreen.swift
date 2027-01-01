import SwiftMultiplatformFoundation
import SwiftMultiplatform
import SwiftMultiplatformCupertino
import SwiftMultiplatformMaterial3
import SwiftMultiplatformRuntime

/// Material 3 Expressive's floating toolbars over a list: scrolling collapses one and moves the other away.
@Composable
func ToolbarScreen() {
    let kind = rememberSaveable { mutableStateOf(0) }, expanded = rememberSaveable { mutableStateOf(true) }, vibrant = rememberSaveable { mutableStateOf(false) }
    let away = FloatingToolbarDefaults.exitAlwaysScrollBehavior(exitDirection: .bottom)
    let colors = vibrant.value ? FloatingToolbarDefaults.vibrantFloatingToolbarColors() : FloatingToolbarDefaults.standardFloatingToolbarColors()
    let actions: () -> Void = {
        for (i, icon) in [LabIcons.home, LabIcons.heart, LabIcons.add].enumerated() {
            key(i) { IconButton(onClick: { vibrant.value.toggle() }) { Icon(imageVector: icon, contentDescription: ["Home", "Like", "Add"][i]) } }
        }
    }
    let fab: () -> Void = {
        let click = { expanded.value.toggle() }, icon = { Icon(imageVector: LabIcons.heart, contentDescription: "Expand or collapse") }
        if vibrant.value { FloatingToolbarDefaults.VibrantFloatingActionButton(onClick: click, content: icon) } else { FloatingToolbarDefaults.StandardFloatingActionButton(onClick: click, content: icon) }
    }
    Column(Modifier.empty.fillMaxSize()) {
        PrimaryScrollableTabRow(selectedTabIndex: kind.value) {
            for (i, name) in ["Expands", "With button", "Leaves", "Upright"].enumerated() {
                key(i) { Tab(selected: kind.value == i, onClick: { kind.value = i; expanded.value = true }, text: { SwiftMultiplatformMaterial3.Text(name) }) }
            }
        }
        Box(Modifier.empty.fillMaxWidth().weight(1)) {
            let list = Modifier.empty.fillMaxSize()
            LazyColumn(kind.value == 2 ? list.nestedScroll(away) : list.floatingToolbarVerticalNestedScroll(expanded: expanded.value, onExpand: { expanded.value = true }, onCollapse: { expanded.value = false }),
                       contentPadding: EdgeInsets(left: 0, top: 0, right: 0, bottom: 96)) { s in
                s.items(count: 40) { i in ListItem(headlineContent: { SwiftMultiplatformMaterial3.Text("Row \(i + 1)") }, supportingContent: { SwiftMultiplatformMaterial3.Text("Scroll down to collapse, up to expand") }) }
            }
            let place = Modifier.empty.align(kind.value == 3 ? .centerEnd : .bottomCenter).padding(FloatingToolbarDefaults.ScreenOffset)
            key(kind.value) {
                switch kind.value {
                case 0:
                    HorizontalFloatingToolbar(expanded: expanded.value, modifier: place, colors: colors,
                                              leadingContent: { IconButton(onClick: {}) { Icon(imageVector: LabIcons.home, contentDescription: "First") } },
                                              trailingContent: { IconButton(onClick: {}) { Icon(imageVector: LabIcons.add, contentDescription: "Last") } }) {
                        FilledIconButton(onClick: { expanded.value.toggle() }, modifier: Modifier.empty.width(64)) { Icon(imageVector: LabIcons.heart, contentDescription: "Expand or collapse") }
                    }
                case 1: HorizontalFloatingToolbar(expanded: expanded.value, floatingActionButton: fab, modifier: place, colors: colors, content: actions)
                case 2: HorizontalFloatingToolbar(expanded: true, modifier: place, colors: colors, scrollBehavior: away, content: actions)
                default: VerticalFloatingToolbar(expanded: expanded.value, floatingActionButton: fab, modifier: place, colors: colors, content: actions)
                }
            }
        }
    }
}
