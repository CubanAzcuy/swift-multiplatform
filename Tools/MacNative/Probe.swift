// Run: swiftc -O Harness.swift Probe.swift -o /tmp/probe && /tmp/probe OUTDIR   (checks the key / inactive look and the view tree)
import AppKit
import SwiftUI
@main struct Probe { static func main() {
    setup()
    var cells: [(String, Shot)] = []
    for (an, ap) in appearances {
        for key in [true, false] {
            let h = host(HStack {
                Button("Default") {}.buttonStyle(.borderedProminent)
                Button("Return") {}.keyboardShortcut(.defaultAction)
                Toggle("Check", isOn: .constant(true)).toggleStyle(.checkbox)
                Toggle("", isOn: .constant(true)).toggleStyle(.switch)
                Slider(value: .constant(0.5)).frame(width: 100)
                Picker("", selection: .constant(1)) { Text("A").tag(1); Text("B").tag(2) }.pickerStyle(.segmented).fixedSize()
                Button("Glass") {}.buttonStyle(.glass)
            }, ap, key: key)
            cells.append(("\(an) \(key ? "key(simulated)" : "inactive")", shot(h.host, bg: .windowBackgroundColor)))
            if key && an == "light" { print("isKey \(h.window.isKeyWindow) scale \(h.window.backingScaleFactor) size \(h.size)"); dumpTree(h.host, h.host) }
        }
    }
    sheet(cells, "probe", cols: 1)
} }
