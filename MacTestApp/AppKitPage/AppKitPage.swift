import AppKit
import SwiftUI

/// Apple's own Mac controls for the page "Compose vs AppKit". SwiftUI built for macOS draws these with AppKit.
@objc(AppKitPageImpl) final class AppKitPageImpl: NSObject, AppKitPage {
    private var host: NSView?
    override init() { super.init() }
    func attach(page: String, frame: CGRect, dark: Bool) {
        guard let window = NSApp.windows.first(where: { $0.isVisible && $0.contentView != nil && $0.styleMask.contains(.titled) }), let content = window.contentView else { return }
        let view = host ?? NSHostingView(rootView: page == "lists" ? SwiftUI.AnyView(MacNativeLists()) : SwiftUI.AnyView(MacNative()))
        view.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
        if view.superview !== content { content.addSubview(view, positioned: .above, relativeTo: nil) }
        view.frame = content.isFlipped ? frame : CGRect(x: frame.minX, y: content.bounds.height - frame.maxY, width: frame.width, height: frame.height)
        host = view
    }
    func detach() { host?.removeFromSuperview(); host = nil }
}

private struct SearchBox: NSViewRepresentable {
    @Binding var text: String
    func makeNSView(context: Context) -> NSSearchField { let f = NSSearchField(); f.placeholderString = "Search"; f.controlSize = .regular; return f }
    func updateNSView(_ f: NSSearchField, context: Context) { if f.stringValue != text { f.stringValue = text } }
}

private struct MacNative: SwiftUI.View {
    @State private var on = true
    @State private var off = false
    @State private var level = 0.6
    @State private var count = 3
    @State private var fruit = "Pear"
    @State private var name = "Text"
    @State private var empty = ""
    @State private var query = ""
    var body: some SwiftUI.View {
        SwiftUI.VStack(alignment: .leading, spacing: 10) {
            SwiftUI.HStack(spacing: 8) {
                SwiftUI.Button("Button") {}
                SwiftUI.Button("Button") {}.buttonStyle(.borderedProminent)
                SwiftUI.Button("Button") {}.buttonStyle(.borderless)
                SwiftUI.Button("Button") {}.buttonStyle(.plain)
            }
            SwiftUI.HStack(spacing: 8) {
                SwiftUI.Button("Button") {}.disabled(true)
                SwiftUI.Button("Button") {}.buttonStyle(.borderedProminent).disabled(true)
                if #available(macOS 26, *) {
                    SwiftUI.Button("Button") {}.buttonStyle(.glass)
                    SwiftUI.Button("Button") {}.buttonStyle(.glassProminent)
                }
            }
            SwiftUI.HStack(spacing: 8) {
                SwiftUI.Button("Button") {}.controlSize(.mini)
                SwiftUI.Button("Button") {}.controlSize(.small)
                SwiftUI.Button("Button") {}.controlSize(.large)
                SwiftUI.Button("Button") {}.controlSize(.extraLarge)
            }
            SwiftUI.HStack(spacing: 16) {
                SwiftUI.Toggle("Label", isOn: $on)
                SwiftUI.Toggle("Label", isOn: $off)
                SwiftUI.Toggle("Label", isOn: $on).disabled(true)
                SwiftUI.Toggle("Label", isOn: $on).toggleStyle(.button)
            }.fixedSize()
            SwiftUI.HStack(spacing: 16) {
                SwiftUI.Toggle("Label", isOn: $on)
                SwiftUI.Toggle("Label", isOn: $off)
                SwiftUI.Toggle("Label", isOn: $on).disabled(true)
            }.toggleStyle(.switch).fixedSize()
            SwiftUI.Slider(value: $level)
            SwiftUI.Slider(value: $level).disabled(true)
            SwiftUI.HStack(spacing: 16) {
                SwiftUI.Stepper("Label", value: $count)
                SwiftUI.Picker("Pick", selection: $fruit) { options }
                SwiftUI.Menu("Menu") { SwiftUI.Button("One") {}; SwiftUI.Button("Two") {} }
            }.fixedSize()
            SwiftUI.Picker("Pick", selection: $fruit) { options }.pickerStyle(.segmented).fixedSize()
            SwiftUI.Picker("Pick", selection: $fruit) { options }.pickerStyle(.radioGroup).fixedSize()
            SwiftUI.TextField("Name", text: $name).textFieldStyle(.roundedBorder)
            SwiftUI.TextField("Name", text: $empty).textFieldStyle(.roundedBorder)
            SwiftUI.SecureField("Password", text: $name).textFieldStyle(.roundedBorder)
            SwiftUI.ProgressView(value: 0.6)
            SwiftUI.Divider()
            SearchBox(text: $query)
            SwiftUI.Spacer()
        }
    }
    private var options: some SwiftUI.View { ForEach(["Apple", "Pear", "Plum"], id: \.self) { SwiftUI.Text($0).tag($0) } }
}

private struct MacNativeLists: SwiftUI.View {
    @State private var pick: String? = "Pear"
    @State private var box: String? = "Inbox"
    @State private var wifi = true
    @State private var open = true
    var body: some SwiftUI.View {
        SwiftUI.VStack(alignment: .leading, spacing: 10) {
            SwiftUI.List(selection: $pick) {
                SwiftUI.Section("Fruit") { ForEach(["Apple", "Pear", "Plum"], id: \.self) { SwiftUI.Text($0) } }
                SwiftUI.Section("Nuts") { SwiftUI.Text("Almond").tag("Almond") }
            }.frame(height: 170)
            SwiftUI.List(selection: $box) {
                SwiftUI.Section("Mail") {
                    SwiftUI.Label("Inbox", systemImage: "tray").tag("Inbox")
                    SwiftUI.Label("Sent", systemImage: "paperplane").tag("Sent")
                    SwiftUI.Label("Trash", systemImage: "trash").tag("Trash")
                }
            }.listStyle(.sidebar).frame(height: 130)
            SwiftUI.Form {
                SwiftUI.Section("General") {
                    SwiftUI.Toggle("Wi-Fi", isOn: $wifi)
                    SwiftUI.LabeledContent("Name", value: "Mac")
                    SwiftUI.Button("Button") {}
                }
            }.formStyle(.grouped).frame(height: 210)
            SwiftUI.GroupBox("Group") { SwiftUI.Text("Content").frame(maxWidth: .infinity, alignment: .leading) }
            SwiftUI.DisclosureGroup("More", isExpanded: $open) { SwiftUI.Text("Inside") }
            SwiftUI.Spacer()
        }
    }
}
