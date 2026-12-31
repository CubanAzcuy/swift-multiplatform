import SwiftMultiplatformFoundation
import SwiftMultiplatformLinuxStyles
import SwiftMultiplatform
import SwiftMultiplatformCupertino
import SwiftMultiplatformMaterial3
import SwiftMultiplatformRuntime

/// Every control of SwiftMultiplatformLinuxStyles, in the running desktop's look to begin with; any of the four can be chosen.
/// `open` shows one popup from the start, for pictures: "date", "time", "menu", "dropdown", "dialog" or "focus".
@Composable
func LinuxStylesScreen(look: LinuxStyle? = nil, dark: Bool? = nil, open: String = "") {
    let chosen = remember { mutableStateOf(look) }, night = remember { mutableStateOf(dark) }, page = remember { mutableStateOf(0) }
    let said = remember { mutableStateOf("nothing yet") }
    LinuxTheme(style: chosen.value, dark: night.value) {
        let l = LocalLinuxLook.current
        BoxWithConstraints(Modifier.empty.fillMaxSize().background(l.window)) { size in
            // Narrow: the pane shows its icons alone and the looks move to a line of their own.
            let narrow = size.maxW < 700
            let looks: () -> Void = {
                LinuxTabs(["GNOME", "KDE", "COSMIC", "Cinnamon"], selected: LinuxStyle.allCases.firstIndex(of: l.style) ?? 0, minWidth: narrow ? 60 : 80) { chosen.value = LinuxStyle.allCases[$0] }
            }
            Column(Modifier.empty.fillMaxSize()) {
                LinuxHeaderBar(middle: { if !narrow { looks() } }, start: {
                    // COSMIC's header has the pane's button and search at its start.
                    if l.style == .cosmic {
                        LinuxIconButton("Side pane", draw: { LinuxSign.sidebar.draw($0, l.text) }) { said.value = "Side pane" }
                        LinuxIconButton("Search", draw: { LinuxSign.search.draw($0, l.text) }) { said.value = "Search" }
                    } else { LinuxLabel("Styles", heading: true) }
                }, end: {
                    LinuxLabel("Dark")
                    LinuxSwitch(l.dark) { night.value = $0 }
                })
                if narrow { Box(Modifier.empty.fillMaxWidth().padding(6), contentAlignment: .center) { looks() } }
                Row(Modifier.empty.fillMaxWidth().weight(1)) {
                    LinuxStylesPane(compact: narrow, selected: page.value) { page.value = $0 }
                    Column(Modifier.empty.weight(1).fillMaxHeight()) {
                        // What works and what is only there to be looked at.
                        Box(Modifier.empty.fillMaxWidth().padding(horizontal: 12, vertical: 6)) {
                            LinuxLabel(page.value == 0 ? "Every control on this page works. Last button: \(said.value)" : "Sample page: only its name in the side list is real", dim: true)
                        }
                        Box(Modifier.empty.fillMaxWidth().weight(1), contentAlignment: .center) {
                            if page.value == 0 { LinuxStylesControls(open: open, narrow: narrow, said: said) }
                            else { LinuxLabel("\(linuxPages[page.value].0): nothing here. Choose General for the controls.") }
                        }
                        // Plasma's settings pages end in a bar with Reset and Apply.
                        if l.style == .breeze { LinuxFooter(start: { LinuxButton("Reset") { said.value = "Reset, below" } }, end: { LinuxButton("Apply") { said.value = "Apply, below" } }) }
                    }
                }
            }
        }
    }
}

private let linuxPages: [(String, LinuxSign)] = [("General", .gear), ("Appearance", .appearance), ("Notifications", .bell), ("Sound", .sound), ("Keyboard", .keyboard), ("About", .info)]

@Composable
func LinuxStylesPane(compact: Bool, selected: Int, onSelect: @escaping (Int) -> Void) {
    let l = LocalLinuxLook.current, search = remember { TextFieldState() }
    // COSMIC's pane floats, with round corners; the others run to the window's edge.
    var m = Modifier.empty.width(compact ? 52 : 220).fillMaxHeight()
    if l.style == .cosmic { m = m.padding(compact ? 3 : 8).clip(.rounded(min(l.cardRadius * 2, 16))) }
    Column(m.background(l.sidebar).padding(compact ? (l.style == .cosmic ? 3 : 6) : 8).selectableGroup(), spacing: 2) {
        if !compact {
            if l.style != .cosmic { LinuxSearchField(search, modifier: Modifier.empty.fillMaxWidth()) }
            Spacer(Modifier.empty.height(6))
        }
        // The search field finds pages by name.
        let wanted = String(search.text).lowercased()
        for n in linuxPages.indices where wanted.isEmpty || linuxPages[n].0.lowercased().contains(wanted) {
            key(n) {
                if n == 3 && !compact { LinuxSideHeading("Input and output") }
                LinuxSideRow(linuxPages[n].0, selected: selected == n, icon: linuxPages[n].1, compact: compact) { onSelect(n) }
            }
        }
    }
}

@Composable
func LinuxStylesControls(open: String, narrow: Bool, said: MutableState<String>) {
    let l = LocalLinuxLook.current, scroll = rememberScrollState()
    let wifi = remember { mutableStateOf(true) }, quiet = remember { mutableStateOf(false) }, monday = remember { mutableStateOf(true) }, radio = remember { mutableStateOf(1) }
    let volume = remember { mutableStateOf(0.6) }, copies = remember { mutableStateOf(2) }, calendar = remember { mutableStateOf(0) }
    let day = remember { mutableStateOf(LinuxDate(2026, 12, 23)) }, at = remember { mutableStateOf(LinuxTime(14, 30)) }, asking = remember { mutableStateOf(open == "dialog") }
    let name = remember { TextFieldState(initialText: "Alex") }, empty = remember { TextFieldState() }
    let more = remember { mutableStateOf(true) }, view = remember { mutableStateOf(0) }, updates = remember { mutableStateOf(Set([0, 1])) }, ring = remember { FocusRequester() }
    let wide: CGFloat = narrow ? 120 : 220
    Row(Modifier.empty.fillMaxSize()) {
        Column(Modifier.empty.weight(1).fillMaxHeight().verticalScroll(scroll).padding(horizontal: narrow ? 8 : 24, vertical: 16), spacing: l.spacing + 6, horizontalAlignment: .center) {
            if l.style == .cosmic { Box(Modifier.empty.widthIn(max: 640).fillMaxWidth()) { Text("General", size: l.font * 2, fontWeight: .bold, color: l.text) } }
            LinuxGroup("Date and time", modifier: Modifier.empty.widthIn(max: 640)) {
                LinuxRow("Date", subtitle: "Type it or choose it", first: true) { LinuxDateField(day.value, open: open == "date", today: LinuxDate(2026, 12, 23)) { day.value = $0 } }
                LinuxRow("Time", subtitle: "24 hour clock") { LinuxTimeField(at.value, open: open == "time") { at.value = $0 } }
            }
            LinuxGroup("Switches and choices", modifier: Modifier.empty.widthIn(max: 640)) {
                LinuxRow("Reminders", first: true, modifier: Modifier.empty.focusRequester(ring), onClick: { wifi.value.toggle() }) { LinuxSwitch(wifi.value) { wifi.value = $0 } }
                LinuxRow("Do not disturb") { LinuxSwitch(quiet.value) { quiet.value = $0 } }
                LinuxRow("Week starts on Monday") { LinuxCheckbox(monday.value, "Yes") { monday.value = $0 } }
                LinuxRow("Repeat") {
                    let choices: () -> Void = { for (n, t) in ["Never", "Daily", "Weekly"].enumerated() { key(n) { LinuxRadio(radio.value == n, t) { radio.value = n } } } }
                    if narrow { Column(Modifier.empty.selectableGroup()) { choices() } } else { Row(Modifier.empty.selectableGroup(), spacing: 14) { choices() } }
                }
                LinuxRow("Calendar") { LinuxDropDown(["Personal", "Work", "Family"], selected: calendar.value, label: "Calendar", width: narrow ? 120 : 160, open: open == "dropdown") { calendar.value = $0 } }
                LinuxRow("Volume") { LinuxSlider(volume.value, label: "Volume", ticks: l.style == .breeze ? 10 : 0, modifier: Modifier.empty.width(wide)) { volume.value = $0 } }
                LinuxRow("Download", subtitle: "Follows the volume") { LinuxProgressBar(volume.value, modifier: Modifier.empty.width(wide)) }
                LinuxRow("Copies") { LinuxNumberField(copies.value, in: 1...99, label: "copies") { copies.value = $0 } }
            }
            LinuxGroup("Text", modifier: Modifier.empty.widthIn(max: 640)) {
                LinuxRow("Name", first: true) { LinuxTextField(name, modifier: Modifier.empty.width(narrow ? 140 : 240), onSubmit: { said.value = "Name entered" }) }
                LinuxRow("Nickname") { LinuxTextField(empty, placeholder: "Optional", modifier: Modifier.empty.width(narrow ? 140 : 240)) }
            }
            LinuxGroup("Buttons", modifier: Modifier.empty.widthIn(max: 640)) {
                LinuxRow("Menu of actions", first: true) { LinuxMenu("Menu", items: ["New window", "Preferences", "About"], open: open == "menu") { said.value = "Menu item \($0 + 1)" } }
                FlowRow(Modifier.empty.fillMaxWidth().padding(12), horizontalArrangement: .spacedBy(8), verticalArrangement: .spacedBy(8), itemVerticalAlignment: .center) {
                    LinuxTooltip("Saves the settings") { LinuxButton("Apply", kind: .suggested) { said.value = "Applied" } }
                    LinuxButton("Reset") { said.value = "Reset" }
                    LinuxButton("Delete", kind: .destructive) { asking.value = true }
                    LinuxButton("Help", kind: .flat) { said.value = "Help" }
                    LinuxButton("Switched off", enabled: false) {}
                }
            }
            LinuxGroup("More rows", modifier: Modifier.empty.widthIn(max: 640)) {
                LinuxExpanderRow("Network", subtitle: "Two connections", first: true, expanded: more.value, onToggle: { more.value = $0 }) {
                    LinuxRow("Home") { LinuxIconButton("Settings for Home", draw: { LinuxSign.gear.draw($0, l.text) }) { said.value = "Settings for Home" } }
                    LinuxRow("Office") { LinuxIconButton("Settings for Office", draw: { LinuxSign.gear.draw($0, l.text) }) { said.value = "Settings for Office" } }
                }
                LinuxRow("View") { LinuxTabs(["Details", "Sound", "Keys"], selected: view.value, icons: [.info, .sound, .keyboard], minWidth: narrow ? 40 : 80) { view.value = $0 } }
            }
            Column(Modifier.empty.widthIn(max: 640).fillMaxWidth(), spacing: 6) {
                LinuxToolbar([LinuxToolbarItem("Clear", icon: .clear) { updates.value = [] }, LinuxToolbarItem("Select All", icon: .selectAll) { updates.value = [0, 1, 2] },
                              LinuxToolbarItem("Refresh", icon: .refresh) { said.value = "Refresh" }, LinuxToolbarItem("Install", icon: .download) { said.value = "Install" }])
                LinuxTable(["Name", "New Version"], count: 3, checked: { updates.value.contains($0) }, onCheck: { if $1 { updates.value.insert($0) } else { updates.value.remove($0) } }) { row, column in
                    column == 0 ? [("editor", "Writes text"), ("player", "Plays music"), ("viewer", "Shows pictures")].map { ($0.0, Optional($0.1)) }[row] : (["2.4.1", "1.9.0", "46.2"][row], nil)
                }
                LinuxLabel("\(updates.value.count) updates selected", dim: true)
            }
        }
        LinuxScrollbar(scroll)
        // For pictures: keys are what move focus, so say so before asking for it.
        let input = LocalInputModeManager.current
        LaunchedEffect(open) { _ in
            guard open == "focus" else { return }
            _ = input.requestInputMode(.keyboard)
            _ = await withFrameNanos()
            ring.requestFocus()
        }
        if asking.value {
            LinuxDialog(title: "Delete the calendar?", onDismiss: { asking.value = false }, buttons: {
                LinuxButton("Cancel") { asking.value = false }
                LinuxButton("Delete", kind: .destructive) { asking.value = false; said.value = "Deleted" }
            }) { LinuxLabel("Its events go with it.") }
        }
    }
}
