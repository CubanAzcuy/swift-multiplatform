import XCTest
@testable import SwiftMultiplatform
import SwiftMultiplatformCupertino
import SwiftMultiplatformMaterial3

/// `NavigationSuiteScaffold`, the call Android and Linux make too, has Apple's look here: a bar over the content, or a sidebar.
@MainActor
final class NavigationSuiteTests: XCTestCase {
    private func show(_ type: NavigationSuiteType, check: (_ body: CGRect, _ item: CGRect) -> Void) throws {
        try runComposeUiTest(size: CGSize(width: 1000, height: 800)) { t in
            try t.setContent {
                NavigationSuiteScaffold(navigationItems: {
                    NavigationSuiteItem(selected: true, onClick: {}, icon: { Icon(systemName: "house", contentDescription: nil) },
                                        label: { Text("Home") })
                }, navigationSuiteType: type) {
                    Box(Modifier.fillMaxSize().testTag("body")) {}
                }
            }
            try t.waitForIdle()
            check(try t.onNodeWithTag("body").getBoundsInRoot(), try t.onNodeWithText("Home").getBoundsInRoot())
        }
    }

    func testABarLiesOverTheContent() throws {
        try show(.ShortNavigationBarCompact) { body, item in
            XCTAssertEqual(body, CGRect(x: 0, y: 0, width: 1000, height: 800))
            XCTAssertGreaterThan(item.minY, 600)
        }
    }

    func testARailIsASidebar() throws {
        try show(.WideNavigationRailCollapsed) { body, item in
            XCTAssertGreaterThanOrEqual(body.minX, 280)
            XCTAssertEqual(body.maxX, 1000)
            XCTAssertLessThanOrEqual(item.maxX, body.minX)
            XCTAssertLessThan(item.minY, 200)
        }
    }
}
