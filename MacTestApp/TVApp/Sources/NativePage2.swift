import SwiftUI
import UIKit

// Apple's cards, posters, search, tabs over a long page and tabs as a sidebar (`MC_PAGE=native-cards`, `native-search`, `native-scroll`, `native-side`).

func nativePage2(_ page: String) -> UIViewController? {
    switch page {
    case "native-cards": UIHostingController(rootView: NativeCards())
    case "native-search": UIHostingController(rootView: NativeSearch())
    case "native-scroll": UIHostingController(rootView: NativeScrollTabs(side: false))
    case "native-side": UIHostingController(rootView: NativeScrollTabs(side: true))
    default: nil
    }
}

let posterImage: UIImage = UIGraphicsImageRenderer(size: CGSize(width: 400, height: 240)).image { c in
    UIColor(red: 0.2, green: 0.4, blue: 0.9, alpha: 1).setFill(); c.fill(CGRect(x: 0, y: 0, width: 400, height: 240))
    UIColor(red: 0.95, green: 0.6, blue: 0.1, alpha: 1).setFill(); c.cgContext.fillEllipse(in: CGRect(x: 140, y: 60, width: 120, height: 120))
}

struct NativeCards: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 80) {
            HStack(spacing: 40) {
                ForEach(0..<3) { i in
                    Button {} label: { VStack(alignment: .leading) { Text("Card \(i)"); Text("Second line").font(.caption).foregroundStyle(.secondary) }.padding(24).frame(width: 400, height: 240, alignment: .bottomLeading) }
                        .buttonStyle(.card)
                }
            }
            HStack(alignment: .top, spacing: 40) {
                ForEach(0..<3) { i in
                    Button {} label: { SwiftUI.Image(uiImage: posterImage); Text("Poster \(i)") }.buttonStyle(.borderless)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).padding(.top, 40)
        .background(NativeGround())
    }
}

struct NativeSearch: View {
    @State private var text = ""
    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVGrid(columns: Array(repeating: GridItem(.fixed(400), spacing: 40), count: 4), spacing: 40) {
                    ForEach(0..<8) { i in Button("Result \(i)") {}.buttonStyle(.card) }
                }
            }
            .searchable(text: $text, prompt: "Films").searchSuggestions { Text("Space").searchCompletion("space"); Text("Sea").searchCompletion("sea") }
        }
    }
}

struct NativeScrollTabs: View {
    let side: Bool
    var body: some View {
        if #available(tvOS 18, *) {
            let tabs = TabView {
                Tab("Watch", systemImage: "play") {
                    ScrollView { LazyVStack(spacing: 40) { ForEach(0..<12) { i in Button("Row \(i)") {}.frame(maxWidth: .infinity) } } }
                }
                Tab("Listen", systemImage: "music.note") { Text("Two") }
                TabSection("Library") { Tab("Albums", systemImage: "square.stack") { Text("Albums") }; Tab("Artists", systemImage: "music.mic") { Text("Artists") } }
            }
            if side { tabs.tabViewStyle(.sidebarAdaptable) } else { tabs }
        }
    }
}
