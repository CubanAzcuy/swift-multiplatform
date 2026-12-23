import ComposeFoundation
import MetalCompose
import MetalComposeRuntime

@Composable
func FieldsScreen() {
    let name = rememberTextFieldState(""), notes = rememberTextFieldState("Long press to select. Drag the handles, copy and paste 👋")
    let number = rememberTextFieldState(""), secret = rememberTextFieldState(""), last = rememberTextFieldState("")
    let long = rememberTextFieldState((1...12).map { "Line \($0) of a long note" }.joined(separator: "\n"))
    let c = MaterialThemeValues.colorScheme
    let style = TextStyle(size: 18).copy(color: c.onSurface)
    let box: (String, TextFieldState) -> TextFieldDecorator = { hint, s in { inner in
        Box(Modifier.empty.fillMaxWidth().border(1, c.outline, shape: .rounded(4)).padding(16)) {
            if s.text.isEmpty { Text(hint, size: 18, color: c.onSurfaceVariant) }
            inner()
        }
    } }
    Column(Modifier.empty.fillMaxSize().verticalScroll(rememberScrollState()).padding(16), spacing: 16) {
        BasicTextField(state: name, modifier: Modifier.empty.fillMaxWidth(), textStyle: style,
                       keyboardOptions: KeyboardOptions(capitalization: .words, imeAction: .next), lineLimits: .SingleLine, decorator: box("Name", name))
        BasicTextField(state: notes, modifier: Modifier.empty.fillMaxWidth(), textStyle: style, decorator: box("Notes", notes))
        BasicTextField(state: number, modifier: Modifier.empty.fillMaxWidth(), inputTransformation: InputTransformations.maxLength(6), textStyle: style,
                       keyboardOptions: KeyboardOptions(keyboardType: .number, imeAction: .done), lineLimits: .SingleLine, decorator: box("Number, 6 digits at most", number))
        BasicSecureTextField(state: secret, modifier: Modifier.empty.fillMaxWidth(), textStyle: style, decorator: box("Password", secret))
        Text("\(name.text.count) characters in Name", size: 14, color: c.onSurfaceVariant)
        BasicTextField(state: long, modifier: Modifier.empty.fillMaxWidth(), textStyle: style, lineLimits: .multiLine(minHeightInLines: 1, maxHeightInLines: 4), decorator: box("Long note", long))
        Box(Modifier.empty.fillMaxWidth().height(160).background(c.surfaceContainer, shape: .rounded(4)))
        BasicTextField(state: last, modifier: Modifier.empty.fillMaxWidth(), textStyle: style, decorator: box("Stays above the keyboard", last))
    }
}

@Composable
func WindowsScreen() {
    let popup = remember { mutableStateOf(false) }, dialog = remember { mutableStateOf(false) }, stubborn = remember { mutableStateOf(false) }
    let asked = remember { mutableStateOf(0) }
    let c = MaterialThemeValues.colorScheme
    Column(Modifier.empty.fillMaxSize().padding(24), spacing: 16) {
        Text("Back or a tap outside closes them.", size: 14, color: c.onSurfaceVariant)
        Box {
            Button("Popup") { popup.value = true }
            if popup.value {
                Popup(alignment: .topStart, offset: CGPoint(x: 0, y: 48), onDismissRequest: { popup.value = false }, properties: PopupProperties(focusable: true)) {
                    Column(Modifier.empty.width(200).clip(.rounded(8)).background(c.surfaceContainerHighest)) {
                        for i in 1...3 { Text("Choice \(i)", modifier: Modifier.empty.fillMaxWidth().clickable { popup.value = false }.padding(16), color: c.onSurface) }
                    }
                }
            }
        }
        Button("Dialog") { dialog.value = true }
        Button("Dialog that stays until its button") { asked.value = 0; stubborn.value = true }
        if dialog.value { Sheet("A dialog", "Closes with Back, a tap outside or the button.") { dialog.value = false } onDismiss: { dialog.value = false } }
        if stubborn.value { Sheet("Asked to close \(asked.value) times", "Back and a tap outside only count.") { stubborn.value = false } onDismiss: { asked.value += 1 } }
    }
}

@Composable
func Sheet(_ title: String, _ text: String, onDone: @escaping () -> Void, onDismiss: @escaping () -> Void) {
    let c = MaterialThemeValues.colorScheme
    Dialog(onDismissRequest: onDismiss) {
        Column(Modifier.empty.fillMaxWidth().clip(.rounded(28)).background(c.surfaceContainerHigh).padding(24), spacing: 16) {
            Text(title, size: 24, color: c.onSurface)
            Text(text, size: 14, color: c.onSurfaceVariant)
            Button("Done", onClick: onDone)
        }
    }
}

@Composable
func ControlsScreen() {
    let wifi = remember { mutableStateOf(false) }, agree = remember { mutableStateOf(true) }, choice = remember { mutableStateOf(0) }, held = remember { mutableStateOf(0) }
    let row = Modifier.empty.fillMaxWidth().height(56).padding(horizontal: 24)
    Column(Modifier.empty.fillMaxSize().verticalScroll(rememberScrollState())) {
        Text("Try these with TalkBack on.", modifier: Modifier.empty.padding(horizontal: 24, vertical: 12), size: 14, color: MaterialThemeValues.colorScheme.onSurfaceVariant)
        Row(row.toggleable(value: wifi.value, role: .switch) { wifi.value = $0 }, spacing: 12, verticalAlignment: .center) { Text("Wi-Fi (switch)", modifier: Modifier.empty.weight(1)); Dot(wifi.value) }
        Row(row.toggleable(value: agree.value, role: .checkbox) { agree.value = $0 }, spacing: 12, verticalAlignment: .center) { Text("I agree (checkbox)", modifier: Modifier.empty.weight(1)); Dot(agree.value) }
        Column(Modifier.empty.selectableGroup()) {
            for (i, n) in ["First", "Second", "Third"].enumerated() {
                Row(row.selectable(selected: choice.value == i, role: .radioButton) { choice.value = i }, spacing: 12, verticalAlignment: .center) { Text("\(n) (radio button)", modifier: Modifier.empty.weight(1)); Dot(choice.value == i) }
            }
        }
        Box(row.combinedClickable(onLongClickLabel: "count", onLongClick: { held.value += 1 }) {}, contentAlignment: .centerStart) { Text("Hold me: \(held.value)") }
        Box(row.clickable(enabled: false) {}, contentAlignment: .centerStart) { Text("Disabled", color: .gray) }
    }
}
@Composable
func Dot(_ on: Bool) {
    let c = MaterialThemeValues.colorScheme
    Box(Modifier.empty.size(24).background(on ? c.primary : c.surfaceContainerHighest, shape: .circle).border(2, on ? c.primary : c.outline, shape: .circle))
}

@Composable
func DeviceScreen() {
    let zoom = remember { mutableStateOf(CGFloat(1)) }, turn = remember { mutableStateOf(CGFloat(0)) }, move = remember { mutableStateOf(CGPoint.zero) }
    let gesture = rememberTransformableState { z, p, r in
        zoom.value = min(max(zoom.value * z, 0.3), 4); turn.value += r
        move.value = CGPoint(x: move.value.x + p.x, y: move.value.y + p.y)
    }
    let links = LocalUriHandler.current, c = MaterialThemeValues.colorScheme
    Column(Modifier.empty.fillMaxSize().padding(24), spacing: 16) {
        Text("Pinch, turn and drag the square with two fingers.", size: 14, color: c.onSurfaceVariant)
        FlowRow(horizontalArrangement: .spacedBy(8), verticalArrangement: .spacedBy(8)) {
            Button("Put it back") { zoom.value = 1; turn.value = 0; move.value = .zero }
            Button("Open a link") { links.openUri("https://developer.android.com/compose") }
        }
        Box(Modifier.empty.fillMaxWidth().weight(1).clipToBounds().transformable(gesture), contentAlignment: .center) {
            Box(Modifier.empty.graphicsLayer { g in
                g.scaleX = zoom.value; g.scaleY = zoom.value; g.rotationZ = turn.value; g.translationX = move.value.x; g.translationY = move.value.y
            }.size(160).clip(.rounded(24)).background(c.primaryContainer), contentAlignment: .center) { Text("Two fingers", color: c.onPrimaryContainer) }
        }
    }
}

/// Google's components, ported from their files.
@Composable
func MaterialScreen() {
    let clicks = remember { mutableStateOf(0) }, on = remember { mutableStateOf(true) }, wifi = remember { mutableStateOf(false) }, choice = remember { mutableStateOf(0) }
    let parts = remember { mutableStateOf([true, false, false]) }, page = Modifier.empty.fillMaxSize().verticalScroll(rememberScrollState()).padding(16)
    let all = parts.value.allSatisfy { $0 }, none = !parts.value.contains(true), t = MaterialThemeValues.typography
    Column(page, spacing: 12) {
        MetalCompose.Text("Buttons, clicked \(clicks.value) times", style: t.titleMedium)
        Row(spacing: 8) { Button(onClick: { clicks.value += 1 }, enabled: on.value) { MetalCompose.Text("Filled") }; FilledTonalButton(onClick: { clicks.value += 1 }, enabled: on.value) { MetalCompose.Text("Tonal") } }
        Row(spacing: 8) {
            ElevatedButton(onClick: { clicks.value += 1 }, enabled: on.value) { MetalCompose.Text("Elevated") }; OutlinedButton(onClick: { clicks.value += 1 }, enabled: on.value) { MetalCompose.Text("Outlined") }
            TextButton(onClick: { clicks.value += 1 }, enabled: on.value) { MetalCompose.Text("Text") }
        }
        Row(Modifier.empty.fillMaxWidth(), horizontalArrangement: .spaceBetween, verticalAlignment: .center) { MetalCompose.Text("Everything enabled"); Switch(checked: on.value, onCheckedChange: { on.value = $0 }) }
        Row(Modifier.empty.fillMaxWidth(), horizontalArrangement: .spaceBetween, verticalAlignment: .center) { MetalCompose.Text("Wi-Fi"); Switch(checked: wifi.value, onCheckedChange: { wifi.value = $0 }, enabled: on.value) }
        HorizontalDivider()
        Row(verticalAlignment: .center) {
            TriStateCheckbox(state: all ? .on : none ? .off : .indeterminate, onClick: { parts.value = [!all, !all, !all] }, enabled: on.value); MetalCompose.Text("All")
            for i in 0..<3 { key(i) { Checkbox(checked: parts.value[i], onCheckedChange: { parts.value[i] = $0 }, enabled: on.value) } }
        }
        Row(Modifier.empty.selectableGroup(), verticalAlignment: .center) {
            for (i, n) in ["Small", "Medium", "Large"].enumerated() { key(i) { RadioButton(selected: choice.value == i, onClick: { choice.value = i }, enabled: on.value); MetalCompose.Text(n) } }
        }
        HorizontalDivider()
        let wide = Modifier.empty.fillMaxWidth()
        Card(onClick: {}, modifier: wide, enabled: on.value) { MetalCompose.Text("Filled card. Press it to see the ripple.", modifier: Modifier.empty.padding(16)) }
        ElevatedCard(onClick: {}, modifier: wide, enabled: on.value) { MetalCompose.Text("Elevated card", modifier: Modifier.empty.padding(16)) }
        OutlinedCard(onClick: {}, modifier: wide, enabled: on.value) { MetalCompose.Text("Outlined card", modifier: Modifier.empty.padding(16)) }
    }
}
