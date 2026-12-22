// Run: swiftc -O -parse-as-library Harness.swift Chrome.swift -o /tmp/chrome && /tmp/chrome OUTDIR   (split view, toolbar, TabView, alert, menu, scrollers)
import AppKit
import SwiftUI

struct Split: View { var body: some View {
    NavigationSplitView { List { ForEach(1...4, id: \.self) { Label("Item \($0)", systemImage: "star") } } }
    detail: { Text("Detail").toolbar { ToolbarItem(placement: .primaryAction) { Button { } label: { Image(systemName: "plus") } }
                                      ToolbarItem(placement: .primaryAction) { Button { } label: { Image(systemName: "trash") } } }.navigationTitle("Title") } } }
struct Tabs: View { var body: some View { TabView { Text("a").tabItem { Text("First") }; Text("b").tabItem { Text("Second") } } } }

func interesting(_ v: NSView, _ root: NSView, depth: Int = 1) {
    for s in v.subviews {
        let n = String(describing: type(of: s))
        if ["Toolbar", "Split", "Table", "Titlebar", "Segment", "Tab", "Button", "Visual", "Glass", "TextField", "Title"].contains(where: { n.contains($0) }) && !s.isHidden {
            print(String(repeating: " ", count: min(depth, 12)) + "\(n.prefix(80)) \(s.convert(s.bounds, to: root))")
        }
        interesting(s, root, depth: depth + 1)
    }
}
@main struct Main { static func main() {
    setup()
    for (an, ap) in [appearances[0]] {
        print("\n### NavigationSplitView 800x500, \(an)")
        let h = host(Split(), ap, width: 800, height: 500, pad: 0, titled: true)
        h.window.toolbarStyle = .automatic; spin(0.6)
        let frameView = h.host.superview!
        print("window frame \(h.window.frame.size), contentLayoutRect \(h.window.contentLayoutRect), toolbar items \(h.window.toolbar?.items.map { $0.itemIdentifier.rawValue.suffix(40) } ?? [])")
        print("(coordinates below are in the window frame view, origin bottom left unless flipped)")
        interesting(frameView, frameView)
        if let t = subviews(frameView).compactMap({ $0 as? NSTableView }).first {
            print("sidebar table effective style \(t.effectiveStyle.rawValue) rowHeight \(t.rowHeight) rowSizeStyle \(t.effectiveRowSizeStyle.rawValue) intercell \(t.intercellSpacing)")
            for i in 0..<min(t.numberOfRows, 2) { print("  row \(t.rect(ofRow: i)) cell \(t.view(atColumn: 0, row: i, makeIfNecessary: false).map { "\($0.convert($0.bounds, to: t))" } ?? "-")") }
        }
        shot(frameView, bg: .windowBackgroundColor).save("splitview-\(an)")
        print("\n### TabView, \(an)")
        let t = host(Tabs(), ap, width: 300, height: 160, pad: 0)
        dumpTree(t.host, t.host)
        let s = shot(t.host, bg: .windowBackgroundColor); s.save("tabview-\(an)")
        print("column x=20: \(runs(s, x: 20))")
    }
    print("\n### NSAlert (laid out, never shown)")
    for n in [1, 2, 3] {
        let a = NSAlert(); a.messageText = "Delete the item?"; a.informativeText = "This cannot be undone."
        for i in 0..<n { a.addButton(withTitle: ["Delete", "Cancel", "Other"][i]) }
        a.layout()
        let v = a.window.contentView!
        print("\(n) buttons: window \(a.window.frame.size)")
        for s in subviews(v) where !s.isHidden {
            if let b = s as? NSButton { print("  button '\(b.title)' \(b.convert(b.bounds, to: v)) size \(b.controlSize.rawValue)") }
            else if let f = s as? NSTextField { print("  text '\(f.stringValue.prefix(20))' \(f.convert(f.bounds, to: v)) font \(f.font!.pointSize) \(f.font!.fontName) align \(f.alignment.rawValue)") }
            else if let i = s as? NSImageView { print("  icon \(i.convert(i.bounds, to: v))") }
        }
        if n == 2 { v.wantsLayer = true; shot(v, bg: .windowBackgroundColor).save("alert") }
    }
    print("\n### NSMenu item heights")
    let m = NSMenu(); var last = CGFloat(0)
    for i in 1...4 { m.addItem(withTitle: "Item \(i)", action: nil, keyEquivalent: ""); print("\(i) items \(m.size) delta \(m.size.height - last)"); last = m.size.height }
    m.addItem(.separator()); print("+separator delta \(m.size.height - last)"); last = m.size.height
    if #available(macOS 14, *) { m.addItem(.sectionHeader(title: "Head")); print("+section header delta \(m.size.height - last)") }
    let sm = NSMenu(); sm.font = .menuFont(ofSize: 11); sm.addItem(withTitle: "a", action: nil, keyEquivalent: ""); let h1 = sm.size.height; sm.addItem(withTitle: "a", action: nil, keyEquivalent: ""); print("small (11 pt) menu item \(sm.size.height - h1)")
    print("\n### scroll view")
    let sc = host(ScrollView { VStack { ForEach(0..<40) { Text("line \($0)") } }.frame(maxWidth: .infinity) }, width: 200, height: 150, pad: 0)
    for s in subviews(sc.host) { if let x = s as? NSScroller { print("NSScroller \(x.frame) style \(x.scrollerStyle == .overlay ? "overlay" : "legacy") knobProportion \(x.knobProportion) knob rect \(x.rect(for: .knob))") }; if let v = s as? NSScrollView { print("NSScrollView elasticity v \(v.verticalScrollElasticity.rawValue) autohides \(v.autohidesScrollers)") } }
    for st in [NSScroller.Style.legacy, .overlay] {
        let sv = NSScrollView(frame: NSRect(x: 0, y: 0, width: 200, height: 150)); sv.scrollerStyle = st; sv.hasVerticalScroller = true
        sv.documentView = NSView(frame: NSRect(x: 0, y: 0, width: 180, height: 600)); sv.tile()
        let x = sv.verticalScroller!
        let w = MWindow(contentRect: NSRect(x: -20000, y: -20000, width: 200, height: 150), styleMask: .borderless, backing: .buffered, defer: false); w.contentView = sv; w.orderBack(nil); spin(0.3)
        let s = shot(sv, bg: .white)
        print("\(st == .legacy ? "legacy" : "overlay"): scroller frame \(x.frame) knob \(x.rect(for: .knob)) content width \(sv.contentSize.width); drawn row y=20 \(runs(s, y: 20))")
        s.save("scroller-\(st == .legacy ? "legacy" : "overlay")")
    }
} }
