#if DEBUG   // @testable needs a testable (Debug) build
import XCTest
@testable import MetalCompose

final class GlassPassTests: XCTestCase {
    /// Random pages: whatever overlaps keeps its order, and a lens reads exactly what was drawn before it.
    func testOrderIsKept() {
        for seed in 0..<400 {
            var g = Seeded(state: UInt64(seed) &* 7919 &+ 1)
            func rect(_ most: Int) -> CGRect {
                CGRect(x: .random(in: 0..<300, using: &g), y: .random(in: 0..<300, using: &g),
                       width: .random(in: 1...most, using: &g), height: .random(in: 1...most, using: &g))
            }
            let items: [GlassPasses.Item] = (0..<(seed == 0 ? 1300 : 60)).map { _ in
                let box = rect(90)
                return .init(box: box, reads: Int.random(in: 0..<4, using: &g) == 0 ? box.insetBy(dx: -12, dy: -12) : nil)
            }
            let level = GlassPasses.assign(items)
            for j in items.indices {
                if items[j].reads != nil { XCTAssertGreaterThan(level[j], 0) }
                for i in 0..<j {
                    if items[i].box.intersects(items[j].box) { XCTAssertLessThanOrEqual(level[i], level[j], "\(seed): \(i) is under \(j)") }
                    if let r = items[j].reads, items[i].box.intersects(r) { XCTAssertLessThan(level[i], level[j], "\(seed): \(j) reads \(i)") }
                    if let r = items[i].reads, items[j].box.intersects(r) { XCTAssertLessThanOrEqual(level[i], level[j], "\(seed): \(i) must not see \(j)") }
                }
            }
        }
    }

    /// Cards with glass and a label on each need one stop, a bar over them one more.
    @MainActor func testCardsShareOnePass() throws {
        try runComposeUiTest(size: CGSize(width: 300, height: 600)) { t in
            let bar = mutableStateOf(false)
            try t.setContent {
                Box(Modifier.fillMaxSize().background(Color(1, 1, 1))) {
                    Column(spacing: 20) {
                        for i in 0..<5 {
                            key(i) {
                                Box(Modifier.fillMaxWidth().height(100).background(Color(0.2, 0.5, 0.9)), contentAlignment: .center) {
                                    Box(Modifier.size(80, 40).glassEffect(), contentAlignment: .center) { Text("Glass \(i)") }
                                }
                            }
                        }
                    }
                    if bar.value { Box(Modifier.fillMaxWidth().height(200).glassEffect(in: .rect(cornerRadius: 0))) {} }
                }
            }
            _ = try t.onRoot().captureToImage()
            let view = try XCTUnwrap(t.view)
            view.renderer.countPasses()
            _ = try t.onRoot().captureToImage()
            XCTAssertEqual(view.lastGlassPasses, 1)
            bar.value = true
            view.renderer.countPasses()
            _ = try t.onRoot().captureToImage()
            XCTAssertEqual(view.lastGlassPasses, 2)
        }
    }
    private struct Seeded: RandomNumberGenerator {
        var state: UInt64
        mutating func next() -> UInt64 { state ^= state << 13; state ^= state >> 7; state ^= state << 17; return state }
    }
}
#endif
