import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

/// `backgroundExtensionEffect()`: how far it reaches, that it draws there, and that the view still works.
@MainActor
final class BackgroundExtensionTests: XCTestCase {
    func testReach() {
        let window = CGSize(width: 1180, height: 820), safe = CGRect(x: 320, y: 32, width: 580, height: 768)
        func reach(_ r: CGRect) -> [CGFloat] { let a = BackgroundExtensionLook.reach(r, safe: safe, window: window); return [a.left, a.top, a.right, a.bottom] }
        XCTAssertEqual(reach(safe), [320, 32, 280, 20], "a view filling the safe area goes on to every side of the window")
        XCTAssertEqual(reach(CGRect(x: 320, y: 32, width: 580, height: 300)), [320, 32, 280, 0])
        XCTAssertEqual(reach(CGRect(x: 400, y: 100, width: 100, height: 100)), [0, 0, 0, 0], "not touching")
        XCTAssertEqual(reach(CGRect(x: 0, y: 0, width: 1180, height: 820)), [0, 0, 0, 0], "already at the window's edges")
        XCTAssertEqual(reach(.zero), [0, 0, 0, 0])
    }

    func testItDrawsPastItsEdges() throws {
        let on = mutableStateOf(true), column = NodeAnchor()
        try runComposeUiTest(size: CGSize(width: 1180, height: 820)) { t in
            try t.setContent {
                // A column inside the window, as beside a sidebar: what touches its edge goes on to the window's.
                CompositionLocalProvider(LocalSafeContainer.provides(column)) {
                    Box(Modifier.fillMaxSize().background(Color(1, 1, 1)).padding(start: 200, top: 100)) {
                        Box(Modifier.size(600, 500).then(NodeAnchor.Element(anchor: column))) {
                            Box(Modifier.size(300, 200).backgroundExtensionEffect(isEnabled: on.value).background(Color(1, 0, 0))) {}
                        }
                    }
                }
            }
            for enabled in [true, false] {
                on.value = enabled
                for _ in 0..<3 { t.mainClock.advanceTimeBy(100); try t.waitForIdle() }
                let image = try XCTUnwrap(try t.onRoot().captureToImage().cgImage)
                // 10 pt left of the picture.
                let scale = CGFloat(image.width) / 1180
                var p = [UInt8](repeating: 0, count: 4)
                let c = try XCTUnwrap(CGContext(data: &p, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4, space: CGColorSpaceCreateDeviceRGB(),
                                                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
                c.draw(try XCTUnwrap(image.cropping(to: CGRect(x: 190 * scale, y: 200 * scale, width: 1, height: 1))), in: CGRect(x: 0, y: 0, width: 1, height: 1))
                if enabled { XCTAssertLessThan(p[1], 80, "the picture goes on to the left of itself") }
                else { XCTAssertGreaterThan(p[1], 200, "and only with the effect on") }
            }
        }
    }

    func testTheViewStaysWhereItIsAndTakesTaps() throws {
        let on = mutableStateOf(true), taps = mutableStateOf(0)
        try runComposeUiTest(size: CGSize(width: 1180, height: 820)) { t in
            try t.setContent {
                Box(Modifier.fillMaxSize().padding(start: 200, top: 100)) {
                    Box(Modifier.size(300, 200).testTag("picture").backgroundExtensionEffect(isEnabled: on.value).background(Color(1, 0, 0)).clickable { taps.value += 1 }) {}
                }
            }
            try t.waitForIdle()
            for enabled in [true, false] {
                on.value = enabled
                for _ in 0..<3 { t.mainClock.advanceTimeBy(100); try t.waitForIdle() }
                XCTAssertEqual(try t.onNodeWithTag("picture").getBoundsInRoot(), CGRect(x: 200, y: 100, width: 300, height: 200))
                try t.onNodeWithTag("picture").performClick(); try t.waitForIdle()
            }
            XCTAssertEqual(taps.value, 2)
        }
    }
}
