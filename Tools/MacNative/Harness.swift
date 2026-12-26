// Shared off-screen host. Compile with a program: swiftc -O Harness.swift X.swift -o /tmp/x && /tmp/x OUTDIR
// Windows sit far off screen, are never activated, and every program exits by itself within 60 s.
import AppKit
import SwiftUI

/// A window that can claim to be key, so controls draw their active look without taking focus.
final class MWindow: NSWindow {
    var fakeKey = true
    override var canBecomeKey: Bool { true }
    override var isKeyWindow: Bool { fakeKey }
    override var isMainWindow: Bool { fakeKey }
    @objc(hasKeyAppearance) var mHasKeyAppearance: Bool { fakeKey }
    @objc(hasMainAppearance) var mHasMainAppearance: Bool { fakeKey }
    @objc(_hasKeyAppearance) var m_HasKeyAppearance: Bool { fakeKey }
    @objc(_hasMainAppearance) var m_HasMainAppearance: Bool { fakeKey }
    @objc(_hasActiveAppearance) var m_HasActive: Bool { fakeKey }
    override func constrainFrameRect(_ f: NSRect, to s: NSScreen?) -> NSRect { f }
}

let outDir = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "/tmp"
func setup() {
    let app = NSApplication.shared
    app.setActivationPolicy(.accessory)
    // These change native colours, borders and motion, so every recording says what it was taken with.
    let ws = NSWorkspace.shared
    print("conditions: contrast \(ws.accessibilityDisplayShouldIncreaseContrast) transparency-reduced \(ws.accessibilityDisplayShouldReduceTransparency) motion-reduced \(ws.accessibilityDisplayShouldReduceMotion) accent \(NSColor.controlAccentColor)")
    DispatchQueue.global().asyncAfter(deadline: .now() + 55) { print("TIMEOUT"); exit(2) }
}
func spin(_ s: Double = 0.15) { RunLoop.current.run(until: Date(timeIntervalSinceNow: s)) }

let appearances: [(String, NSAppearance.Name)] = [("light", .aqua), ("dark", .darkAqua)]

struct Hosted { let window: MWindow; let host: NSView; let size: CGSize }

func host<V: View>(_ v: V, _ ap: NSAppearance.Name = .aqua, width: CGFloat? = nil, height: CGFloat? = nil,
                   key: Bool = true, pad: CGFloat = 8, titled: Bool = false) -> Hosted {
    let root = v.padding(pad).frame(width: width, height: height).environment(\.controlActiveState, key ? .key : .inactive)
    let h = NSHostingView(rootView: root)
    let size = CGSize(width: width ?? h.fittingSize.width, height: height ?? h.fittingSize.height)
    let w = MWindow(contentRect: NSRect(x: -20000, y: -20000, width: max(size.width, 1), height: max(size.height, 1)),
                    styleMask: titled ? [.titled, .closable, .resizable] : [.borderless], backing: .buffered, defer: false)
    w.fakeKey = key
    w.isReleasedWhenClosed = false
    w.appearance = NSAppearance(named: ap)
    w.backgroundColor = .clear
    w.isOpaque = false
    w.contentView = h
    w.orderBack(nil)
    NotificationCenter.default.post(name: key ? NSWindow.didBecomeKeyNotification : NSWindow.didResignKeyNotification, object: w)
    spin(0.2)
    h.layoutSubtreeIfNeeded()
    return Hosted(window: w, host: h, size: size)
}

/// 2x sRGB picture of a view. `bg` nil keeps transparency.
struct Shot {
    let rep: NSBitmapImageRep
    var w: Int { rep.pixelsWide }
    var h: Int { rep.pixelsHigh }
    /// straight (un-premultiplied) r,g,b,a 0-255 at pixel x,y, origin top left
    func px(_ x: Int, _ y: Int) -> [Int] {
        guard x >= 0, y >= 0, x < w, y < h, let d = rep.bitmapData else { return [0, 0, 0, 0] }
        let p = d + y * rep.bytesPerRow + x * rep.samplesPerPixel
        let a = Int(p[3])
        if a == 0 { return [0, 0, 0, 0] }
        return [min(255, Int(p[0]) * 255 / a), min(255, Int(p[1]) * 255 / a), min(255, Int(p[2]) * 255 / a), a]
    }
    func c(_ x: CGFloat, _ y: CGFloat) -> String { let v = px(Int(x * 2), Int(y * 2)); return "\(v[0]),\(v[1]),\(v[2])" + (v[3] < 255 ? " a\(v[3])" : "") }
    func save(_ name: String) { try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: outDir + "/" + name + ".png")) }
}

func shot(_ view: NSView, bg: NSColor? = nil) -> Shot {
    let s = view.bounds.size
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(ceil(s.width)) * 2, pixelsHigh: Int(ceil(s.height)) * 2, bitsPerSample: 8,
                               samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        .retagging(with: .sRGB)!
    rep.size = NSSize(width: ceil(s.width), height: ceil(s.height))
    if let bg = bg {
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        view.effectiveAppearance.performAsCurrentDrawingAppearance { bg.setFill(); NSRect(origin: .zero, size: rep.size).fill() }
        NSGraphicsContext.restoreGraphicsState()
    }
    view.cacheDisplay(in: view.bounds, to: rep)
    return Shot(rep: rep)
}

/// Bounding box (points) and corner radius estimate of the pixels with alpha above `minA`.
struct Shape: CustomStringConvertible {
    var x = 0.0, y = 0.0, w = 0.0, h = 0.0, r = 0.0, alpha = 0
    var description: String { w == 0 ? "none" : String(format: "x%.1f y%.1f w%.1f h%.1f r~%.1f", x, y, w, h, r) }
}
func shape(_ s: Shot, minA: Int = 8, in region: CGRect? = nil) -> Shape {
    let x0 = max(0, Int((region?.minX ?? 0) * 2)), y0 = max(0, Int((region?.minY ?? 0) * 2))
    let x1 = region.map { min(s.w, Int($0.maxX * 2)) } ?? s.w, y1 = region.map { min(s.h, Int($0.maxY * 2)) } ?? s.h
    var l = Int.max, t = Int.max, rt = -1, b = -1
    for y in y0..<y1 { for x in x0..<x1 where s.px(x, y)[3] > minA { l = min(l, x); t = min(t, y); rt = max(rt, x); b = max(b, y) } }
    if rt < 0 { return Shape() }
    let fillA = s.px((l + rt) / 2, (t + b) / 2)[3]
    let edgeA = s.px((l + rt) / 2, min(b, t + 2))[3]
    let th = max(minA, max(fillA, edgeA) / 2)
    var d = 0
    while d < min(rt - l, b - t) / 2 && s.px(l + d, t + d)[3] <= th { d += 1 }
    var sh = Shape()
    sh.x = Double(l) / 2; sh.y = Double(t) / 2; sh.w = Double(rt - l + 1) / 2; sh.h = Double(b - t + 1) / 2
    sh.r = min(Double(d) / 2 / 0.2929, min(sh.w, sh.h) / 2)
    sh.alpha = fillA
    return sh
}

func subviews(_ v: NSView) -> [NSView] { v.subviews.flatMap { [$0] + subviews($0) } }
func dumpTree(_ v: NSView, _ root: NSView, _ depth: Int = 1) {
    for s in v.subviews {
        let f = s.convert(s.bounds, to: root)
        var extra = ""
        if let c = s as? NSControl { extra = " size=\(c.controlSize.rawValue) font=\(c.font?.pointSize ?? 0)/\(c.font?.fontName ?? "-")" }
        if let b = s as? NSButton { extra += " bezel=\(b.bezelStyle.rawValue)" }
        print(String(repeating: "  ", count: depth) + "\(type(of: s)) \(Int(f.minX*2)/2),\(f.minY) \(f.width)x\(f.height)\(extra)")
        dumpTree(s, root, depth + 1)
    }
}
/// How many pixels differ between two shots, and the largest channel difference.
func diff(_ a: Shot, _ b: Shot) -> (Int, Int) {
    var n = 0, m = 0
    for y in 0..<min(a.h, b.h) { for x in 0..<min(a.w, b.w) {
        let p = a.px(x, y), q = b.px(x, y)
        let d = max(abs(p[0]-q[0]), abs(p[1]-q[1]), abs(p[2]-q[2]), abs(p[3]-q[3]))
        if d > 3 { n += 1; m = max(m, d) }
    } }
    return (n, m)
}
/// Labelled grid of shots on the window background colour, saved as PNG.
func sheet(_ cells: [(String, Shot)], _ name: String, cols: Int = 4, dark: Bool = false) {
    if cells.isEmpty { return }
    let cw = cells.map { CGFloat($0.1.w) / 2 }.max()! + 16, ch = cells.map { CGFloat($0.1.h) / 2 }.max()! + 26
    let n = min(cols, cells.count), rows = (cells.count + n - 1) / n
    let W = cw * CGFloat(n), H = ch * CGFloat(rows)
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(W * 2), pixelsHigh: Int(H * 2), bitsPerSample: 8, samplesPerPixel: 4,
                               hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!.retagging(with: .sRGB)!
    rep.size = NSSize(width: W, height: H)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    (dark ? NSColor(srgbRed: 30/255, green: 30/255, blue: 30/255, alpha: 1) : .white).setFill()
    NSRect(x: 0, y: 0, width: W, height: H).fill()
    for (i, cell) in cells.enumerated() {
        let x = CGFloat(i % n) * cw + 8, top = CGFloat(i / n) * ch
        (cell.0 as NSString).draw(at: NSPoint(x: x, y: H - top - 16), withAttributes: [.font: NSFont.systemFont(ofSize: 10), .foregroundColor: dark ? NSColor.white : NSColor.black])
        let s = NSSize(width: CGFloat(cell.1.w) / 2, height: CGFloat(cell.1.h) / 2)
        cell.1.rep.draw(in: NSRect(x: x, y: H - top - 20 - s.height, width: s.width, height: s.height), from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: false, hints: nil)
    }
    NSGraphicsContext.restoreGraphicsState()
    try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: outDir + "/" + name + ".png"))
}

// MARK: - pointer and label helpers
func mouse(_ t: NSEvent.EventType, _ p: NSPoint, _ w: NSWindow) -> NSEvent {
    NSEvent.mouseEvent(with: t, location: p, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: w.windowNumber,
                       context: nil, eventNumber: 1, clickCount: t == .mouseMoved ? 0 : 1, pressure: t == .leftMouseDown ? 1 : 0)!
}
/// centre of the hosted content in window coordinates
func mid(_ h: Hosted) -> NSPoint { NSPoint(x: h.size.width / 2, y: h.size.height / 2) }
/// Tells every tracking area under the point that the pointer entered, and sends mouseMoved. Returns areas told.
@discardableResult func hover(_ h: Hosted, _ p: NSPoint? = nil) -> Int {
    let pt = p ?? mid(h); var n = 0
    for v in [h.host] + subviews(h.host) {
        v.updateTrackingAreas()
        for a in v.trackingAreas where v.convert(v.bounds, to: nil).contains(pt) {
            guard let o = a.owner as? NSObject else { continue }
            let e = NSEvent.enterExitEvent(with: .mouseEntered, location: pt, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                                           windowNumber: h.window.windowNumber, context: nil, eventNumber: 2, trackingNumber: 0, userData: nil)!
            if o.responds(to: #selector(NSResponder.mouseEntered(with:))) { o.perform(#selector(NSResponder.mouseEntered(with:)), with: e); n += 1 }
            if o.responds(to: #selector(NSResponder.mouseMoved(with:))) { o.perform(#selector(NSResponder.mouseMoved(with:)), with: mouse(.mouseMoved, pt, h.window)) }
        }
    }
    h.window.sendEvent(mouse(.mouseMoved, pt, h.window))
    spin(0.35)
    return n
}
/// Pressed look. AppKit-backed buttons are highlighted directly (their tracking loop would block);
/// SwiftUI-drawn ones get mouseDown through window.sendEvent.
func pressedShot(_ h: Hosted, bg: NSColor?) -> Shot {
    if let b = subviews(h.host).compactMap({ $0 as? NSButton }).first {
        b.highlight(true); spin(0.2); let s = shot(h.host, bg: bg); b.highlight(false); return s
    }
    h.window.sendEvent(mouse(.leftMouseDown, mid(h), h.window)); spin(0.35)
    let s = shot(h.host, bg: bg)
    h.window.sendEvent(mouse(.leftMouseUp, mid(h), h.window)); spin(0.2)
    return s
}
/// Bounding box of pixels that differ from the pixel at `ref` (label ink inside a filled shape).
func ink(_ s: Shot, in r: CGRect, ref: CGPoint, th: Int = 40) -> Shape {
    let f = s.px(Int(ref.x * 2), Int(ref.y * 2))
    var l = Int.max, t = Int.max, rt = -1, b = -1
    for y in max(0, Int(r.minY * 2))..<min(s.h, Int(r.maxY * 2)) { for x in max(0, Int(r.minX * 2))..<min(s.w, Int(r.maxX * 2)) {
        let p = s.px(x, y)
        if abs(p[0]-f[0]) + abs(p[1]-f[1]) + abs(p[2]-f[2]) + abs(p[3]-f[3]) > th { l = min(l, x); t = min(t, y); rt = max(rt, x); b = max(b, y) }
    } }
    var sh = Shape(); if rt < 0 { return sh }
    sh.x = Double(l)/2; sh.y = Double(t)/2; sh.w = Double(rt-l+1)/2; sh.h = Double(b-t+1)/2; return sh
}
/// The most contrasting pixel inside `r` compared with `ref`: the label or glyph colour.
func strongest(_ s: Shot, in r: CGRect, ref: CGPoint) -> String {
    let f = s.px(Int(ref.x * 2), Int(ref.y * 2)); var best = -1, c = [0,0,0,0]
    for y in max(0, Int(r.minY * 2))..<min(s.h, Int(r.maxY * 2)) { for x in max(0, Int(r.minX * 2))..<min(s.w, Int(r.maxX * 2)) {
        let p = s.px(x, y); let d = abs(p[0]-f[0]) + abs(p[1]-f[1]) + abs(p[2]-f[2]) + abs(p[3]-f[3])
        if d > best { best = d; c = p }
    } }
    return "\(c[0]),\(c[1]),\(c[2])" + (c[3] < 255 ? " a\(c[3])" : "")
}
/// Font size and weight of a label, found by matching its ink box against reference Text renders.
var refInk: [String: [(String, Double, Double)]] = [:]
/// `th`: the threshold `inkBox` was found with; the references are boxed with the same, or faint edges count on one side only.
func fontGuess(_ text: String, _ inkBox: Shape, th: Int = 40) -> String {
    let cached = "\(th) \(text)"
    if refInk[cached] == nil {
        var table: [(String, Double, Double)] = []
        for size in [9.0, 10, 11, 12, 13, 14, 15, 16, 17] { for (wn, w) in [("regular", Font.Weight.regular), ("medium", .medium), ("semibold", .semibold)] {
            let h = host(Text(text).font(.system(size: size, weight: w)).fixedSize(), pad: 4)
            let k = ink(shot(h.host), in: CGRect(origin: .zero, size: h.size), ref: CGPoint(x: 1, y: 1), th: th)
            table.append(("\(Int(size)) \(wn)", k.w, k.h))
        } }
        refInk[cached] = table
    }
    return refInk[cached]!.min { abs($0.1 - inkBox.w) * 2 + abs($0.2 - inkBox.h) < abs($1.1 - inkBox.w) * 2 + abs($1.2 - inkBox.h) }!.0
}

/// Scan along a horizontal (dx) or vertical line, in points: the runs of equal colour, "from-to r,g,b".
func runs(_ s: Shot, x: CGFloat? = nil, y: CGFloat? = nil, tol: Int = 6) -> String {
    var out: [(Int, Int, [Int])] = []
    let n = x == nil ? s.w : s.h
    for i in 0..<n {
        let p = x == nil ? s.px(i, Int(y! * 2)) : s.px(Int(x! * 2), i)
        if let last = out.last, zip(last.2, p).allSatisfy({ abs($0 - $1) <= tol }) { out[out.count - 1].1 = i + 1 }
        else { out.append((i, i + 1, p)) }
    }
    return out.filter { $0.1 - $0.0 >= 2 }.map { "\(Double($0.0)/2)-\(Double($0.1)/2):\($0.2[0]),\($0.2[1]),\($0.2[2])\($0.2[3] < 255 ? "a\($0.2[3])" : "")" }.joined(separator: " | ")
}
