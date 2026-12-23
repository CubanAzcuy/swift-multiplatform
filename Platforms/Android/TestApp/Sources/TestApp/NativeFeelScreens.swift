import ComposeFoundation
import MetalCompose
import MetalComposeRuntime

// What makes an app feel native on Android: shadows, haptics, and what TalkBack reads.

@Composable
private func Section(_ title: String, _ note: String? = nil) {
    let c = MaterialThemeValues.colorScheme
    Column(Modifier.empty.fillMaxWidth().padding(top: 8), spacing: 2) {
        Text(title, modifier: Modifier.empty.semantics { $0.heading() }, size: 16, role: .medium, color: c.onSurface)
        if let note { Text(note, size: 12, color: c.onSurfaceVariant) }
    }
}

/// Android's shadows are hard to see on black, so the samples stand on a light sheet unless you switch it.
@Composable
func ShadowScreen() {
    let c = MaterialThemeValues.colorScheme, dark = rememberSaveable { mutableStateOf(false) }, height = remember { mutableStateOf(1) }
    let levels: [(String, CGFloat)] = [("0", 0), ("1", 1), ("2", 3), ("3", 6), ("4", 8), ("5", 12)]
    let sheet = dark.value ? Color(0xFF141218) : Color(0xFFF3EDF7), tile = dark.value ? Color(0xFF2B2930) : Color(0xFFFFFFFF), ink = dark.value ? Color(0xFFE6E0E9) : Color(0xFF1D1B20)
    let lift = animateDpAsState(levels[height.value].1)
    Column(Modifier.empty.fillMaxSize().verticalScroll(rememberScrollState()).padding(pagePadding), spacing: 12) {
        Row(Modifier.empty.fillMaxWidth().toggleable(value: dark.value, role: .switch) { dark.value = $0 }, verticalAlignment: .center) {
            Text("Dark sheet", modifier: Modifier.empty.weight(1)); Switch(checked: dark.value, onCheckedChange: nil)
        }
        Section("Material's levels", "0, 1, 3, 6, 8 and 12 dp")
        Column(Modifier.empty.fillMaxWidth().background(sheet, shape: .rounded(12)).padding(20), spacing: 24) {
            for row in 0..<2 {
                Row(Modifier.empty.fillMaxWidth(), spacing: 20) {
                    for (name, e) in levels[(row * 3)..<(row * 3 + 3)] {
                        Box(Modifier.empty.weight(1).height(64).shadow(e, shape: .rounded(12)).background(tile, shape: .rounded(12)), contentAlignment: .center) { Text("Level \(name)", size: 12, color: ink) }
                    }
                }
            }
        }
        Section("Shapes and colours", "The same 8 dp")
        Row(Modifier.empty.fillMaxWidth().background(sheet, shape: .rounded(12)).padding(20), spacing: 20, verticalAlignment: .center) {
            Box(Modifier.empty.weight(1).height(64).shadow(8).background(tile))
            Box(Modifier.empty.size(64).shadow(8, shape: .circle).background(tile, shape: .circle))
            Box(Modifier.empty.weight(1).height(64).shadow(8, shape: .rounded(16), color: Color(0xFF6750A4)).background(tile, shape: .rounded(16)))
            Box(Modifier.empty.weight(1).height(64).shadow(8, shape: .rounded(16), color: Color(0xFFD32F2F)).background(tile, shape: .rounded(16)))
        }
        Section("Moving between levels", "Tap the card")
        Box(Modifier.empty.fillMaxWidth().background(sheet, shape: .rounded(12)).padding(24)) {
            Surface(onClick: { height.value = (height.value + 1) % levels.count }, modifier: Modifier.empty.fillMaxWidth(), shape: .rounded(12), color: tile, contentColor: ink, shadowElevation: lift) {
                MetalCompose.Text("Level \(levels[height.value].0), \(Int(levels[height.value].1)) dp", modifier: Modifier.empty.padding(16))
            }
        }
        Section("Tonal elevation", "Dark themes lift with a lighter colour instead of a shadow")
        Row(Modifier.empty.fillMaxWidth(), spacing: 8) {
            for (name, e) in levels {
                Surface(Modifier.empty.weight(1), shape: .rounded(8), color: c.surface, tonalElevation: e) {
                    Box(Modifier.empty.fillMaxWidth().height(56), contentAlignment: .center) { MetalCompose.Text(name) }
                }
            }
        }
        Section("Components", "Press and hold: they rise or stay as Material says")
        Row(Modifier.empty.fillMaxWidth().background(sheet, shape: .rounded(12)).padding(16), spacing: 12) {
            ElevatedButton(onClick: {}) { MetalCompose.Text("Elevated") }
            Button(onClick: {}) { MetalCompose.Text("Filled") }
        }
        Box(Modifier.empty.fillMaxWidth().background(sheet, shape: .rounded(12)).padding(16)) {
            ElevatedCard(onClick: {}, modifier: Modifier.empty.fillMaxWidth()) { MetalCompose.Text("Elevated card", modifier: Modifier.empty.padding(16)) }
        }
    }
}

@Composable
func HapticsScreen() {
    let haptics = LocalHapticFeedback.current, last = remember { mutableStateOf("nothing yet") }, held = remember { mutableStateOf(0) }, tick = remember { mutableStateOf(0) }
    let on = remember { mutableStateOf(false) }, c = MaterialThemeValues.colorScheme
    let kinds: [(String, HapticFeedbackType)] = [
        ("Confirm", .confirm), ("Reject", .reject), ("Long press", .longPress), ("Context click", .contextClick), ("Virtual key", .virtualKey), ("Keyboard tap", .keyboardTap),
        ("Toggle on", .toggleOn), ("Toggle off", .toggleOff), ("Segment tick", .segmentTick), ("Frequent tick", .segmentFrequentTick),
        ("Gesture threshold", .gestureThresholdActivate), ("Gesture end", .gestureEnd), ("Text handle move", .textHandleMove)]
    Column(Modifier.empty.fillMaxSize().verticalScroll(rememberScrollState()).padding(pagePadding), spacing: 12) {
        Text("Needs touch feedback turned on in Android's settings. Last: \(last.value)", modifier: Modifier.empty.semantics { $0.liveRegion = .polite }, size: 14, color: c.onSurfaceVariant)
        Section("Every kind Compose has")
        FlowRow(horizontalArrangement: .spacedBy(8), verticalArrangement: .spacedBy(0)) {
            for (name, kind) in kinds {
                FilledTonalButton(onClick: { haptics.performHapticFeedback(kind); last.value = name }) { MetalCompose.Text(name) }
            }
        }
        Section("Where you would meet them")
        Surface(Modifier.empty.fillMaxWidth(), shape: .rounded(12), color: c.surfaceContainerHigh) {
            Box(Modifier.empty.fillMaxWidth().combinedClickable(onLongClickLabel: "count", onLongClick: { held.value += 1 }) {}.padding(16)) { MetalCompose.Text("Hold me: \(held.value)") }
        }
        Row(Modifier.empty.fillMaxWidth().toggleable(value: on.value, role: .switch) { on.value = $0; haptics.performHapticFeedback($0 ? .toggleOn : .toggleOff) }, verticalAlignment: .center) {
            Text("A switch you can feel", modifier: Modifier.empty.weight(1)); Switch(checked: on.value, onCheckedChange: nil)
        }
        Text("Drag across: a tick at each step (\(tick.value))", size: 14)
        Row(Modifier.empty.fillMaxWidth().height(48).clip(.rounded(12)).pointerInput("ticks") { scope in
            try await scope.detectHorizontalDragGestures { change, _ in
                let n = min(max(Int(change.position.x / 24), 0), 40)
                if n != tick.value { tick.value = n; haptics.performHapticFeedback(.segmentFrequentTick) }
            }
        }, spacing: 2) {
            for i in 0..<16 { Box(Modifier.empty.weight(1).fillMaxHeight().background(i <= tick.value ? c.primary : c.surfaceContainerHighest)) }
        }
    }
}

/// The TalkBack page: each row says what TalkBack should read.
@Composable
func ControlsScreen() {
    let wifi = remember { mutableStateOf(false) }, agree = remember { mutableStateOf(true) }, choice = remember { mutableStateOf(0) }, held = remember { mutableStateOf(0) }
    let volume = remember { mutableStateOf(Float(0.4)) }, count = remember { mutableStateOf(0) }, open = remember { mutableStateOf(false) }, mail = remember { mutableStateOf("Unread") }
    let c = MaterialThemeValues.colorScheme, row = Modifier.empty.fillMaxWidth().heightIn(min: 56).padding(horizontal: pagePadding), side = Modifier.empty.padding(horizontal: pagePadding)
    Column(Modifier.empty.fillMaxSize().verticalScroll(rememberScrollState()).padding(bottom: pagePadding)) {
        Text("Turn TalkBack on and swipe through. Titles are headings, so you can jump between them.", modifier: side.padding(top: 12), size: 14, color: c.onSurfaceVariant)
        Box(side) { Section("On and off") }
        Row(Modifier.empty.toggleable(value: wifi.value, role: .switch) { wifi.value = $0 }.then(row), spacing: 12, verticalAlignment: .center) { Text("Wi-Fi", modifier: Modifier.empty.weight(1)); Switch(checked: wifi.value, onCheckedChange: nil) }
        Row(Modifier.empty.toggleable(value: agree.value, role: .checkbox) { agree.value = $0 }.then(row), spacing: 12, verticalAlignment: .center) { Text("I agree", modifier: Modifier.empty.weight(1)); Checkbox(checked: agree.value, onCheckedChange: nil) }
        Box(side) { Section("One of three") }
        Column(Modifier.empty.selectableGroup()) {
            for (i, n) in ["First", "Second", "Third"].enumerated() {
                Row(Modifier.empty.selectable(selected: choice.value == i, role: .radioButton) { choice.value = i }.then(row), spacing: 12, verticalAlignment: .center) { Text(n, modifier: Modifier.empty.weight(1)); RadioButton(selected: choice.value == i, onClick: nil) }
            }
        }
        Box(side) { Section("Values", "Volume keys change it while TalkBack is on it") }
        Box(Modifier.empty.semantics(mergeDescendants: true) { s in
            s.contentDescription = "Volume"; s.stateDescription = "\(Int(volume.value * 100)) percent"
            s.progressBarRangeInfo = ProgressBarRangeInfo(volume.value, 0...1, steps: 9)
            s.setProgress { volume.value = min(max($0, 0), 1); return true }
        }.then(row), contentAlignment: .centerStart) {
            Box(Modifier.empty.fillMaxWidth().height(8).clip(.rounded(4)).background(c.surfaceContainerHighest)) { Box(Modifier.empty.fillMaxWidth(CGFloat(volume.value)).fillMaxHeight().background(c.primary)) }
        }
        Row(row, spacing: 12, verticalAlignment: .center) {
            Text("Added \(count.value)", modifier: Modifier.empty.weight(1).semantics { $0.liveRegion = .polite })
            Button(onClick: { count.value += 1 }) { MetalCompose.Text("Add, it is read out") }
        }
        Box(side) { Section("Actions") }
        Box(Modifier.empty.combinedClickable(onLongClickLabel: "count", onLongClick: { held.value += 1 }) {}.then(row), contentAlignment: .centerStart) { Text("Hold me: \(held.value)") }
        Box(Modifier.empty.clickable { mail.value = mail.value == "Unread" ? "Read" : "Unread" }.semantics { s in
            s.stateDescription = mail.value
            s.customActions = [CustomAccessibilityAction(label: "Archive") { mail.value = "Archived"; return true }, CustomAccessibilityAction(label: "Delete") { mail.value = "Deleted"; return true }]
        }.then(row), contentAlignment: .centerStart) { Text("A mail with Archive and Delete in the actions menu: \(mail.value)") }
        Box(Modifier.empty.clickable { open.value.toggle() }.semantics { s in
            if open.value { s.collapse { open.value = false; return true } } else { s.expand { open.value = true; return true } }
        }.then(row), contentAlignment: .centerStart) { Text(open.value ? "Collapse me" : "Expand me") }
        if open.value { Text("This part was hidden.", modifier: side, color: c.onSurfaceVariant) }
        Box(side) { Section("Order and hiding") }
        Column(Modifier.empty.semantics { $0.isTraversalGroup = true }.then(row)) {
            Text("Read second", modifier: Modifier.empty.semantics { $0.traversalIndex = 2 })
            Text("Read first", modifier: Modifier.empty.semantics { $0.traversalIndex = 1 })
            Text("Never read, only for the eyes", modifier: Modifier.empty.semantics { $0.hideFromAccessibility() }, color: c.onSurfaceVariant)
        }
        Column(Modifier.empty.semantics(mergeDescendants: true) { _ in }.then(row)) { Text("One stop"); Text("for both of these lines", size: 14, color: c.onSurfaceVariant) }
        Box(Modifier.empty.clickable(enabled: false) {}.then(row), contentAlignment: .centerStart) { Text("Disabled", color: c.onSurface.copy(alpha: 0.38)) }
        Text("Wrong code", modifier: side.semantics { $0.error = "Enter six digits" }, color: c.error)
    }
}
