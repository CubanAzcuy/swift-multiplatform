// Films real AppKit buttons being pressed a little left of their middle, and photographs fields, tables and the list of a combo box: live.sh OUTDIR LivePress.swift.
// The presses go to this program's own window only.
import AppKit
import SwiftUI

let out = CommandLine.arguments[1]
let app = NSApplication.shared
app.setActivationPolicy(.regular)
let started = Date()
func idle() -> Double {
    [CGEventType.keyDown, .leftMouseDown, .rightMouseDown, .scrollWheel, .mouseMoved, .leftMouseDragged]
        .map { CGEventSource.secondsSinceLastEventType(.hidSystemState, eventType: $0) }.min()!
}
guard idle() > 45 else { try? "BUSY".write(toFile: "\(out)/result", atomically: true, encoding: .utf8); exit(3) }
let previous = NSWorkspace.shared.frontmostApplication
func finish(_ why: String, _ code: Int32) -> Never {
    try? why.write(toFile: "\(out)/result", atomically: true, encoding: .utf8)
    previous?.activate(); exit(code)
}
// Through `finish`, which puts the pointer and the front app back and leaves a result, so it isn't started again.
DispatchQueue.global().asyncAfter(deadline: .now() + 115) { finish("DONE (TIMEOUT, incomplete)", 2) }
func spin(_ s: Double) {
    let end = Date(timeIntervalSinceNow: s)
    while Date() < end {
        if let e = app.nextEvent(matching: .any, until: Date(timeIntervalSinceNow: 0.01), inMode: .default, dequeue: true) { app.sendEvent(e) }
        if idle() < Date().timeIntervalSince(started) { finish("STOPPED: somebody is using the Mac", 4) }
    }
}
final class Rows: NSObject, NSTableViewDataSource, NSTableViewDelegate, NSComboBoxDataSource {
    let names = ["Apple", "Pear", "Plum", "Cherry", "Quince", "Fig"]
    func numberOfRows(in t: NSTableView) -> Int { names.count }
    func tableView(_ t: NSTableView, viewFor c: NSTableColumn?, row: Int) -> NSView? {
        let v = NSTableCellView(), l = NSTextField(labelWithString: names[row]); v.textField = l; v.addSubview(l); l.frame = NSRect(x: 4, y: 3, width: 120, height: 17); return v
    }
}
let rows = Rows()
let main = NSScreen.screens[0].frame, screen = NSScreen.screens.first { $0.localizedName.contains("Built-in") } ?? NSScreen.screens[0]
let size = NSSize(width: 640, height: 400)
let w = NSWindow(contentRect: NSRect(x: screen.frame.midX - 320, y: screen.frame.midY - 200, width: size.width, height: size.height), styleMask: [.titled, .closable], backing: .buffered, defer: false)
w.title = "Measuring buttons"; w.level = .floating; w.isReleasedWhenClosed = false
let page = NSView(frame: NSRect(origin: .zero, size: size)); w.contentView = page
func add<V: NSView>(_ v: V, _ x: CGFloat, _ y: CGFloat, _ width: CGFloat? = nil, _ height: CGFloat? = nil) -> V {
    let s = v.fittingSize; v.frame = NSRect(x: x, y: size.height - y - (height ?? s.height), width: width ?? s.width, height: height ?? s.height); page.addSubview(v); return v
}
func button(_ t: String, _ x: CGFloat, _ y: CGFloat, _ set: (NSButton) -> Void = { _ in }) -> NSButton {
    let b = NSButton(title: t, target: nil, action: nil); set(b); return add(b, x, y, b.fittingSize.width + 40)
}
let push = button("Push", 20, 20), prominent = button("Prominent", 20, 60) { $0.bezelColor = .controlAccentColor }
let glass = button("Glass", 20, 100) { $0.bezelStyle = .glass }, tinted = button("Tinted", 20, 140) { $0.bezelStyle = .glass; $0.bezelColor = .controlAccentColor }
let large = button("Large", 20, 180) { $0.controlSize = .large }, largeGlass = button("Large glass", 20, 230) { $0.bezelStyle = .glass; $0.controlSize = .large }
let toggled = button("Toggle", 20, 280) { $0.setButtonType(.pushOnPushOff); $0.state = .on }
let popup = add(NSPopUpButton(title: "", target: nil, action: nil), 20, 330, 120); popup.addItems(withTitles: rows.names)
let segments = add(NSSegmentedControl(labels: ["Day", "Week", "Month"], trackingMode: .selectOne, target: nil, action: nil), 160, 330); segments.selectedSegment = 0
let field = add(NSTextField(string: "Text"), 220, 20, 150), empty = add(NSTextField(string: ""), 220, 60, 150), search = add(NSSearchField(string: ""), 220, 100, 150)
empty.placeholderString = "Name"; search.placeholderString = "Search"
let combo = add(NSComboBox(string: "Pear"), 220, 140, 150); combo.addItems(withObjectValues: rows.names); combo.selectItem(at: 1)
func table(_ y: CGFloat, _ style: NSTableView.Style, bezel: Bool) -> NSTableView {
    let t = NSTableView(); t.style = style; t.headerView = nil; t.addTableColumn(NSTableColumn(identifier: .init("a"))); t.dataSource = rows; t.delegate = rows; t.rowHeight = 24
    let s = NSScrollView(); s.documentView = t; s.hasVerticalScroller = true; s.borderType = bezel ? .bezelBorder : .noBorder; _ = add(s, 400, y, 220, 150)
    t.reloadData(); t.selectRowIndexes([1], byExtendingSelection: false); return t
}
let inset = table(20, .inset, bezel: true), side = table(190, .sourceList, bezel: false)
let byHand = CommandLine.arguments.contains("hand")          // somebody holds the buttons down themselves: 24 s dark, 24 s light
let grouped = byHand || CommandLine.arguments.contains("toolbar")
final class Bar: NSObject, NSToolbarDelegate {
    func toolbarDefaultItemIdentifiers(_ t: NSToolbar) -> [NSToolbarItem.Identifier] { grouped ? [.flexibleSpace, .init("pair"), .space, .init("trash")] : [.flexibleSpace, .init("plus"), .init("trash")] }
    func toolbarAllowedItemIdentifiers(_ t: NSToolbar) -> [NSToolbarItem.Identifier] { toolbarDefaultItemIdentifiers(t) }
    func toolbar(_ t: NSToolbar, itemForItemIdentifier i: NSToolbarItem.Identifier, willBeInsertedIntoToolbar f: Bool) -> NSToolbarItem? {
        if i.rawValue == "pair" {
            // Two buttons in one capsule of glass, as the system draws neighbours.
            let g = NSToolbarItemGroup(itemIdentifier: i, images: ["plus", "minus"].map { NSImage(systemSymbolName: $0, accessibilityDescription: nil)! }, selectionMode: .momentary, labels: ["Add", "Remove"], target: app, action: #selector(NSApplication.updateWindows))
            pair = g; return g
        }
        let b = NSButton(image: NSImage(systemSymbolName: i.rawValue, accessibilityDescription: nil)!, target: nil, action: nil); b.bezelStyle = .toolbar
        let it = NSToolbarItem(itemIdentifier: i); it.view = b; tools.append(b); return it
    }
    var tools: [NSButton] = []
    var pair: NSToolbarItemGroup?
}
let bar = Bar(), tool = NSToolbar(identifier: "press"); tool.delegate = bar; w.toolbar = tool; w.toolbarStyle = .unified
let swift = add(NSHostingView(rootView: HStack(spacing: 16) { Button("SwiftUI glass") {}.buttonStyle(.glass); Text("piece").padding(12).glassEffect(.regular.interactive()) }), 220, 250)
w.makeKeyAndOrderFront(nil); app.activate(ignoringOtherApps: true); spin(1)
try? "active \(app.isActive) key \(w.isKeyWindow)".write(toFile: "\(out)/state", atomically: true, encoding: .utf8)
func ask(_ name: String, wait: Bool) {
    let f = w.frame, p = "\(out)/request"
    try? "\(Int(f.minX)),\(Int(main.maxY - f.maxY)),\(Int(f.width)),\(Int(f.height)) \(name).png".write(toFile: p + ".tmp", atomically: true, encoding: .utf8)
    rename(p + ".tmp", p)
    if wait { for _ in 0..<100 where FileManager.default.fileExists(atPath: p) { usleep(20_000) } } else { spin(0.6) }
}
func send(_ type: NSEvent.EventType, _ v: NSView, at x: CGFloat) -> NSEvent {
    NSEvent.mouseEvent(with: type, location: v.convert(NSPoint(x: v.bounds.width * x, y: v.bounds.midY), to: nil), modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                       windowNumber: w.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: type == .leftMouseUp ? 0 : 1)!
}
/// Down for `hold` seconds, through the program's event queue like a real click; with `drag` it wanders to the right meanwhile.
func press(_ v: NSView, at x: CGFloat = 0.25, hold: Double, drag: Bool = false) {
    func later(_ t: Double, _ type: NSEvent.EventType, _ x: CGFloat) {
        let timer = Timer(timeInterval: t, repeats: false) { _ in app.postEvent(send(type, v, at: x), atStart: false) }
        RunLoop.current.add(timer, forMode: .common); RunLoop.current.add(timer, forMode: .eventTracking)
    }
    if drag { for k in 1...30 { later(hold * Double(k) / 32, .leftMouseDragged, x + 0.5 * CGFloat(k) / 30) } }
    later(hold, .leftMouseUp, drag ? x + 0.5 : x)
    app.postEvent(send(.leftMouseDown, v, at: x), atStart: false)
}
func film(_ name: String, _ go: () -> Void) {
    let p = "\(out)/request"
    ask("\(name).mov", wait: true); while FileManager.default.fileExists(atPath: p) { spin(0.02) }
    spin(2.4); go(); spin(2.6)                       // recording may start up to two seconds late: the film runs for five
}
/// The control that a click `x` points from the window's right end of the toolbar lands on.
func hit(_ x: CGFloat) -> NSView? { w.contentView?.superview?.hitTest(NSPoint(x: w.frame.width - x, y: w.frame.height - 26)) }
if byHand {
    app.appearance = NSAppearance(named: .darkAqua); w.title = "Hold each button down (dark)"; spin(0.5)
    ask("hand.mov", wait: true); spin(24)
    app.appearance = NSAppearance(named: .aqua); w.title = "Now the same again (light)"; spin(26)
    finish("DONE by hand", 0)
}
if grouped {
    for (mode, ap) in [("dark", NSAppearance.Name.darkAqua), ("light", .aqua)] {
        app.appearance = NSAppearance(named: ap); spin(0.6)
        guard let b = bar.tools.last else { break }
        film("edge-\(mode)") { press(b, at: 0.1, hold: 0.8) }
        film("pull-\(mode)") { press(b, at: 0.3, hold: 1.2, drag: true) }
        if let v = hit(104) { print(type(of: v), v.frame); film("pair-\(mode)") { press(v, at: v is NSSegmentedControl ? 0.25 : 0.5, hold: 0.8) } }
        film("quick-\(mode)") { press(b, at: 0.5, hold: 0.06) }
        // The list of a combo box is a window of its own: accessibility opens it, a click would track.
        combo.cell?.setAccessibilityExpanded(true); spin(0.6)
        ask("combo-\(mode)", wait: true); combo.cell?.setAccessibilityExpanded(false); spin(0.4)
    }
    finish("DONE \(Int(Date().timeIntervalSince(started))) s", 0)
}
for (mode, ap) in [("dark", NSAppearance.Name.darkAqua), ("light", .aqua)] {
    app.appearance = NSAppearance(named: ap); w.makeFirstResponder(inset); spin(0.6); ask("rest-\(mode)", wait: true)
    film("push-\(mode)") { press(push, hold: 0.8) }
    film("glass-\(mode)") { press(glass, hold: 0.8) }
    film("tool-\(mode)") { if let b = bar.tools.last { press(b, at: 0.5, hold: 0.8) } }
    film("swiftui-\(mode)") { press(swift, at: 0.12, hold: 0.8) }
    film("drag-\(mode)") { press(glass, hold: 1.2, drag: true) }
    if mode == "dark" { film("prominent") { press(prominent, hold: 0.8) }; film("tinted") { press(tinted, hold: 0.8) }; film("piece") { press(swift, at: 0.85, hold: 0.8) } }
}
finish("DONE \(Int(Date().timeIntervalSince(started))) s", 0)
