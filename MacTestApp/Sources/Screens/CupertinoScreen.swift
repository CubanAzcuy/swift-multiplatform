import UIKit
import SwiftMultiplatform
import SwiftMultiplatformCupertino
import SwiftMultiplatformMaterial3

/// The Cupertino component catalog, as an iOS app would use it: a TabView with a Settings-style
/// NavigationStack, a controls gallery and presentations. `MC_CUPERTINO_TAB=<n>` opens a tab;
/// `MC_CUPERTINO_SHOW=sheet|alert|dialog|menu|push` opens a presentation at launch (screenshots).
@Composable
func CupertinoScreen() {
    let env = ProcessInfo.processInfo.environment
    let tab = remember { mutableStateOf(Int(env["MC_CUPERTINO_TAB"] ?? "0") ?? 0) }
    // Dark mode, contrast and tint from the Settings tab, for the whole catalog.
    let system = LocalColorScheme.current
    let dark = remember { mutableStateOf(system.isDark) }
    let contrast = remember { mutableStateOf(false) }
    let tintIndex = remember { mutableStateOf(0) }
    LaunchedEffect(system.isDark) { _ in dark.value = system.isDark }
    LaunchedEffect("cycle") { _ in                     // MC_CUPERTINO_CYCLE=<ms>: opens the tabs one after another, to measure it
        guard let ms = env["MC_CUPERTINO_CYCLE"].flatMap(UInt64.init) else { return }
        while !Task.isCancelled { try? await Task.sleep(nanoseconds: ms * 1_000_000); tab.value = (tab.value + 1) % 4 }
    }
    let tints: [UIColor] = [.systemBlue, .systemPink, .systemOrange, .systemPurple, .systemGreen]
    let theme = ColorScheme.resolve(UITraitCollection(userInterfaceStyle: dark.value ? .dark : .light),
                                    elevated: false, highContrast: contrast.value, tint: tints[tintIndex.value])
    ComposeTheme(colorScheme: theme) {
    CompositionLocalProvider(LocalTint.provides(theme.tint), LocalHighContrast.provides(contrast.value)) {
    TabView(selection: tab, preloadsTabs: true) {
        Tab("Settings", systemImage: "gearshape") { SettingsTab(dark: dark, contrast: contrast, tintIndex: tintIndex) }
        Tab("Controls", systemImage: "slider.horizontal.3") { ControlsTab() }
        Tab("Present", systemImage: "rectangle.stack", badge: "3") { PresentTab() }
        Tab("More", systemImage: "square.grid.2x2") { MoreTab() }
    }
    }
    }
}

@Composable
func SettingsTab(dark: MutableState<Bool> = mutableStateOf(false), contrast: MutableState<Bool> = mutableStateOf(false),
                 tintIndex: MutableState<Int> = mutableStateOf(0)) {
    NavigationStack(swipeToGoBack: false, onBack: LabActions.back) {
        SettingsRoot(dark: dark, contrast: contrast, tintIndex: tintIndex)
    }
}

@Composable
func SettingsRoot(dark: MutableState<Bool>, contrast: MutableState<Bool>, tintIndex: MutableState<Int>) {
    NavigationTitle("Settings")
    @Remembered var airplane = false
    @Remembered var wifi = true
    @Remembered var search = ""
    let nav = LocalNavigationController.current
    LaunchedEffect("push") { _ in
        if ProcessInfo.processInfo.environment["MC_CUPERTINO_SHOW"] == "push" {
            nav?.push { WiFiPage(wifi: $wifi) }
        }
    }
    let theme = LocalColorScheme.current
    let body = LocalTypography.current
        Form {
            Row(Modifier.listRow(hidesBackground: true).padding(top: 8), spacing: 10, verticalAlignment: .center) {
                Box(Modifier.weight(1)) { SearchField(text: $search) }
                Icon(systemName: "mic.fill", contentDescription: "Dictate", pointSize: 17, tint: theme.secondaryLabel)
            }
            // Apple Account header card, its own inset-grouped section.
            Section {
                ListRow(modifier: Modifier.layoutId(ListRowInfo(fullBleed: true, separatorInset: 55)),
                        onClick: { MainActor.assumeIsolated { nav?.push { DetailPage(title: "Apple Account") } } },
                        trailing: {
                    Icon(systemName: "chevron.right", contentDescription: nil, pointSize: 14, weight: .semibold,
                         tint: theme.tertiaryLabel)
                }, content: {
                    Row(spacing: 12, verticalAlignment: .center) {
                        Box(Modifier.size(60).background(theme.gray4, shape: .circle), contentAlignment: .center) {
                            Icon(systemName: "person.crop.circle.fill", contentDescription: nil, pointSize: 40,
                                 tint: Color(1, 1, 1))
                        }
                        Column(spacing: 2) {
                            Text("Apple Account", style: body.headline)
                            Text("Apple Account, iCloud+, and more", style: body.subheadline,
                                 color: theme.secondaryLabel)
                        }
                    }
                })
            }
            Section("Appearance") {
                Toggle(isOn: dark,
                       modifier: Modifier.layoutId(ListRowInfo(fullBleed: false, separatorInset: 55)),
                       accessibilityLabel: "Dark Mode") {
                    SettingsTileRow("moon.fill", theme.indigo, "Dark Mode")
                }
                Toggle(isOn: contrast,
                       modifier: Modifier.layoutId(ListRowInfo(fullBleed: false, separatorInset: 55)),
                       accessibilityLabel: "Increase Contrast") {
                    SettingsTileRow("circle.lefthalf.filled", theme.gray, "Increase Contrast")
                }
                ListRow(modifier: Modifier.layoutId(ListRowInfo(fullBleed: true, separatorInset: 55)),
                        trailing: {
                    Row(spacing: 9, verticalAlignment: .center) {
                        for (i, c) in [theme.blue, theme.pink, theme.orange, theme.purple, theme.green].enumerated() {
                            TintSwatch(c, selected: tintIndex.value == i) { tintIndex.value = i }
                        }
                    }
                }, content: { SettingsTileRow("paintpalette.fill", theme.pink, "Accent Tint") })
            }
            Section {
                Toggle(isOn: $airplane,
                       modifier: Modifier.layoutId(ListRowInfo(fullBleed: false, separatorInset: 55)),
                       accessibilityLabel: "Airplane Mode") {
                    SettingsTileRow("airplane", theme.orange, "Airplane Mode")
                }
                SettingsLinkRow("Wi-Fi", tile: "wifi", tileColor: theme.blue, value: wifi ? "HomeNet" : "Off") {
                    WiFiPage(wifi: $wifi)
                }
                SettingsLinkRow("Bluetooth", tile: "dot.radiowaves.left.and.right", tileColor: theme.blue, value: "On") {
                    DetailPage(title: "Bluetooth")
                }
                SettingsLinkRow("Cellular", tile: "antenna.radiowaves.left.and.right", tileColor: theme.green) {
                    DetailPage(title: "Cellular")
                }
                SettingsLinkRow("Personal Hotspot", tile: "personalhotspot", tileColor: theme.green) {
                    DetailPage(title: "Personal Hotspot")
                }
            }
            Section {
                SettingsLinkRow("Battery", tile: "battery.100percent", tileColor: theme.green) {
                    DetailPage(title: "Battery")
                }
            }
            Section("General", footer: "Updates download automatically when connected to Wi-Fi.") {
                SettingsLinkRow("General", tile: "gearshape.fill", tileColor: theme.gray) { DetailPage(title: "General") }
                SettingsLinkRow("Accessibility", tile: "accessibility", tileColor: theme.blue) { DetailPage(title: "Accessibility") }
                SettingsLinkRow("Standby", tile: "moon.stars.fill", tileColor: theme.teal) { DetailPage(title: "Standby") }
                SettingsLinkRow("Camera", tile: "camera.fill", tileColor: theme.gray) { DetailPage(title: "Camera") }
                SettingsLinkRow("Display & Brightness", tile: "sun.max.fill", tileColor: theme.blue) {
                    DetailPage(title: "Display & Brightness")
                }
                SettingsLinkRow("Privacy & Security", tile: "hand.raised.fill", tileColor: theme.blue) {
                    DetailPage(title: "Privacy & Security")
                }
            }
            Section {
                ListButton("Sign Out", role: .destructive) {}
            }
        }
}

/// iOS 26 Settings icon tile: 29×29 continuous squircle (corner radius 7) with a white medium glyph.
@Composable
func SettingsTile(_ systemImage: String, _ color: Color) {
    Box(Modifier.size(29).background(color, shape: .continuous(7)), contentAlignment: .center) {
        Icon(systemName: systemImage, contentDescription: nil, pointSize: 17, weight: .medium, tint: Color(1, 1, 1))
    }
}

/// A Settings row label: the icon tile then the title (10 pt gap, as in Settings).
@Composable
func SettingsTileRow(_ systemImage: String, _ tileColor: Color, _ title: String) {
    Row(spacing: 10, verticalAlignment: .center) {
        SettingsTile(systemImage, tileColor)
        Text(title, style: LocalTypography.current.body)
    }
}

/// A Settings link row: 29 pt tile, title, optional trailing value and chevron; the separator insets to
/// the text (16 cell padding + 29 tile + 10 gap), not to the icon.
@Composable
func SettingsLinkRow(_ title: String, tile: String, tileColor: Color, value: String? = nil,
                     destination: @escaping () -> Void) {
    let nav = LocalNavigationController.current
    ListRow(value: value, showsChevron: true,
            modifier: Modifier.layoutId(ListRowInfo(fullBleed: true, separatorInset: 55)),
            onClick: { MainActor.assumeIsolated { nav?.push(destination) } },
            content: { SettingsTileRow(tile, tileColor, title) })
}

/// One accent-color swatch of the tint picker: a 26 pt circle, checkmarked when selected.
@Composable
func TintSwatch(_ color: Color, selected: Bool, select: @escaping () -> Void) {
    let colors = LocalColorScheme.current
    Box(Modifier.size(26).background(color, shape: .circle)
            .border(2, selected ? colors.label : Color.clear, shape: .circle)
            .clickable(role: .button) { select() }, contentAlignment: .center) {
        if selected {
            Icon(systemName: "checkmark", contentDescription: "Selected", pointSize: 11, weight: .bold,
                 tint: Color(1, 1, 1))
        }
    }
}

@Composable
func WiFiPage(wifi: MutableState<Bool>) {
    NavigationTitle("Wi-Fi", displayMode: .inline)
    ToolbarItems(trailing: { ToolbarButton("Edit") {} })
    let networks = ["Home", "Office 5G", "Café Guest", "Library", "Airport Free WiFi"]
    @Remembered var joined = "Home"
    List {
        Section {
            Toggle("Wi-Fi", isOn: wifi)
            if wifi.value {
                ListRow(title: joined, systemImage: "checkmark", iconColor: .blue, trailing: {
                    Icon(systemName: "wifi", contentDescription: nil, pointSize: 17)
                })
            }
        }
        if wifi.value {
            Section("Networks") {
                for n in networks where n != joined {
                    ListRow(title: n, onClick: { joined = n }, trailing: {
                        Icon(systemName: "lock.fill", contentDescription: nil, pointSize: 13, tint: .gray)
                        Icon(systemName: "wifi", contentDescription: nil, pointSize: 17)
                    })
                }
            }
        }
        Section(footer: "Known networks will be joined automatically.") {
            Picker("Ask to Join Networks", selection: remember { mutableStateOf("Notify") }, options: ["Off", "Notify", "Ask"]) { $0 }
        }
    }
}

@Composable
func DetailPage(title: String) {
    Recompositions.track("DetailPage \(title)")
    NavigationTitle(title, displayMode: .inline)
    @Remembered var on = true
    Form {
        Section("Options") {
            Toggle("Enabled", isOn: $on)
            LabeledContent("Version", value: "26.2")
            NavigationLink("More", systemImage: "ellipsis.circle", iconColor: .purple) { DetailPage(title: "More") }
            NavigationLink("Cover (swipe down)", systemImage: "rectangle.bottomthird.inset.filled", iconColor: .green, presentation: .cover) {
                DetailPage(title: "Cover")
            }
            NavigationLink("Unsaved changes", systemImage: "exclamationmark.triangle", iconColor: .orange) { UnsavedPage() }
        }
        Section {
            DisclosureGroup("Advanced") {
                Text("Hidden settings live here.", color: .gray)
            }
        }
    }
}

/// `BackHandler`: the back button, the swipe and `dismiss()` all ask first.
@Composable
func UnsavedPage() {
    NavigationTitle("Unsaved changes", displayMode: .inline)
    @Remembered var edited = true
    @Remembered var asking = false
    let dismiss = LocalDismiss.current
    BackHandler(enabled: edited) { asking = true }
    Form { Section { Toggle("Edited", isOn: $edited); ListButton("Done") { dismiss() } } }
    Alert("Discard changes?", isPresented: $asking, actions: [
        AlertAction("Keep editing", role: .cancel) {},
        AlertAction("Discard", role: .destructive) { edited = false; DispatchQueue.main.async { dismiss() } },
    ])
}

@Composable
func ControlsTab() {
    @Remembered var on = true
    @Remembered var volume = 0.4
    @Remembered var stepped = 3.0
    @Remembered var count = 2
    @Remembered var segment = 1
    @Remembered var flavor = "Vanilla"
    @Remembered var page = 1
    @Remembered var name = ""
    @Remembered var password = ""
    @Remembered var date = Date(timeIntervalSince1970: 1_798_000_000)
    @Remembered var color = Color(0.2, 0.5, 1)
    NavigationStack(swipeToGoBack: false, onBack: LabActions.back) {
        NavigationTitle("Controls")
        Form {
            Section("Toggles") {
                Toggle("Switch", isOn: $on)
                Toggle("Tinted", isOn: $on, tint: .orange)
                Toggle("Disabled", isOn: .constant(true), enabled: false)
                Toggle("Checkbox", isOn: $on, style: .checkbox)
            }
            Section("Sliders & steppers") {
                Slider(value: $volume, minimumValueLabel: { Icon(systemName: "speaker.fill", contentDescription: nil, pointSize: 15, tint: .gray) },
                       maximumValueLabel: { Icon(systemName: "speaker.wave.3.fill", contentDescription: nil, pointSize: 15, tint: .gray) })
                Slider(value: $stepped, in: 0...10, step: 1)
                Stepper("Quantity: \(count)", value: $count, in: 0...10)
                ProgressView("Downloading", value: volume)
            }
            Section("Pickers") {
                SegmentedControl(selection: $segment, segments: ["Day", "Week", "Month", "Year"])
                Picker("Flavor", selection: $flavor, options: ["Vanilla", "Chocolate", "Strawberry"]) { $0 }
                DatePicker("Date", selection: $date)
                ColorPicker("Color", selection: $color)
                Box(Modifier.fillMaxWidth(), contentAlignment: .center) { PageControl(numberOfPages: 5, currentPage: $page) }
            }
            Section("Text input") {
                TextField("Name", text: $name)
                TextField("Name, no word suggestions", text: $name, keyboardOptions: KeyboardOptions(showsSuggestions: false))
                TextField("Name, suggestions but no correcting", text: $name, keyboardOptions: KeyboardOptions(autoCorrectEnabled: false, showsSuggestions: true))
                SecureField("Password", text: $password)
            }
            Section("Buttons") {
                Row(spacing: 10) {
                    Button("Filled") {}
                    Button("Tinted", style: .tinted) {}
                    Button("Gray", style: .gray) {}
                    Button("Plain", style: .plain) {}
                }
                Row(spacing: 16, verticalAlignment: .center) {
                    Menu("Menu", systemImage: "ellipsis.circle", items: [
                        MenuItem("Copy", systemImage: "doc.on.doc") {}, MenuItem("Share", systemImage: "square.and.arrow.up") {},
                        .divider, MenuItem("Delete", systemImage: "trash", role: .destructive) {}])
                    ShareLink(items: ["SwiftMultiplatform"])
                    Link("Apple", destination: URL(string: "https://www.apple.com")!)
                    ActivityIndicator()
                }
            }
        }
    }
}

@Composable
func PresentTab() {
    let show = ProcessInfo.processInfo.environment["MC_CUPERTINO_SHOW"]
    @Remembered var sheet = show == "sheet"
    @Remembered var alert = show == "alert"
    @Remembered var dialog = show == "dialog"
    @Remembered var menu = show == "menu"
    @Remembered var last = "—"
    NavigationStack(swipeToGoBack: false, onBack: LabActions.back) {
        NavigationTitle("Presentations")
        List {
            Section(footer: "Last action: \(last)") {
                ListButton("Show Sheet", systemImage: "rectangle.bottomhalf.inset.filled") { sheet = true }
                ListButton("Show Alert", systemImage: "exclamationmark.bubble") { alert = true }
                ListButton("Show Confirmation Dialog", systemImage: "list.bullet.rectangle") { dialog = true }
                ContextMenu(items: [MenuItem("Copy", systemImage: "doc.on.doc") { last = "Copy" },
                                    MenuItem("Delete", systemImage: "trash", role: .destructive) { last = "Delete" }]) {
                    Text("Long-press for a context menu", color: .gray)
                }
                Box { Menu(items: [MenuItem("Rename") { last = "Rename" }, MenuItem("Duplicate") { last = "Duplicate" }]) {
                    Text("Open menu", color: .blue)
                } }
            }
        }
        Sheet(isPresented: $sheet, detents: [.medium, .large]) {
            SheetContent()
        }
        Alert("Delete Photo?", isPresented: $alert, message: "This photo will be deleted from all your devices.",
              actions: [.cancel { last = "Cancel" }, .destructive("Delete") { last = "Delete" }])
        ConfirmationDialog("Photo", isPresented: $dialog, message: "Choose an action",
                           actions: [AlertAction("Save to Files") { last = "Save" }, AlertAction("Duplicate") { last = "Duplicate" },
                                     .destructive("Delete") { last = "Delete" }, .cancel()])
        if menu {
            Box(Modifier.fillMaxSize()) {
                MenuPopup(items: [MenuItem("Copy", systemImage: "doc.on.doc") {}, MenuItem("Paste", systemImage: "doc.on.clipboard") {},
                                  .divider, MenuItem("Delete", systemImage: "trash", role: .destructive) {}],
                          isPresented: $menu, offset: CGPoint(x: 40, y: 200))
            }
        }
    }
}

@Composable
func SheetContent() {
    let dismiss = LocalDismiss.current
    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(20), spacing: 14) {
        Row(verticalAlignment: .center) {
            Text("Sheet", modifier: Modifier.weight(1), size: 22, fontWeight: .bold)
            Button("Done", style: .plain) { dismiss() }
        }
        Text("Drag the sheet between medium and large, or scroll this content: at the top, pulling down moves the sheet.", color: .gray)
        for i in 1...20 { Text("Row \(i)") }
    }
}

/// Swipe actions, refreshable, gauges, group boxes, control groups, full-screen cover, empty states.
let demoInbox = ["Lunch tomorrow?", "Invoice #2041", "Build passed", "Weekend plans", "Design review"]

@Composable
func MoreTab() {
    let refreshes = remember { mutableStateOf(0) }
    let cover = remember { mutableStateOf(ProcessInfo.processInfo.environment["MC_CUPERTINO_SHOW"] == "cover") }
    NavigationStack(swipeToGoBack: false, onBack: LabActions.back) {
        NavigationTitle("More")
        Refreshable(action: { @MainActor in
            try? await Task.sleep(nanoseconds: 900_000_000)
            refreshes.value += 1
        }) {
            List {
                InboxSection(refreshes: refreshes.value)
                StatusSection()
                GroupsSection()
                Section {
                    ListButton("Show Full-Screen Cover", systemImage: "rectangle.inset.filled") { cover.value = true }
                }
            }
        }
        FullScreenCover(isPresented: cover, swipeToDismiss: true) { CoverContent() }
    }
}

@Composable
func InboxSection(refreshes: Int) {
    let mail = remember { mutableStateOf(demoInbox) }
    let flagged = remember { mutableStateOf(Set<String>()) }
    Section("Inbox — swipe rows", footer: "Pulled to refresh \(refreshes) time(s).") {
        // Keyed, so that a row's swipe stays with its message.
        for m in mail.value {
            key(m) {
                let isFlagged = flagged.value.contains(m)
                let flag = SwipeAction(isFlagged ? "Unflag" : "Flag", systemImage: "flag.fill", tint: Color.orange) {
                    if isFlagged { _ = flagged.value.remove(m) } else { _ = flagged.value.insert(m) }
                }
                let delete = SwipeAction("Delete", systemImage: "trash", role: .destructive) { mail.value.removeAll { $0 == m } }
                let archive = SwipeAction("Archive", systemImage: "archivebox", tint: Color.purple) { mail.value.removeAll { $0 == m } }
                SwipeActionsRow(leading: [flag], trailing: [delete, archive]) {
                    ListRow(title: m, systemImage: isFlagged ? "flag.fill" : "envelope", iconColor: isFlagged ? Color.orange : Color.blue)
                }
            }
        }
        if mail.value.isEmpty {
            ListButton("Restore inbox") { mail.value = demoInbox }
        }
    }
}

@Composable
func StatusSection() {
    Section("Status") {
        Box(Modifier.padding(vertical: 12)) {
            Gauge(value: 0.62, label: "Storage", tint: Color.indigo)
        }
        Row(Modifier.padding(vertical: 12), spacing: 20, verticalAlignment: .center) {
            Gauge(value: 0.7, style: .accessoryCircularCapacity, currentValueLabel: "70", tint: Color.green)
            Gauge(value: 0.35, style: .accessoryCircular, currentValueLabel: "35", tint: Color.orange)
        }
    }
}

@Composable
func GroupsSection() {
    let notes = remember { mutableStateOf("Type multi-line notes here.") }
    Section("Groups") {
        Column(Modifier.padding(vertical: 12), spacing: 12) {
            GroupBox("Group box") { Text("Secondary background, rounded corners.") }
            let items: [(title: String?, systemImage: String?, action: () -> Void)] = [
                (nil, "arrow.uturn.backward", {}), (nil, "arrow.uturn.forward", {}), (nil, "square.and.arrow.up", {})]
            ControlGroup(items: items)
        }
    }
    Section("Text editor") {
        Box(Modifier.padding(vertical: 8)) { TextEditor(text: notes) }
    }
}

@Composable
func CoverContent() {
    let dismiss = LocalDismiss.current
    Column(Modifier.fillMaxSize().padding(top: 60)) {
        Row(Modifier.fillMaxWidth().padding(horizontal: 20)) {
            Spacer(Modifier.weight(1))
            Button("Close") { dismiss() }
        }
        ContentUnavailableView("No Downloads", systemImage: "arrow.down.circle",
                               description: "Movies and shows you download appear here.")
    }
}
