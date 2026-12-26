// Liquid Glass at one position of the slider in System Settings › Appearance (macOS 27), over fixed colours, and a window with a sidebar.
// The position is this program's own (`-NSGlassTintAmount 0.5` behind the folder); the system's setting is not touched.
// Run it with live.sh: LIVE_ARGS="-NSGlassTintAmount 0" live.sh OUTDIR LiveGlass.swift
import AppKit
import SwiftUI

let out = CommandLine.arguments[1]
let app = NSApplication.shared
app.setActivationPolicy(.regular)
let started = Date(), amount = UserDefaults.standard.object(forKey: "NSGlassTintAmount").map { "\($0)" } ?? "unset"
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
DispatchQueue.global().asyncAfter(deadline: .now() + 60) { finish("DONE (TIMEOUT, incomplete)", 2) }
func spin(_ s: Double) {
    let end = Date(timeIntervalSinceNow: s)
    while Date() < end {
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.02))
        if idle() < Date().timeIntervalSince(started) { finish("STOPPED: somebody is using the Mac", 4) }
    }
}
/// Columns: white, light gray, gray, black, orange. Rows: regular, tinted blue, clear, a glass button, a prominent one. 110 x 60 each.
struct Board: View {
    let grounds: [Color] = [.white, Color(white: 0.75), Color(white: 0.5), .black, Color(red: 1, green: 0.5, blue: 0)]
    var body: some View {
        HStack(spacing: 0) {
            ForEach(0..<5, id: \.self) { i in
                VStack(spacing: 20) {
                    Color.clear.frame(width: 110, height: 60).glassEffect(.regular, in: .rect(cornerRadius: 16))
                    Color.clear.frame(width: 110, height: 60).glassEffect(.regular.tint(.blue), in: .rect(cornerRadius: 16))
                    Color.clear.frame(width: 110, height: 60).glassEffect(.clear, in: .rect(cornerRadius: 16))
                    Button("Glass") {}.buttonStyle(.glass)
                    Button("Glass") {}.buttonStyle(.glassProminent)
                }.frame(width: 150, height: 420).background(grounds[i])
            }
        }
    }
}
struct Split: View {
    @State var pick: Int? = 2
    var body: some View {
        NavigationSplitView {
            List(1..<6, id: \.self, selection: $pick) { Label("Item \($0)", systemImage: "star") }.navigationSplitViewColumnWidth(148)
        } detail: {
            LinearGradient(colors: [.red, .yellow, .green, .blue], startPoint: .topLeading, endPoint: .bottomTrailing).backgroundExtensionEffect()
                .navigationTitle("Title").toolbar { Button("Add", systemImage: "plus") {}; Button("Delete", systemImage: "trash") {} }
        }
    }
}
guard let screen = NSScreen.screens.first(where: { CGDisplayIsBuiltin($0.deviceDescription[.init("NSScreenNumber")] as! CGDirectDisplayID) != 0 }) else { finish("NO BUILT-IN DISPLAY", 5) }
let topY = NSScreen.screens[0].frame.maxY
func shot(_ w: NSWindow, _ name: String) {
    let r = w.frame, ask = "\(out)/request"
    try? "\(Int(r.minX)),\(Int(topY - r.maxY)),\(Int(r.width)),\(Int(r.height)) \(name).png".write(toFile: ask + ".tmp", atomically: true, encoding: .utf8)
    rename(ask + ".tmp", ask)
    for _ in 0..<100 where FileManager.default.fileExists(atPath: ask) { usleep(20_000) }
}
func window(_ v: some View, _ size: CGSize) -> NSWindow {
    let w = NSWindow(contentRect: NSRect(x: screen.frame.midX - size.width / 2, y: screen.frame.midY - size.height / 2, width: size.width, height: size.height),
                     styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView], backing: .buffered, defer: false)
    w.level = .floating; w.isReleasedWhenClosed = false
    w.contentViewController = NSHostingController(rootView: v)
    w.setContentSize(size); w.makeKeyAndOrderFront(nil); app.activate(ignoringOtherApps: true)
    return w
}
for (kind, make) in [("board", { window(Board(), CGSize(width: 750, height: 450)) }), ("split", { window(Split(), CGSize(width: 700, height: 420)) })] {
    let w = make()
    for (mode, ap) in [("light", NSAppearance.Name.aqua), ("dark", .darkAqua)] {
        w.appearance = NSAppearance(named: ap); spin(1); shot(w, "\(kind)-\(mode)-\(amount)")
    }
    w.orderOut(nil)
}
finish("DONE \(amount), active \(app.isActive)", 0)
