import SwiftMultiplatformFoundation
import SwiftMultiplatform
import SwiftMultiplatformCupertino
import SwiftMultiplatformMaterial3
import SwiftMultiplatformRuntime

/// What Android has windows, captureToImage and EmojiCompat for: popups, a menu, dialogs, a keyboard under a popup, and new emoji.
@Composable
public func GoogleWindowsScreen() {
    let popup = remember { mutableStateOf(false) }, top = remember { mutableStateOf(false) }, menu = remember { mutableStateOf(false) }
    let dialog = remember { mutableStateOf(false) }, suggest = remember { mutableStateOf(false) }
    let typed = remember { mutableStateOf("hi \u{1FAE9} there") }, inDialog = remember { mutableStateOf("") }
    #if os(Android)
    let captured = remember { mutableStateOf(nil as ImageBitmap?) }, view = LocalView.current
    #endif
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
                Popup(offset: CGPoint(x: 200, y: 40), onDismissRequest: { suggest.value = false }, properties: PopupProperties(dismissOnClickOutside: false)) {
                    Surface(shadowElevation: 6) { SwiftMultiplatform.Text("Not focusable", modifier: Modifier.empty.padding(12)) }
                }
            }
            #if os(Android)
            // ui-test's captureToImage, without a test: the top of this view, popups and all, drawn again into a picture.
            Button(onClick: {
                let side: Int32 = 990
                captured.value = JavaObject.call("dev.swiftmultiplatform.Bridge", "captureRegion", .int(view?.number ?? 0), .int(0), .int(0), .int(side), .int(side), .int(0)).object?.asImageBitmap()
            }) { SwiftMultiplatform.Text("Capture") }
            if let picture = captured.value { Image(bitmap: picture, contentDescription: nil, modifier: Modifier.empty.size(200).border(1, Color(1, 0, 0))) }
            #endif
        }
        if dialog.value {
            AlertDialog(onDismissRequest: { dialog.value = false },
                        confirmButton: { TextButton(onClick: { dialog.value = false }) { SwiftMultiplatform.Text("OK") } },
                        title: { SwiftMultiplatform.Text("A dialog") },
                        text: { TextField(value: inDialog.value, onValueChange: { inDialog.value = $0 }) })
        }
    }
}

#if os(Android)
/// What handlers inside a list see of a drag it takes: every event, consumed; only an Android view's filter is cancelled.
@Composable
public func GoogleScrollScreen() {
    let moves = remember { mutableStateOf(0) }, consumed = remember { mutableStateOf(0) }, ups = remember { mutableStateOf(0) }
    let clicks = remember { mutableStateOf(0) }, spy = remember { mutableStateOf(0) }
    let filterMoves = remember { mutableStateOf(0) }, filterCancels = remember { mutableStateOf(0) }
    MaterialTheme {
        Column(Modifier.empty.fillMaxSize().background(Color(1, 1, 1)).statusBarsPadding().padding(16), spacing: 6) {
            SwiftMultiplatform.Text("moves \(moves.value) consumed \(consumed.value) ups \(ups.value) clicks \(clicks.value)")
            SwiftMultiplatform.Text("spy moves \(spy.value); filter moves \(filterMoves.value) cancels \(filterCancels.value)")
            LazyColumn(Modifier.empty.fillMaxWidth().height(400).motionEventSpy { e in if e.actionMasked == PlatformTouchEvent.ACTION_MOVE { spy.value += 1 } }) {
                $0.items(count: 30) { i in
                    var row = Modifier.empty.fillMaxWidth().height(100).background(Color(0.9, 0.9, i % 2 == 0 ? 1 : 0.85))
                    if i % 2 == 0 {
                        row = row.clickable { clicks.value += 1 }.pointerInput(i) { scope in
                            try? await scope.awaitPointerEventScope { await_ in
                                while true {
                                    guard let e = try? await await_.awaitPointerEvent(.final), let c = e.changes.first else { return }
                                    if c.pressed && c.previousPressed { moves.value += 1; if c.isConsumed { consumed.value += 1 } }
                                    else if !c.pressed { ups.value += 1 }
                                }
                            }
                        }
                    } else {
                        row = row.pointerInteropFilter { e in
                            if e.actionMasked == PlatformTouchEvent.ACTION_MOVE { filterMoves.value += 1 }
                            if e.actionMasked == PlatformTouchEvent.ACTION_CANCEL { filterCancels.value += 1 }
                            return true
                        }
                    }
                    Box(row) { SwiftMultiplatform.Text("Row \(i)") }
                }
            }
        }
    }
}
#endif
