// Run: swiftc -O -parse-as-library Harness.swift Geometry.swift -o /tmp/geom && /tmp/geom OUTDIR   (corner radii, label spacing, focus ring)
import AppKit
import SwiftUI

@main struct Main { static func main() {
    setup()
    print("## radius method calibration (RoundedRectangle drawn with a known radius)")
    for r in [4.0, 6, 8, 12] { for st in [RoundedCornerStyle.circular, .continuous] {
        let h = host(RoundedRectangle(cornerRadius: r, style: st).fill(Color.black).frame(width: 80, height: 40), pad: 8)
        print("true r \(r) \(st == .circular ? "circular" : "continuous"): \(shape(shot(h.host)))")
    } }
    func corner<V: View>(_ n: String, _ v: V, part: Int? = nil) {
        let h = host(v)
        let s = shot(h.host)
        var rect: CGRect? = nil
        if let i = part { let c = subviews(h.host).compactMap { $0 as? NSControl }; if i < c.count { rect = c[i].convert(c[i].bounds, to: h.host).insetBy(dx: -2, dy: -2) } }
        print("| \(n) | \(shape(s, minA: 4, in: rect)) |")
    }
    print("\n## visible shapes (light, key)\n| control | box and radius estimate |\n|---|---|")
    for (n, sz) in [("small", ControlSize.small), ("regular", .regular), ("large", .large)] {
        corner("button bordered \(n), empty label", Button { } label: { Color.clear.frame(width: 40, height: 1) }.controlSize(sz))
    }
    corner("checkbox box", Toggle("", isOn: .constant(false)).toggleStyle(.checkbox).labelsHidden(), part: 0)
    corner("popup", Picker("", selection: .constant(1)) { Text(" ").tag(1) }.labelsHidden().frame(width: 80), part: 0)
    corner("segmented track", Picker("", selection: .constant(9)) { Text(" ").tag(1); Text(" ").tag(2) }.pickerStyle(.segmented).labelsHidden().frame(width: 120), part: 0)
    corner("stepper", Stepper("", value: .constant(1)).labelsHidden(), part: 0)
    corner("textfield rounded", TextField("", text: .constant("")).textFieldStyle(.roundedBorder).frame(width: 120))
    corner("textfield square", TextField("", text: .constant("")).textFieldStyle(.squareBorder).frame(width: 120))
    corner("groupbox", GroupBox { Color.clear.frame(width: 100, height: 50) })
    corner("gauge linearCapacity", Gauge(value: 1.0) { EmptyView() }.gaugeStyle(.linearCapacity).frame(width: 100))
    corner("progress linear", ProgressView(value: 1.0).frame(width: 100))

    print("\n## spacing")
    for (n, t) in [("13 regular 'Label'", "Label")] { let h = NSHostingView(rootView: Text(t)); print("\(n) text width \(h.fittingSize)") }
    print("checkbox+Label \(NSHostingView(rootView: Toggle("Label", isOn: .constant(true)).toggleStyle(.checkbox)).fittingSize) (box 16)")
    print("switch+Label \(NSHostingView(rootView: Toggle("Label", isOn: .constant(true)).toggleStyle(.switch)).fittingSize) (track 54)")
    print("switch labelsHidden \(NSHostingView(rootView: Toggle("Label", isOn: .constant(true)).toggleStyle(.switch).labelsHidden()).fittingSize)")
    print("VStack 2 texts default spacing \(NSHostingView(rootView: VStack { Text("A"); Text("A") }).fittingSize); HStack \(NSHostingView(rootView: HStack { Color.red.frame(width: 10, height: 10); Color.red.frame(width: 10, height: 10) }).fittingSize); default .padding() on 10x10 \(NSHostingView(rootView: Color.red.frame(width: 10, height: 10).padding()).fittingSize)")

    print("\n## focus ring")
    for (n, v) in [("textfield", AnyView(TextField("", text: .constant("Text")).textFieldStyle(.roundedBorder).frame(width: 120))),
                   ("checkbox", AnyView(Toggle("Label", isOn: .constant(false)).toggleStyle(.checkbox))),
                   ("button", AnyView(Button("Button") {}))] {
        let h = host(v, pad: 12)
        let before = shot(h.host, bg: .white)
        var target: NSView? = subviews(h.host).first { $0 is NSTextField && ($0 as! NSTextField).isEditable }
        if target == nil { target = subviews(h.host).first { $0 is NSButton } }
        if target == nil { target = subviews(h.host).first { $0.acceptsFirstResponder } }
        var ok = false
        if let t = target { ok = h.window.makeFirstResponder(t) }
        spin(0.6)
        let after = shot(h.host, bg: .white)
        print("live \(n): firstResponder \(ok) (\(target.map { String(describing: type(of: $0)) } ?? "no AppKit view")), pixels changed \(diff(before, after))")
        after.save("focus-\(n)")
    }
    // AppKit's own ring drawing around a known rect
    for (an, ap) in appearances {
        let v = Ring(frame: NSRect(x: 0, y: 0, width: 80, height: 40))
        v.appearance = NSAppearance(named: ap)
        let s = shot(v)
        print("NSFocusRingPlacement \(an), path = rect x20..60 y10..30 r6: ring box \(shape(s, minA: 4)); row y=20 \(runs(s, y: 20))")
        s.save("focusring-\(an)")
    }
    let f = NSTextField(frame: NSRect(x: 0, y: 0, width: 100, height: 24))
    print("NSTextField focusRingMaskBounds \(f.cell!.focusRingMaskBounds(forFrame: f.bounds, in: f)) for bounds \(f.bounds)")
} }
final class Ring: NSView {
    override func draw(_ r: NSRect) {
        effectiveAppearance.performAsCurrentDrawingAppearance {
            NSGraphicsContext.saveGraphicsState()
            NSFocusRingPlacement.only.set()
            NSBezierPath(roundedRect: NSRect(x: 20, y: 10, width: 40, height: 20), xRadius: 6, yRadius: 6).fill()
            NSGraphicsContext.restoreGraphicsState()
        }
    }
}
