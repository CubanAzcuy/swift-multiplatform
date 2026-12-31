import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

/// Rulers as in Compose 1.13.1 (RulerTest, RectRulersTest, RulerAlignmentTest).
@MainActor
final class CompareRulerTests: XCTestCase {
    private let v = VerticalRuler(), h = HorizontalRuler()
    private func providing(_ v: CGFloat, _ h: CGFloat) -> Modifier {
        let a = self.v, b = self.h
        return Modifier.empty.layout { m, c in
            let p = m.measure(c)
            return layout(p.width, p.height, rulers: { $0.provides(a, v); $0.provides(b, h) }) { _ in p.place(x: 0, y: 0) }
        }
    }
    private func reading(_ got: @escaping (CGFloat, CGFloat) -> Void) -> Modifier {
        let a = self.v, b = self.h
        return Modifier.empty.layout { m, c in
            let p = m.measure(c)
            return layout(p.width, p.height) { s in got(s.current(a, -1), s.current(b, -1)); p.place(x: 0, y: 0) }
        }
    }

    func testAModifierReadsWhereARulerIs() throws {
        let at = mutableStateOf(CGFloat(50)), x = mutableStateOf(CGFloat(10)); var got: (CGFloat, CGFloat) = (0, 0), none: (CGFloat, CGFloat) = (0, 0)
        try runComposeUiTest(size: CGSize(width: 200, height: 200)) { t in
            try t.setContent {
                Column {
                    Box(self.providing(at.value, 60).size(100, 100)) { Box(Modifier.empty.offset(x: x.value, y: 20).then(self.reading { got = ($0, $1) }).size(10, 10)) {} }
                    Box(self.reading { none = ($0, $1) }.size(10, 10)) {}
                }
            }
            XCTAssertEqual(got.0, 40); XCTAssertEqual(got.1, 40)
            XCTAssertEqual(none.0, -1, "nothing around provides it")
            at.value = 70; try t.waitForIdle(); XCTAssertEqual(got.0, 60)
            x.value = 30; try t.waitForIdle(); XCTAssertEqual(got.0, 40)
        }
    }

    func testAReaderFollowsWhenOnlyTheProviderChanges() throws {
        let at = mutableStateOf(CGFloat(50)), a = v; var got: CGFloat = 0, measured = 0
        try runComposeUiTest(size: CGSize(width: 200, height: 200)) { t in
            try t.setContent {
                Box(Modifier.empty.layout { m, c in let p = m.measure(c); return layout(p.width, p.height, rulers: { $0.provides(a, at.value) }) { _ in p.place(x: 0, y: 0) } }.size(100, 100)) {
                    Box { Layout(content: {}) { _, _, _ in measured += 1; return layout(10, 10) { s in got = s.current(a, 0) } } }
                }
            }
            XCTAssertEqual(got, 50); let n = measured
            at.value = 20; try t.waitForIdle()
            XCTAssertEqual(got, 20); XCTAssertEqual(measured, n, "placed again, not measured")
        }
    }

    func testMergedAndDerivedRulers() throws {
        let a = VerticalRuler(), b = VerticalRuler(), missing = VerticalRuler(), most = VerticalRuler.maxOf(a, b, missing), least = VerticalRuler.minOf(a, b, missing)
        let twice = VerticalRuler.derived { $0.current(a, $1) * 2 }, nobody = VerticalRuler.maxOf(missing); var got: [CGFloat] = []
        try runComposeUiTest(size: CGSize(width: 200, height: 200)) { t in
            try t.setContent {
                Box(Modifier.empty.layout { m, c in let p = m.measure(c); return layout(p.width, p.height, rulers: { $0.provides(a, 10); $0.providesRelative(b, 30) }) { _ in p.place(x: 0, y: 0) } }.size(100, 100)) {
                    Box(Modifier.empty.layout { m, c in let p = m.measure(c); return layout(p.width, p.height) { s in got = [most, least, twice, nobody].map { s.current($0, 7) }; p.place(x: 0, y: 0) } }.size(5, 5)) {}
                }
            }
            XCTAssertEqual(got, [30, 7, 20, 7], "the lowest of them takes a missing one, as Compose's does")
        }
    }

    /// `providesRelative` is from the start edge, and horizontal rulers merge as vertical ones do.
    func testRulersRightToLeftAndHorizontalOnes() throws {
        let a = VerticalRuler(), x = HorizontalRuler(), y = HorizontalRuler(), most = HorizontalRuler.maxOf(x, y), least = HorizontalRuler.minOf(x, y)
        var got: [CGFloat] = []
        try runComposeUiTest(size: CGSize(width: 200, height: 200)) { t in
            try t.setContent {
                CompositionLocalProvider(LocalLayoutDirection.provides(.rtl)) {
                    Box(Modifier.empty.layout { m, c in let p = m.measure(c); return layout(p.width, p.height, rulers: { $0.providesRelative(a, 30); $0.provides(x, 10); $0.provides(y, 40) }) { _ in p.place(x: 0, y: 0) } }.size(100, 100)) {
                        Box(Modifier.empty.layout { m, c in let p = m.measure(c); return layout(100, 100) { s in got = [s.current(a, -1), s.current(most, -1), s.current(least, -1)]; p.place(x: 0, y: 0) } }.size(100, 100)) {}
                    }
                }
            }
            XCTAssertEqual(got, [70, 40, 10])
        }
    }

    func testFitInsideAndOutside() throws {
        let r = RectRulers()
        func provider() -> Modifier { Modifier.empty.layout { m, c in let p = m.measure(c); return layout(p.width, p.height, rulers: { $0.provides(r.left, 10); $0.provides(r.top, 20); $0.provides(r.right, 90); $0.provides(r.bottom, 70) }) { _ in p.place(x: 0, y: 0) } }.size(100, 100) }
        try runComposeUiTest(size: CGSize(width: 300, height: 300)) { t in
            var inside = CGRect.zero, outside = CGRect.zero
            try t.setContent {
                Box(provider()) {
                    Box(Modifier.empty.fillMaxSize().fitInside(r)) { Box(Modifier.empty.fillMaxSize().onGloballyPositioned { inside = $0.boundsInRoot }) {} }
                    Box(Modifier.empty.fillMaxSize().fitOutside(r)) { Box(Modifier.empty.fillMaxSize().onGloballyPositioned { outside = $0.boundsInRoot }) {} }
                }
            }
            XCTAssertEqual(inside, CGRect(x: 10, y: 20, width: 80, height: 50))
            XCTAssertEqual(outside, CGRect(x: 0, y: 0, width: 10, height: 100), "the left side comes first")
        }
    }

#if canImport(UIKit)
    func testTheKeyboardMovesWhatFitsInside() throws {
        try runComposeUiTest(size: CGSize(width: 200, height: 200)) { t in
            var r = CGRect.zero
            try t.setContent { Box(Modifier.empty.fillMaxSize().fitInside(WindowInsetsRulers.Ime.current)) { Box(Modifier.empty.fillMaxSize().onGloballyPositioned { r = $0.boundsInRoot }) {} } }
            XCTAssertEqual(r.height, 200)
            let holder = try XCTUnwrap(t.view).windowInsets
            Task { @MainActor in await holder.imeAnimation.snapTo(80) }
            RunLoop.main.run(until: Date() + 0.05); try t.waitForIdle()
            XCTAssertEqual(r.height, 120)
        }
    }
#endif

    func testCoordinatesWhilePlacing() throws {
        let x = mutableStateOf(CGFloat(10)); var got: CGPoint?
        try runComposeUiTest(size: CGSize(width: 200, height: 200)) { t in
            try t.setContent {
                Box(Modifier.empty.offset(x: x.value, y: 0)) { Box(Modifier.empty.layout { m, c in
                    let p = m.measure(c)
                    return layout(p.width, p.height) { s in if let c = s.coordinates { got = c.positionInRoot }; p.place(x: 0, y: 0) }
                }.size(10, 10)) {} }
            }
            XCTAssertEqual(got, CGPoint(x: 10, y: 0))
            x.value = 40; try t.waitForIdle(); XCTAssertEqual(got, CGPoint(x: 40, y: 0))
        }
    }
}
