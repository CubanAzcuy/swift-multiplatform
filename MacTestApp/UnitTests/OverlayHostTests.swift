import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

/// 6.7.4: with UIKit interop views present, Popups / Dialogs render in a transparent Metal overlay host above
/// the native views, and touches on them go to Compose; without interop views nothing changes.
@MainActor
final class OverlayHostTests: XCTestCase {
    @Composable private func popup(_ n: Int) { Popup { Box(Modifier.size(10).testTag("p\(n)")) {} } }
    /// The list of popups is kept between changes; it is the one a search of the tree gives, whatever comes, goes, moves or scrolls.
    func testTheKeptListOfPopupsIsTheTreesOwn() throws {
        let order = mutableStateOf([1, 2, 3]), more = mutableStateOf(false), list = LazyListState()
        try runComposeUiTest(size: CGSize(width: 300, height: 300)) { t in
            try t.setContent {
                Column(Modifier.fillMaxSize()) {
                    for n in order.value { key(n) { Box(Modifier.size(20)) { self.popup(n) } } }
                    if more.value { Box { self.popup(9); Popup { Box(Modifier.size(30)) { self.popup(10) } } } }
                    LazyColumn(Modifier.size(300, 100), state: list) { s in s.items(count: 40) { i in Box(Modifier.size(50)) { if i % 5 == 0 { self.popup(100 + i) } } } }
                }
            }
            let view = try XCTUnwrap(t.view)
            func check(_ what: String, _ atLeast: Int) {
                var fresh: [LayoutNode] = []
                view.rootNode.collectOverlays(into: &fresh)
                XCTAssertEqual(view.overlayNodes.map(ObjectIdentifier.init), fresh.map(ObjectIdentifier.init), what)
                XCTAssertGreaterThanOrEqual(fresh.count, atLeast, what)
            }
            check("start", 4)
            order.value = [3, 1, 2]; try t.waitForIdle(); check("moved", 4)
            more.value = true; try t.waitForIdle(); check("two more, one inside the other", 7)
            list.requestScrollToItem(12); try t.waitForIdle(); check("scrolled", 6)
            order.value = [2]; try t.waitForIdle(); check("two gone", 4)
            more.value = false; order.value = []; try t.waitForIdle(); check("only the list's", 0)
        }
    }

#if canImport(UIKit)
    func testPopupGoesAboveNativeView() throws {
        let show = mutableStateOf(false)
        var native: UIView?
        try runComposeUiTest(size: CGSize(width: 300, height: 300)) { t in
            try t.setContent {
                Box(Modifier.fillMaxSize()) {
                    UIKitView(factory: { () -> UIView in
                        let v = UIView(); v.backgroundColor = .red; native = v; return v
                    }, modifier: Modifier.size(300, 300))
                    if show.value {
                        Popup(alignment: .topStart, offset: CGPoint(x: 20, y: 20)) {
                            Box(Modifier.size(100, 60).background(Color(0, 0, 1)).testTag("popup")) {}
                        }
                    }
                }
            }
            t.mainClock.advanceTimeByFrame()
            let view = try XCTUnwrap(t.view)
            XCTAssertNil(view.overlayHost, "no overlays: no host")
            let nativeView = try XCTUnwrap(native)
            XCTAssertTrue(view.hitTest(CGPoint(x: 50, y: 50), with: nil)?.isDescendant(of: nativeView) == true)

            show.value = true
            try t.waitForIdle()
            try t.onNodeWithTag("popup").assertIsDisplayed()
            view.runTestFrame(nanos: 10_000_000_000, sendClock: false, draw: true)
            let host = try XCTUnwrap(view.overlayHost, "popup over a native view: overlay host")
            XCTAssertTrue(view.subviews.last === host, "above the interop container")
            XCTAssertGreaterThan(view.lastOverlayHostCommands, 0, "the popup is drawn by the host")
            XCTAssertEqual(host.metalLayer.drawableSize, view.metalLayerDrawableSize)
            // Touch routing: on the popup → Compose; elsewhere → the native view.
            XCTAssertTrue(view.hitTest(CGPoint(x: 60, y: 40), with: nil) === view)
            XCTAssertTrue(view.hitTest(CGPoint(x: 250, y: 250), with: nil)?.isDescendant(of: nativeView) == true)

            show.value = false
            try t.waitForIdle()
            view.runTestFrame(nanos: 11_000_000_000, sendClock: false, draw: true)
            XCTAssertNil(view.overlayHost, "removed with the last overlay")
        }
    }

    func testNoHostWithoutInteropViews() throws {
        try runComposeUiTest(size: CGSize(width: 300, height: 300)) { t in
            try t.setContent {
                Popup { Box(Modifier.size(100, 60).background(Color(0, 0, 1)).testTag("popup")) {} }
            }
            try t.onNodeWithTag("popup").assertIsDisplayed()
            let view = try XCTUnwrap(t.view)
            view.runTestFrame(nanos: 10_000_000_000, sendClock: false, draw: true)
            XCTAssertNil(view.overlayHost)
        }
    }
#endif
}
