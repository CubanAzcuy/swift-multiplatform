// On-screen measurements that an off-screen window can't give: real active look, hover, glass, sheet, popover, menu,
// scroller. Shows its own opaque window on the built-in display for under a minute and photographs only that window's
// area. Starts only when the Mac has been idle, stops at the first key, click or pointer movement, then puts the
// pointer and the front app back. Run it with live.sh: only an app opened by the system becomes active.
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
    CGWarpMouseCursorPosition(home)
    previous?.activate()
    print(why); exit(code)
}
// Through `finish`, which puts the pointer and the front app back and leaves a result, so it isn't started again.
DispatchQueue.global().asyncAfter(deadline: .now() + 70) { finish("DONE (TIMEOUT, incomplete)", 2) }
func spin(_ s: Double) {
    let end = Date(timeIntervalSinceNow: s)
    while Date() < end {
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.02))
        if idle() < Date().timeIntervalSince(started) { finish("STOPPED: somebody is using the Mac", 4) }
    }
}

final class Model: ObservableObject { @Published var sheet = false; @Published var popover = false; @Published var frames: [String: CGRect] = [:]
    @Published var on = true; @Published var v = 0.5; @Published var text = "Text"; @Published var pick = 0 }
let model = Model()
struct Spot: ViewModifier {
    let name: String
    func body(content: Content) -> some View {
        content.background(GeometryReader { g in Color.clear.onAppear { model.frames[name] = g.frame(in: .global) } })
    }
}
/// Must turn red under the pointer: without it, "no change on hover" would prove nothing.
struct Proof: View { @State var over = false
    var body: some View { Text("Hover proof").padding(4).background(over ? Color.red : .gray.opacity(0.2)).onHover { over = $0 } } }
struct Board: View {
    @ObservedObject var m = model
    var body: some View {
        HStack(alignment: .top, spacing: 30) {
            VStack(alignment: .leading, spacing: 14) {
                Button("Bordered") {}.modifier(Spot(name: "bordered"))
                Button("Prominent") {}.buttonStyle(.borderedProminent).modifier(Spot(name: "prominent"))
                Button("Destructive", role: .destructive) {}.modifier(Spot(name: "destructive"))
                Button("Borderless") {}.buttonStyle(.borderless).modifier(Spot(name: "borderless"))
                Button("Plain") {}.buttonStyle(.plain).modifier(Spot(name: "plain"))
                Toggle("Checkbox", isOn: $m.on).modifier(Spot(name: "checkbox"))
                Toggle("Switch", isOn: $m.on).toggleStyle(.switch).modifier(Spot(name: "switch"))
                Slider(value: $m.v).frame(width: 160).modifier(Spot(name: "slider"))
                Picker("Pick", selection: $m.pick) { Text("One").tag(0); Text("Two").tag(1) }.frame(width: 160).modifier(Spot(name: "popup"))
                Picker("Seg", selection: $m.pick) { Text("One").tag(0); Text("Two").tag(1) }.pickerStyle(.segmented).frame(width: 160).modifier(Spot(name: "segmented"))
                Proof().modifier(Spot(name: "proof"))
                TextField("Field", text: $m.text).frame(width: 160).modifier(Spot(name: "field"))
            }.frame(width: 190, alignment: .leading)
            ZStack {
                LinearGradient(colors: [.red, .yellow, .green, .blue], startPoint: .topLeading, endPoint: .bottomTrailing)
                VStack(spacing: 18) {
                    Button("Glass") {}.buttonStyle(.glass).modifier(Spot(name: "glass"))
                    Button("Glass Prominent") {}.buttonStyle(.glassProminent).modifier(Spot(name: "glassProminent"))
                    Text("glassEffect").padding(16).glassEffect()
                    Text("clear").padding(16).glassEffect(.clear)
                    Text("material").padding(16).background(.regularMaterial, in: .rect(cornerRadius: 12))
                }
            }.frame(width: 220, height: 380)
            VStack(alignment: .leading) {
                Button("Popover") {}.popover(isPresented: $m.popover) { Text("Popover content").padding(20) }
                List(0..<40, id: \.self) { Text("Row \($0)") }.frame(width: 200, height: 330).modifier(Spot(name: "list"))
            }
        }.padding(20).frame(width: 760, height: 510, alignment: .topLeading)
            .sheet(isPresented: $m.sheet) { VStack(spacing: 16) { Text("Sheet title").font(.headline); Text("Sheet content"); Button("Done") {}.keyboardShortcut(.defaultAction) }.padding(24) }
    }
}
guard let screen = NSScreen.screens.first(where: { CGDisplayIsBuiltin($0.deviceDescription[.init("NSScreenNumber")] as! CGDirectDisplayID) != 0 }) else { print("NO BUILT-IN DISPLAY"); exit(5) }
let w = NSWindow(contentRect: NSRect(x: screen.frame.midX - 380, y: screen.frame.midY - 255, width: 760, height: 510),
                 styleMask: [.titled, .closable], backing: .buffered, defer: false)
w.title = "Measuring native controls"
w.level = .floating
w.isReleasedWhenClosed = false
let host = NSHostingView(rootView: Board())
w.contentView = host
w.makeKeyAndOrderFront(nil)
app.activate(ignoringOtherApps: true)
let topY = NSScreen.screens[0].frame.maxY          // CoreGraphics counts from the top of the main display
func area(_ r: NSRect) -> CGRect { CGRect(x: r.minX, y: topY - r.maxY, width: r.width, height: r.height) }
func shot(_ name: String) {
    // The script that started us takes the picture (it has the permission): it answers by deleting the request.
    let r = area(w.frame), ask = "\(out)/request"
    try? "\(Int(r.minX)),\(Int(r.minY)),\(Int(r.width)),\(Int(r.height)) live-\(name).png".write(toFile: ask + ".tmp", atomically: true, encoding: .utf8)
    rename(ask + ".tmp", ask)
    for _ in 0..<100 where FileManager.default.fileExists(atPath: ask) { usleep(20_000) }
}
func point(to name: String) {
    guard let f = model.frames[name] else { print("no frame", name); return }
    let c = area(w.convertToScreen(host.convert(NSRect(x: f.midX, y: host.isFlipped ? f.midY : host.bounds.height - f.midY, width: 0, height: 0), to: nil)))
    for k in stride(from: 12.0, through: 0, by: -2) { CGWarpMouseCursorPosition(CGPoint(x: c.minX - k, y: c.minY)); usleep(8000) }
}
spin(1.2)
try? "active \(app.isActive) key \(w.isKeyWindow)".write(toFile: "\(out)/state", atomically: true, encoding: .utf8)
for (mode, ap) in [("light", NSAppearance.Name.aqua), ("dark", .darkAqua)] {
    w.appearance = NSAppearance(named: ap)
    CGWarpMouseCursorPosition(CGPoint(x: area(w.frame).minX + 8, y: area(w.frame).maxY - 6)); spin(0.6); shot("rest-\(mode)")
    for n in mode == "light" ? ["proof", "bordered", "prominent", "borderless", "plain", "checkbox", "switch", "slider", "popup", "segmented", "field", "glass", "glassProminent", "list"] : ["bordered", "prominent", "glass"] {
        point(to: n); spin(0.45); shot("hover-\(n)-\(mode)")
    }
    model.popover = true; spin(0.8); shot("popover-\(mode)"); model.popover = false; spin(0.5)
    model.sheet = true; spin(0.9); shot("sheet-\(mode)"); model.sheet = false; spin(0.6)
    let menu = NSMenu(); for t in ["Copy", "Paste"] { menu.addItem(withTitle: t, action: #selector(NSText.copy(_:)), keyEquivalent: t == "Copy" ? "c" : "v") }
    menu.addItem(.separator()); menu.addItem(withTitle: "Delete", action: nil, keyEquivalent: ""); menu.autoenablesItems = false
    let timer = Timer(timeInterval: 0.5, repeats: false) { _ in shot("menu-\(mode)"); menu.cancelTracking() }
    RunLoop.current.add(timer, forMode: .eventTracking)
    menu.popUp(positioning: menu.items[0], at: NSPoint(x: 300, y: 200), in: host)
    spin(0.4)
}
finish("DONE \(Int(Date().timeIntervalSince(started))) s", 0)
