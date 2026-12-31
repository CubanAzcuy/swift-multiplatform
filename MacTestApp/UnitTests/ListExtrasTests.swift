#if canImport(UIKit) && DEBUG
import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
@testable import SwiftMultiplatformMaterial3

/// List places and behaviour as on SwiftUI (iOS 26.5).
@MainActor
final class ListExtrasTests: XCTestCase {
    private func top(_ t: ComposeUiTest, _ s: String) throws -> CGFloat { try t.onNodeWithText(s).getBoundsInRoot().minY }

    /// Cards without a header are 35 apart; a header takes 18 and its own height; an inline picker straight in the list is a headed section.
    func testSectionSpacingAndInlinePicker() throws {
        #if targetEnvironment(macCatalyst)
        throw XCTSkip("sizes for the iPhone's 17 pt text; a Mac's is 13 pt")
        #endif
        try runComposeUiTest(size: CGSize(width: 402, height: 800)) { t in
            try t.setContent {
                List {
                    Section { Text("Above") }
                    Picker("Flavor", selection: .constant(1), options: [0, 1], style: .inline) { "Option \($0)" }
                    Section { Text("Below") }
                    Section { Text("Last") }
                }
            }
            try t.waitForIdle()
            let line = try t.onNodeWithText("Above").getBoundsInRoot()
            XCTAssertEqual(try self.top(t, "Option 0") - (line.midY - 26), 52 + 58.33, accuracy: 1.5, "the card 58 under the one above: no title row, the title is the header")
            XCTAssertEqual(try self.top(t, "Last") - self.top(t, "Below"), 52 + 35, accuracy: 1.5)
        }
    }

    /// A list scrolled by code shows no indicator, as UIKit's.
    func testNoIndicatorWhenScrolledByCode() throws {
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(x: 0, y: 0, width: 360, height: 560)
        window.rootViewController = UIViewController()
        window.isHidden = false
        defer { window.isHidden = true }
        let state = ScrollState()
        let view = try XCTUnwrap(ComposeView(frame: window.bounds) { List(state: state) { for i in 0..<60 { ListRow(title: "Row \(i)") } } })
        window.rootViewController!.view.addSubview(view)
        func run() { RunLoop.main.run(until: Date().addingTimeInterval(0.25)); _ = view.captureImage() }
        run()
        state.scrollTo(400)
        run()
        XCTAssertEqual(state.value, 400)
        var bars: [ScrollIndicatorNode] = []
        view.rootNode.allNodes(ScrollIndicatorNode.self, into: &bars)
        XCTAssertFalse(bars.isEmpty)
        XCTAssertFalse(bars.contains { $0.visible })
    }
}
#endif
