// Run: swiftc -O -parse-as-library Harness.swift Lists.swift -o /tmp/lists && /tmp/lists OUTDIR   (List styles, Table, Form)
import AppKit
import SwiftUI

struct Row: Identifiable { let id: Int; let name: String }
let rows = (1...4).map { Row(id: $0, name: "Row \($0)") }
struct L<S: ListStyle>: View { let style: S; var sections = true
    var body: some View { List(selection: .constant(Set([2]))) { Section("Header") { ForEach(rows) { Text($0.name).tag($0.id) } } }.listStyle(style) } }

func table(_ h: Hosted) -> NSTableView? { subviews(h.host).compactMap { $0 as? NSTableView }.first }

@main struct Main { static func main() {
    setup()
    var light: [(String, Shot)] = [], dark: [(String, Shot)] = []
    let items: [(String, AnyView)] = [
        ("list automatic", AnyView(L(style: .automatic))), ("list inset", AnyView(L(style: .inset))), ("list bordered", AnyView(L(style: .bordered))),
        ("list sidebar", AnyView(L(style: .sidebar))), ("list plain", AnyView(L(style: .plain))),
        ("list inset alternating", AnyView(List(rows) { Text($0.name) }.listStyle(.inset(alternatesRowBackgrounds: true)))),
        ("table", AnyView(Table(rows, selection: .constant(Set([2]))) { TableColumn("Name", value: \.name); TableColumn("Id") { Text("\($0.id)") } })),
        ("form columns", AnyView(Form { TextField("Name", text: .constant("x")); Toggle("Enabled", isOn: .constant(true)); Picker("Kind", selection: .constant(1)) { Text("One").tag(1) } }.formStyle(.columns).padding())),
        ("form grouped", AnyView(Form { Section("Header") { TextField("Name", text: .constant("x")); Toggle("Enabled", isOn: .constant(true)); LabeledContent("Info", value: "Value") } }.formStyle(.grouped))),
    ]
    for (name, v) in items {
        print("\n### \(name)")
        for (an, ap) in appearances {
            for key in [true, false] {
                let h = host(v, ap, width: 260, height: 180, key: key, pad: 0)
                if let t = table(h) { h.window.makeFirstResponder(t) }
                spin(0.4)
                let s = shot(h.host, bg: .windowBackgroundColor)
                let tag = "\(an) \(key ? "key" : "inactive")"
                if an == "light" { light.append(("\(name) \(tag)", s)) } else { dark.append(("\(name) \(tag)", s)) }
                if let t = table(h) {
                    if tag == "light key" {
                        print("\(type(of: t)) style \(t.style.rawValue) effective \(t.effectiveStyle.rawValue) rowHeight \(t.rowHeight) intercell \(t.intercellSpacing) rows \(t.numberOfRows) header \(t.headerView?.frame.height ?? 0) alternating \(t.usesAlternatingRowBackgroundColors) firstResponder \(h.window.firstResponder === t)")
                        for i in 0..<min(t.numberOfRows, 6) {
                            let r = t.convert(t.rect(ofRow: i), to: h.host)
                            let cell = t.view(atColumn: 0, row: i, makeIfNecessary: false)
                            print("  row \(i) rect \(r)  cell \(cell.map { "\($0.convert($0.bounds, to: h.host))" } ?? "-") selected \(t.isRowSelected(i))")
                        }
                        for v in subviews(h.host) where ["ListTableRowView", "NSTableRowView"].contains(where: { String(describing: type(of: v)).contains($0) }) || v is NSVisualEffectView {
                            print("  \(type(of: v)) \(v.convert(v.bounds, to: h.host))")
                        }
                    }
                    if t.numberOfRows > 2 {
                        let i = t.selectedRowIndexes.first ?? 2
                        let r = t.convert(t.rect(ofRow: i), to: h.host)
                        print("\(tag) selected row \(i): horizontal \(runs(s, y: r.minY + 3))")
                        print("\(tag) column x=200 (rows): \(runs(s, x: 200))")
                    }
                } else if an == "light" && key {
                    dumpTree(h.host, h.host)
                    print("column x=20: \(runs(s, x: 20))\nrow y=20: \(runs(s, y: 20))")
                } else if key { print("dark column x=20: \(runs(s, x: 20))") }
            }
        }
    }
    sheet(light, "lists-light", cols: 4); sheet(dark, "lists-dark", cols: 4, dark: true)
} }
