import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

/// What is measured again when something inside changes (Compose's MeasureAndLayoutDelegate).
@MainActor
final class RelayoutTests: XCTestCase {
    private func run(_ intrinsic: Bool = false, _ body: (ComposeUiTest, MutableState<CGFloat>, MutableState<CGFloat>, () -> Int) throws -> Void) throws {
        let inner = mutableStateOf(CGFloat(20)), room = mutableStateOf(CGFloat(100))
        var outer = 0
        try runComposeUiTest(size: CGSize(width: 300, height: 300)) { t in
            try t.setContent {
                Layout(content: {
                    // As tall as the larger of `room` and what is inside.
                    Layout(Modifier.testTag("middle"), content: {
                        Box(Modifier.testTag("inner").layout { m, _ in
                            let p = m.measure(Constraints(minW: 10, maxW: 10, minH: inner.value, maxH: inner.value))
                            return layout(10, inner.value) { _ in p.place(x: 0, y: 0) }
                        })
                    }, measurePolicy: { scope, ms, c in
                        let p = ms[0].measure(c)
                        return scope.layout(50, max(p.height, room.value)) { _ in p.place(x: 0, y: 0) }
                    })
                    Box(Modifier.testTag("below").size(10, 10))
                }, measurePolicy: { scope, ms, c in
                    outer += 1
                    let loose = Constraints(maxW: c.maxW, maxH: c.maxH)
                    if intrinsic { _ = ms[0].minIntrinsicHeight(50) }
                    let ps = ms.map { $0.measure(loose) }
                    return scope.layout(c.maxW, c.maxH) { _ in ps[0].place(x: 0, y: 0); ps[1].place(x: 0, y: ps[0].height) }
                })
            }
            try t.waitForIdle()
            try body(t, inner, room) { outer }
        }
    }

    func testStopsWhereTheSizeStays() throws {
        try run { t, inner, _, outer in
            let before = outer()
            inner.value = 60; try t.waitForIdle()
            XCTAssertEqual(try t.onNodeWithTag("inner").getBoundsInRoot().height, 60)
            XCTAssertEqual(outer(), before, "the middle kept its size")
        }
    }
    func testGoesOnInTheSameFrameWhereItChanges() throws {
        try run { t, inner, room, outer in
            let before = outer()
            inner.value = 150; try t.waitForIdle()
            XCTAssertEqual(try t.onNodeWithTag("middle").getBoundsInRoot().height, 150)
            XCTAssertEqual(try t.onNodeWithTag("below").getBoundsInRoot().minY, 150)
            XCTAssertEqual(outer(), before + 1)
            inner.value = 30; room.value = 40; try t.waitForIdle()
            XCTAssertEqual(try t.onNodeWithTag("below").getBoundsInRoot().minY, 40)
        }
    }
    /// 056-22: Compose measures for neither.
    func testRecompositionAndReadsWhilePlacingDoNotMeasure() throws {
        let tick = mutableStateOf(0), x = mutableStateOf(CGFloat(0))
        var measures = 0
        try runComposeUiTest(size: CGSize(width: 300, height: 300)) { t in
            try t.setContent {
                _ = tick.value
                Layout(content: { Box(Modifier.size(10, 10).testTag("child")) }, measurePolicy: { scope, ms, c in
                    measures += 1
                    let p = ms[0].measure(c)
                    return scope.layout(100, 100) { _ in p.place(x: x.value, y: 0) }
                })
            }
            try t.waitForIdle()
            var before = measures
            x.value = 5; try t.waitForIdle()
            XCTAssertEqual(try t.onNodeWithTag("child").getBoundsInRoot().minX, 5)
            XCTAssertEqual(measures, before, "read only while placing")
            before = measures
            tick.value = 1; try t.waitForIdle()
            XCTAssertEqual(measures, before, "recomposition alone")
        }
    }
    func testAParentThatAskedForIntrinsicsIsMeasured() throws {
        try run(true) { t, inner, _, outer in
            let before = outer()
            inner.value = 60; try t.waitForIdle()
            XCTAssertGreaterThan(outer(), before)
        }
    }
}
