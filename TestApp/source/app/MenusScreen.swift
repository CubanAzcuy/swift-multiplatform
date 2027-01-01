import SwiftMultiplatformFoundation
import SwiftMultiplatform
import SwiftMultiplatformCupertino
import SwiftMultiplatformMaterial3
import SwiftMultiplatformRuntime

/// Material 3 Expressive's menus: groups on sheets of their own, items that are checked or chosen.
@Composable
func MenusScreen() {
    let open = rememberSaveable { mutableStateOf(-1) }, size = rememberSaveable { mutableStateOf(1) }
    let checks = remember { mutableStateListOf(true, false, true) }
    Column(Modifier.empty.fillMaxSize().padding(horizontal: pagePadding, vertical: 8), spacing: 12) {
        SwiftMultiplatformMaterial3.Text("Tap a button, then check and choose: corners and colours move")
        for (kind, name) in ["Standard", "Vibrant"].enumerated() {
            key(kind) {
                Box {
                    Button(onClick: { open.value = kind }) { SwiftMultiplatformMaterial3.Text(name) }
                    DropdownMenuPopup(expanded: open.value == kind, onDismissRequest: { open.value = -1 }) { menu(kind == 1, size, checks, { open.value = -1 }) }
                }
            }
        }
        SwiftMultiplatformMaterial3.Text("Size: " + ["Small", "Medium", "Large"][size.value])
    }
}

@Composable
private func menu(_ vibrant: Bool, _ size: MutableState<Int>, _ checks: SnapshotStateList<Bool>, _ close: @escaping () -> Void) {
    let box = vibrant ? MenuDefaults.groupVibrantContainerColor : MenuDefaults.groupStandardContainerColor
    let colors = vibrant ? MenuDefaults.selectableItemVibrantColors() : MenuDefaults.selectableItemColors()
    let tick = { Icon(imageVector: LabIcons.check, contentDescription: nil, modifier: Modifier.empty.size(MenuDefaults.LeadingIconSize)) }
    let heart = { Icon(imageVector: LabIcons.heart, contentDescription: nil, modifier: Modifier.empty.size(MenuDefaults.LeadingIconSize)) }
    DropdownMenuGroup(shapes: MenuDefaults.groupShape(index: 0, count: 3), containerColor: box) {
        MenuDefaults.DropdownMenuGroupLabel { SwiftMultiplatformMaterial3.Text("Show") }
        for (i, name) in ["Ruler", "Grid", "Comments"].enumerated() {
            key(i) {
                CheckableDropdownMenuItem(checked: checks[i], onCheckedChange: { checks[i] = $0 }, text: { SwiftMultiplatformMaterial3.Text(name) }, shapes: MenuDefaults.itemShape(index: i, count: 3),
                                          leadingIcon: i == 0 ? nil : heart, checkedLeadingIcon: tick, colors: colors)
            }
        }
    }
    Spacer(Modifier.empty.height(MenuDefaults.GroupSpacing))
    DropdownMenuGroup(shapes: MenuDefaults.groupShape(index: 1, count: 3), containerColor: box) {
        for (i, name) in ["Small", "Medium", "Large"].enumerated() {
            key(i) { SelectableDropdownMenuItem(selected: size.value == i, onClick: { size.value = i }, text: { SwiftMultiplatformMaterial3.Text(name) }, shapes: MenuDefaults.itemShape(index: i, count: 3), colors: colors) }
        }
    }
    Spacer(Modifier.empty.height(MenuDefaults.GroupSpacing))
    DropdownMenuGroup(shapes: MenuDefaults.groupShape(index: 2, count: 3), containerColor: box) {
        DropdownMenuItem(onClick: close, text: { SwiftMultiplatformMaterial3.Text("Print") }, shape: MenuDefaults.leadingItemShape, leadingIcon: heart,
                         trailingContent: { MenuDefaults.DropdownMenuItemTrailingLabel { SwiftMultiplatformMaterial3.Text("Ctrl P") } }, colors: vibrant ? MenuDefaults.itemVibrantColors() : nil)
        DropdownMenuItem(onClick: close, text: { SwiftMultiplatformMaterial3.Text("Close") }, shape: MenuDefaults.trailingItemShape, supportingText: { SwiftMultiplatformMaterial3.Text("Changes are kept") },
                         colors: vibrant ? MenuDefaults.itemVibrantColors() : nil)
    }
}
