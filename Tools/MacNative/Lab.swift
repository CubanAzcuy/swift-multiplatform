// Run: swiftc -O -parse-as-library Harness.swift Lab.swift -o /tmp/lab && /tmp/lab OUTDIR
// The lists of the lab's Mac page (`MC_SCREEN=mac MC_MAC_PAGE=lists`) in real macOS SwiftUI: Catalyst draws its lists as on iPad.
import AppKit
import SwiftUI

struct Lists: View {
    @State var pick: String? = "Pear"
    @State var box: String? = "Inbox"
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            List(selection: $pick) {
                Section("Fruit") { ForEach(["Apple", "Pear", "Plum"], id: \.self) { Text($0) } }
                Section("Nuts") { Text("Almond").tag("Almond") }
            }.frame(height: 170)
            List(selection: $box) {
                Section("Mail") {
                    Label("Inbox", systemImage: "tray").tag("Inbox")
                    Label("Sent", systemImage: "paperplane").tag("Sent")
                    Label("Trash", systemImage: "trash").tag("Trash")
                }
            }.listStyle(.sidebar).frame(height: 130)
            Form {
                Section("General") {
                    Toggle("Wi-Fi", isOn: .constant(true))
                    LabeledContent("Name", value: "Mac")
                    Button("Button") {}
                }
            }.formStyle(.grouped).frame(height: 210)
            GroupBox("Group") { Text("Content").frame(maxWidth: .infinity, alignment: .leading) }
            DisclosureGroup("More", isExpanded: .constant(true)) { Text("Inside") }
        }
    }
}

@main struct Main { static func main() {
    setup()
    for (name, ap) in appearances { for key in [true, false] {
        let h = host(Lists(), ap, width: 330, height: 690, key: key, pad: 0)
        spin(0.6)
        shot(h.host, bg: .windowBackgroundColor).save("lists-\(name)\(key ? "" : "-idle")")
        h.window.close()
    } }
    exit(0)
} }
