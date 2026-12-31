import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
@testable import SwiftMultiplatformMaterial3

/// Top tabs are safe area to the page under them; a navigation bar shares their row.
@MainActor
final class TabSafeTests: XCTestCase {
    func testTopTabsAreSafeArea() throws {
        for (size, extra) in [(CGSize(width: 1180, height: 820), CGFloat(64)), (CGSize(width: 390, height: 844), 0)] {
            try runComposeUiTest(size: size) { t in
                let sel = mutableStateOf(0)
                var inPage = CGFloat(-1), outside = CGFloat(-1)
                try t.setContent {
                    outside = WindowInsets.systemBars.top
                    TabView(selection: sel, style: .sidebarAdaptable, defaultPlacement: .tabBar) {
                        Tab("Watch", systemImage: "play") { let i = WindowInsets.systemBars.top; inPage = i; Box(Modifier.fillMaxSize()) {} }
                        Tab("Listen", systemImage: "music.note") {
                            NavigationStack { NavigationTitle("Listen", displayMode: .inline); Box(Modifier.fillMaxSize().testTag("body")) {} }
                        }
                    }
                }
                try t.waitForIdle()
                XCTAssertEqual(inPage - outside, extra, "\(size)")
                sel.value = 1; try t.waitForIdle(); t.mainClock.advanceTimeBy(500); try t.waitForIdle()
                if extra > 0 {
                    XCTAssertEqual(try t.onNodeWithTag("body").getBoundsInRoot().minY, outside + CupertinoMetrics.navBarHeight, accuracy: 0.5, "the bar stays in the tabs' row")
                }
            }
        }
    }
}
