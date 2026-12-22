// Run: swiftc -O -parse-as-library Harness.swift Fonts.swift -o /tmp/fonts && /tmp/fonts OUTDIR   (header fonts, grouped form box radius, high contrast)
import AppKit
import SwiftUI

@main struct Main { static func main() {
    setup()
    func guess<V: View>(_ n: String, _ v: V, _ text: String, _ r: CGRect, width: CGFloat, height: CGFloat) {
        let h = host(v, width: width, height: height, pad: 0); let s = shot(h.host, bg: .white)
        let i = ink(s, in: r, ref: CGPoint(x: r.minX, y: r.minY), th: 40)
        print("\(n): ink \(i) -> \(fontGuess(text, i)); colour \(strongest(s, in: r, ref: CGPoint(x: r.minX, y: r.minY)))")
    }
    guess("list header (inset)", List { Section("Header") { Text("x") } }.listStyle(.inset), "Header", CGRect(x: 8, y: 4, width: 100, height: 20), width: 260, height: 100)
    guess("list header (sidebar)", List { Section("Header") { Text("x") } }.listStyle(.sidebar), "Header", CGRect(x: 8, y: 13, width: 100, height: 19), width: 260, height: 100)
    guess("grouped form header", Form { Section("Header") { Text("x") } }.formStyle(.grouped), "Header", CGRect(x: 20, y: 12, width: 100, height: 28), width: 300, height: 120)
    guess("groupbox title", GroupBox("Title") { Color.clear.frame(width: 120, height: 20) }, "Title", CGRect(x: 2, y: 0, width: 80, height: 16), width: 130, height: 50)
    let g = host(Form { Section { Text(" "); Text(" ") } }.formStyle(.grouped), width: 300, height: 140, pad: 0)
    let s = shot(g.host, bg: .white)
    let p = s.px(60, 120)
    var rows: [String] = []
    for x in [20.5, 21.5, 23.0, 25.0, 28.0] { let col = runs(s, x: CGFloat(x), tol: 2).split(separator: "|").first { $0.contains("\(p[0]),\(p[1]),\(p[2])") }; rows.append("x=\(x):\(col ?? "-")") }
    print("grouped box top edge by x (box starts x=20): \(rows.joined(separator: "; ")); full \(runs(s, x: 150, tol: 2))")

    print("\n## high contrast appearance set on the window only")
    var cells: [(String, Shot)] = []
    for (n, ap) in [("aqua", NSAppearance.Name.aqua), ("HC light", .accessibilityHighContrastAqua), ("darkAqua", .darkAqua), ("HC dark", .accessibilityHighContrastDarkAqua)] {
        let h = host(HStack { Button("Button") {}; Toggle("Check", isOn: .constant(false)).toggleStyle(.checkbox); Toggle("", isOn: .constant(false)).toggleStyle(.switch)
                              TextField("", text: .constant("Text")).frame(width: 70); Picker("", selection: .constant(1)) { Text("A").tag(1); Text("B").tag(2) }.pickerStyle(.segmented).fixedSize() }, ap)
        let s = shot(h.host, bg: .windowBackgroundColor); cells.append((n, s)); print("\(n): row mid \(runs(s, y: h.size.height / 2 - 7).prefix(500))")
    }
    sheet(cells, "high-contrast", cols: 1)
} }
