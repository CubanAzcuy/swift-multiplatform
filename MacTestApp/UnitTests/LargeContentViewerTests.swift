import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
@testable import SwiftMultiplatformMaterial3

@MainActor
final class LargeContentViewerTests: XCTestCase {
    func testItemAtPointTitleAndClick() throws {
        var clicks = 0
        try runComposeUiTest(size: CGSize(width: 200, height: 100)) { t in
            try t.setContent {
                Row {
                    Box(Modifier.size(80, 60).clickable { clicks += 1 }.showsLargeContentViewer(image: UIImage(systemName: "house"))) {
                        Text("Home")
                    }
                    Box(Modifier.size(80, 60).clickable {}) { Text("Plain") }
                }
            }
            let view = try XCTUnwrap(t.view)
            XCTAssertTrue(view.interactions.contains { $0 is UILargeContentViewerInteraction })
            let item = try XCTUnwrap(view.largeContentItem(at: CGPoint(x: 40, y: 30)))
            XCTAssertEqual(item.largeContentTitle, "Home", "title falls back to the merged text")
            XCTAssertNotNil(item.largeContentImage)
            XCTAssertNil(view.largeContentItem(at: CGPoint(x: 120, y: 30)), "not opted in")
            let bridge = try XCTUnwrap(view.largeContentViewerBridge)
            let interaction = view.interactions.compactMap { $0 as? UILargeContentViewerInteraction }.first!
            bridge.largeContentViewerInteraction(interaction, didEndOn: item, at: CGPoint(x: 40, y: 30))
            XCTAssertEqual(clicks, 1, "lifting on the element clicks it")
            bridge.largeContentViewerInteraction(interaction, didEndOn: item, at: CGPoint(x: 150, y: 30))
            XCTAssertEqual(clicks, 1, "lifting elsewhere doesn't")
        }
    }
}
