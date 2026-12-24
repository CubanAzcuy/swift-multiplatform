import ComposeFoundation
import ComposeLinuxStyles
import MetalCompose
import MetalComposeRuntime

/// Every control of ComposeLinuxStyles, in the running desktop's look to begin with; any of the four can be chosen.
/// `open` shows one popup from the start, for pictures: "date", "time", "menu", "dropdown" or "dialog".
@Composable
func LinuxStylesScreen(look: LinuxStyle? = nil, dark: Bool? = nil, open: String = "") {
    let chosen = remember { mutableStateOf(look) }, night = remember { mutableStateOf(dark) }
    LinuxTheme(style: chosen.value, dark: night.value) {
        let l = LocalLinuxLook.current
        BoxWithConstraints(Modifier.empty.fillMaxSize().background(l.window)) { size in
            Column(Modifier.empty.fillMaxSize()) {
                LinuxHeaderBar(middle: {
                    LinuxTabs(["GNOME", "KDE", "COSMIC", "Cinnamon"], selected: LinuxStyle.allCases.firstIndex(of: l.style) ?? 0) { chosen.value = LinuxStyle.allCases[$0] }
                }, start: { LinuxLabel("Styles", heading: true) }, end: {
                    LinuxLabel("Dark")
                    LinuxSwitch(l.dark) { night.value = $0 }
                })
                Row(Modifier.empty.fillMaxWidth().weight(1)) {
                    if size.maxW >= 700 { LinuxStylesPane() }
                    LinuxStylesControls(open: open)
                }
            }
        }
    }
}

@Composable
func LinuxStylesPane() {
    let l = LocalLinuxLook.current, page = remember { mutableStateOf(0) }, search = remember { TextFieldState() }
    Column(Modifier.empty.width(220).fillMaxHeight().background(l.sidebar).padding(8).selectableGroup(), spacing: 2) {
        LinuxSearchField(search, modifier: Modifier.empty.fillMaxWidth())
        Spacer(Modifier.empty.height(6))
        for (n, name) in ["General", "Appearance", "Notifications", "Sound", "Keyboard", "About"].enumerated() {
            key(n) { LinuxSideRow(name, selected: page.value == n) { page.value = n } }
        }
    }
}

@Composable
func LinuxStylesControls(open: String) {
    let l = LocalLinuxLook.current, scroll = rememberScrollState()
    let wifi = remember { mutableStateOf(true) }, quiet = remember { mutableStateOf(false) }, monday = remember { mutableStateOf(true) }, radio = remember { mutableStateOf(1) }
    let volume = remember { mutableStateOf(0.6) }, copies = remember { mutableStateOf(2) }, calendar = remember { mutableStateOf(0) }, said = remember { mutableStateOf("Nothing yet") }
    let day = remember { mutableStateOf(LinuxDate(2026, 12, 23)) }, at = remember { mutableStateOf(LinuxTime(14, 30)) }, asking = remember { mutableStateOf(open == "dialog") }
    let name = remember { TextFieldState(initialText: "Alex") }, empty = remember { TextFieldState() }
    Box(Modifier.empty.fillMaxSize()) {
        Column(Modifier.empty.fillMaxSize().verticalScroll(scroll).padding(horizontal: 24, vertical: 16), spacing: l.spacing + 6, horizontalAlignment: .center) {
            LinuxGroup("Date and time", modifier: Modifier.empty.widthIn(max: 640)) {
                LinuxRow("Date", subtitle: "Type it or choose it", first: true) { LinuxDateField(day.value, open: open == "date", today: LinuxDate(2026, 12, 23)) { day.value = $0 } }
                LinuxRow("Time", subtitle: "24 hour clock") { LinuxTimeField(at.value, open: open == "time") { at.value = $0 } }
            }
            LinuxGroup("Switches and choices", modifier: Modifier.empty.widthIn(max: 640)) {
                LinuxRow("Reminders", first: true, onClick: { wifi.value.toggle() }) { LinuxSwitch(wifi.value) { wifi.value = $0 } }
                LinuxRow("Do not disturb") { LinuxSwitch(quiet.value) { quiet.value = $0 } }
                LinuxRow("Week starts on Monday") { LinuxCheckbox(monday.value, "Yes") { monday.value = $0 } }
                LinuxRow("Repeat") {
                    Row(Modifier.empty.selectableGroup(), spacing: 14) {
                        for (n, t) in ["Never", "Daily", "Weekly"].enumerated() { key(n) { LinuxRadio(radio.value == n, t) { radio.value = n } } }
                    }
                }
                LinuxRow("Calendar") { LinuxDropDown(["Personal", "Work", "Family"], selected: calendar.value, label: "Calendar", open: open == "dropdown") { calendar.value = $0 } }
                LinuxRow("Volume") { LinuxSlider(volume.value, label: "Volume", modifier: Modifier.empty.width(220)) { volume.value = $0 } }
                LinuxRow("Download") { LinuxProgressBar(volume.value, modifier: Modifier.empty.width(220)) }
                LinuxRow("Copies") { LinuxNumberField(copies.value, in: 1...99, label: "copies") { copies.value = $0 } }
            }
            LinuxGroup("Text", modifier: Modifier.empty.widthIn(max: 640)) {
                LinuxRow("Name", first: true) { LinuxTextField(name, modifier: Modifier.empty.width(240), onSubmit: { said.value = "Name entered" }) }
                LinuxRow("Nickname") { LinuxTextField(empty, placeholder: "Optional", modifier: Modifier.empty.width(240)) }
            }
            LinuxGroup("Buttons", modifier: Modifier.empty.widthIn(max: 640)) {
                LinuxRow(said.value, first: true) { LinuxMenu("Menu", items: ["New window", "Preferences", "About"], open: open == "menu") { said.value = "Menu item \($0 + 1)" } }
                Row(Modifier.empty.padding(12), spacing: 8, verticalAlignment: .center) {
                    LinuxTooltip("Saves the settings") { LinuxButton("Apply", kind: .suggested) { said.value = "Applied" } }
                    LinuxButton("Reset") { said.value = "Reset" }
                    LinuxButton("Delete", kind: .destructive) { asking.value = true }
                    LinuxButton("Help", kind: .flat) { said.value = "Help" }
                    LinuxButton("Off", enabled: false) {}
                }
            }
        }
        Box(Modifier.empty.fillMaxSize(), contentAlignment: .centerEnd) { LinuxScrollbar(scroll) }
        if asking.value {
            LinuxDialog(title: "Delete the calendar?", onDismiss: { asking.value = false }, buttons: {
                LinuxButton("Cancel") { asking.value = false }
                LinuxButton("Delete", kind: .destructive) { asking.value = false; said.value = "Deleted" }
            }) { LinuxLabel("Its events go with it.") }
        }
    }
}
