import SwiftMultiplatform
import SwiftMultiplatformCupertino
import SwiftUI
import UIKit

// Smaller parts of lists and controls, Apple's and ours: `MC_IPAD=native-listx`, `ours-listx`, `native-ctrlx`, `ours-ctrlx`.

#if os(iOS) && !targetEnvironment(macCatalyst)
@available(iOS 26, *)
extension IPadPages {
@MainActor static func pageE(_ page: String) -> UIViewController? {
    switch page {
    case "native-listx": UIHostingController(rootView: NListX())
    case "native-listy": UIHostingController(rootView: NListY())
    case "native-ctrlx": UIHostingController(rootView: NCtrlX())
    case "native-pickx": UIHostingController(rootView: NPickX())
    case "native-gapx": UIHostingController(rootView: NGapX())
    case "native-pages": UIHostingController(rootView: NPages())
    case "ours-pages": ComposeUIViewController { PagesPart() }
    case "ours-parts": ComposeUIViewController { PartsScreen() }
    case "ours-listx": ComposeUIViewController { OListX() }
    case "ours-listy": ComposeUIViewController { SwiftMultiplatformCupertino.List(style: .plain) {
        for l in ["A", "B", "C", "D", "E", "F", "G"] { key(l) { SwiftMultiplatformCupertino.Section(l, indexLabel: l) { for i in 0..<6 { SwiftMultiplatformCupertino.Text("\(l) \(i)") } } } }
    } }
    case "ours-gapx": ComposeUIViewController { SwiftMultiplatformCupertino.List {
        for (i, v) in [-1, -2, -2, -1, 0, 0, -2, 30, 30, -2, 60, -1, 10, 10].enumerated() {
            key(i) { SwiftMultiplatformCupertino.Section(spacing: v == -1 ? .default : v == -2 ? .compact : .custom(CGFloat(v))) { SwiftMultiplatformCupertino.Text(v == -1 ? "default" : v == -2 ? "compact" : "\(v)") } }
        }
    } }
    case "ours-ctrlx": ComposeUIViewController { OCtrlX() }
    case "ours-pickx": ComposeUIViewController { OPickX() }
    default: nil
    }
}

static func OListX() {
    SwiftMultiplatformCupertino.List {
        SwiftMultiplatformCupertino.Section("Standard") {
            SwiftMultiplatformCupertino.Text("Inbox", modifier: .badge(12))
            SwiftMultiplatformCupertino.Label("Drafts", systemImage: "doc", modifier: .badge(3))
            SwiftMultiplatformCupertino.Text("Text badge", modifier: .badge("New"))
            SwiftMultiplatformCupertino.Text("Prominent", modifier: .badge(7, prominence: .increased))
            SwiftMultiplatformCupertino.Text("Decreased", modifier: .badge(7, prominence: .decreased))
            SwiftMultiplatformCupertino.Text("Zero", modifier: .badge(0))
        }
        SwiftMultiplatformCupertino.Section("Increased", headerProminence: .increased) { SwiftMultiplatformCupertino.Text("One") }
        SwiftMultiplatformCupertino.Section(spacing: .compact) { SwiftMultiplatformCupertino.Text("Compact above") }
        SwiftMultiplatformCupertino.Section(spacing: .custom(30)) { SwiftMultiplatformCupertino.Text("Thirty above") }
        SwiftMultiplatformCupertino.Section { SwiftMultiplatformCupertino.Text("After thirty") }
        SwiftMultiplatformCupertino.Section("Outline") {
            SwiftMultiplatformCupertino.OutlineGroup([NNode(id: "Folder", children: [NNode(id: "File"), NNode(id: "Subfolder", children: [NNode(id: "Deep")])]), NNode(id: "Leaf")], children: \.children) { n in SwiftMultiplatformCupertino.Text(n.id) }
        }
    }
}

static func OCtrlX() {
    let dates = remember { mutableStateOf(Set<DateComponents>()) }
    SwiftMultiplatform.Column(Modifier.fillMaxSize().background(SwiftMultiplatformCupertino.Theme.colors.background).safeDrawingPadding(), verticalArrangement: .spacedBy(14, alignment: VAlign.center), horizontalAlignment: .center) {
        SwiftMultiplatform.Row(spacing: 30) {
            SwiftMultiplatformCupertino.Label("Titled", systemImage: "star", labelStyle: .titleAndIcon); SwiftMultiplatformCupertino.Label("Titled", systemImage: "star", labelStyle: .titleOnly); SwiftMultiplatformCupertino.Label("Titled", systemImage: "star", labelStyle: .iconOnly)
        }
        SwiftMultiplatform.Row(spacing: 30, verticalAlignment: .center) {
            SwiftMultiplatformCupertino.ProgressView(value: 0.3, style: .circular)
            SwiftMultiplatformCupertino.ProgressView("Loading", value: 0.3, currentValueLabel: "30 %", modifier: .width(200))
            SwiftMultiplatformCupertino.ProgressView("Loading", style: .circular)
        }
        SwiftMultiplatform.Row(spacing: 20) {
            SwiftMultiplatformCupertino.PasteButton { _ in }; SwiftMultiplatformCupertino.PasteButton(labelStyle: .iconOnly) { _ in }
            SwiftMultiplatformCupertino.PasteButton(borderShape: .capsule, tint: SwiftMultiplatformCupertino.Theme.colors.red) { _ in }
        }
        Redacted(reason: .placeholder) {
            SwiftMultiplatform.Column(Modifier.width(300), spacing: 8) {
                SwiftMultiplatformCupertino.Text("A title of some length", style: SwiftMultiplatformCupertino.Theme.typography.headline)
                SwiftMultiplatformCupertino.Text("Body text that goes over more than one line so that the bars can be seen in every line of it, one after another.")
                SwiftMultiplatformCupertino.Label("Titled", systemImage: "star")
                SwiftMultiplatformCupertino.Icon(systemName: "photo", contentDescription: nil, pointSize: 34)
                SwiftMultiplatformCupertino.Button("Button", style: .borderedProminent) {}
            }
        }
        SwiftMultiplatformCupertino.MultiDatePicker("Dates", selection: dates, modifier: .size(340, 330))
    }
}

static func OPickX() {
    let one = remember { mutableStateOf("Medium") }, all = ["Small", "Medium", "Large"]
    SwiftMultiplatformCupertino.NavigationStack {
        SwiftMultiplatformCupertino.NavigationTitle("Pickers")
        SwiftMultiplatformCupertino.List {
            SwiftMultiplatformCupertino.Picker("Size", selection: one, options: all, style: .navigationLink) { $0 }
            SwiftMultiplatformCupertino.Section("Before") { SwiftMultiplatformCupertino.Text("Row") }
            SwiftMultiplatformCupertino.Picker("Inline", selection: one, options: all, style: .inline) { $0 }
            SwiftMultiplatformCupertino.Menu("Menu", items: [.palette("Palette", selection: remember { mutableStateOf("heart") }, options: ["star", "heart", "flag"], systemImage: { $0 }, label: { $0 }), MenuItem("Other") {}])
        }
    }
}

struct NPages: SwiftUI.View {
    var body: some SwiftUI.View {
        SwiftUI.TabView {
            SwiftUI.Color(.sRGB, red: 0.2, green: 0.4, blue: 0.9).ignoresSafeArea()
            SwiftUI.Color(.sRGB, red: 0.9, green: 0.2, blue: 0.2).ignoresSafeArea()
            SwiftUI.Color(.sRGB, red: 0.2, green: 0.7, blue: 0.3).ignoresSafeArea()
        }.tabViewStyle(.page).ignoresSafeArea()
    }
}

struct NNode: Identifiable { var id: String; var children: [NNode]? }

/// Badges, a prominent header, a closer section, an outline.
struct NListX: SwiftUI.View {
    var body: some SwiftUI.View {
        SwiftUI.List {
            SwiftUI.Section("Standard") {
                SwiftUI.Text("Inbox").badge(12)
                SwiftUI.Label("Drafts", systemImage: "doc").badge(3)
                SwiftUI.Text("Text badge").badge("New")
                SwiftUI.Text("Prominent").badge(7).badgeProminence(.increased)
                SwiftUI.Text("Decreased").badge(7).badgeProminence(.decreased)
                SwiftUI.Text("Zero").badge(0)
            }
            SwiftUI.Section("Increased") { SwiftUI.Text("One") }.headerProminence(.increased)
            SwiftUI.Section { SwiftUI.Text("Compact above") }.listSectionSpacing(.compact)
            SwiftUI.Section { SwiftUI.Text("Thirty above") }.listSectionSpacing(30)
            SwiftUI.Section { SwiftUI.Text("After thirty") }
            SwiftUI.Section("Outline") {
                SwiftUI.OutlineGroup([NNode(id: "Folder", children: [NNode(id: "File"), NNode(id: "Subfolder", children: [NNode(id: "Deep")])]), NNode(id: "Leaf")], children: \.children) { n in SwiftUI.Text(n.id) }
            }
        }
    }
}

/// Sections at every pair of distances.
struct NGapX: SwiftUI.View {
    var body: some SwiftUI.View {
        SwiftUI.List {
            SwiftUI.ForEach(Array([-1, -2, -2, -1, 0, 0, -2, 30, 30, -2, 60, -1, 10, 10].enumerated()), id: \.offset) { _, v in
                if v == -1 { SwiftUI.Section { SwiftUI.Text("default") } } else if v == -2 { SwiftUI.Section { SwiftUI.Text("compact") }.listSectionSpacing(.compact) }
                else { SwiftUI.Section { SwiftUI.Text("\(v)") }.listSectionSpacing(CGFloat(v)) }
            }
        }
    }
}

/// The letters at the side of a long list.
struct NListY: SwiftUI.View {
    var body: some SwiftUI.View {
        SwiftUI.List {
            SwiftUI.ForEach(["A", "B", "C", "D", "E", "F", "G"], id: \.self) { l in
                SwiftUI.Section(l) { SwiftUI.ForEach(0..<6, id: \.self) { SwiftUI.Text("\(l) \($0)") } }.sectionIndexLabel(l)
            }
        }.listStyle(.plain)
    }
}

struct NCtrlX: SwiftUI.View {
    @SwiftUI.State private var dates: Set<DateComponents> = []
    var body: some SwiftUI.View {
        SwiftUI.VStack(spacing: 14) {
            SwiftUI.HStack(spacing: 30) {
                SwiftUI.Label("Titled", systemImage: "star").labelStyle(.titleAndIcon)
                SwiftUI.Label("Titled", systemImage: "star").labelStyle(.titleOnly)
                SwiftUI.Label("Titled", systemImage: "star").labelStyle(.iconOnly)
            }
            SwiftUI.HStack(spacing: 30) {
                SwiftUI.ProgressView(value: 0.3).progressViewStyle(.circular)
                SwiftUI.ProgressView(value: 0.3) { SwiftUI.Text("Loading") } currentValueLabel: { SwiftUI.Text("30 %") }.frame(width: 200)
                SwiftUI.ProgressView("Loading").progressViewStyle(.circular)
            }
            SwiftUI.HStack(spacing: 20) {
                SwiftUI.PasteButton(payloadType: String.self) { _ in }
                SwiftUI.PasteButton(payloadType: String.self) { _ in }.labelStyle(.iconOnly)
                SwiftUI.PasteButton(payloadType: String.self) { _ in }.buttonBorderShape(.capsule).tint(.red)
            }
            SwiftUI.VStack(alignment: .leading, spacing: 8) {
                SwiftUI.Text("A title of some length").font(.headline)
                SwiftUI.Text("Body text that goes over more than one line so that the bars can be seen in every line of it, one after another.")
                SwiftUI.Label("Titled", systemImage: "star")
                SwiftUI.Image(systemName: "photo").font(.largeTitle)
                SwiftUI.Button("Button") {}.buttonStyle(.borderedProminent)
            }.frame(width: 300).redacted(reason: .placeholder)
            SwiftUI.MultiDatePicker("Dates", selection: $dates).frame(width: 340, height: 330)
        }
    }
}

struct NPickX: SwiftUI.View {
    @SwiftUI.State private var one = "Medium"
    var body: some SwiftUI.View {
        SwiftUI.NavigationStack {
            SwiftUI.List {
                SwiftUI.Picker("Size", selection: $one) { SwiftUI.ForEach(["Small", "Medium", "Large"], id: \.self) { SwiftUI.Text($0) } }.pickerStyle(.navigationLink)
                SwiftUI.Section("Before") { SwiftUI.Text("Row") }
                SwiftUI.Picker("Inline", selection: $one) { SwiftUI.ForEach(["Small", "Medium", "Large"], id: \.self) { SwiftUI.Text($0) } }.pickerStyle(.inline)
                SwiftUI.Menu("Menu") {
                    SwiftUI.Picker("Palette", selection: $one) { SwiftUI.Label("Small", systemImage: "star").tag("Small"); SwiftUI.Label("Medium", systemImage: "heart").tag("Medium"); SwiftUI.Label("Large", systemImage: "flag").tag("Large") }.pickerStyle(.palette)
                    SwiftUI.Button("Other") {}
                }
            }.navigationTitle("Pickers")
        }
    }
}
}
#endif
