import XCTest
@testable import SwiftMultiplatform

/// 6.7.4: with UIKit interop views present, Popups / Dialogs render in a transparent Metal overlay host above
/// the native views, and touches on them go to Compose; without interop views nothing changes.
@MainActor
final class OverlayHostTests: XCTestCase {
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
