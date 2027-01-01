#if canImport(UIKit) && !os(tvOS) && !targetEnvironment(macCatalyst)
import SwiftUI
import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

/// A row of SwiftUI's list and of ours around the same content, at several text sizes.
@MainActor
final class ListRowHeightTests: XCTestCase {
    private struct Page: SwiftUI.View {
        @SwiftUI.State var value = 0.5
        @SwiftUI.State var picked = 0
        @SwiftUI.State var on = true
        @SwiftUI.State var name = ""
        @SwiftUI.State var count = 1
        @SwiftUI.State var date = Date(timeIntervalSince1970: 0)
        var body: some SwiftUI.View {
            SwiftUI.List {
                SwiftUI.Text("one line")
                SwiftUI.Text("two\nlines")
                SwiftUI.Button("Bordered") {}.buttonStyle(.bordered)
                SwiftUI.Button("Large") {}.buttonStyle(.bordered).controlSize(.large)
                SwiftUI.Picker("", selection: $picked) { SwiftUI.Text("One").tag(0); SwiftUI.Text("Two").tag(1) }.pickerStyle(.segmented)
                SwiftUI.Slider(value: $value)
                SwiftUI.VStack(alignment: .leading) { SwiftUI.Text("Title"); SwiftUI.Text("Below").font(.subheadline) }
                SwiftUI.Color.red.frame(width: 50, height: 20)
                SwiftUI.Color.red.frame(width: 50, height: 60)
                SwiftUI.Group {
                    SwiftUI.Toggle("Wi-Fi", isOn: $on)
                    SwiftUI.TextField("Name", text: $name)
                    SwiftUI.Stepper("Count", value: $count)
                    SwiftUI.DatePicker("Date", selection: $date, displayedComponents: .date)
                }
            }
        }
    }
    private static let names = ["one line", "two lines", "bordered", "large", "segmented", "slider", "title and subtitle", "20 high", "60 high", "toggle", "field", "stepper", "date"]

    private func theirs(_ window: UIWindow, plain: Bool) throws -> [CGFloat] {
        window.rootViewController = UIHostingController(rootView: plain ? AnyView(Page().listStyle(.plain)) : AnyView(Page()))
        window.layoutIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))
        var all: [UIView] = [window], list: UICollectionView?
        while list == nil, let v = all.popLast() { list = v as? UICollectionView; all += v.subviews }
        let c = try XCTUnwrap(list)
        return Self.names.indices.map { c.layoutAttributesForItem(at: IndexPath(item: $0, section: 0))?.frame.height ?? -1 }
    }
    /// A row's height is the way from one marked row to the next: each content is measured between two rows of no content.
    private func ours(_ window: UIWindow, plain: Bool) throws -> [CGFloat] {
        let holder = UIViewController()
        window.rootViewController = holder
        window.layoutIfNeeded()
        var middle: [Int: CGFloat] = [:]
        let view = try XCTUnwrap(ComposeView(frame: window.bounds) {
            let value = remember { mutableStateOf(0.5) }, picked = remember { mutableStateOf(0) }, count = remember { mutableStateOf(1) }
            let date = remember { mutableStateOf(Date(timeIntervalSince1970: 0)) }
            SwiftMultiplatformCupertino.List(style: plain ? .plain : .insetGrouped) {
                SwiftMultiplatformCupertino.Section {
                    for i in 0 ..< Self.names.count * 2 {
                        key(i) {
                            let m = Modifier.onGloballyPositioned { middle[i] = $0.boundsInRoot(clipBounds: false).midY }
                            switch i / 2 {
                            case 0: SwiftMultiplatformCupertino.Text("one line", modifier: m)
                            case 1: SwiftMultiplatformCupertino.Text("two\nlines", modifier: m)
                            case 2: SwiftMultiplatformCupertino.Button("Bordered", modifier: m, style: .bordered) {}
                            case 3: SwiftMultiplatformCupertino.Button("Large", modifier: m, style: .bordered, controlSize: .large) {}
                            case 4: SegmentedControl(selection: picked, segments: ["One", "Two"], modifier: m)
                            case 5: SwiftMultiplatformCupertino.Slider(value: value, modifier: m)
                            case 6: ListRow(title: "Title", subtitle: "Below", modifier: m)
                            case 7: Box(m.size(50, 20))
                            case 8: Box(m.size(50, 60))
                            case 9: SwiftMultiplatformCupertino.Toggle("Wi-Fi", isOn: .constant(true), modifier: m)
                            case 10: SwiftMultiplatformCupertino.TextField("Name", text: .constant(""), modifier: m)
                            case 11: SwiftMultiplatformCupertino.Stepper("Count", value: count, modifier: m)
                            default: SwiftMultiplatformCupertino.DatePicker("Date", selection: date, displayedComponents: .date, modifier: m)
                            }
                        }
                    }
                }
            }
        })
        holder.view.addSubview(view)
        window.layoutIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.1))
        _ = view.captureImage()
        return try Self.names.indices.map { try XCTUnwrap(middle[$0 * 2 + 1]) - XCTUnwrap(middle[$0 * 2]) }     // two equal rows: middle to middle
    }

    func testRowsAreAsHighAsSwiftUIs() throws {
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(x: 0, y: 0, width: 390, height: 3600)
        window.isHidden = false
        defer { window.isHidden = true }
        for category in [UIContentSizeCategory.extraSmall, .large, .extraExtraExtraLarge, .accessibilityMedium, .accessibilityExtraLarge] {
            window.traitOverrides.preferredContentSizeCategory = category
            for plain in [false, true] {
                let a = try theirs(window, plain: plain), b = try ours(window, plain: plain)
                for (name, (x, y)) in zip(Self.names, zip(a, b)) {
                    let label = "\(category.rawValue.replacingOccurrences(of: "UICTContentSizeCategory", with: "")) \(plain ? "plain" : "grouped") \(name)"
                    print(String(format: "ROW|%@|%.1f|%.1f", label, x, y))
                    // SwiftUI's VStack moves two texts closer the larger they are (2.6 points at the accessibility XL size).
                    XCTAssertEqual(y, x, accuracy: name == "title and subtitle" ? 3 : 2, label)
                }
            }
        }
    }
}
#endif
