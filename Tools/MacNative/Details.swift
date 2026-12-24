// Run: swiftc -O -parse-as-library Harness.swift Details.swift -o /tmp/details && /tmp/details OUTDIR   (second checks: titlebar, switch sizes, selection shape, scroller colours)
import AppKit
import SwiftUI

struct R: Identifiable { let id: Int }
@main struct Main { static func main() {
    setup()
    print("## titlebar (second method: height of NSTitlebarContainerView, traffic light frames)")
    for (n, t) in [("no toolbar", Optional<NSWindow.ToolbarStyle>.none), ("unified", .unified), ("unifiedCompact", .unifiedCompact), ("expanded", .expanded), ("automatic", .automatic)] {
        let w = MWindow(contentRect: NSRect(x: -20000, y: -20000, width: 500, height: 300), styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
        if let t = t { let tb = NSToolbar(identifier: n); final class D: NSObject, NSToolbarDelegate {
            func toolbar(_ t: NSToolbar, itemForItemIdentifier i: NSToolbarItem.Identifier, willBeInsertedIntoToolbar f: Bool) -> NSToolbarItem? { let it = NSToolbarItem(itemIdentifier: i); it.image = NSImage(systemSymbolName: "plus", accessibilityDescription: nil); it.isBordered = true; return it }
            func toolbarDefaultItemIdentifiers(_ t: NSToolbar) -> [NSToolbarItem.Identifier] { [.init("a")] }
            func toolbarAllowedItemIdentifiers(_ t: NSToolbar) -> [NSToolbarItem.Identifier] { [.init("a")] } }
            let d = D(); tb.delegate = d; w.toolbar = tb; w.toolbarStyle = t; objc_setAssociatedObject(w, "d", d, .OBJC_ASSOCIATION_RETAIN) }
        w.orderBack(nil); spin(0.5)
        let f = w.contentView!.superview!
        let bar = subviews(f).first { String(describing: type(of: $0)) == "NSTitlebarContainerView" }
        let item = subviews(f).first { String(describing: type(of: $0)).contains("ToolbarPlatterView") }
        let c = w.standardWindowButton(.closeButton), m = w.standardWindowButton(.miniaturizeButton)
        guard let c, let m else { print("\(n): no window buttons off screen (macOS 27)"); continue }
        let cr = c.convert(c.bounds, to: f), mr = m.convert(m.bounds, to: f)
        print("\(n): titlebar \(bar?.frame.height ?? -1); frame \(w.frame.size) contentLayout \(w.contentLayoutRect.height); close x \(cr.minX) fromTop \(f.bounds.height - cr.maxY) size \(cr.size); pitch \(mr.minX - cr.minX); item platter \(item?.frame.size ?? .zero)")
    }
    print("\n## switch sizes (track frame)")
    for (n, s) in [("mini", ControlSize.mini), ("small", .small), ("regular", .regular), ("large", .large), ("extraLarge", .extraLarge)] {
        let h = host(Toggle("", isOn: .constant(true)).toggleStyle(.switch).labelsHidden().controlSize(s))
        let sw = subviews(h.host).first { String(describing: type(of: $0)) == "PlatformSwitch" }!
        let knob = subviews(h.host).first { String(describing: type(of: $0)) == "LiftPortalView" }!
        print("SwiftUI \(n): track \(sw.frame.size) knob \(knob.bounds.size)")
    }
    for (n, s) in [("mini", NSControl.ControlSize.mini), ("small", .small), ("regular", .regular)] { let b = NSSwitch(); b.controlSize = s; print("NSSwitch \(n): \(b.intrinsicContentSize)") }
    print("\n## list selection and separator (light, key), scan at the row middle")
    for (n, v) in [("inset", AnyView(List(selection: .constant(Set([2]))) { ForEach(1...4, id: \.self) { Text("Row \($0)").tag($0) } }.listStyle(.inset))),
                   ("sidebar", AnyView(List(selection: .constant(Set([2]))) { ForEach(1...4, id: \.self) { Text("Row \($0)").tag($0) } }.listStyle(.sidebar)))] {
        let h = host(v, width: 260, height: 160, pad: 0)
        let t = subviews(h.host).compactMap { $0 as? NSTableView }.first!
        h.window.makeFirstResponder(t); spin(0.4)
        let s = shot(h.host, bg: .windowBackgroundColor)
        let r = t.convert(t.rect(ofRow: 1), to: h.host), next = t.convert(t.rect(ofRow: 2), to: h.host)
        print("\(n): selected row \(r); mid \(runs(s, y: r.midY))")
        print("  top edge scan x=14 \(runs(s, x: 14))")
        for dx in [0.5, 1.5, 2.5, 3.5, 5, 7] { let col = runs(s, x: 10 + dx).split(separator: "|").first { $0.contains("0,100,225") }; print("  blue at x=\(10 + dx): \(col ?? "-")") }
        print("  separator row y=\(next.maxY - 0.5): \(runs(s, y: next.maxY - 0.5))")
    }
    print("\n## grouped form")
    let g = host(Form { Section("Header") { LabeledContent("A", value: "1"); LabeledContent("B", value: "2"); LabeledContent("C", value: "3") } }.formStyle(.grouped), width: 300, height: 220, pad: 0)
    let s = shot(g.host, bg: .windowBackgroundColor); s.save("form-grouped")
    print("column x=25 \(runs(s, x: 25, tol: 3))\nrow y=70 \(runs(s, y: 70, tol: 3))\ncolumn x=150 \(runs(s, x: 150, tol: 3))")
    print("\n## scrollers (document is clear, window appearance set)")
    for (an, ap) in appearances { for st in [NSScroller.Style.legacy, .overlay] {
        let sv = NSScrollView(frame: NSRect(x: 0, y: 0, width: 200, height: 150)); sv.scrollerStyle = st; sv.hasVerticalScroller = true; sv.autohidesScrollers = false
        sv.documentView = NSView(frame: NSRect(x: 0, y: 0, width: 180, height: 600))
        let w = MWindow(contentRect: NSRect(x: -20000, y: -20000, width: 200, height: 150), styleMask: .borderless, backing: .buffered, defer: false)
        w.appearance = NSAppearance(named: ap); w.contentView = sv; w.orderBack(nil); spin(0.2); sv.flashScrollers(); spin(0.2)
        let x = shot(sv); let knob = sv.verticalScroller!.convert(sv.verticalScroller!.rect(for: .knob), to: sv)
        print("\(an) \(st == .legacy ? "legacy" : "overlay"): knob \(knob) row through knob \(runs(x, y: sv.isFlipped ? knob.midY : 150 - knob.midY))")
    } }
} }
