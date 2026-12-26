// Real menus and alerts on screen: live.sh OUTDIR LiveMenu.swift. Like Live.swift it only runs while nobody uses the Mac, photographs its own
// window's area, and puts the pointer and the front app back.
import AppKit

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
let home = CGEvent(source: nil)!.location
func finish(_ why: String, _ code: Int32) -> Never {
    try? why.write(toFile: "\(out)/result", atomically: true, encoding: .utf8)
    CGWarpMouseCursorPosition(home); previous?.activate(); exit(code)
}
// Through `finish`, which puts the pointer and the front app back and leaves a result, so it isn't started again.
DispatchQueue.global().asyncAfter(deadline: .now() + 50) { finish("DONE (TIMEOUT, incomplete)", 2) }
func spin(_ s: Double, _ mode: RunLoop.Mode = .default) {
    let end = Date(timeIntervalSinceNow: s)
    while Date() < end {
        RunLoop.current.run(mode: mode, before: Date(timeIntervalSinceNow: 0.02)); usleep(5000)
        if idle() < Date().timeIntervalSince(started) { finish("STOPPED: somebody is using the Mac", 4) }
    }
}
let screen = NSScreen.screens.first { $0.localizedName.contains("Built-in") } ?? NSScreen.screens[0]
let main = NSScreen.screens[0].frame
let w = NSWindow(contentRect: NSRect(x: screen.frame.midX - 260, y: screen.frame.midY - 200, width: 520, height: 400), styleMask: [.titled, .closable], backing: .buffered, defer: false)
w.title = "Menus"; w.level = .floating; w.isReleasedWhenClosed = false
let host = NSView(frame: NSRect(x: 0, y: 0, width: 520, height: 400)); w.contentView = host
w.makeKeyAndOrderFront(nil); app.activate(ignoringOtherApps: true); spin(1.2)
try? "active \(app.isActive) key \(w.isKeyWindow)".write(toFile: "\(out)/state", atomically: true, encoding: .utf8)
func shot(_ name: String) {
    let f = w.frame
    try? "\(Int(f.minX)),\(Int(main.maxY - f.maxY)),\(Int(f.width)),\(Int(f.height)) \(name).png".write(toFile: "\(out)/request", atomically: true, encoding: .utf8)
    for _ in 0..<60 where FileManager.default.fileExists(atPath: "\(out)/request") { usleep(50000) }
}
func item(_ t: String, icon: String? = nil, on: Bool = false, off: Bool = false, key: String = "") -> NSMenuItem {
    let i = NSMenuItem(title: t, action: nil, keyEquivalent: key); i.isEnabled = !off; i.state = on ? .on : .off
    if let icon { i.image = NSImage(systemSymbolName: icon, accessibilityDescription: nil) }
    return i
}
let kinds: [(String, () -> [NSMenuItem])] = [
    ("plain", { [item("Apple"), item("Pear"), item("Plum", off: true), .separator(), item("Remove")] }),
    ("checks", { [item("Apple", on: true), item("Pear"), item("Plum")] }),
    ("icons", { [item("Share", icon: "square.and.arrow.up"), item("Print", icon: "printer", key: "p"), .separator(), item("Trash", icon: "trash"), item("Other")] }),
    ("both", { [item("Share", icon: "square.and.arrow.up", on: true), item("Print", icon: "printer"), item("Trash", icon: "trash")] })]
for (mode, ap) in [("light", NSAppearance.Name.aqua), ("dark", .darkAqua)] {
    w.appearance = NSAppearance(named: ap); app.appearance = w.appearance
    for (name, items) in kinds {
        let menu = NSMenu(); menu.autoenablesItems = false; items().forEach { menu.addItem($0) }
        // The pointer waits on the second item.
        let at = w.convertPoint(toScreen: NSPoint(x: 160, y: 300 - 5 - 36))
        CGWarpMouseCursorPosition(CGPoint(x: at.x, y: main.maxY - at.y)); spin(0.2)
        let timer = Timer(timeInterval: 0.6, repeats: false) { _ in shot("menu-\(name)-\(mode)"); menu.cancelTracking() }
        RunLoop.current.add(timer, forMode: .eventTracking)
        menu.popUp(positioning: nil, at: NSPoint(x: 100, y: 300), in: host)
        spin(0.35)
    }
    for (name, buttons) in [("one", ["OK"]), ("two", ["Delete", "Cancel"]), ("three", ["Save", "Cancel", "Don't Save"])] {
        let a = NSAlert(); a.messageText = "Delete this file?"; a.informativeText = "You can't undo this action."
        for (i, b) in buttons.enumerated() { let n = a.addButton(withTitle: b); if name == "two", i == 0 { n.hasDestructiveAction = true } }
        a.beginSheetModal(for: w) { _ in }
        spin(0.8); shot("alert-\(name)-\(mode)")
        w.endSheet(a.window); spin(0.4)
    }
}
finish("DONE \(Int(Date().timeIntervalSince(started))) s", 0)
