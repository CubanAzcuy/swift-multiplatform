#if canImport(UIKit)
import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

/// The speed a page leaves the finger with, against what UIScrollView gave for the same samples (ScrollShadow, iOS 26.5).
final class ThrowVelocityTests: XCTestCase {
    func testMatchesUIScrollView() {
        for (before, last, apple) in [(2826.0, 3629.0, 3027.0), (2536, 2128, 2434), (2400, 2880, 2520), (1872, 4320, 2484), (4972, 4642, 4889), (1200, 960, 1140)] {
            XCTAssertEqual(ComposeView.throwVelocity((CGFloat(before), CGFloat(last))), CGFloat(apple), accuracy: 2)
        }
    }
    /// A quick short flick: the pan begins with speed 0. It used to leave with a quarter of its speed.
    func testLeavesOutTheEmptyFirstSample() {
        for v in [2003.0, 2700, 900, -1500, -300] { XCTAssertEqual(ComposeView.throwVelocity((0, CGFloat(v))), CGFloat(v)) }
        XCTAssertEqual(ComposeView.throwVelocity((0, 0)), 0)
    }

    private final class Page {}
    /// Quick flicks in a row against UIScrollView's landing points: (points the finger moved, factor on the throw).
    func testQuickFlicksAddUp() {
        let id = ObjectIdentifier(Page.self as AnyObject)
        for (speed, gap, row) in [(2703.0, 0.35, [(100.0, 1.0), (133.5, 1), (100, 1), (133.5, 1.557), (133.5, 2.392), (33.5, 2.671), (100, 3.707), (100, 4.963), (133.5, 6.914), (100, 8.577)]),
                                  (2703, 0.7, [(100, 1), (100, 1), (100, 1), (100, 1.417), (133.5, 2.252), (100, 3.085), (100, 4.127), (100, 5.377)]),
                                  (942, 0.44, [(35, 1), (46.5, 1), (35, 1), (35, 1.145), (35, 1.364), (35, 1.656)])] {
            var s = FlickSeries(), now = 100.0
            for (points, factor) in row {
                s.touched(id, at: now - 0.05)
                XCTAssertEqual(s.thrown(id, velocity: CGFloat(speed), last: CGFloat(speed), points: CGFloat(points), at: now) / CGFloat(speed), CGFloat(factor), accuracy: CGFloat(factor) * 0.012)
                now += gap
            }
        }
    }
    /// What starts the series over, each after five flicks.
    func testSeriesStartsOver() {
        let id = ObjectIdentifier(Page.self as AnyObject), other = ObjectIdentifier(NSObject.self as AnyObject)
        func five() -> FlickSeries {
            var s = FlickSeries()
            for i in 0..<5 { s.touched(id, at: Double(i) * 0.4 - 0.05); _ = s.thrown(id, velocity: 1000, last: 1000, points: 100, at: Double(i) * 0.4) }
            XCTAssertGreaterThan(s.factor, 2)
            return s
        }
        var a = five(); a.touched(id, at: 1.9); XCTAssertEqual(a.thrown(id, velocity: -1000, last: -1000, points: -100, at: 2), -1000, "turned round")
        var b = five(); b.touched(id, at: 1.9); XCTAssertEqual(b.thrown(id, velocity: 200, last: 200, points: 100, at: 2), 200, "slow drag")
        b.touched(id, at: 2.1); XCTAssertEqual(b.thrown(id, velocity: 1000, last: 1000, points: 100, at: 2.2), 1000, "after a slow drag")
        var f = five(); f.touched(id, at: 1.9); XCTAssertEqual(f.thrown(id, velocity: 792, last: 576, points: 48, at: 2), 792, "slowed down before it lifted")
        var g = five(); g.touched(id, at: 2.56); XCTAssertGreaterThan(g.thrown(id, velocity: 842, last: 612, points: 42, at: 2.6), 2 * 842, "0.96 s, just quick enough")
        var h = five(); h.touched(id, at: 2.63); XCTAssertEqual(h.thrown(id, velocity: 1176, last: 1536, points: 80, at: 2.7), 1176, "1.03 s")
        var c = five(); c.touched(id, at: 5); XCTAssertEqual(c.thrown(id, velocity: 1000, last: 1000, points: 100, at: 5.1), 1000, "after a pause")
        var d = five(); d.touched(nil, at: 1.9); XCTAssertEqual(d.thrown(id, velocity: 1000, last: 1000, points: 100, at: 2), 1000, "the page was at rest")
        var e = five(); e.touched(other, at: 1.9); XCTAssertEqual(e.thrown(other, velocity: 1000, last: 1000, points: 100, at: 2), 1000, "another page")
    }
}
#endif
