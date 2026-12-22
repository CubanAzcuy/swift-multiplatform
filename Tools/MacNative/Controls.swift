// Run: swiftc -O -parse-as-library Harness.swift Controls.swift -o /tmp/controls && /tmp/controls OUTDIR 0   (second argument 0, 1 or 2 picks a batch)
import AppKit
import SwiftUI

let day = Date(timeIntervalSince1970: 1_780_000_000)
struct Item { let name: String; let batch: Int; let scan: Bool; let make: () -> AnyView }
func it<V: View>(_ n: String, _ b: Int, scan: Bool = true, _ v: @escaping () -> V) -> Item { Item(name: n, batch: b, scan: scan) { AnyView(v()) } }
func pick<S: PickerStyle>(_ s: S) -> some View { Picker("Pick", selection: .constant(1)) { Text("One").tag(1); Text("Two").tag(2); Text("Three").tag(3) }.pickerStyle(s).fixedSize() }

let items: [Item] = [
    it("checkbox on", 0) { Toggle("Label", isOn: .constant(true)).toggleStyle(.checkbox) },
    it("checkbox off", 0) { Toggle("Label", isOn: .constant(false)).toggleStyle(.checkbox) },
    it("checkbox mixed", 0) { Toggle(sources: [Binding.constant(true), .constant(false)], isOn: \.self) { Text("Label") }.toggleStyle(.checkbox) },
    it("toggle automatic", 0) { Toggle("Label", isOn: .constant(true)) },
    it("switch on", 0) { Toggle("Label", isOn: .constant(true)).toggleStyle(.switch) },
    it("switch off", 0) { Toggle("Label", isOn: .constant(false)).toggleStyle(.switch) },
    it("toggle button on", 0) { Toggle("Label", isOn: .constant(true)).toggleStyle(.button) },
    it("toggle button off", 0) { Toggle("Label", isOn: .constant(false)).toggleStyle(.button) },
    it("picker automatic", 0) { pick(.automatic) },
    it("picker menu", 0) { pick(.menu) },
    it("picker segmented", 0) { pick(.segmented) },
    it("picker radioGroup", 0) { pick(.radioGroup) },
    it("picker inline", 0) { pick(.inline) },
    it("menu button", 0) { Menu("Menu") { Button("A") {} }.fixedSize() },
    it("stepper", 0) { Stepper("Label", value: .constant(1)) },
    it("slider", 1) { Slider(value: .constant(0.4)).frame(width: 140) },
    it("slider ticks", 1) { Slider(value: .constant(0.4), in: 0...1, step: 0.2).frame(width: 140) },
    it("textfield automatic", 1) { TextField("Placeholder", text: .constant("")).frame(width: 140) },
    it("textfield plain", 1) { TextField("Placeholder", text: .constant("Text")).textFieldStyle(.plain).frame(width: 140) },
    it("textfield roundedBorder", 1) { TextField("Placeholder", text: .constant("Text")).textFieldStyle(.roundedBorder).frame(width: 140) },
    it("textfield squareBorder", 1) { TextField("Placeholder", text: .constant("Text")).textFieldStyle(.squareBorder).frame(width: 140) },
    it("textfield placeholder", 1) { TextField("Placeholder", text: .constant("")).textFieldStyle(.roundedBorder).frame(width: 140) },
    it("securefield", 1) { SecureField("Password", text: .constant("abcd")).frame(width: 140) },
    it("texteditor", 1) { TextEditor(text: .constant("Editor text")).frame(width: 160, height: 60) },
    it("progress linear", 2) { ProgressView(value: 0.4).frame(width: 140) },
    it("progress circular indeterminate", 2) { ProgressView() },
    it("progress circular value", 2) { ProgressView(value: 0.4).progressViewStyle(.circular) },
    it("gauge automatic", 2) { Gauge(value: 0.4) { Text("G") }.frame(width: 140) },
    it("gauge linearCapacity", 2) { Gauge(value: 0.4) { EmptyView() }.gaugeStyle(.linearCapacity).frame(width: 140) },
    it("gauge accessoryCircular", 2) { Gauge(value: 0.4) { Text("G") }.gaugeStyle(.accessoryCircularCapacity) },
    it("label", 2) { Label("Label", systemImage: "star") },
    it("labeledContent", 2) { LabeledContent("Name", value: "Value").frame(width: 160) },
    it("groupbox", 2) { GroupBox("Title") { Text("Content").frame(width: 120, alignment: .leading) } },
    it("disclosure closed", 2) { DisclosureGroup("More") { Text("x") }.frame(width: 120) },
    it("disclosure open", 2) { DisclosureGroup("More", isExpanded: .constant(true)) { Text("Child") }.frame(width: 120) },
    it("divider", 2) { Divider().frame(width: 120) },
    it("link", 2) { Link("Link text", destination: URL(string: "https://example.com")!) },
    it("datepicker compact", 1) { DatePicker("Date", selection: .constant(day)).datePickerStyle(.compact).fixedSize() },
    it("datepicker field", 1) { DatePicker("Date", selection: .constant(day), displayedComponents: .date).datePickerStyle(.field).fixedSize() },
    it("datepicker stepperField", 1) { DatePicker("Date", selection: .constant(day), displayedComponents: .date).datePickerStyle(.stepperField).fixedSize() },
    it("datepicker graphical", 1, scan: false) { DatePicker("Date", selection: .constant(day), displayedComponents: .date).datePickerStyle(.graphical).labelsHidden().fixedSize() },
    it("colorpicker", 2) { ColorPicker("Color", selection: .constant(.red)).fixedSize() },
    it("search field (NSSearchField)", 1) { SearchBox().frame(width: 160) },
]
struct SearchBox: NSViewRepresentable {
    func makeNSView(context: Context) -> NSSearchField { let f = NSSearchField(); f.placeholderString = "Search"; return f }
    func updateNSView(_ v: NSSearchField, context: Context) {}
}

@main struct Main { static func main() {
    setup()
    let batch = Int(CommandLine.arguments[2])!
    var light: [(String, Shot)] = [], dark: [(String, Shot)] = []
    for item in items where item.batch == batch {
        print("\n### \(item.name)")
        var sizes: [String] = []
        for (sn, sz) in [("mini", ControlSize.mini), ("small", .small), ("regular", .regular), ("large", .large), ("extraLarge", .extraLarge)] {
            let h = NSHostingView(rootView: item.make().controlSize(sz))
            sizes.append("\(sn) \(h.fittingSize.width)x\(h.fittingSize.height)")
        }
        print("sizes: " + sizes.joined(separator: "; "))
        for (an, ap) in appearances {
            for state in ["key", "inactive", "disabled"] {
                let h = host(item.make().disabled(state == "disabled"), ap, key: state != "inactive")
                let clear = shot(h.host), s = shot(h.host, bg: .windowBackgroundColor)
                if an == "light" { light.append(("\(item.name) \(state)", s)) } else { dark.append(("\(item.name) \(state)", s)) }
                if state == "key" && an == "light" { print("shape (incl. 8pt padding origin): \(shape(clear))"); dumpTree(h.host, h.host) }
                if item.scan {
                    let k = shape(clear)
                    // scan lines through the middle of each AppKit part, or of the whole shape
                    let parts = subviews(h.host).compactMap { $0 as? NSControl }.map { $0.convert($0.bounds, to: h.host) }
                    let rects = parts.isEmpty ? [CGRect(x: k.x, y: k.y, width: k.w, height: k.h)] : parts
                    for r in rects.prefix(2) {
                        print("\(an) \(state) row y=\(r.midY): \(runs(s, y: r.midY))")
                        if an == "light" && state == "key" { print("\(an) \(state) col x=\(r.minX + 6): \(runs(s, x: r.minX + 6))") }
                    }
                }
            }
        }
    }
    sheet(light, "controls\(batch)-light", cols: 3); sheet(dark, "controls\(batch)-dark", cols: 3, dark: true)
} }
