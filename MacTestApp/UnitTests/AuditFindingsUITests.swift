import XCTest
#if canImport(UIKit)
import UIKit
#else
import SwiftMultiplatformFoundation
#endif
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformRuntime

/// Found by the audit of 2026-12-25; the numbers are its own.
@MainActor
final class AuditFindingsUITests: XCTestCase {
    /// 012-1
    func testAZoomedPicturePansBackByWhatItIsAsked() {
        let s = ZoomableState()
        s.viewportState.value = CGSize(width: 400, height: 400)
        s.contentState.value = CGSize(width: 2000, height: 2000)
        s.rawOffset.x = 500
        XCTAssertEqual(s.scrollAxis(horizontal: true, -30), -30)
        XCTAssertEqual(s.rawOffset.x, 470)
        XCTAssertEqual(s.scrollAxis(horizontal: true, -1000), -470)
        XCTAssertEqual(s.rawOffset.x, 0)
    }

    /// 014-1
    func testAPolygonShapeIsFreedWithItsLastShape() {
        weak var gone: PolygonShape?
        var shape: Shape?
        do {
            let p = PolygonShape.regularPolygon(numVertices: 5)
            gone = p
            shape = p.shape
            XCTAssertEqual(p.shape, shape)
        }
        XCTAssertNotNil(gone, "the shape in use still needs it")
        shape = nil
        XCTAssertNil(gone)
        XCTAssertNil(shape)
    }

    /// 013-1
    func testAListLetsGoOfItsContent() {
        final class Held {}
        weak var gone: Held?
        do {
            let held = Held(), state = LazyListItemProviderState()
            gone = held
            _ = state.provider({ _ in _ = held }, localsUnchanged: false, scope: nil)
        }
        XCTAssertNil(gone)
    }

    /// 011-18
    func testAFlingOutlivesItsModifier() {
        var scrollable: NodeScrollable?
        do {
            let element = ScrollableElement(state: ScrollState(), vertical: true, enabled: true, reverseDirection: false, flingBehavior: nil,
                                            overscrollEffect: nil, interactionSource: nil, bringIntoViewSpec: nil)
            scrollable = NodeScrollable(element.create())
        }
        XCTAssertEqual(scrollable?.dispatchRawDelta(10), 0)
        XCTAssertEqual(scrollable?.canScrollForward, false)
    }

    /// 024-1
    func testAFadedShaderBrushKeepsItsShader() {
        let shader = RuntimeShader("half4 main(float2 p) { return half4(1); }"), faded = ShaderBrush(shader).multipliedAlpha(0.5)
        XCTAssertTrue(faded.shader === shader)
        XCTAssertEqual(faded.start.a, 0.5, accuracy: 0.001)
    }
}
