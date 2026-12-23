// Run: swiftc -O -parse-as-library Harness.swift Extras.swift -o /tmp/extras && /tmp/extras OUTDIR
// Apple's table, split view, date pickers and small controls, for `cupertino/MacExtras.swift`.
import AppKit
import SwiftUI

struct Person: Identifiable { let id: String; let age: Int; let city: String }
struct Extras: View {
    @State var pick: Set<String> = ["Ben"]
    @State var order = [KeyPathComparator(\Person.id)]
    @State var date = Date(timeIntervalSince1970: 1_700_000_000)
    let people = [Person(id: "Ann", age: 31, city: "Rome"), Person(id: "Ben", age: 42, city: "Oslo"), Person(id: "Cleo", age: 23, city: "Lima"), Person(id: "Dan", age: 37, city: "Kyiv")]
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Table(people, selection: $pick, sortOrder: $order) {
                TableColumn("Name", value: \.id)
                TableColumn("Age", value: \.age) { Text("\($0.age)") }.width(80)
                TableColumn("City", value: \.city)
            }.frame(width: 460, height: 170)
            HSplitView { Color.gray.opacity(0.2).frame(minWidth: 80); Color.blue.opacity(0.2).frame(minWidth: 80) }.frame(width: 460, height: 50)
            HStack(spacing: 20) {
                DatePicker("Date", selection: $date).datePickerStyle(.stepperField)
                DatePicker("", selection: $date, displayedComponents: .date).datePickerStyle(.field).labelsHidden()
            }
            HStack(alignment: .top, spacing: 20) {
                DatePicker("", selection: $date).datePickerStyle(.graphical).labelsHidden()
                VStack(alignment: .leading, spacing: 12) {
                    Small { let c = NSComboBox(); c.addItems(withObjectValues: ["One", "Two"]); c.stringValue = "One"; return c }.frame(width: 140, height: 26)
                    Small { let t = NSTokenField(); t.objectValue = ["Red", "Green"]; return t }.frame(width: 160, height: 24)
                    Small { let p = NSPathControl(); p.url = URL(fileURLWithPath: "/System/Library/Fonts"); return p }.frame(width: 240, height: 24)
                    Small { let l = NSLevelIndicator(); l.levelIndicatorStyle = .continuousCapacity; l.maxValue = 10; l.doubleValue = 6; return l }.frame(width: 140, height: 18)
                    Small { let l = NSLevelIndicator(); l.levelIndicatorStyle = .discreteCapacity; l.maxValue = 5; l.doubleValue = 3; return l }.frame(width: 140, height: 18)
                    Small { let l = NSLevelIndicator(); l.levelIndicatorStyle = .rating; l.maxValue = 5; l.doubleValue = 3; return l }.frame(width: 140, height: 18)
                    HStack { HelpLink {}; Small { let b = NSButton(); b.bezelStyle = .disclosure; b.setButtonType(.pushOnPushOff); b.title = ""; return b }.frame(width: 24, height: 24)
                        ColorPicker("", selection: .constant(.blue)).labelsHidden() }
                }
            }
        }.padding(20).frame(width: 520, alignment: .leading)
    }
}
struct Small: NSViewRepresentable {
    let make: () -> NSView
    init(_ make: @escaping () -> NSView) { self.make = make }
    func makeNSView(context: Context) -> NSView { make() }
    func updateNSView(_ v: NSView, context: Context) {}
}

@main struct Main { static func main() {
    setup()
    for (name, ap) in appearances {
        let h = host(Extras(), ap, width: 520, height: 640, key: true, pad: 0)
        spin(0.8)
        shot(h.host, bg: .windowBackgroundColor).save("extras-\(name)")
        h.window.close()
    }
    exit(0)
} }
