import SwiftMultiplatformFoundation
import SwiftMultiplatform
import SwiftMultiplatformCupertino
import SwiftMultiplatformMaterial3
import SwiftMultiplatformRuntime

/// Material 3 Expressive's split buttons and the floating button that opens a menu.
@Composable
func ActionsScreen() {
    let open = rememberSaveable { mutableStateOf(-1) }, menu = rememberSaveable { mutableStateOf(false) }, picked = rememberSaveable { mutableStateOf("Nothing picked") }
    Box(Modifier.empty.fillMaxSize()) {
        Column(Modifier.empty.fillMaxSize().verticalScroll(rememberScrollState()).padding(horizontal: pagePadding, vertical: 8), spacing: 12) {
            SwiftMultiplatformMaterial3.Text("Split buttons: the arrow turns and its button gets round while open")
            split(0, "Filled", open, picked)
            split(1, "Tonal", open, picked)
            split(2, "Outlined", open, picked)
            split(3, "Elevated", open, picked)
            SwiftMultiplatformMaterial3.Text("Floating button menu: tap the plus")
            SwiftMultiplatformMaterial3.Text(picked.value)
        }
        FloatingActionButtonMenu(expanded: menu.value, button: {
            ToggleFloatingActionButton(checked: menu.value, onCheckedChange: { menu.value = $0 }) { s in
                Icon(imageVector: LabIcons.add, contentDescription: menu.value ? "Close menu" : "Open menu",
                     modifier: Modifier.empty.graphicsLayer { $0.rotationZ = CGFloat(s.checkedProgress) * 45 }.animateIcon({ s.checkedProgress }))
            }
        }, modifier: Modifier.empty.align(.bottomEnd)) { s in
            for name in ["Reply", "Reply all", "Forward", "Archive", "Snooze"] {
                key(name) { s.FloatingActionButtonMenuItem(onClick: { picked.value = name; menu.value = false }, text: { SwiftMultiplatformMaterial3.Text(name) }, icon: { Icon(imageVector: LabIcons.heart, contentDescription: nil) }) }
            }
        }
    }
}

@Composable
private func split(_ i: Int, _ name: String, _ open: MutableState<Int>, _ picked: MutableState<String>) {
    let checked = open.value == i, turn = animateFloatState(checked ? 180 : 0)
    let change: (Bool) -> Void = { open.value = $0 ? i : -1 }, act: () -> Void = { picked.value = name }
    let label: () -> Void = {
        Icon(imageVector: LabIcons.heart, contentDescription: nil, modifier: Modifier.empty.size(SplitButtonDefaults.LeadingIconSize))
        Spacer(Modifier.empty.width(8))
        SwiftMultiplatformMaterial3.Text(name)
    }
    let arrow: () -> Void = {
        Icon(imageVector: LabIcons.down, contentDescription: "More choices", modifier: Modifier.empty.size(SplitButtonDefaults.TrailingIconSize).graphicsLayer { $0.rotationZ = CGFloat(turn.value) })
    }
    Box {
        SplitButtonLayout(leadingButton: {
            switch i {
            case 0: SplitButtonDefaults.LeadingButton(onClick: act, content: label)
            case 1: SplitButtonDefaults.TonalLeadingButton(onClick: act, content: label)
            case 2: SplitButtonDefaults.OutlinedLeadingButton(onClick: act, content: label)
            default: SplitButtonDefaults.ElevatedLeadingButton(onClick: act, content: label)
            }
        }, trailingButton: {
            switch i {
            case 0: SplitButtonDefaults.TrailingButton(checked: checked, onCheckedChange: change, content: arrow)
            case 1: SplitButtonDefaults.TonalTrailingButton(checked: checked, onCheckedChange: change, content: arrow)
            case 2: SplitButtonDefaults.OutlinedTrailingButton(checked: checked, onCheckedChange: change, content: arrow)
            default: SplitButtonDefaults.ElevatedTrailingButton(checked: checked, onCheckedChange: change, content: arrow)
            }
        })
        DropdownMenu(expanded: checked, onDismissRequest: { open.value = -1 }) {
            for choice in ["One", "Two", "Three"] {
                key(choice) { DropdownMenuItem(text: { SwiftMultiplatformMaterial3.Text(choice) }, onClick: { picked.value = name + ": " + choice; open.value = -1 }) }
            }
        }
    }
}
