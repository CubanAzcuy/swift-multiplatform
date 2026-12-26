// Run: swiftc -O -parse-as-library Harness.swift Buttons.swift -o /tmp/buttons && /tmp/buttons OUTDIR
import AppKit
import SwiftUI

struct Styled: View {
    let style: String, size: ControlSize, role: ButtonRole?, text: String
    var body: some View {
        let b = Button(text, role: role) {}.controlSize(size)
        switch style {
        case "bordered": b.buttonStyle(.bordered)
        case "borderedProminent": b.buttonStyle(.borderedProminent)
        case "borderless": b.buttonStyle(.borderless)
        case "plain": b.buttonStyle(.plain)
        case "link": b.buttonStyle(.link)
        case "glass": b.buttonStyle(.glass)
        case "glassProminent": b.buttonStyle(.glassProminent)
        case "defaultAction": b.keyboardShortcut(.defaultAction)
        default: b.buttonStyle(.automatic)
        }
    }
}
let styles = ["automatic", "bordered", "borderedProminent", "borderless", "plain", "link", "glass", "glassProminent", "defaultAction"]
let sizes: [(String, ControlSize)] = [("mini", .mini), ("small", .small), ("regular", .regular), ("large", .large), ("extraLarge", .extraLarge)]

@main struct Main { static func main() {
    setup()
    let text = "Button"
    if CommandLine.arguments.count <= 2 {
    print("## sizes (regular label 'Button', light, key)\n| style | size | intrinsic w x h | visible shape | label ink w x h | label font |\n|---|---|---|---|---|---|")
    for st in ["automatic", "borderedProminent", "borderless", "plain", "link"] {
        for (sn, sz) in sizes {
            let h = host(Styled(style: st, size: sz, role: nil, text: text))
            let s = shot(h.host)
            let k = shape(s)
            let full = CGRect(origin: .zero, size: h.size)
            let filled = st == "automatic" || st == "borderedProminent"
            let inner = filled ? CGRect(x: k.x + max(3, k.r * 0.6), y: k.y + 3, width: k.w - 2 * max(3, k.r * 0.6), height: k.h - 6) : full
            let i = ink(s, in: inner, ref: filled ? CGPoint(x: k.x + 4, y: k.y + k.h / 2) : CGPoint(x: 1, y: 1), th: filled ? 60 : 100)
            print("| \(st) | \(sn) | \(h.size.width - 16) x \(h.size.height - 16) | \(filled ? k.description : "no fill") | \(i.w) x \(i.h) | \(fontGuess(text, i, th: filled ? 60 : 100)) |")
        }
    }
    }
    let only = CommandLine.arguments.count > 2 ? CommandLine.arguments[2] : "light"
    for (an, ap) in appearances where an == only {
        print("\n## colours and states, regular, \(an), composited on windowBackground\n| style | state | fill at (left+5, mid) | label | shape alpha | pixels changed vs normal (count, max) |\n|---|---|---|---|---|---|")
        var cells: [(String, Shot)] = []
        for st in styles + ["destructive", "destructiveProminent", "destructiveBorderless"] {
            let real = st.hasPrefix("destructive") ? (st == "destructive" ? "automatic" : st == "destructiveProminent" ? "borderedProminent" : "borderless") : st
            let role: ButtonRole? = st.hasPrefix("destructive") ? .destructive : nil
            var normal: Shot? = nil
            for state in ["normal", "hover", "pressed", "disabled", "inactive"] {
                let h = host(Styled(style: real, size: .regular, role: role, text: text).disabled(state == "disabled"), ap, key: state != "inactive")
                if state == "hover" { hover(h) }
                let s = state == "pressed" ? pressedShot(h, bg: .windowBackgroundColor) : shot(h.host, bg: .windowBackgroundColor)
                if state == "normal" { normal = s }
                // Pressed again for the transparent picture: after the first one it is up.
                let k = shape(state == "pressed" ? pressedShot(h, bg: nil) : shot(h.host))
                let unfilled = ["borderless", "plain", "link", "glass", "glassProminent", "destructiveBorderless"].contains(st)
                let p = unfilled ? CGPoint(x: 1, y: 1) : CGPoint(x: 13, y: h.size.height / 2)
                let area = unfilled ? CGRect(x: 9, y: 9, width: h.size.width - 18, height: h.size.height - 18) : CGRect(x: 16, y: 11, width: h.size.width - 32, height: h.size.height - 22)
                let d = diff(normal!, s)
                print("| \(st) | \(state) | \(s.c(p.x, p.y)) | \(strongest(s, in: area, ref: p)) | \(k.alpha) | \(state == "normal" ? "-" : "\(d.0), \(d.1)") |")
                cells.append(("\(st) \(state)", s))
            }
        }
        sheet(cells, "buttons-\(an)", cols: 5, dark: an == "dark")
    }
    print("\n## AppKit NSButton (push)\n| controlSize | intrinsic | alignment insets t,l,b,r | font |\n|---|---|---|---|")
    for (sn, sz) in [("mini", NSControl.ControlSize.mini), ("small", .small), ("regular", .regular), ("large", .large), ("extraLarge", .extraLarge)] {
        let b = NSButton(title: "Button", target: nil, action: nil); b.controlSize = sz; b.font = .systemFont(ofSize: NSFont.systemFontSize(for: sz)); b.sizeToFit()
        let i = b.alignmentRectInsets
        print("| \(sn) | \(b.intrinsicContentSize) | \(i.top),\(i.left),\(i.bottom),\(i.right) | \(b.font!.pointSize) |")
    }
} }
