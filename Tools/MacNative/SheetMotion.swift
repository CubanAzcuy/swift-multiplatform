// Samples a real sheet's window while it opens and closes: its frame, opacity and layer, as the window server has them.
import AppKit
func idle() -> Double { [CGEventType.keyDown, .leftMouseDown, .scrollWheel, .mouseMoved].map { CGEventSource.secondsSinceLastEventType(.hidSystemState, eventType: $0) }.min()! }
guard idle() > 40 else { print("BUSY"); exit(3) }
let previous = NSWorkspace.shared.frontmostApplication
let app = NSApplication.shared; app.setActivationPolicy(.regular)
let w = NSWindow(contentRect: NSRect(x: 300, y: 300, width: 700, height: 500), styleMask: [.titled], backing: .buffered, defer: false); w.isReleasedWhenClosed = false
w.makeKeyAndOrderFront(nil); app.activate(ignoringOtherApps: true)
func spin(_ s: Double) { let e = Date(timeIntervalSinceNow: s); while Date() < e { RunLoop.current.run(mode: .default, before: Date(timeIntervalSinceNow: 0.01)) } }
spin(0.8)
let sheet = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 300, height: 200), styleMask: [.titled], backing: .buffered, defer: false); sheet.isReleasedWhenClosed = false
var t0 = CACurrentMediaTime(), last = ""
let lock = NSLock()      // `t0` and `last` are the sampling thread's and the main one's
let id = CGWindowID(sheet.windowNumber)
func sample() {
    // Every window of this app: the sheet's and the dimming behind it.
    let list = (CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? []).filter { ($0[kCGWindowOwnerPID as String] as? Int32) == getpid() }
    let s = list.map { i in let b = i[kCGWindowBounds as String] as? [String: Double] ?? [:]; return String(format: "[%d a%.3f %.1f,%.1f %.1fx%.1f]", i[kCGWindowNumber as String] as? Int ?? 0, i[kCGWindowAlpha as String] as? Double ?? -1, b["X"] ?? 0, b["Y"] ?? 0, b["Width"] ?? 0, b["Height"] ?? 0) }.joined(separator: " ")
    lock.lock(); defer { lock.unlock() }
    if s != last { print(String(format: "%.0f ms  ", (CACurrentMediaTime() - t0) * 1000) + s); last = s }
}
print("sheet", id)
Thread.detachNewThread { while true { sample(); usleep(4000) } }
print("OPEN"); lock.lock(); t0 = CACurrentMediaTime(); lock.unlock(); w.beginSheet(sheet) { _ in }; print(String(format: "returned %.0f", (CACurrentMediaTime() - t0) * 1000)); spin(0.8)
print("CLOSE"); lock.lock(); last = ""; t0 = CACurrentMediaTime(); lock.unlock(); w.endSheet(sheet); print(String(format: "returned %.0f", (CACurrentMediaTime() - t0) * 1000)); spin(0.6)
previous?.activate(); exit(0)
