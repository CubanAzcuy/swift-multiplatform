import SwiftMultiplatformFoundation
import SwiftMultiplatform
import SwiftMultiplatformCupertino
import SwiftMultiplatformMaterial3
import SwiftMultiplatformRuntime

/// Material 3 Expressive's toggle buttons and button groups, and menus.
@Composable
func GroupsScreen() {
    let on = rememberSaveable { mutableStateOf(1) }, bold = rememberSaveable { mutableStateOf(true) }, italic = rememberSaveable { mutableStateOf(false) }
    let day = rememberSaveable { mutableStateOf(0) }, open = remember { mutableStateOf(false) }, picked = rememberSaveable { mutableStateOf("Nothing picked") }
    Column(Modifier.empty.fillMaxSize().verticalScroll(rememberScrollState()).padding(horizontal: pagePadding, vertical: 8), spacing: 12) {
        SwiftMultiplatform.Text("Toggle buttons: the corners change when pressed and when on")
        FlowRow(horizontalArrangement: .spacedBy(8)) {
            ToggleButton(checked: on.value == 0, onCheckedChange: { _ in on.value = 0 }) { SwiftMultiplatform.Text("Filled") }
            ElevatedToggleButton(checked: on.value == 1, onCheckedChange: { _ in on.value = 1 }) { SwiftMultiplatform.Text("Elevated") }
            FilledTonalToggleButton(checked: on.value == 2, onCheckedChange: { _ in on.value = 2 }) { SwiftMultiplatform.Text("Tonal") }
            OutlinedToggleButton(checked: on.value == 3, onCheckedChange: { _ in on.value = 3 }) { SwiftMultiplatform.Text("Outlined") }
        }
        ToggleButton(checked: bold.value, onCheckedChange: { bold.value = $0 }, buttonSize: .Large, icon: { Icon(imageVector: LabIcons.heart, contentDescription: nil) }) { SwiftMultiplatform.Text("Large") }
        SwiftMultiplatform.Text("Button group: press one, it grows and its neighbours give way")
        ButtonGroup(overflowIndicator: { ButtonGroupDefaults.OverflowIndicator($0) }) { s in
            s.toggleableItem(checked: bold.value, label: "Bold", onCheckedChange: { bold.value = $0 })
            s.toggleableItem(checked: italic.value, label: "Italic", onCheckedChange: { italic.value = $0 })
            s.clickableItem(onClick: { picked.value = "Share" }, label: "Share")
            s.clickableItem(onClick: { picked.value = "Copy" }, label: "Copy")
            s.clickableItem(onClick: { picked.value = "Delete" }, label: "Delete")
        }
        SwiftMultiplatform.Text("Connected: one choice of three")
        Row(spacing: ButtonGroupDefaults.ConnectedSpaceBetween) {
            for (i, name) in ["Day", "Week", "Month"].enumerated() {
                key(i) {
                    ToggleButton(checked: day.value == i, onCheckedChange: { _ in day.value = i }, modifier: Modifier.empty.weight(1),
                                 shapes: i == 0 ? ButtonGroupDefaults.connectedLeadingButtonShapes() : i == 1 ? ButtonGroupDefaults.connectedMiddleButtonShapes() : ButtonGroupDefaults.connectedTrailingButtonShapes()) { SwiftMultiplatform.Text(name) }
                }
            }
        }
        SwiftMultiplatform.Text("Menu")
        Box {
            SwiftMultiplatform.Button(onClick: { open.value = true }) { SwiftMultiplatform.Text("Open menu") }
            DropdownMenu(expanded: open.value, onDismissRequest: { open.value = false }) {
                for name in ["Edit", "Settings", "Send feedback"] {
                    key(name) { DropdownMenuItem(text: { SwiftMultiplatform.Text(name) }, onClick: { picked.value = name; open.value = false }, leadingIcon: { Icon(imageVector: LabIcons.home, contentDescription: nil) }) }
                }
                HorizontalDivider()
                DropdownMenuItem(text: { SwiftMultiplatform.Text("Not available") }, onClick: {}, enabled: false)
            }
        }
        SwiftMultiplatform.Text(picked.value)
    }
}
