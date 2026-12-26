import XCTest
@testable import SwiftMultiplatform
#if os(Linux)
// XCTest brings Foundation's types of the same names.
import SwiftMultiplatformFoundation
private typealias CGFloat = SwiftMultiplatformFoundation.CGFloat
private typealias CGPoint = SwiftMultiplatformFoundation.CGPoint
private typealias CGSize = SwiftMultiplatformFoundation.CGSize
private typealias CGRect = SwiftMultiplatformFoundation.CGRect
private typealias CGVector = SwiftMultiplatformFoundation.CGVector
#endif

final class VelocityTrackerTests: XCTestCase {
    /// Constant-velocity motion sampled at 8 ms with jitter: both strategies recover the velocity.
    func testConstantVelocityRecovered() {
        var rng = SystemRandomNumberGenerator()
        for _ in 0..<200 {
            let v = CGFloat.random(in: -4000...4000, using: &rng)          // points per second
            for strategy in [VelocityTracker1D.Strategy.impulse, .lsq2] {
                let t = VelocityTracker1D(strategy: strategy)
                var time = Double.random(in: 0...1000, using: &rng)
                for _ in 0..<12 {
                    t.addDataPoint(timeMillis: time, dataPoint: v * CGFloat(time) / 1000)
                    time += Double.random(in: 6...10, using: &rng)
                }
                let got = t.calculateVelocity()
                XCTAssertEqual(got, v, accuracy: max(1, abs(v) * 0.02), "strategy \(strategy) v=\(v)")
            }
        }
    }

    /// Speeding up tells the two strategies apart; the numbers are Google's for x = t² (milliseconds).
    func testAcceleratingMotionMatchesGoogle() {
        for (strategy, expected) in [(VelocityTracker1D.Strategy.lsq2, 60000.0), (.impulse, 51908.0)] {
            let t = VelocityTracker1D(strategy: strategy)
            for ms in [0.0, 10, 20, 30] { t.addDataPoint(timeMillis: ms, dataPoint: CGFloat(ms * ms)) }
            XCTAssertEqual(Double(t.calculateVelocity()), expected, accuracy: 2, "\(strategy)")
        }
    }

    /// A pause longer than 40 ms means the pointer stopped: velocity is ~0.
    func testStopGapGivesZero() {
        let t = VelocityTracker()
        for i in 0..<10 { t.addPosition(timeMillis: Double(i * 8), position: CGPoint(x: CGFloat(i * 10), y: 0)) }
        t.addPosition(timeMillis: 72 + 60, position: CGPoint(x: 90, y: 0))
        XCTAssertEqual(t.calculateVelocity().x, 0, accuracy: 0.001)
    }

    func testMaximumVelocityClamp() {
        let t = VelocityTracker()
        for i in 0..<6 { t.addPosition(timeMillis: Double(i * 8), position: CGPoint(x: CGFloat(i * 100), y: 0)) }
        XCTAssertEqual(t.calculateVelocity(maximumVelocity: Velocity(500, 500)).x, 500, accuracy: 0.001)
    }
}

final class GeometryTests: XCTestCase {
    func testRoundRectContainsMatchesEllipse() {
        let rr = RoundRect(rect: CGRect(x: 0, y: 0, width: 100, height: 60), cornerRadius: CornerRadius(20, 10))
        XCTAssertFalse(rr.contains(CGPoint(x: 1, y: 1)))          // outside the top-left ellipse
        XCTAssertTrue(rr.contains(CGPoint(x: 20, y: 1)))          // past the corner horizontally
        XCTAssertTrue(rr.contains(CGPoint(x: 50, y: 30)))
        XCTAssertFalse(rr.contains(CGPoint(x: 99.5, y: 59.5)))
        // Random points: inside iff the elliptical-corner test agrees with a brute-force definition.
        var rng = SystemRandomNumberGenerator()
        for _ in 0..<5000 {
            let p = CGPoint(x: .random(in: -5...105, using: &rng), y: .random(in: -5...65, using: &rng))
            var expected = p.x >= 0 && p.x < 100 && p.y >= 0 && p.y < 60
            for (cx, cy) in [(20.0, 10.0), (80.0, 10.0), (80.0, 50.0), (20.0, 50.0)] {
                let inCornerBox = (p.x < 20 || p.x > 80) && (p.y < 10 || p.y > 50)
                let nearest = abs(p.x - cx) <= 20 && abs(p.y - cy) <= 10
                if expected && inCornerBox && nearest {
                    let nx = (p.x - cx) / 20, ny = (p.y - cy) / 10
                    expected = nx * nx + ny * ny <= 1
                }
            }
            XCTAssertEqual(rr.contains(p), expected, "\(p)")
        }
    }

    func testIntRectAndUnits() {
        let r = IntRect(offset: IntOffset(2, 3), size: IntSize(10, 5))
        XCTAssertEqual(r.right, 12); XCTAssertEqual(r.bottom, 8); XCTAssertTrue(r.contains(IntOffset(11, 7)))
        XCTAssertFalse(r.contains(IntOffset(12, 7)))
        XCTAssertEqual(16.dp, 16); XCTAssertEqual(1.5.em, TextUnit.em(1.5)); XCTAssertEqual(12.sp.toPoints(fontSize: 99), 12)
        XCTAssertEqual(CGSize(width: 10.4, height: 9.6).round(), IntSize(10, 10))
        XCTAssertEqual(CGRect(left: 1, top: 2, right: 5, bottom: 4).intersect(CGRect(left: 3, top: 0, right: 9, bottom: 3)),
                       CGRect(left: 3, top: 2, right: 5, bottom: 3))
    }
}
