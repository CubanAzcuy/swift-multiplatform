// A real window with sidebar, toolbar and tabs, and films of what opens over it: live.sh OUTDIR LiveWindow.swift. Runs only while nobody uses the Mac.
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
let home = CGEvent(source: nil)!.location
func finish(_ why: String, _ code: Int32) -> Never {
    try? why.write(toFile: "\(out)/result", atomically: true, encoding: .utf8)
    CGWarpMouseCursorPosition(home); previous?.activate(); exit(code)
}
// Through `finish`, which puts the pointer and the front app back and leaves a result, so it isn't started again.
DispatchQueue.global().asyncAfter(deadline: .now() + 90) { finish("DONE (TIMEOUT, incomplete)", 2) }
func spin(_ s: Double, _ mode: RunLoop.Mode = .default) {
    let end = Date(timeIntervalSinceNow: s)
    while Date() < end {
        RunLoop.current.run(mode: mode, before: Date(timeIntervalSinceNow: 0.02)); usleep(5000)
        if idle() < Date().timeIntervalSince(started) { finish("STOPPED: somebody is using the Mac", 4) }
    }
}
let screen = NSScreen.screens.first { $0.localizedName.contains("Built-in") } ?? NSScreen.screens[0]
let top = NSScreen.screens[0].frame.maxY
final class M: ObservableObject { @Published var alert = false; @Published var sheet = false; @Published var popover = false; @Published var pick: String? = "Inbox"; @Published var tab = 0
    @Published var columns = NavigationSplitViewVisibility.all }
let m = M()
struct Split: View { @ObservedObject var s = m
    var body: some View {
        NavigationSplitView(columnVisibility: $s.columns) {
            List(selection: $s.pick) { Section("Mail") { ForEach([("Inbox", "tray"), ("Sent", "paperplane"), ("Trash", "trash")], id: \.0) { Label($0.0, systemImage: $0.1).tag($0.0) } } }
        } detail: {
            VStack(spacing: 14) { ForEach(0..<12) { Text("Line \($0) of the detail") } }.frame(maxWidth: .infinity, maxHeight: .infinity)
                .navigationTitle("Inbox").navigationSubtitle("3 messages")
                .toolbar {
                    ToolbarItem(placement: .navigation) { Button { } label: { Image(systemName: "chevron.left") } }
                    ToolbarItemGroup { Button { } label: { Image(systemName: "square.and.arrow.up") }; Button { } label: { Image(systemName: "trash") } }
                    ToolbarItem { Button("Edit") {} }
                }
        }
        .alert("Delete this file?", isPresented: $s.alert) { Button("OK") {} } message: { Text("You can't undo this action.") }
        .sheet(isPresented: $s.sheet) { VStack(spacing: 16) { Text("Sheet title").font(.headline); Text("Sheet content") }.padding(40) }
        .overlay(alignment: .bottom) { Button("Popover") {}.popover(isPresented: $s.popover) { Text("Popover content").padding(20) }.padding(40) }
    }
}
struct Tabs: View { @ObservedObject var s = m
    var body: some View { TabView(selection: $s.tab) {
        Tab("General", systemImage: "gear", value: 0) { Text("General settings").frame(maxWidth: .infinity, maxHeight: .infinity) }
        Tab("Accounts", systemImage: "person", value: 1) { Text("Accounts") }
        Tab("Advanced", systemImage: "star", value: 2) { Text("Advanced") } }.padding(20) } }
var w: NSWindow!
func open<V: View>(_ v: V, _ size: CGSize) {
    w?.orderOut(nil)
    w = NSWindow(contentRect: NSRect(x: screen.frame.midX - size.width / 2, y: screen.frame.midY - size.height / 2, width: size.width, height: size.height),
                 styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView], backing: .buffered, defer: false)
    w.level = .floating; w.isReleasedWhenClosed = false
    w.contentViewController = NSHostingController(rootView: v); w.setContentSize(size)
    w.setFrameOrigin(NSPoint(x: screen.frame.midX - size.width / 2, y: screen.frame.midY - size.height / 2))
    w.makeKeyAndOrderFront(nil); app.activate(ignoringOtherApps: true); spin(1)
}
func shot(_ name: String) {
    let f = w.frame, ask = "\(out)/request"
    try? "\(Int(f.minX)),\(Int(top - f.maxY)),\(Int(f.width)),\(Int(f.height)) \(name).png".write(toFile: ask, atomically: true, encoding: .utf8)
    for _ in 0..<100 where FileManager.default.fileExists(atPath: ask) { usleep(20_000) }
}
/// Films three seconds. Recording starts late, by up to two seconds on a busy Mac: things open and close until it must be over.
func film(_ name: String, on: () -> Void, off: () -> Void) { shot(name + ".mov"); for _ in 0..<4 { spin(0.8); on(); spin(0.8); off() }; spin(0.4) }
open(Split(), CGSize(width: 760, height: 460))
try? "active \(app.isActive) key \(w.isKeyWindow)".write(toFile: "\(out)/state", atomically: true, encoding: .utf8)
for (mode, ap) in [("light", NSAppearance.Name.aqua), ("dark", .darkAqua)] {
    app.appearance = NSAppearance(named: ap); spin(0.5); shot("split-\(mode)")
}
app.appearance = NSAppearance(named: .aqua); spin(0.4)
film("alert", on: { m.alert = true }, off: { m.alert = false })
film("sheet", on: { m.sheet = true }, off: { m.sheet = false })
film("popover", on: { m.popover = true }, off: { m.popover = false })
film("sidebar", on: { withAnimation { m.columns = .detailOnly } }, off: { withAnimation { m.columns = .all } })
open(Tabs(), CGSize(width: 480, height: 300))
for (mode, ap) in [("light", NSAppearance.Name.aqua), ("dark", .darkAqua)] { app.appearance = NSAppearance(named: ap); spin(0.5); shot("tabs-\(mode)") }
finish("DONE \(Int(Date().timeIntervalSince(started))) s", 0)
