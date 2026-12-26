// The sidebar of a real split view over pages of several colours, and its selection with and without the keyboard's focus: live.sh OUTDIR LiveSidebar.swift.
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
enum Page: String, CaseIterable { case plain, white, gray, black, red, blue, stripes }
final class M: ObservableObject { @Published var pick: String? = "Inbox"; @Published var page = Page.plain; @Published var text = "Text" }
let m = M()
struct Ground: View { let page: Page
    var body: some View {
        switch page {
        case .plain: Color.clear
        case .white: Color(.sRGB, white: 1)
        case .gray: Color(.sRGB, white: 128 / 255)
        case .black: Color(.sRGB, white: 0)
        case .red: Color(.sRGB, red: 1, green: 0, blue: 0)
        case .blue: Color(.sRGB, red: 0, green: 0.4, blue: 1)
        // 80 pt wide bars of black and white from the window's left: how far the sidebar blurs.
        case .stripes: Canvas { c, s in
            c.fill(Path(CGRect(origin: .zero, size: s)), with: .color(.white))
            for x in stride(from: CGFloat(0), to: s.width, by: 160) { c.fill(Path(CGRect(x: x, y: 0, width: 80, height: s.height)), with: .color(.black)) }
        }
        }
    }
}
struct Split: View { @ObservedObject var s = m
    var body: some View {
        NavigationSplitView {
            List(selection: $s.pick) { Section("Mail") { ForEach([("Inbox", "tray"), ("Sent", "paperplane"), ("Trash", "trash")], id: \.0) { Label($0.0, systemImage: $0.1).tag($0.0) } } }
        } detail: {
            ZStack { Ground(page: s.page).ignoresSafeArea(); TextField("Name", text: $s.text).frame(width: 160) }
                .navigationTitle("Inbox").toolbar { ToolbarItem { Button("Edit") {} } }
        }
    }
}
let size = CGSize(width: 720, height: 360)
let w = NSWindow(contentRect: NSRect(x: screen.frame.midX - size.width / 2, y: screen.frame.midY - size.height / 2, width: size.width, height: size.height),
                 styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView], backing: .buffered, defer: false)
w.level = .floating; w.isReleasedWhenClosed = false
w.contentViewController = NSHostingController(rootView: Split()); w.setContentSize(size)
w.setFrameOrigin(NSPoint(x: screen.frame.midX - size.width / 2, y: screen.frame.midY - size.height / 2))
w.makeKeyAndOrderFront(nil); app.activate(ignoringOtherApps: true); spin(1)
func shot(_ name: String) {
    let f = w.frame, ask = "\(out)/request"
    try? "\(Int(f.minX)),\(Int(top - f.maxY)),\(Int(f.width)),\(Int(f.height)) \(name).png".write(toFile: ask + ".tmp", atomically: true, encoding: .utf8)
    rename(ask + ".tmp", ask)
    for _ in 0..<100 where FileManager.default.fileExists(atPath: ask) { usleep(20_000) }
}
func first<V: NSView>(_ type: V.Type, _ v: NSView) -> V? { v as? V ?? v.subviews.lazy.compactMap { first(type, $0) }.first }
let root = w.contentView!
try? "active \(app.isActive) key \(w.isKeyWindow) list \(first(NSTableView.self, root) != nil) field \(first(NSTextField.self, root) != nil)".write(toFile: "\(out)/state", atomically: true, encoding: .utf8)
for (mode, ap) in [("light", NSAppearance.Name.aqua), ("dark", .darkAqua)] {
    app.appearance = NSAppearance(named: ap)
    if let t = first(NSTableView.self, root) { w.makeFirstResponder(t) }
    for p in Page.allCases { m.page = p; spin(0.5); shot("\(p.rawValue)-\(mode)") }
    m.page = .plain
    // The list loses the keyboard's focus to a field beside it.
    func fields(_ v: NSView) -> [NSTextField] { (v as? NSTextField).map { [$0] } ?? v.subviews.flatMap(fields) }
    if let f = fields(root).first(where: \.isEditable) { w.makeFirstResponder(f) }
    spin(0.5); shot("unfocused-\(mode)")
}
finish("DONE \(Int(Date().timeIntervalSince(started))) s", 0)
