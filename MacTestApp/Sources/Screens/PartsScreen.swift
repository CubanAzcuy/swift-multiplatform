import UIKit
import SwiftMultiplatform
import SwiftMultiplatformCupertino
import SwiftMultiplatformMaterial3
#if canImport(UniformTypeIdentifiers)
import UniformTypeIdentifiers
#endif

/// The smaller parts of SwiftUI's lists, controls, sheets and transitions, one page each.
func PartsScreen() {
    NavigationStack {
        NavigationTitle("New parts")
        List {
            Section("Lists") {
                NavigationLink("Badges and headers") { NavigationTitle("Badges and headers", displayMode: .inline); BadgesPart() }
                NavigationLink("Outline") { NavigationTitle("Outline", displayMode: .inline); OutlinePart() }
                NavigationLink("Index at the side") { NavigationTitle("Index", displayMode: .inline); IndexPart() }
            }
            Section("Controls") {
                NavigationLink("Labels, progress, placeholders") { NavigationTitle("Controls", displayMode: .inline); ControlsPart() }
                NavigationLink("Pickers and palette") { NavigationTitle("Pickers", displayMode: .inline); PickersPart() }
            }
            Section("Pages") {
                NavigationLink("Zoom transition") { ZoomGrid() }
                NavigationLink("Swipe from page to page") { NavigationTitle("Pages", displayMode: .inline); PagesPart() }
                NavigationLink("Sheet over a usable page") { NavigationTitle("Sheet", displayMode: .inline); SheetPart() }
                NavigationLink("What fits, and saving a file") { NavigationTitle("Fits", displayMode: .inline); FitsPart() }
            }
        }
    }
}

private func BadgesPart() {
    List {
        Section("Standard") {
            Text("Inbox", modifier: .badge(12)); Text("With a text", modifier: .badge("New")); Text("Prominent", modifier: .badge(7, prominence: .increased))
        }
        Section("Increased", headerProminence: .increased) { Text("A header that stands out") }
        Section(spacing: .compact) { Text("Close to the one above") }
    }
}

private struct Folder: Identifiable { var id: String; var children: [Folder]? }
private func OutlinePart() {
    let data = [Folder(id: "Work", children: [Folder(id: "Notes"), Folder(id: "Plans", children: [Folder(id: "This year"), Folder(id: "Next year")])]),
                Folder(id: "Home", children: [Folder(id: "Recipes")]), Folder(id: "Archive")]
    List { Section { OutlineGroup(data, children: \.children) { Label($0.id, systemImage: $0.children == nil ? "doc" : "folder") } } }
}

private func IndexPart() {
    List(style: .plain) {
        for l in "ABCDEFGHIJKLMNOPQRSTUVWXYZ".map(String.init) { key(l) { Section(l, indexLabel: l) { for i in 1..<6 { Text("\(l) \(i)") } } } }
    }
}

private func ControlsPart() {
    let loading = remember { mutableStateOf(true) }, dates = remember { mutableStateOf(Set<DateComponents>()) }, pasted = remember { mutableStateOf("Nothing pasted yet") }
    List {
        Section("Label styles") {
            Label("Title and icon", systemImage: "star"); Label("Title only", systemImage: "star", labelStyle: .titleOnly); Label("Icon only", systemImage: "star", labelStyle: .iconOnly)
        }
        Section("Progress") { ProgressView("Loading", value: 0.3, currentValueLabel: "30 %"); ProgressView(value: 0.3, style: .circular) }
        Section("Placeholder") {
            Toggle("Loading", isOn: loading)
            Redacted(reason: loading.value ? .placeholder : []) { Label("A title of some length", systemImage: "photo"); Text("Text that goes over more than one line, so that every line of it gets a bar.") }
        }
        #if !os(tvOS)
        Section("Clipboard") { PasteButton { pasted.value = $0.first ?? "" }; Text(pasted.value) }
        Section("Several days") { MultiDatePicker("Days", selection: dates, modifier: .fillMaxWidth().height(330)) }
        #endif
    }
}

private func PickersPart() {
    let one = remember { mutableStateOf("Medium") }, symbol = remember { mutableStateOf("heart") }
    List {
        Picker("Size", selection: one, options: ["Small", "Medium", "Large"], style: .navigationLink) { $0 }
        Section("Palette in a menu") {
            Menu("Menu with symbols", items: [.palette("Symbol", selection: symbol, options: ["star", "heart", "flag"], systemImage: { $0 }, label: { $0 }), MenuItem("Other") {}])
            Label(symbol.value, systemImage: symbol.value)
        }
    }
}

let partColors = [Color(0.9, 0.2, 0.2), Color(0.2, 0.7, 0.3), Color(0.2, 0.4, 0.9), Color(0.95, 0.6, 0.1), Color(0.6, 0.3, 0.8), Color(0.1, 0.7, 0.7)]

/// A grid whose cells grow into their page. `yellow` paints the page, to read the zoom's frame from a film; `plain`: nothing but that.
func ZoomGrid(yellow: Bool = false, plain: Bool = false) {
    let content = {
        NavigationTitle("Grid", displayMode: .inline)
        Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(16), spacing: 12) {
            for row in 0..<12 {
                key(row) {
                    Row(Modifier.fillMaxWidth(), spacing: 12) {
                        for i in [row * 2, row * 2 + 1] {
                            key(i) {
                                NavigationLink(transition: .zoom(sourceID: i, in: "grid"), modifier: Modifier.weight(1).matchedTransitionSource(id: i, in: "grid", cornerRadius: 16), destination: { ZoomPage(i, yellow: yellow, plain: plain) }) {
                                    Box(Modifier.fillMaxWidth().height(120).background(partColors[i % 6], shape: .continuous(16))) {}
                                }
                            }
                        }
                    }
                }
            }
        }
    }
    if LocalNavigationController.current != nil { content() } else { NavigationStack { content() } }
}
private func ZoomPage(_ i: Int, yellow: Bool, plain: Bool) {
    if plain { Box(Modifier.fillMaxSize().background(Color(1, 1, 0))) {}; return }
    NavigationTitle("Picture", displayMode: .inline)
    Column(Modifier.fillMaxSize().background(yellow ? Color(1, 1, 0) : Color.clear).verticalScroll(rememberScrollState()), spacing: 16) {
        Box(Modifier.fillMaxWidth().height(300).background(partColors[i % 6])) {}
        Text("Picture \(i). A page with a picture and some text under it. Swipe right or pull down to go back.", modifier: .padding(horizontal: 16))
    }
}

func PagesPart() {
    TabView(style: .page()) {
        for i in 0..<3 { Tab("\(i)", systemImage: "circle") { Box(Modifier.fillMaxSize().background(partColors[[2, 0, 1][i]])) {} } }
    }
}

private func SheetPart() {
    let shown = remember { mutableStateOf(false) }, detent = remember { mutableStateOf(SheetDetent.fraction(0.3)) }, count = remember { mutableStateOf(0) }
    List {
        Section { Button("Show the sheet") { shown.value = true }; Button("Count: \(count.value)") { count.value += 1 }; Button("Make it medium") { detent.value = .medium } }
        Section { for i in 0..<30 { Text("Row \(i)") } }
    }
    Sheet(isPresented: shown, detents: [.fraction(0.3), .medium, .large], selectedDetent: Binding(detent), presentationBackgroundInteraction: .enabledUpThrough(.medium), presentationCornerRadius: 24) {
        Column(Modifier.fillMaxWidth().padding(24), spacing: 12) { Text("The page behind still scrolls and takes taps, up to the middle height."); Button("Close") { shown.value = false } }
    }
}

private func FitsPart() {
    let save = remember { mutableStateOf(false) }, result = remember { mutableStateOf("") }, wide = remember { mutableStateOf(true) }
    List {
        Section("ViewThatFits") {
            Toggle("Wide", isOn: wide)
            Box(wide.value ? .fillMaxWidth() : .width(120)) {
                ViewThatFits(in: .horizontal, { Text("A long text where there is room for it", maxLines: 1) }, { Text("Short", maxLines: 1) })
            }
        }
        #if !os(tvOS)
        Section("fileExporter") { Button("Save a text file") { save.value = true }; Text(result.value) }
        #endif
    }
    #if !os(tvOS)
    FileExporter(isPresented: save, contentType: .plainText, defaultFilename: "Note", document: { Data("Saved from SwiftMultiplatform".utf8) }) { r in
        result.value = (try? r.get().lastPathComponent) ?? "Not saved"
    }
    #endif
}
