import SwiftMultiplatformFoundation
import SwiftMultiplatform
import SwiftMultiplatformCupertino
import SwiftMultiplatformMaterial3
import SwiftMultiplatformRuntime

/// Rows of a list that can be tapped, held, chosen and switched; their corners grow while a finger is on them.
@Composable
func RowsScreen() {
    let one = rememberSaveable { mutableStateOf(1) }, some = remember { mutableStateOf(Set<Int>([0])) }, said = remember { mutableStateOf("Tap or hold a row") }
    let heart: () -> Void = { Icon(imageVector: LabIcons.heart, contentDescription: nil) }
    Column(Modifier.empty.fillMaxSize().verticalScroll(rememberScrollState()).padding(horizontal: 8, vertical: 8), spacing: ListItemDefaults.SegmentedGap) {
        ListItem(overlineContent: { SwiftMultiplatformMaterial3.Text("Last") }) { SwiftMultiplatformMaterial3.Text(said.value) }
        ListItem(onClick: { said.value = "Tapped" }, leadingContent: heart, supportingContent: { SwiftMultiplatformMaterial3.Text("Hold it for something else") }, onLongClick: { said.value = "Held" }) { SwiftMultiplatformMaterial3.Text("Tap me") }
        Text("One of three", modifier: Modifier.empty.padding(8))
        for i in 0..<3 {
            key(i) {
                SegmentedListItem(selected: one.value == i, onClick: { one.value = i }, shapes: ListItemDefaults.segmentedShapes(index: i, count: 3), leadingContent: { RadioButton(selected: one.value == i, onClick: nil) },
                                  colors: ListItemDefaults.segmentedColors(containerColor: MaterialThemeValues.colorScheme.surfaceContainerHigh)) { SwiftMultiplatformMaterial3.Text(["Small", "Medium", "Large"][i]) }
            }
        }
        Text("As many as you like", modifier: Modifier.empty.padding(8))
        for i in 0..<3 {
            key(10 + i) {
                let on = some.value.contains(i)
                SegmentedListItem(checked: on, onCheckedChange: { if $0 { some.value.insert(i) } else { some.value.remove(i) } }, shapes: ListItemDefaults.segmentedShapes(index: i, count: 3), enabled: i != 2,
                                  trailingContent: { Checkbox(checked: on, onCheckedChange: nil, enabled: i != 2) }, supportingContent: { SwiftMultiplatformMaterial3.Text(i == 2 ? "Not today" : "Every morning") },
                                  colors: ListItemDefaults.segmentedColors(containerColor: MaterialThemeValues.colorScheme.surfaceContainerHigh)) { SwiftMultiplatformMaterial3.Text(["Milk", "Bread", "Eggs"][i]) }
            }
        }
    }
}

