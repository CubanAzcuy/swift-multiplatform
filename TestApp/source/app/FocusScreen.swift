import SwiftMultiplatformFoundation
import SwiftMultiplatform
import SwiftMultiplatformCupertino
import SwiftMultiplatformMaterial3
import SwiftMultiplatformRuntime

/// Keyboard, game pad and TV remote focus: Tab, the arrows and Enter. The first line names what has it.
@Composable
func FocusScreen() {
    let now = remember { mutableStateOf("nothing") }, last = remember { mutableStateOf("nothing") }
    let first = rememberSaveable { mutableStateOf("") }, second = rememberSaveable { mutableStateOf("") }
    let on = rememberSaveable { mutableStateOf(false) }, asking = remember { mutableStateOf(false) }
    let mode = LocalInputModeManager.current.inputMode == .keyboard ? "keys" : "touch"
    let focus = LocalFocusManager.current
    Column(Modifier.empty.fillMaxSize().padding(horizontal: pagePadding, vertical: 8), spacing: 8) {
        SwiftMultiplatformMaterial3.Text("Focus: \(now.value)  (\(mode))")
        SwiftMultiplatformMaterial3.Text("Last click: \(last.value)")
        OutlinedTextField(value: first.value, onValueChange: { first.value = $0 }, modifier: Modifier.empty.fillMaxWidth().named("first field", now), label: { SwiftMultiplatformMaterial3.Text("First") }, singleLine: true)
        OutlinedTextField(value: second.value, onValueChange: { second.value = $0 }, modifier: Modifier.empty.fillMaxWidth().named("second field", now), label: { SwiftMultiplatformMaterial3.Text("Second") }, singleLine: true)
        Row(spacing: 8, verticalAlignment: .center) {
            Checkbox(checked: on.value, onCheckedChange: { on.value = $0; last.value = "checkbox" }, modifier: Modifier.empty.named("checkbox", now))
            Switch(checked: on.value, onCheckedChange: { on.value = $0; last.value = "switch" }, modifier: Modifier.empty.named("switch", now))
            SwiftMultiplatformMaterial3.Button(onClick: { last.value = "OK" }, modifier: Modifier.empty.named("OK", now)) { SwiftMultiplatformMaterial3.Text("OK") }
            SwiftMultiplatformMaterial3.Button(onClick: { asking.value = true }, modifier: Modifier.empty.named("Dialog", now)) { SwiftMultiplatformMaterial3.Text("Dialog") }
            SwiftMultiplatformMaterial3.Button(onClick: { focus.clearFocus() }, modifier: Modifier.empty.named("Clear", now)) { SwiftMultiplatformMaterial3.Text("Clear") }
        }
        for row in 0..<2 {
            key(row) {
                Row(spacing: 8) {
                    for column in 0..<4 {
                        key(column) {
                            let name = "cell \(row + 1).\(column + 1)"
                            Surface(onClick: { last.value = name }, modifier: Modifier.empty.weight(1).named(name, now), shape: .rounded(12), color: MaterialThemeValues.colorScheme.surfaceContainerHigh) {
                                SwiftMultiplatformMaterial3.Text("\(row + 1).\(column + 1)", modifier: Modifier.empty.padding(16))
                            }
                        }
                    }
                }
            }
        }
        LazyColumn(Modifier.empty.fillMaxWidth().weight(1)) { l in
            l.items(count: 40) { i in
                SwiftMultiplatformMaterial3.Text("List row \(i + 1)", modifier: Modifier.empty.fillMaxWidth().named("row \(i + 1)", now).clickable { last.value = "row \(i + 1)" }.padding(vertical: 12))
            }
        }
    }
    if asking.value {
        AlertDialog(onDismissRequest: { asking.value = false },
                    confirmButton: { TextButton(onClick: { last.value = "dialog OK"; asking.value = false }, modifier: Modifier.empty.named("dialog OK", now)) { SwiftMultiplatformMaterial3.Text("OK") } },
                    dismissButton: { TextButton(onClick: { asking.value = false }, modifier: Modifier.empty.named("dialog Cancel", now)) { SwiftMultiplatformMaterial3.Text("Cancel") } },
                    title: { SwiftMultiplatformMaterial3.Text("Dialog") }, text: { SwiftMultiplatformMaterial3.Text("Tab stays in here.") })
    }
}

private extension Modifier {
    /// Writes `name` to the line at the top while the element after this has the focus.
    func named(_ name: String, _ now: MutableState<String>, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> Modifier {
        onFocusChanged(file: file, line: line, column: column) { if $0.isFocused { now.value = name } else if now.untrackedValue == name { now.value = "nothing" } }
    }
}
