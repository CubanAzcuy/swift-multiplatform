import XCTest
import UIKit
import simd
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
@testable import SwiftMultiplatformLab

/// SwiftUI's `.containerShape(_:)` and `.rect(corner: .containerConcentric)`.
@MainActor
final class ConcentricTests: XCTestCase {
    /// The radii (tl, tr, br, bl) each drawing of a probe used, newest last.
    private final class Log {
        var drawn: [SIMD4<Float>] = []
        var last: SIMD4<Float> { drawn.last ?? SIMD4(repeating: -1) }
    }

    private func probe(_ log: Log, minimum: CGFloat = 0) -> Modifier {
        Modifier.drawBehind { s in
            let shape = Shape.rect(corner: .containerConcentric(minimum: minimum))
            log.drawn.append(s.resolved(shape).radii(for: s.size))
        }
    }

    /// Draws what is dirty, and nothing else (a capture would draw everything again).
    private func draw(_ t: ComposeUiTest) throws {
        try t.waitForIdle()
        t.view!.runTestFrame(nanos: t.mainClock.nanos, sendClock: false, draw: true)
    }

    private func run(_ content: @escaping () -> Void, _ body: (ComposeUiTest) throws -> Void = { _ in }) throws {
        try runComposeUiTest(size: CGSize(width: 300, height: 300)) { t in
            try t.setContent(content)
            try self.draw(t)
            try body(t)
        }
    }

    private func assert(_ log: Log, _ expected: SIMD4<Float>, _ what: String = "", file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertLessThan(simd_reduce_max(simd_abs(log.last - expected)), 0.1, "\(what) got \(log.last), want \(expected)", file: file, line: line)
    }

    private var container: Modifier { Modifier.size(200).containerShape(.rect(cornerRadius: 40)) }

    func testInsetsAndMinimum() throws {
        let near = Log(), far = Log(), least = Log(), lopsided = Log(), alone = Log()
        try run({
            Box {
                Box(self.container) {
                    Box(Modifier.padding(10).fillMaxSize().then(self.probe(near)))
                    Box(Modifier.padding(50).fillMaxSize().then(self.probe(far)))
                    Box(Modifier.padding(50).fillMaxSize().then(self.probe(least, minimum: 12)))
                    Box(Modifier.padding(start: 10, top: 10, end: 60, bottom: 60).fillMaxSize().then(self.probe(lopsided, minimum: 4)))
                }
                Box(Modifier.size(100).then(self.probe(alone, minimum: 12)))
            }
        })
        assert(near, SIMD4(repeating: 30))
        assert(far, .zero)
        assert(least, SIMD4(repeating: 12))
        assert(lopsided, SIMD4(30, 4, 4, 4))
        assert(alone, SIMD4(repeating: 12), "no container")
        XCTAssertEqual(near.drawn.first, SIMD4(repeating: 30), "right in the first drawing")
    }

    func testNeverMoreThanHalfTheShortSide() throws {
        let log = Log()
        try run({ Box(self.container) { Box(Modifier.padding(4).size(150, 40).then(self.probe(log))) } })
        XCTAssertEqual(log.last.max(), 20, accuracy: 0.1)      // clamped: the inset radius 36 is more than half of 40
    }

    func testSameElementAndNestedContainers() throws {
        let same = Log(), nested = Log()
        try run({
            Box {
                Box(self.container.padding(10).fillMaxSize().then(self.probe(same)))
                Box(self.container) {
                    Box(Modifier.padding(10).fillMaxSize().containerShape(.rect(cornerRadius: 20))) {
                        Box(Modifier.padding(5).fillMaxSize().then(self.probe(nested)))
                    }
                }
            }
        })
        assert(same, SIMD4(repeating: 30))
        assert(nested, SIMD4(repeating: 15), "the nearest container")
    }

    func testRightToLeft() throws {
        let log = Log()
        try run({
            CompositionLocalProvider(LocalLayoutDirection.provides(.rtl)) {
                Box(self.container) { Box(Modifier.padding(start: 10, top: 10).size(100).then(self.probe(log))) }
            }
        })
        assert(log, SIMD4(0, 30, 0, 0), "start is on the right")
    }

    func testFollowsTheContainersSizeAndRadius() throws {
        let side = mutableStateOf(CGFloat(200)), radius = mutableStateOf(CGFloat(40)), log = Log()
        try run({
            Box(Modifier.size(side.value).containerShape(.rect(cornerRadius: radius.value))) {
                Box(Modifier.padding(start: 10, top: 10).size(150).then(self.probe(log)))   // stays put
            }
        }) { t in
            assert(log, SIMD4(30, 0, 0, 0))
            side.value = 170
            try draw(t)
            assert(log, SIMD4(30, 30, 30, 30), "smaller container")
            radius.value = 50
            try draw(t)
            assert(log, SIMD4(40, 40, 40, 40), "rounder container")
        }
    }

    /// The inner shape scrolls inside a still container: only its layer's place changes, yet the corners must follow.
    func testFollowsScrollingInsideTheContainer() throws {
        let scroll = ScrollState(), log = Log()
        try run({
            Box(self.container) {
                Column(Modifier.fillMaxSize().verticalScroll(scroll)) {
                    Box(Modifier.padding(start: 10, top: 40).size(180, 100).then(self.probe(log)))
                    Box(Modifier.size(180, 400))
                }
            }
        }) { t in
            assert(log, .zero, "40 from the top")
            scroll.scrollTo(30)
            try draw(t)
            assert(log, SIMD4(30, 30, 0, 0), "scrolled to 10 from the top")
            scroll.scrollTo(0)
            try draw(t)
            assert(log, .zero)
        }
    }

    /// Concentric corners add no drawing to a scroll that keeps them where they are in their container.
    func testScrollingBothTogetherDoesNotRedraw() throws {
        /// Drawings of a box inside the container while the page holding both scrolls.
        func drawings(concentric: Bool) throws -> Int {
            let scroll = ScrollState(), log = Log()
            var count = 0
            try run({
                Column(Modifier.fillMaxSize().verticalScroll(scroll)) {
                    Box(Modifier.padding(top: 50).then(self.container)) {
                        Box(Modifier.padding(10).fillMaxSize()
                            .then(concentric ? self.probe(log) : Modifier.empty).drawBehind { _ in count += 1 })
                    }
                    Box(Modifier.size(200, 600))
                }
            }) { t in
                for y: CGFloat in [10, 25, 40] {
                    scroll.scrollTo(y)
                    try draw(t)
                }
                XCTAssertEqual(scroll.value, 40)
                if concentric { assert(log, SIMD4(repeating: 30)) }
            }
            return count
        }
        let plain = try drawings(concentric: false), concentric = try drawings(concentric: true)
        XCTAssertEqual(concentric, plain)
        print("CONCENTRIC drawings while scrolling: with \(concentric), without \(plain)")
    }

    // MARK: - Pixels

    /// Black shapes inset 10 pt in a radius 40 container: 3 pt in from their corner is outside the rounding, 12 pt is inside.
    private func assertRounded(_ inner: @escaping () -> Modifier, file: StaticString = #filePath, line: UInt = #line) throws {
        try runComposeUiTest(size: CGSize(width: 200, height: 200)) { t in
            try t.setContent {
                Box(Modifier.testTag("host").size(200).background(Color(1, 1, 1)).containerShape(.rect(cornerRadius: 40))) {
                    Box(Modifier.padding(10).fillMaxSize().then(inner()))
                }
            }
            let cg = try XCTUnwrap(t.onNodeWithTag("host").captureToImage().cgImage)
            var data = [UInt8](repeating: 0, count: cg.width * cg.height * 4)
            let ctx = CGContext(data: &data, width: cg.width, height: cg.height, bitsPerComponent: 8, bytesPerRow: cg.width * 4,
                                space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
            ctx.draw(cg, in: CGRect(x: 0, y: 0, width: cg.width, height: cg.height))
            let k = cg.width / 200       // pixels per point
            func green(_ x: Int, _ y: Int) -> Int { Int(data[(y * k * cg.width + x * k) * 4 + 1]) }
            for (x, y, dx, dy) in [(10, 10, 1, 1), (190, 10, -1, 1), (190, 190, -1, -1), (10, 190, 1, -1)] {
                XCTAssertGreaterThan(green(x + 3 * dx, y + 3 * dy), 230, "outside the corner at \(x), \(y)", file: file, line: line)
            }
            XCTAssertLessThan(green(100, 11), 60, "the edge", file: file, line: line)
            XCTAssertLessThan(green(24, 24), 60, "inside the corner", file: file, line: line)
        }
    }

    func testBackgroundPixels() throws {
        try assertRounded { Modifier.background(Color(0, 0, 0), in: .rect(corner: .containerConcentric)) }
    }

    func testClipPixels() throws {
        try assertRounded { Modifier.clip(.rect(corner: .containerConcentric)).background(Color(0, 0, 0)) }
    }

    func testBorderPixels() throws {
        try assertRounded { Modifier.border(30, Color(0, 0, 0), shape: .rect(corner: .containerConcentric)) }
    }

    func testGlassPixels() throws {
        // Only the corner is told apart: glass is see-through, whatever its tint.
        try runComposeUiTest(size: CGSize(width: 200, height: 200)) { t in
            let log = Log()
            try t.setContent {
                Box(Modifier.size(200).containerShape(.rect(cornerRadius: 40))) {
                    Box(Modifier.testTag("glass").padding(10).fillMaxSize()
                        .glassEffect(.regular, in: .rect(corner: .containerConcentric)).then(self.probe(log)))
                }
            }
            try self.draw(t)
            let node = try t.onNodeWithTag("glass").fetchSemanticsNode()
            let used = try XCTUnwrap(node.node.layoutNode).concentricUses.values.map(\.radii)
            XCTAssertEqual(used.count, 2, "the glass and the probe")
            XCTAssertTrue(used.allSatisfy { $0 == SIMD4(repeating: 30) }, "\(used)")
        }
    }
}
