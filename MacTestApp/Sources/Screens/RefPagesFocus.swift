import SwiftMultiplatform
import SwiftMultiplatformCupertino
import SwiftMultiplatformMaterial3
import SwiftUI

#if os(iOS) && !targetEnvironment(macCatalyst)
/// Pages driven with a keyboard: `FocusUITests`.
@available(iOS 26, *)
@MainActor enum FocusPages {
    struct Native: SwiftUI.View {
        @SwiftUI.State var log = "-"; @SwiftUI.State var on = false; @SwiftUI.State var value = 0.5; @SwiftUI.State var seg = 0; @SwiftUI.State var text = ""; @SwiftUI.State var steps = 0
        @SwiftUI.State var alert = false
        var body: some SwiftUI.View {
            SwiftUI.NavigationStack {
                SwiftUI.List {
                    SwiftUI.Section("Controls") {
                        SwiftUI.Text(log).accessibilityIdentifier("log")
                        SwiftUI.Button("Plain") { log = "plain" }
                        SwiftUI.Button("Bordered") { log = "bordered" }.buttonStyle(.bordered)
                        SwiftUI.Toggle("Toggle", isOn: $on)
                        SwiftUI.Slider(value: $value)
                        SwiftUI.Stepper("Steps \(steps)", value: $steps)
                        SwiftUI.Picker("", selection: $seg) { SwiftUI.Text("One").tag(0); SwiftUI.Text("Two").tag(1); SwiftUI.Text("Three").tag(2) }.pickerStyle(.segmented)
                        SwiftUI.TextField("Name", text: $text)
                        SwiftUI.Button("Alert") { alert = true }
                    }
                    SwiftUI.Section("Rows") { ForEach(0..<30) { i in SwiftUI.NavigationLink("Row \(i)") { SwiftUI.Text("Page \(i)") } } }
                }
                .navigationTitle("Focus").navigationBarTitleDisplayMode(.inline)
                .toolbar { SwiftUI.Button("Add", systemImage: "plus") { log = "add" } }
                .alert("Sure?", isPresented: $alert) { SwiftUI.Button("Yes") { log = "yes" }; SwiftUI.Button("No", role: .cancel) { log = "no" } }
            }
        }
    }
    static func Ours() {
        let log = remember { mutableStateOf("-") }, on = remember { mutableStateOf(false) }, value = remember { mutableStateOf(0.5) }, seg = remember { mutableStateOf(0) }
        let steps = remember { mutableStateOf(0) }, alert = remember { mutableStateOf(false) }, text = remember { mutableStateOf("") }
        SwiftMultiplatform.NavigationStack {
            NavigationTitle("Focus", displayMode: .inline)
            ToolbarItems(trailing: { ToolbarButton("Add", systemImage: "plus") { log.value = "add" } })
            SwiftMultiplatform.List {
                SwiftMultiplatform.Section("Controls") {
                    Text(log.value, modifier: Modifier.testTag("log"))
                    SwiftMultiplatform.Button("Plain") { log.value = "plain" }
                    SwiftMultiplatform.Button("Bordered", style: .bordered) { log.value = "bordered" }
                    SwiftMultiplatform.Toggle("Toggle", isOn: on)
                    SwiftMultiplatform.Slider(value: value)
                    SwiftMultiplatform.Stepper("Steps \(steps.value)", value: steps)
                    SegmentedControl(selection: seg, segments: ["One", "Two", "Three"])
                    SwiftMultiplatform.TextField("Name", text: text)
                    SwiftMultiplatform.Button("Alert") { alert.value = true }
                }
                SwiftMultiplatform.Section("Rows") { for i in 0..<30 { SwiftMultiplatform.NavigationLink("Row \(i)") { SwiftMultiplatform.Text("Page \(i)") } } }
            }
            SwiftMultiplatform.Alert("Sure?", isPresented: alert, actions: [AlertAction("Yes") { log.value = "yes" }, .cancel("No") { log.value = "no" }])
        }
    }
}
#endif
