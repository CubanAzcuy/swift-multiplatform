import SwiftMultiplatform
import SwiftMultiplatformCupertino
import SwiftMultiplatformMaterial3
import UIKit

/// The margin of the pages shared with the other test apps.
let pagePadding: CGFloat = 80

/// The test app for Apple TV: components one after the other, driven with the remote.
@main
final class AppDelegate: UIResponder, UIApplicationDelegate {
    var window: UIWindow?
    func application(_ application: UIApplication, didFinishLaunchingWithOptions options: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        let w = UIWindow(frame: UIScreen.main.bounds)
        w.overrideUserInterfaceStyle = ProcessInfo.processInfo.environment["MC_LIGHT"] == "1" ? .light : .dark
        w.rootViewController = nativePage(ProcessInfo.processInfo.environment["MC_PAGE"] ?? "") ?? nativePage2(ProcessInfo.processInfo.environment["MC_PAGE"] ?? "") ?? ComposeUIViewController { OurPage() }
        w.makeKeyAndVisible()
        window = w
        return true
    }
}

@Composable
func TVScreen() {
    let taps = remember { mutableStateOf(0) }, on = remember { mutableStateOf(true) }, part = remember { mutableStateOf(0) }
    let colors = LocalColorScheme.current
    Column(Modifier.fillMaxSize().background(colors.background).padding(horizontal: 80, vertical: 60), spacing: 40) {
        Text("SwiftMultiplatform on Apple TV", style: LocalTypography.current.title2, color: colors.label)
        Row(spacing: 40, verticalAlignment: .center) {
            Button("Play") { taps.value += 1 }
            Button("Pressed \(taps.value) times") { taps.value += 1 }
            Button("Delete", role: .destructive) { taps.value = 0 }
        }
        SegmentedControl(selection: part, segments: ["Watch", "Listen", "Read"], modifier: .width(700))
        List {
            Section("Settings") {
                Toggle("Subtitles", isOn: on)
                ListRow(title: "Audio", value: "English", onClick: { taps.value += 1 })
                ListRow(title: "Quality", value: "4K", onClick: { taps.value += 1 })
            }
        }
    }
}

/// Ours, in the order and with the labels of Apple's in `NativePage.swift` (`MC_PAGE=ours`, `ours-list`).
@Composable
func OurPage() {
    switch ProcessInfo.processInfo.environment["MC_PAGE"] ?? "" {
    case "phone": PhoneServicesScreen()
    case "ours": OurControls()
    case "ours-list": OurList()
    case "ours-tabs": OurTabs()
    case "ours-over": OurOver()
    case "ours-long": OurLong()
    case "ours-cards": OurCards()
    case "ours-search": OurSearch()
    case "ours-scroll": OurScrollTabs(false)
    case "ours-side": OurScrollTabs(true)
    case "ours-basic": OurBasicField()
    case "ours-more": OurMore()
    default: TVScreen()
    }
}

@Composable
func OurControls() {
    @Remembered var part = 0
    @Remembered var on = true
    @Remembered var name = "Text"
    @Remembered var empty = ""
    Column(Modifier.fillMaxSize().background(LocalColorScheme.current.background).padding(horizontal: 80, vertical: 60), spacing: 40) {
        Row(spacing: 40, verticalAlignment: .center) {
            Button("Button") {}
            Button("Button", style: .gray) {}
            Button("Button", style: .borderedProminent) {}
            Button("Button", style: .plain) {}
            Button("Button", style: .borderless) {}
        }
        Row(spacing: 40, verticalAlignment: .center) {
            Button("Button", role: .destructive) {}
            Button("Button", style: .glass) {}
            Button("Button", style: .glassProminent) {}
            Button("Button", controlSize: .small) {}
            Button("Button", enabled: false) {}
        }
        SegmentedControl(selection: $part, segments: ["Watch", "Listen", "Read"], modifier: .width(700))
        Toggle("Subtitles", isOn: $on, modifier: .width(700))
        TextField("Name", text: $name, modifier: .width(700))
        TextField("Name", text: $empty, modifier: .width(700))
        ProgressView(value: 0.6, modifier: .width(700))
        Text("Holds \(name)")
    }
}

@Composable
func OurList() {
    @Remembered var on = true
    @Remembered var part = 0
    NavigationStack {
        NavigationTitle("Title")
        List {
            Section("Settings") {
                Toggle("Subtitles", isOn: $on)
                NavigationLink("Audio") { NavigationTitle("Audio"); Column(Modifier.fillMaxSize(), horizontalAlignment: .center) { Button("Audio page") {} } }
                Button("Quality") {}
                LabeledContent("Version", value: "26")
                SegmentedControl(selection: $part, segments: ["English", "German"])
            }
            Section("More", footer: "A footer") { ListButton("Delete", role: .destructive) {} }
        }
    }
}

@Composable
func OurTabs() {
    @Remembered var alert = false
    @Remembered var chosen = "Alert"
    TabView {
        Tab("Watch", systemImage: "play") {
            Box(Modifier.fillMaxSize(), contentAlignment: .center) { Button(chosen) { alert = true } }
            Alert("Title", isPresented: $alert, message: "A message under the title.",
                  actions: [AlertAction("OK") { chosen = "OK chosen" }, .cancel { chosen = "Cancel chosen" }, .destructive("Delete") { chosen = "Delete chosen" }])
        }
        Tab("Listen", systemImage: "music.note") { Box(Modifier.fillMaxSize(), contentAlignment: .center) { Text("Two") } }
        Tab("Read", systemImage: "book") { Box(Modifier.fillMaxSize(), contentAlignment: .center) { Text("Three") } }
    }
}

@Composable
func OurLong() {
    Column(Modifier.fillMaxSize().background(LocalColorScheme.current.background).padding(horizontal: 80, vertical: 60)) {
        LazyRow(Modifier.fillMaxWidth().padding(vertical: 30), horizontalArrangement: .spacedBy(40)) { scope in
            scope.items(count: 20) { i in Button("Card \(i)", modifier: .width(260)) {} }
        }
        List { Section { for i in 0..<40 { key(i) { Button("Row \(i)") {} } } } }
    }
}

@Composable
func OurOver() {
    @Remembered var fruit = "Pear"
    @Remembered var dialog = false
    @Remembered var sheet = false
    @Remembered var said = "Context"
    Column(Modifier.fillMaxSize().background(LocalColorScheme.current.background).padding(horizontal: 80, vertical: 60), spacing: 40) {
        Menu("Menu", items: [MenuItem("Copy") { said = "Copied" }, MenuItem("Share", systemImage: "square.and.arrow.up") {}, .divider, MenuItem("Delete", role: .destructive) {}])
        Picker("Fruit", selection: $fruit, options: ["Apple", "Pear", "Plum"]) { $0 }
        Button("Dialog") { dialog = true }
        Button("Sheet") { sheet = true }
        ContextMenu(items: [MenuItem("Held") { said = "Held it" }, MenuItem("Delete", role: .destructive) {}]) { Button(said) { said = "Pressed" } }
        ConfirmationDialog("Title", isPresented: $dialog, message: "A message.", actions: [AlertAction("One"), .destructive("Delete") {}])
        Sheet(isPresented: $sheet) {
            Column(spacing: 40, horizontalAlignment: .center) { Text("In the sheet"); Button("Done") { sheet = false } }
        }
    }
}

@Composable
func OurCards() {
    Column(Modifier.fillMaxSize().background(LocalColorScheme.current.background).padding(start: 80, top: 100, end: 80), spacing: 80) {
        Row(spacing: 40) {
            for i in 0..<3 {
                key(i) {
                    Button(action: {}, style: .card) {
                        Box(Modifier.size(400, 240).padding(24), contentAlignment: .bottomStart) {
                            Column { Text("Card \(i)"); Text("Second line", style: LocalTypography.current.caption1, color: LocalColorScheme.current.secondaryLabel) }
                        }
                    }
                }
            }
        }
        Row(spacing: 40) { for i in 0..<3 { key(i) { PosterButton("Poster \(i)", action: {}) { Image(uiImage: posterImage, contentDescription: nil, modifier: .size(400, 240)) } } } }
    }
}

@Composable
func OurSearch() {
    @Remembered var text = ""
    NavigationStack {
        Searchable(text: $text, prompt: "Films", suggestions: { Button("space") { text = "space" }; Button("sea") { text = "sea" } })
        Column(Modifier.fillMaxSize(), spacing: 40) {
            for r in 0..<2 { key(r) { Row(spacing: 40) { for i in 0..<4 { key(i) { Button(action: { text = "chosen" }, modifier: .width(400), style: .card) { Text("Result \(r * 4 + i) \(text)") } } } } } }
        }
    }
}

@Composable
func OurScrollTabs(_ side: Bool) {
    @Remembered var chosen = ""
    let row = { (n: String) in Button(chosen == n ? "\(n) chosen" : n) { chosen = n } }
    TabView(style: side ? .sidebarAdaptable : .automatic) {
        Tab("Watch", systemImage: "play") {
            LazyColumn(Modifier.fillMaxSize(), verticalArrangement: .spacedBy(40), horizontalAlignment: .center) { s in s.items(count: 12) { i in row("Row \(i)") } }
        }
        Tab("Listen", systemImage: "music.note") { Box(Modifier.fillMaxSize(), contentAlignment: .center) { row("Two") } }
        TabSection("Library") {
            Tab("Albums", systemImage: "square.stack") { Box(Modifier.fillMaxSize(), contentAlignment: .center) { row("Albums page") } }
            Tab("Artists", systemImage: "music.mic") { Box(Modifier.fillMaxSize(), contentAlignment: .center) { row("Artists page") } }
        }
    }
}

/// Buttons that go when they are pressed, a row read from the right, and the remote's play/pause.
@Composable
func OurMore() {
    @Remembered var left = [1, 2, 3]
    @Remembered var said = "Nothing"
    @Remembered var plays = 0
    Column(Modifier.fillMaxSize().background(LocalColorScheme.current.background).padding(80)
        .onPreviewKeyEvent { e in
            guard e.key == .MediaPlayPause else { return false }
            if e.type == .keyDown { plays += 1 }
            return true
        }, spacing: 40) {
        Row(spacing: 40) { for i in left { key(i) { Button("Gone \(i)") { left.removeAll { $0 == i } } } } }
        CompositionLocalProvider(LocalLayoutDirection.provides(.rtl)) {
            Row(Modifier.fillMaxWidth(), spacing: 40) { for n in ["First", "Second", "Third"] { key(n) { Button("\(n) item") { said = n } } } }
        }
        Text("Said \(said)")
        Text("Played \(plays)")
    }
}

@Composable
func OurBasicField() {
    @Remembered var text = "Plain"
    @Remembered var sent = "Nothing sent"
    Column(Modifier.fillMaxSize().background(LocalColorScheme.current.background).padding(80), spacing: 40) {
        Button("First") {}
        BasicTextField(value: text, onValueChange: { text = $0 }, modifier: .width(700), textStyle: TextStyle(size: 38),
                       keyboardActions: KeyboardActions(onDone: { sent = "Sent \(text)" }), singleLine: true)
        Text(sent)
        Text("Field holds \(text)")
    }
}
