#if canImport(UIKit) && !os(tvOS) && !targetEnvironment(macCatalyst)
import SwiftUI
import XCTest
@testable import SwiftMultiplatform

/// SwiftUI's button and ours at every text size, measured in points.
@MainActor
final class ButtonTextSizeTests: XCTestCase {
    private static let sizes: [UIContentSizeCategory] = [.extraSmall, .small, .medium, .large, .extraLarge, .extraExtraLarge, .extraExtraExtraLarge, .accessibilityMedium,
                                                         .accessibilityLarge, .accessibilityExtraLarge, .accessibilityExtraExtraLarge, .accessibilityExtraExtraExtraLarge]
    private static let controls: [(SwiftUI.ControlSize, SwiftMultiplatform.ControlSize)] = [(.mini, .mini), (.small, .small), (.regular, .regular), (.large, .large)]

    private func native<V: View>(_ view: V, _ category: UIContentSizeCategory) -> CGSize {
        let host = UIHostingController(rootView: view.dynamicTypeSize(DynamicTypeSize(category)!).fixedSize())
        return host.sizeThatFits(in: CGSize(width: 1000, height: 1000))
    }
    private func ours(_ category: UIContentSizeCategory, in root: UIView, _ content: @escaping () -> Void) throws -> CGSize {
        let box = UIView(frame: CGRect(x: 0, y: 0, width: 1000, height: 400))
        box.traitOverrides.preferredContentSizeCategory = category
        root.addSubview(box)
        defer { box.removeFromSuperview() }
        var size = CGSize.zero
        let view = try XCTUnwrap(ComposeView(frame: box.bounds) {
            Box(Modifier.fillMaxSize(), contentAlignment: .center) { Box(Modifier.onSizeChanged { size = $0 }) { content() } }
        })
        box.addSubview(view)
        box.layoutIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.03))
        _ = view.captureImage()
        return size
    }

    func testButtonsAreAsLargeAsSwiftUIs() throws {
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        window.rootViewController = UIViewController()
        window.isHidden = false
        defer { window.isHidden = true }
        let root = window.rootViewController!.view!
        for category in Self.sizes {
            for (theirs, mine) in Self.controls {
                for image in [String?.none, "star.fill"] {
                    let a = image.map { native(SwiftUI.Button("Continue", systemImage: $0) {}.buttonStyle(.bordered).controlSize(theirs), category) }
                        ?? native(SwiftUI.Button("Continue") {}.buttonStyle(.bordered).controlSize(theirs), category)
                    let b = try ours(category, in: root) { SwiftMultiplatform.Button("Continue", systemImage: image, style: .bordered, controlSize: mine) {} }
                    let name = "\(category.rawValue.replacingOccurrences(of: "UICTContentSizeCategory", with: "")) \(mine) \(image ?? "text")"
                    print(String(format: "BUTTON|%@|%.1f×%.1f|%.1f×%.1f|%.1f|%.1f", name, a.width, a.height, b.width, b.height, b.width - a.width, b.height - a.height))
                    XCTAssertEqual(a.width, b.width, accuracy: 1.5, name)
                    XCTAssertEqual(a.height, b.height, accuracy: 1.5, name)
                }
            }
        }
    }

    /// TEMPORARY: numbers of SwiftUI's own views.
    func testProbe() {
        for category in Self.sizes {
            let n = category.rawValue.replacingOccurrences(of: "UICTContentSizeCategory", with: "")
            for (c, _) in Self.controls {
                let both = native(SwiftUI.Button("Continue", systemImage: "star.fill") {}.buttonStyle(.bordered).controlSize(c), category)
                let icon = native(SwiftUI.Button("Continue", systemImage: "star.fill") {}.buttonStyle(.bordered).labelStyle(.iconOnly).controlSize(c), category)
                let text = native(SwiftUI.Button("Continue") {}.buttonStyle(.bordered).controlSize(c), category)
                let plain = native(SwiftUI.Button("Continue", systemImage: "star.fill") {}.buttonStyle(.plain).controlSize(c), category)
                let star = native(SwiftUI.Button("Continue", systemImage: "star.fill") {}.buttonStyle(.plain).labelStyle(.iconOnly).controlSize(c), category)
                let word = native(SwiftUI.Button("Continue") {}.buttonStyle(.plain).controlSize(c), category)
                print("PROBE|button|\(n)|\(c)|both \(both) icon \(icon) text \(text) plain \(plain) star \(star) word \(word)")
            }
            let free = native(SwiftUI.Label("Continue", systemImage: "star.fill"), category), image = native(SwiftUI.Image(systemName: "star.fill"), category)
            print("PROBE|label|\(n)|\(free) image \(image)")
            let box = native(SwiftUI.GroupBox("Title") { SwiftUI.Text("Some text") }, category), bare = native(SwiftUI.GroupBox { SwiftUI.Text("Some text") }, category)
            let title = native(SwiftUI.Text("Title").font(.headline), category), body = native(SwiftUI.Text("Some text"), category)
            print("PROBE|group|\(n)|\(box) bare \(bare) title \(title) body \(body)")
            // The width at which the description takes a line less, on its own and in the page.
            var steps: [String] = []
            var last: (CGFloat, CGFloat) = (0, 0)
            for w in stride(from: CGFloat(150), through: 420, by: 1) {
                let own = native(SwiftUI.Text("New mail will show up here.").font(.subheadline).frame(width: w).fixedSize(horizontal: false, vertical: true), category).height
                let page = native(SwiftUI.ContentUnavailableView("No", systemImage: "tray", description: SwiftUI.Text("New mail will show up here."))
                    .frame(width: w).fixedSize(horizontal: false, vertical: true), category).height
                if last.0 != 0, own < last.0 { steps.append("own \(w)") }
                if last.1 != 0, page < last.1 { steps.append("page \(w)") }
                last = (own, page)
            }
            print("PROBE|page|\(n)|\(steps.joined(separator: ", "))")
        }
    }
}
#endif
