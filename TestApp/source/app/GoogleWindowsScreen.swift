import SwiftMultiplatform
import SwiftMultiplatformRuntime

/// What Android has windows and EmojiCompat for: popups, a menu, dialogs, a keyboard under a popup, and new emoji.
@Composable
public func GoogleWindowsScreen() {
    let popup = remember { mutableStateOf(false) }, top = remember { mutableStateOf(false) }, menu = remember { mutableStateOf(false) }
    let dialog = remember { mutableStateOf(false) }, suggest = remember { mutableStateOf(false) }
    let typed = remember { mutableStateOf("") }, inDialog = remember { mutableStateOf("") }
    MaterialTheme {
        Column(Modifier.empty.fillMaxSize().background(Color(1, 1, 1)).statusBarsPadding().padding(16), spacing: 10) {
            SwiftMultiplatform.Text("New emoji: \u{1FAE9} \u{1FADF} \u{1F426}\u{200D}\u{1F525} and \u{1F600}")
            SwiftMultiplatform.Text("Plain text, no emoji at all.")
            Box {
                Button(onClick: { popup.value.toggle() }) { SwiftMultiplatform.Text("Popup") }
                if popup.value {
                    Popup(offset: CGPoint(x: 120, y: 0), onDismissRequest: { popup.value = false }, properties: PopupProperties(focusable: true)) {
                        Surface(shadowElevation: 6) { SwiftMultiplatform.Text("In a window \u{1FAE9}", modifier: Modifier.empty.padding(16)) }
                    }
                }
            }
            Box {
                Button(onClick: { menu.value = true }) { SwiftMultiplatform.Text("Menu") }
                DropdownMenu(expanded: menu.value, onDismissRequest: { menu.value = false }) {
                    DropdownMenuItem(text: { SwiftMultiplatform.Text("First") }, onClick: { menu.value = false })
                    DropdownMenuItem(text: { SwiftMultiplatform.Text("Second") }, onClick: { menu.value = false })
                }
            }
            Button(onClick: { dialog.value = true }) { SwiftMultiplatform.Text("Dialog") }
            Button(onClick: { suggest.value.toggle() }) { SwiftMultiplatform.Text("Suggestions") }
            TextField(value: typed.value, onValueChange: { typed.value = $0 }, modifier: Modifier.empty.fillMaxWidth())
            if suggest.value {
                Popup(offset: CGPoint(x: 40, y: 40), onDismissRequest: { suggest.value = false }) {
                    Surface(shadowElevation: 6) { SwiftMultiplatform.Text("Not focusable", modifier: Modifier.empty.padding(12)) }
                }
            }
        }
        if dialog.value {
            AlertDialog(onDismissRequest: { dialog.value = false },
                        confirmButton: { TextButton(onClick: { dialog.value = false }) { SwiftMultiplatform.Text("OK") } },
                        title: { SwiftMultiplatform.Text("A dialog") },
                        text: { TextField(value: inDialog.value, onValueChange: { inDialog.value = $0 }) })
        }
    }
}
