#if DEBUG   // @testable needs a testable (Debug) build
import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
@testable import SwiftMultiplatformLab

/// A page full of glass keeps scrolling, wherever and however the finger lands on it.
final class GlassScrollTests: XCTestCase {
    private func drag(_ t: ComposeUiTest, from p: CGPoint, dy: CGFloat, restMillis: Int64) throws {
        try t.onRoot().performTouchInput { s in
            s.down(p)
            if restMillis > 0 { s.advanceEventTime(restMillis) }
            for i in 1...10 { s.moveTo(CGPoint(x: p.x, y: p.y + dy * CGFloat(i) / 10), delayMillis: 16) }
            s.advanceEventTime(200)
            s.up()
        }
        try t.waitForIdle()
    }

    /// Random drags over the whole Liquid Glass screen, some after resting on the glass: each one moves the page.
    func testGlassScreenKeepsScrolling() throws {
        var rng = TreeTestRandom(7)      // seeded, so a stuck spot can be run again
        try runComposeUiTest(size: CGSize(width: 402, height: 874)) { t in
            let content = LabScreen.glass.content
            try t.setContent { content() }
            try t.waitForIdle()
            func offset() throws -> CGFloat { try t.onNodeWithText("Show Apple's glass next to ours").getUnclippedBoundsInRoot().minY }
            /// A slider or switch keeps a touch that rested on it, as UIKit's do. Buttons don't, as SwiftUI's.
            let control = SemanticsMatcher("slider or switch") { $0.config.setProgress != nil || $0.config.role == .switch }
            func onControl(_ p: CGPoint) throws -> Bool {
                for n in try t.onAllNodes(control).fetchSemanticsNodes() {
                    let r: CGRect = n.boundsInRoot
                    if abs(p.x - r.midX) < r.width / 2 + 12, abs(p.y - r.midY) < r.height / 2 + 12 { return true }
                }
                return false
            }
            var stuck: [String] = [], up = true
            for step in 0..<40 {
                let rest: Int64 = step % 2 == 0 ? 0 : 400, before = try offset()
                var p = CGPoint.zero
                repeat { p = CGPoint(x: .random(in: 10..<392, using: &rng), y: .random(in: 300..<600, using: &rng)) } while try rest > 0 && onControl(p)
                try drag(t, from: p, dy: up ? -120 : 120, restMillis: rest)
                let moved = try offset() - before
                if abs(moved) < 60 { stuck.append("step \(step): \(Int(p.x)),\(Int(p.y)) rest \(rest) ms moved \(moved)") }
                if step % 5 == 4 { up.toggle() }
            }
            XCTAssertEqual(stuck, [])
        }
    }
}
#endif
