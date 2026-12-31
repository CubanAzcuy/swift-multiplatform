import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

/// SharedTransitionLayout: sharedElement / sharedBounds between AnimatedContent states.
@MainActor
final class SharedTransitionTests: XCTestCase {
    private func rect(_ t: ComposeUiTest, _ tag: String) throws -> CGRect {
        try t.onNodeWithTag(tag).fetchSemanticsNode().boundsInRoot
    }

    @Composable
    private func Content(_ big: MutableState<Bool>, _ scopeOut: @escaping (SharedTransitionScope) -> Void, bounds: Bool = false) {
        SharedTransitionLayout(Modifier.size(300, 300).background(Color(1, 1, 1)).testTag("root")) { scope in
            let _ = scopeOut(scope)
            // It fills the layout: smaller, it would cut off what moves. Without the default's scaleIn(0.92), which comes on top of the shared bounds.
            AnimatedContent(big.value, modifier: Modifier.fillMaxSize(), transitionSpec: { _ in fadeIn().togetherWith(fadeOut()) }) { av, isBig in
                let state = scope.rememberSharedContentState(key: "card")
                let shared = bounds ? Modifier.sharedBounds(state, animatedVisibilityScope: av)
                                    : Modifier.sharedElement(state, animatedVisibilityScope: av)
                // AnimatedContent hands its least size on, as Compose's does: a box around lets the content be as large as it asks.
                Box {
                    if isBig {
                        Box(Modifier.offset(x: 60, y: 100).then(shared).size(120, 80).background(Color(0, 0, 1)).testTag("to"))
                    } else {
                        Box(Modifier.offset(x: 10, y: 10).then(shared).size(40, 40).background(Color(1, 0, 0)).testTag("from"))
                    }
                }
            }
            // Drawn after the content: the shared element must still be above it (overlay).
            Box(Modifier.offset(x: 0, y: 60).size(300, 20).background(Color(0, 0.8, 0)))
        }
    }

#if canImport(UIKit)
    func testSharedElementAnimatesInOverlay() throws {
        let big = mutableStateOf(false)
        var scope: SharedTransitionScope?
        try runComposeUiTest(size: CGSize(width: 300, height: 300)) { t in
            try t.setContent { self.Content(big, { scope = $0 }) }
            XCTAssertEqual(try rect(t, "from"), CGRect(x: 10, y: 10, width: 40, height: 40))
            t.mainClock.autoAdvance = false
            big.value = true
            t.mainClock.advanceTimeBy(96)
            let mid = try rect(t, "to")
            XCTAssertGreaterThan(mid.minX, 15); XCTAssertLessThan(mid.minX, 55, "x between the two")
            XCTAssertGreaterThan(mid.width, 45); XCTAssertLessThan(mid.width, 115, "size animates")
            XCTAssertTrue(scope?.isTransitionActive ?? false)
            let img = try t.onNodeWithTag("root").captureToImage()
            let p = try XCTUnwrap(pixel(img, mid.midX, 70))
            XCTAssertGreaterThan(p.b, 0.8, "the shared element draws above later siblings (overlay)")
            XCTAssertLessThan(p.g, 0.3)
            XCTAssertFalse(try hasRed(img), "sharedElement hides the other element during the transition")
            t.mainClock.autoAdvance = true
            try t.waitForIdle()
            XCTAssertEqual(try rect(t, "to"), CGRect(x: 60, y: 100, width: 120, height: 80))
            try t.onNodeWithTag("from").assertDoesNotExist()
            XCTAssertFalse(scope?.isTransitionActive ?? true)
            let done = try t.onNodeWithTag("root").captureToImage()
            XCTAssertGreaterThan(try XCTUnwrap(pixel(done, 120, 70)).g, 0.7, "after the transition it draws in place again (under the bar)")
        }
    }
#endif

    func testSharedBoundsScalesBothContents() throws {
        let big = mutableStateOf(false)
        try runComposeUiTest(size: CGSize(width: 300, height: 300)) { t in
            try t.setContent { self.Content(big, { _ in }, bounds: true) }
            t.mainClock.autoAdvance = false
            big.value = true
            t.mainClock.advanceTimeBy(64)
            let to = try XCTUnwrap(t.onNodeWithTag("to").fetchSemanticsNode().node.layoutNode)
            let from = try XCTUnwrap(t.onNodeWithTag("from").fetchSemanticsNode().node.layoutNode)
            let sx = to.isolationLayer?.props.scaleX ?? 1
            XCTAssertLessThan(sx, 0.95, "entering content (120 wide) is scaled down into the smaller animated bounds")
            XCTAssertGreaterThan(from.isolationLayer?.props.scaleX ?? 1, 1.05, "exiting content (40 wide) is scaled up")
            XCTAssertNotEqual(from.sharedRender, .hidden, "sharedBounds draws both")
            // Both show on the bounds between the two, although an offset stands outside the shared element.
            let a = try rect(t, "to"), b = try rect(t, "from")
            XCTAssertEqual(a.minX, b.minX, accuracy: 0.6)
            XCTAssertEqual(a.width, b.width, accuracy: 0.6)
            XCTAssertEqual((a.minX - 10) / 50, (a.width - 40) / 80, accuracy: 0.03, "as far along as it has grown")
            t.mainClock.autoAdvance = true
            try t.waitForIdle()
            XCTAssertEqual(to.isolationLayer?.props.scaleX ?? 1, 1, accuracy: 0.001, "reset when done")
            XCTAssertEqual(try rect(t, "to"), CGRect(x: 60, y: 100, width: 120, height: 80))
        }
    }

    func testNoMatchNoSharedAnimation() throws {
        let shown = mutableStateOf(true)
        var scope: SharedTransitionScope?
        try runComposeUiTest(size: CGSize(width: 300, height: 300)) { t in
            try t.setContent {
                SharedTransitionLayout(Modifier.size(300, 300)) { s in
                    let _ = { scope = s }()
                    AnimatedVisibility(shown.value) { av in
                        Box(Modifier.sharedElement(s.rememberSharedContentState(key: "only"), animatedVisibilityScope: av)
                                .size(50, 50).background(Color(1, 0, 0)).testTag("only"))
                    }
                }
            }
            t.mainClock.autoAdvance = false
            shown.value = false
            t.mainClock.advanceTimeBy(32)
            XCTAssertFalse(scope?.isTransitionActive ?? true, "a single element has nothing to animate to")
        }
    }

#if canImport(UIKit)
    private func pixel(_ img: UIImage, _ x: CGFloat, _ y: CGFloat) -> (r: CGFloat, g: CGFloat, b: CGFloat)? {
        guard let cg = img.cgImage else { return nil }
        var data = [UInt8](repeating: 0, count: 4)
        let ctx = CGContext(data: &data, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        let s = img.scale
        ctx.draw(cg, in: CGRect(x: -x * s, y: -(CGFloat(cg.height) - y * s), width: CGFloat(cg.width), height: CGFloat(cg.height)))
        return (CGFloat(data[0]) / 255, CGFloat(data[1]) / 255, CGFloat(data[2]) / 255)
    }

    private func hasRed(_ img: UIImage) throws -> Bool {
        guard let cg = img.cgImage else { return false }
        let w = cg.width, h = cg.height
        var data = [UInt8](repeating: 0, count: w * h * 4)
        let ctx = CGContext(data: &data, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
        for i in stride(from: 0, to: data.count, by: 4) where data[i] > 150 && data[i + 1] < 90 && data[i + 2] < 90 { return true }
        return false
    }
#endif

    /// Turned back while it runs, it goes on from where it is and ends where it began.
    func testATransitionTurnedBackMidway() throws {
        let big = mutableStateOf(false)
        var scope: SharedTransitionScope?
        try runComposeUiTest(size: CGSize(width: 300, height: 300)) { t in
            try t.setContent { self.Content(big, { scope = $0 }) }
            t.mainClock.autoAdvance = false
            big.value = true
            t.mainClock.advanceTimeBy(96)
            let mid = try rect(t, "to")
            big.value = false
            t.mainClock.advanceTimeBy(16)
            XCTAssertEqual(try rect(t, "from").minX, mid.minX, accuracy: 15, "no jump")
            t.mainClock.autoAdvance = true
            try t.waitForIdle()
            XCTAssertEqual(try rect(t, "from"), CGRect(x: 10, y: 10, width: 40, height: 40))
            XCTAssertFalse(scope?.isTransitionActive ?? true)
        }
    }
}
