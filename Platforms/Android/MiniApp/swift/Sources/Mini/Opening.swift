import SwiftMultiplatformFoundation
import SwiftMultiplatform
import SwiftMultiplatformRuntime

/// Things that cost much when they open: dialogs with pickers, sheets, menus, and months that scroll in. Opening.kt is the same in Jetpack Compose.
@Composable
func OpeningScreen() {
    let open = remember { mutableStateOf(0) }, close = { open.value = 0 }
    MaterialTheme {
        Column(Modifier.empty.fillMaxSize().background(MaterialThemeValues.colorScheme.surface).safeDrawingPadding()) {
            Row {
                for (i, n) in ["Date", "Time", "Sheet", "Menu", "Pics"].enumerated() {
                    key(i) {
                        Box {
                            TextButton(onClick: { open.value = i + 1 }) { Text(n) }
                            if i == 3 {
                                DropdownMenu(expanded: open.value == 4, onDismissRequest: close) {
                                    for k in 0..<8 { key(k) { DropdownMenuItem(text: { Text("Choice \(k)") }, onClick: close) } }
                                }
                            }
                        }
                    }
                }
            }
            if open.value == 5 {
                Column { for k in 0..<6 { key(k) { Image(painter: painterResource(k % 2 == 0 ? "photo" : "boat"), contentDescription: nil, modifier: Modifier.empty.size(90)) } } }
            } else {
                DateRangePicker(state: rememberDateRangePickerState(), modifier: Modifier.empty.weight(1))
            }
        }
        if open.value == 1 { DatePickerDialog(onDismissRequest: close, confirmButton: { TextButton(onClick: close) { Text("OK") } }) { DatePicker(state: rememberDatePickerState()) } }
        if open.value == 2 {
            TimePickerDialog(onDismissRequest: close, confirmButton: { TextButton(onClick: close) { Text("OK") } }, title: { Text("Time") }) { TimePicker(state: rememberTimePickerState(initialHour: 9, initialMinute: 30, is24Hour: false)) }
        }
        if open.value == 3 {
            ModalBottomSheet(onDismissRequest: close) { LazyColumn { s in s.items(count: 60) { i in ListItem(headlineContent: { Text("Row \(i)") }, supportingContent: { Text("Under it") }) } } }
        }
    }
}
