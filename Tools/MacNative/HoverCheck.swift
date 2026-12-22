// Run: swiftc -O -parse-as-library Harness.swift HoverCheck.swift -o /tmp/hover && /tmp/hover OUTDIR   (positive control: does synthetic hover / press reach SwiftUI?)
import AppKit
import SwiftUI
struct H: View { @State var on = false; var body: some View { Rectangle().fill(on ? Color.red : .blue).frame(width: 40, height: 20).onHover { on = $0 } } }
struct P: ButtonStyle { func makeBody(configuration c: Configuration) -> some View { c.label.foregroundStyle(.white).padding(6).background(c.isPressed ? Color.red : .blue) } }
@main struct Main { static func main() {
    setup()
    let h = host(H()); let a = shot(h.host); let n = hover(h); let b = shot(h.host)
    print("onHover: areas \(n), changed pixels \(diff(a, b)), colour \(b.c(h.size.width/2, h.size.height/2))")
    let p = host(Button("abc") {}.buttonStyle(P())); let c = shot(p.host); let d = pressedShot(p, bg: nil)
    print("custom ButtonStyle pressed: changed pixels \(diff(c, d))")
    for (name, r) in [("none", ButtonRole?.none), ("destructive", .destructive)] {
        let q = host(Button("Delete", role: r) {}); let e = shot(q.host, bg: .white); let f = pressedShot(q, bg: .white)
        print("role \(name): pressed changed \(diff(e, f)); tracking areas \(hover(q))")
    }
} }
