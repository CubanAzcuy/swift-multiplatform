#if DEBUG
import SwiftUI
import UIKit

private extension View {
    /// A navigation link is only enabled in a stack; the bar is hidden.
    var inStack: some View { NavigationStack { self.contentMargins(.top, 0, for: .scrollContent).toolbar(.hidden, for: .navigationBar) }.ignoresSafeArea() }
}

/// The system's own control for each `NativeLookTests` case. No SwiftMultiplatform here: both libraries use the same names.
@MainActor
enum NativeLook {
    static func control(_ name: String, enabled: Bool) -> UIView? {
        let v = uikit(name)
        (v as? UIControl)?.isEnabled = enabled
        if let v { return v }
        guard let s = swiftUI(name) else { return nil }
        let host = UIHostingController(rootView: AnyView(s.disabled(!enabled)))
        host.view.backgroundColor = .clear
        host.safeAreaRegions = []
        objc_setAssociatedObject(host.view!, &key, host, .OBJC_ASSOCIATION_RETAIN)
        return host.view
    }
    nonisolated(unsafe) private static var key: UInt8 = 0

    private static func uikit(_ name: String) -> UIView? {
        func button(_ c: UIButton.Configuration, image: Bool = false) -> UIView {
            var c = c
            c.title = "Continue"
            if image { c.image = UIImage(systemName: "star.fill"); c.imagePadding = 5 }
            return UIButton(configuration: c)
        }
        func wide(_ v: UIView, _ h: CGFloat? = nil) -> UIView { v.frame.size = CGSize(width: 260, height: h ?? v.sizeThatFits(CGSize(width: 260, height: 100)).height); v.tag = 1; return v }
        switch name {
        case "switch on": let s = UISwitch(); s.isOn = true; return s
        case "switch off": return UISwitch()
        case "slider": let s = UISlider(); s.value = 0.3; return wide(s)
        case "segments": let s = UISegmentedControl(items: ["Day", "Week", "Month"]); s.selectedSegmentIndex = 1; return wide(s)
        case "stepper": let s = UIStepper(); s.value = 3; return s
        case "stepper at the end": let s = UIStepper(); s.maximumValue = 3; s.value = 3; return s
        case "button filled": return button(.filled())
        case "button tinted": return button(.tinted())
        case "button gray": return button(.gray())
        case "button plain": return button(.plain())
        case "button filled image": return button(.filled(), image: true)
        case "page control": let p = UIPageControl(); p.numberOfPages = 5; p.currentPage = 2; p.pageIndicatorTintColor = .tertiaryLabel; p.currentPageIndicatorTintColor = .label; return p
        case "progress": let p = UIProgressView(progressViewStyle: .default); p.progress = 0.4; return wide(p)
        default: return nil
        }
    }

    private static func swiftUI(_ name: String) -> (any View)? {
        switch name {
        case "label": return Label("Favorites", systemImage: "star")
        case "labeled content": return LabeledContent("Version", value: "26.5").frame(width: 260)
        case "progress titled": return ProgressView("Loading", value: 0.4).frame(width: 260)
        // SwiftUI's: a UITextField on its own ignores the layout direction of its traits.
        case "text field": return TextField("Name", text: .constant("Aa")).textFieldStyle(.roundedBorder).frame(width: 260)
        case "text field empty": return TextField("Name", text: .constant("")).textFieldStyle(.roundedBorder).frame(width: 260)
        case "toggle": return Toggle("Wi-Fi", isOn: .constant(true)).frame(width: 260)
        case "list": return List {
            Section { Text("Plain"); LabeledContent("Value", value: "Detail") } header: { Text("Header") } footer: { Text("Footer text") }
            Section { NavigationLink("Next") { EmptyView() } }
        }.inStack
        case "list controls": return List {
            Section { Toggle("Wi-Fi", isOn: .constant(true)); Button("Continue") {}; TextField("Name", text: .constant("")); LabeledContent("Version", value: "26.5") }
        }.inStack
        case "list icons": return List { Section { Label("Favorites", systemImage: "star"); Label("Mail", systemImage: "envelope.fill") } }.inStack
        case "list plain headers": return List {
            Section { Text("One"); Text("Two") } header: { Text("First") }
            Section { Text("Three") } header: { Text("Second") } footer: { Text("Footer text") }
        }.listStyle(.plain).inStack
        case "list plain": return List { Text("One"); Text("Two") }.listStyle(.plain).inStack
        case "group box": return GroupBox("Title") { Text("Some text").frame(maxWidth: .infinity, alignment: .leading) }.frame(width: 260)
        case "gauge": return Gauge(value: 0.4) { Text("Speed") }.gaugeStyle(.accessoryLinearCapacity).frame(width: 260)
        case "disclosure": return VStack(spacing: 0) { DisclosureGroup("More", isExpanded: .constant(true)) { Text("Inside") }; Divider() }.frame(width: 260)
        case "unavailable": return ContentUnavailableView("No Mail", systemImage: "tray", description: Text("New mail will show up here.")).frame(width: 300, height: 262)
        case "divider": return Divider().frame(width: 260)
        case "swiftui bordered": return Button("Continue") {}.buttonStyle(.bordered)
        case "swiftui prominent": return Button("Continue") {}.buttonStyle(.borderedProminent)
        case "swiftui prominent image": return Button("Continue", systemImage: "star.fill") {}.buttonStyle(.borderedProminent)
        case "link": return Link("Open site", destination: URL(string: "https://example.com")!)
        default:
            let styles: [(String, Font)] = [("large title", .largeTitle), ("title", .title), ("title 2", .title2), ("title 3", .title3), ("headline", .headline),
                                            ("subheadline", .subheadline), ("body", .body), ("callout", .callout), ("footnote", .footnote), ("caption", .caption), ("caption 2", .caption2)]
            guard name.hasPrefix("text "), let f = styles.first(where: { "text " + $0.0 == name }) else { return nil }
            return Text("Hamburg 123").font(f.1)
        }
    }
}
#endif
