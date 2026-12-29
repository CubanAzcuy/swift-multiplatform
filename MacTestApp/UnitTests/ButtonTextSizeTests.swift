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

    /// TEMPORARY: numbers of UIKit's and SwiftUI's own views.
    @available(iOS 26, *)
    func testProbe() {
        for category in [UIContentSizeCategory.extraSmall, .large, .accessibilityExtraLarge] {
            let n = category.rawValue.replacingOccurrences(of: "UICTContentSizeCategory", with: "")
            for (name, size) in [("mini", UIButton.Configuration.Size.mini), ("small", .small), ("medium", .medium), ("large", .large)] {
                var c = UIButton.Configuration.tinted(); c.title = "Continue"; c.buttonSize = size
                var g = UIButton.Configuration.glass(); g.title = "Continue"; g.buttonSize = size
                for (kind, configuration) in [("tinted", c), ("glass", g)] {
                    let b = UIButton(configuration: configuration)
                    b.traitOverrides.preferredContentSizeCategory = category
                    b.updateConfiguration()
                    print("PROBE|uikit|\(n)|\(name)|\(kind) \(b.sizeThatFits(CGSize(width: 1000, height: 1000)))")
                }
            }
            for (name, size) in [("mini", SwiftUI.ControlSize.mini), ("small", .small), ("regular", .regular), ("large", .large), ("extraLarge", .extraLarge)] {
                print("PROBE|swiftui|\(n)|\(name)|glass \(native(SwiftUI.Button("Continue") {}.buttonStyle(.glass).controlSize(size), category)) bordered \(native(SwiftUI.Button("Continue") {}.buttonStyle(.bordered).controlSize(size), category)) word \(native(SwiftUI.Button("Continue") {}.buttonStyle(.plain).controlSize(size), category))")
            }
        }
    }
}
#endif
