import XCTest
#if canImport(UIKit)
import UIKit
#else
import SwiftMultiplatformFoundation
#endif
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
@testable import SwiftMultiplatformRuntime

// T13: the zoomable scroll container against `UIScrollView`'s zoom & pan physics (§3.1.1):
// focal-point pinch anchoring, zoom rubber banding + bounce-back, double-tap zoom, 0.998/ms fling
// decay with edge bounce, centering, and 0 recompositions of the zoomed content.

/// The zoomed content must not recompose while it zooms or pans: everything observable is read in
/// the draw phase (`graphicsLayer` block).
@Composable
private func ZoomContent(_ state: ZoomableState, _ tag: String) {
    ZoomableBox(state: state, modifier: Modifier.testTag(tag)) {
        Box(Modifier.requiredSize(800, 900).background(Color(1, 0, 0)))
    }
}

#if canImport(UIKit)
private final class ZoomDelegate: NSObject, UIScrollViewDelegate {
    let view: UIView
    init(_ view: UIView) { self.view = view }
    func viewForZooming(in scrollView: UIScrollView) -> UIView? { view }
}
#endif

@MainActor
final class ZoomableScrollTests: XCTestCase {

    /// A pinch from 1.0× to 2.5× around an off-center point keeps the content point under the
    /// fingers locked to that viewport point (< 1 pt), per §3.1.1's anchoring formula.
    func testFocalPointLockDuringPinch() throws {
        let state = ZoomableState(minScale: 1, maxScale: 4)
        try runComposeUiTest { t in
            try t.setContent { ZoomContent(state, "zoom") }
            try t.onNodeWithTag("zoom").performTouchInput { s in
                // Centroid fixed at (100, 120); the finger distance grows by exactly 2.5×.
                s.pinch(start0: CGPoint(x: 80, y: 100), end0: CGPoint(x: 50, y: 70),
                        start1: CGPoint(x: 120, y: 140), end1: CGPoint(x: 150, y: 170), durationMillis: 400)
            }
            XCTAssertEqual(state.zoomScale, 2.5, accuracy: 0.05)
            // o1 = (c + o0) * s1/s0 - c with o0 = 0 → (150, 180); the content point (100, 120) is
            // still at viewport (100, 120).
            XCTAssertEqual(state.contentOffset.x, 150, accuracy: 1)
            XCTAssertEqual(state.contentOffset.y, 180, accuracy: 1)
            let inset = CGPoint(x: max(0, (390 - state.zoomScale * 800) / 2), y: max(0, (844 - state.zoomScale * 900) / 2))
            XCTAssertEqual(inset.x - state.contentOffset.x + state.zoomScale * 100, 100, accuracy: 1)
            XCTAssertEqual(inset.y - state.contentOffset.y + state.zoomScale * 120, 120, accuracy: 1)
        }
    }

    /// Over-zoom resists asymptotically (rubber band, c = 0.55) and springs back to the bound.
    func testOverZoomRubberBandAndBounceBack() throws {
        let state = ZoomableState(minScale: 1, maxScale: 3)
        try runComposeUiTest { t in
            t.mainClock.autoAdvance = false
            try t.setContent { ZoomContent(state, "zoom") }
            try t.onNodeWithTag("zoom").performTouchInput { s in
                s.down(0, CGPoint(x: 50, y: 70))
                s.down(1, CGPoint(x: 150, y: 170))
                for i in 1...20 {
                    let f = CGFloat(i) / 20
                    s.moveTo(0, CGPoint(x: 50 + (-200 - 50) * f, y: 70 + (-180 - 70) * f))
                    s.moveTo(1, CGPoint(x: 150 + (400 - 150) * f, y: 170 + (420 - 170) * f), delayMillis: 0)
                }
            }
            let raw = 6.0 as CGFloat
            let resisted = 3 * (2 - 3 / raw)
            XCTAssertEqual(state.zoomScale, resisted, accuracy: 0.25)     // 4.5, as UIScrollView gives
            XCTAssertGreaterThan(state.zoomScale, 3.3)
            XCTAssertLessThan(state.zoomScale, raw)
            try t.onNodeWithTag("zoom").performTouchInput { s in
                s.up(1); s.up(0)
            }
            t.mainClock.advanceTimeBy(1500)
            XCTAssertEqual(state.zoomScale, 3.0, accuracy: 0.02)
            XCTAssertGreaterThanOrEqual(state.contentOffset.x, -0.01)
            XCTAssertLessThanOrEqual(state.contentOffset.x, state.zoomScale * 800 - 390 + 0.01)
        }
    }

    /// What a UIScrollView with the scales 1 to 3 gave for a pinch (`ZoomUITests.testNativeZoomBand`, iOS 26.5).
    func testTheBandIsUIScrollViews() {
        let state = ZoomableState(minScale: 1, maxScale: 3)
        for (asked, gave) in [(3.094, 3.091), (3.912, 3.699), (4.837, 4.139), (6.474, 4.610), (0.925, 0.930), (0.657, 0.745), (0.333, 0.600)] as [(CGFloat, CGFloat)] {
            XCTAssertEqual(state.effectiveScale(asked), gave, accuracy: 0.002)
        }
    }

    /// Under-zoom resists and springs back to `minScale`.
    func testUnderZoomRubberBandAndBounceBack() throws {
        let state = ZoomableState(minScale: 1, maxScale: 4)
        try runComposeUiTest { t in
            t.mainClock.autoAdvance = false
            try t.setContent { ZoomContent(state, "zoom") }
            try t.onNodeWithTag("zoom").performTouchInput { s in
                s.down(0, CGPoint(x: 50, y: 70))
                s.down(1, CGPoint(x: 150, y: 170))
                for i in 1...20 {
                    let f = CGFloat(i) / 20
                    s.moveTo(0, CGPoint(x: 50 + 25 * f, y: 70 + 25 * f))
                    s.moveTo(1, CGPoint(x: 150 - 25 * f, y: 170 - 25 * f), delayMillis: 0)
                }
            }
            let resisted = 1 / (1 + (1 - 0.5))
            XCTAssertEqual(state.zoomScale, resisted, accuracy: 0.1)      // 0.67, as UIScrollView gives
            XCTAssertGreaterThan(state.zoomScale, 0.5)
            XCTAssertLessThan(state.zoomScale, 0.95)
            try t.onNodeWithTag("zoom").performTouchInput { s in
                s.up(1); s.up(0)
            }
            t.mainClock.advanceTimeBy(1500)
            XCTAssertEqual(state.zoomScale, 1.0, accuracy: 0.02)
        }
    }

    /// Double-tap zooms in anchored on the tap point, and double-tapping again returns to 1.0×
    /// centered — without delaying a single-finger pan (separate tap detector, no claim).
    func testDoubleTapZoomInOut() throws {
        let state = ZoomableState(minScale: 1, maxScale: 4, doubleTapScale: 2.5)
        try runComposeUiTest { t in
            t.mainClock.autoAdvance = false
            try t.setContent { ZoomContent(state, "zoom") }
            try t.onNodeWithTag("zoom").performTouchInput { s in
                s.doubleClick(CGPoint(x: 50, y: 60))
            }
            t.mainClock.advanceTimeBy(1200)
            XCTAssertEqual(state.zoomScale, 2.5, accuracy: 0.02)
            // The content point under the tap (50, 60) stays at (50, 60).
            XCTAssertEqual(state.contentOffset.x, 2.5 * 50 - 50, accuracy: 1)
            XCTAssertEqual(state.contentOffset.y, 2.5 * 60 - 60, accuracy: 1)
            // Zoomed back out by a second double-tap: 1.0×, content centered (offset 0).
            try t.onNodeWithTag("zoom").performTouchInput { s in
                s.doubleClick(CGPoint(x: 200, y: 400))
            }
            t.mainClock.advanceTimeBy(1200)
            XCTAssertEqual(state.zoomScale, 1.0, accuracy: 0.02)
            XCTAssertEqual(state.contentOffset.x, 0, accuracy: 0.5)
            XCTAssertEqual(state.contentOffset.y, 0, accuracy: 0.5)
        }
    }

#if canImport(UIKit)
    /// A fling while zoomed in decays at 0.998/ms, bounces cleanly at the content bounds, and never
    /// recomposes the zoomed content (everything runs in the draw phase).
    func testPanFlingDecayAndBounceWithoutRecomposition() throws {
        let state = ZoomableState(minScale: 1, maxScale: 4)
        try runComposeUiTest { t in
            t.mainClock.autoAdvance = false
            try t.setContent { ZoomContent(state, "zoom") }
            state.zoomScale = 2.0   // scaled content 1600 × 1800; max offset (1210, 956)
            let counter = RecompositionCounter()
            Composer.tracer = counter
            defer { Composer.tracer = nil }
            try t.onNodeWithTag("zoom").performTouchInput { s in
                s.swipeWithVelocity(start: CGPoint(x: 300, y: 422), end: CGPoint(x: 60, y: 422),
                                    endVelocity: 3000, durationMillis: 200)
            }
            // Let the spawned fling Task reach its first `clock.awaitFrame()` suspension before stepping virtual time.
            RunLoop.main.run(mode: .default, before: Date(timeIntervalSinceNow: 0.01))
            let afterDrag = state.contentOffset.x
            t.mainClock.advanceTimeBy(200)      // mid-fling
            let mid = state.contentOffset.x
            XCTAssertGreaterThan(mid, afterDrag, "the fling must keep moving after release")
            t.mainClock.advanceTimeBy(2400)
            let maxOffset = state.zoomScale * 800 - 390
            XCTAssertGreaterThan(state.contentOffset.x, mid, "deceleration continues toward the edge")
            XCTAssertGreaterThanOrEqual(state.contentOffset.x, maxOffset - 0.5, "bounces, never stuck past the edge")
            XCTAssertLessThanOrEqual(state.contentOffset.x, maxOffset + 0.01)
            XCTAssertEqual(state.zoomScale, 2.0, accuracy: 0.001)
            XCTAssertEqual(counter.recomposed, [:], "the zoomed content must not recompose while panning")
        }
    }

    /// A/B against a real `UIScrollView` (minimumZoomScale 1, maximumZoomScale 4): the same
    /// `setZoomScale(2.5, animated: true)` lands on the same scale and the same centered offset,
    /// and (when the host runs display-link frames) the mid-flight curve is close.
    func testMatchesUIScrollViewSetZoomScale() throws {
        let scroll = UIScrollView(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        scroll.minimumZoomScale = 1
        scroll.maximumZoomScale = 4
        let content = UIView(frame: CGRect(x: 0, y: 0, width: 800, height: 900))
        scroll.addSubview(content)
        scroll.contentSize = CGSize(width: 800, height: 900)
        let delegate = ZoomDelegate(content)
        scroll.delegate = delegate
        _ = delegate
        let window = UIWindow(frame: CGRect(origin: CGPoint(x: -12_000, y: 0), size: scroll.frame.size))
        window.addSubview(scroll)
        window.isHidden = false
        scroll.setZoomScale(2.5, animated: true)
        var samples: [(t: Double, zoom: CGFloat)] = []
        let start = CACurrentMediaTime()
        while CACurrentMediaTime() - start < 0.7 {
            RunLoop.main.run(until: Date().addingTimeInterval(1.0 / 120.0))
            // Read presentation layer transform scale (model `scroll.zoomScale` jumps to 2.5 immediately!).
            let pScale = content.layer.presentation()?.value(forKeyPath: "transform.scale.x") as? CGFloat ?? scroll.zoomScale
            samples.append((CACurrentMediaTime() - start, pScale))
        }
        let finalScrollZoom = scroll.zoomScale
        let finalScrollOffset = scroll.contentOffset

        let state = ZoomableState(minScale: 1, maxScale: 4)
        try runComposeUiTest { t in
            t.mainClock.autoAdvance = false
            try t.setContent { ZoomContent(state, "zoom") }
            Task { await state.setZoomScale(2.5) }
            t.mainClock.advanceTimeBy(150)
            let ourMid = state.zoomScale
            XCTAssertGreaterThan(ourMid, 1.02, "ours moves too, not in one jump")
            XCTAssertLessThan(ourMid, 2.48)
            t.mainClock.advanceTimeBy(1350)
            XCTAssertEqual(state.zoomScale, 2.5, accuracy: 0.01)
            // Same scale, same (center-anchored) offset as the real UIScrollView.
            XCTAssertEqual(state.zoomScale, finalScrollZoom, accuracy: 0.02)
            XCTAssertEqual(state.contentOffset.x, finalScrollOffset.x, accuracy: 2)
            XCTAssertEqual(state.contentOffset.y, finalScrollOffset.y, accuracy: 2)
            // Mid-flight curve: only compare if UIKit actually ran a live CAAnimation on the offscreen window.
            let animatedMidFlight = samples.contains { $0.zoom > 1.02 && $0.zoom < 2.48 }
            if animatedMidFlight, let mid = samples.first(where: { $0.t >= 0.15 }) {
                XCTAssertEqual(ourMid, mid.zoom, accuracy: 0.35, "our zoom follows UIScrollView's")
            }
        }
    }
#endif
}
