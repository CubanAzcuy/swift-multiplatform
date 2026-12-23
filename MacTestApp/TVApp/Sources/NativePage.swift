import SwiftUI
import UIKit

/// Apple's own TV controls, the reference for ours (`MC_PAGE=native`, `native-list`, `native-tabs`). Same order and labels as `TVScreen`.
struct NativeControls: View {
    @State private var part = 0
    @State private var name = "Text"
    @State private var empty = ""
    @State private var on = true
    var body: some View {
        VStack(alignment: .leading, spacing: 40) {
            HStack(spacing: 40) {
                Button("Button") {}.accessibilityIdentifier("automatic")
                Button("Button") {}.buttonStyle(.bordered).accessibilityIdentifier("bordered")
                Button("Button") {}.buttonStyle(.borderedProminent).accessibilityIdentifier("prominent")
                Button("Button") {}.buttonStyle(.plain).accessibilityIdentifier("plain")
                Button("Button") {}.buttonStyle(.borderless).accessibilityIdentifier("borderless")
            }
            HStack(spacing: 40) {
                Button("Button", role: .destructive) {}.accessibilityIdentifier("destructive")
                if #available(tvOS 26, *) {
                    Button("Button") {}.buttonStyle(.glass).accessibilityIdentifier("glass")
                    Button("Button") {}.buttonStyle(.glassProminent).accessibilityIdentifier("glassProminent")
                }
                Button("Button") {}.controlSize(.small).accessibilityIdentifier("small")
                Button("Button") {}.disabled(true).accessibilityIdentifier("disabled")
            }
            Picker("Pick", selection: $part) { Text("Watch").tag(0); Text("Listen").tag(1); Text("Read").tag(2) }
                .pickerStyle(.segmented).frame(width: 700).accessibilityIdentifier("segmented")
            Toggle("Subtitles", isOn: $on).frame(width: 700).accessibilityIdentifier("toggle")
            TextField("Name", text: $name).frame(width: 700).accessibilityIdentifier("field")
            TextField("Name", text: $empty).frame(width: 700).accessibilityIdentifier("empty")
            ProgressView(value: 0.6).frame(width: 700).accessibilityIdentifier("progress")
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(NativeGround())
    }
}

/// A plain ground, so tones can be read off: black, white, or middle gray (`MC_GROUND=gray`).
struct NativeGround: View {
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        (ProcessInfo.processInfo.environment["MC_GROUND"] == "gray" ? Color(white: 0.5) : scheme == .dark ? .black : .white).ignoresSafeArea()
    }
}

struct NativeList: View {
    @State private var on = true
    @State private var part = 0
    var body: some View {
        NavigationStack {
            List {
                Section("Settings") {
                    Toggle("Subtitles", isOn: $on).accessibilityIdentifier("toggle")
                    NavigationLink("Audio") { Text("Audio page") }.accessibilityIdentifier("link")
                    Button("Quality") {}.accessibilityIdentifier("row")
                    LabeledContent("Version", value: "26").accessibilityIdentifier("value")
                    Picker("Language", selection: $part) { Text("English").tag(0); Text("German").tag(1) }.accessibilityIdentifier("picker")
                }
                Section { Button("Delete", role: .destructive) {}.accessibilityIdentifier("delete") } header: { Text("More") } footer: { Text("A footer") }
            }.navigationTitle("Title").background(NativeGround())
        }
    }
}

struct NativeTabs: View {
    @State private var alert = false
    var body: some View {
        TabView {
            Button("Alert") { alert = true }.accessibilityIdentifier("alert").alert("Title", isPresented: $alert) {
                Button("OK") {}; Button("Cancel", role: .cancel) {}; Button("Delete", role: .destructive) {}
            } message: { Text("A message under the title.") }
            .tabItem { Label("Watch", systemImage: "play") }
            Text("Two").tabItem { Label("Listen", systemImage: "music.note") }
            Text("Three").tabItem { Label("Read", systemImage: "book") }
        }
    }
}

/// How far a list and a row of cards scroll with the focus.
struct NativeLong: View {
    var body: some View {
        VStack {
            ScrollView(.horizontal) {
                HStack(spacing: 40) { ForEach(0..<20, id: \.self) { i in Button("Card \(i)") {}.frame(width: 260) } }.padding(.vertical, 30)
            }.scrollClipDisabled()
            List { ForEach(0..<40, id: \.self) { i in Button("Row \(i)") {} } }
        }.background(NativeGround())
    }
}

/// What opens over a page.
struct NativeOver: View {
    @State private var fruit = "Pear"
    @State private var dialog = false
    @State private var sheet = false
    var body: some View {
        VStack(alignment: .leading, spacing: 40) {
            Menu("Menu") { Button("Copy") {}; Button("Share", systemImage: "square.and.arrow.up") {}; Divider(); Button("Delete", role: .destructive) {} }
            Picker("Fruit", selection: $fruit) { ForEach(["Apple", "Pear", "Plum"], id: \.self) { Text($0) } }.pickerStyle(.menu)
            Button("Dialog") { dialog = true }
                .confirmationDialog("Title", isPresented: $dialog, titleVisibility: .visible) { Button("One") {}; Button("Delete", role: .destructive) {} } message: { Text("A message.") }
            Button("Sheet") { sheet = true }.sheet(isPresented: $sheet) { VStack(spacing: 40) { Text("In the sheet"); Button("Done") { sheet = false } } }
            Button("Context") {}.contextMenu { Button("Copy") {}; Button("Delete", role: .destructive) {} }
        }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).background(NativeGround())
    }
}

@MainActor func nativePage(_ name: String) -> UIViewController? {
    switch name {
    case "native": return UIHostingController(rootView: NativeControls())
    case "native-list": return UIHostingController(rootView: NativeList())
    case "native-tabs": return UIHostingController(rootView: NativeTabs())
    case "native-over": return UIHostingController(rootView: NativeOver())
    case "native-long": return UIHostingController(rootView: NativeLong())
    case "native-fonts":
        // The TV's text sizes, for our typography.
        let styles: [(String, UIFont.TextStyle)] = [("largeTitle?", .title1), ("title1", .title1), ("title2", .title2), ("title3", .title3), ("headline", .headline), ("subheadline", .subheadline),
                                                    ("body", .body), ("callout", .callout), ("footnote", .footnote), ("caption1", .caption1), ("caption2", .caption2)]
        let text = styles.map { n, s in let f = UIFont.preferredFont(forTextStyle: s); return "\(n) \(f.pointSize) line \(f.lineHeight) \(f.fontDescriptor.object(forKey: .face) ?? "")" }.joined(separator: "\n")
        return UIHostingController(rootView: Text(text).accessibilityIdentifier("fonts"))
    default: return nil
    }
}
