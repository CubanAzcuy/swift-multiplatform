#if canImport(UIKit) && DEBUG   // @testable needs a testable (Debug) build
import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
@testable import SwiftMultiplatformMaterial3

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
            let g = Glass.regular.spec(rect: CGRect(x: 0, y: 0, width: 80, height: 40), shape: CircleShape, dark: false, contrast: 0)
            print("CORNER lens blur \(g.blur) refraction \(g.refraction) margin \(3 * g.blur + g.refraction * 1.2) shadow \(g.shadow) \(g.shadowRadius) \(g.shadowOffset)")
            view.renderer.countPasses()
            _ = try t.onRoot().captureToImage()
            XCTAssertEqual(view.lastGlassPasses, 1)
            bar.value = true
            view.renderer.countPasses()
            _ = try t.onRoot().captureToImage()
            XCTAssertEqual(view.lastGlassPasses, 2)
        }
    }
    /// The bounds of a lens leave out only what the shader doesn't draw: the same picture with bounds far too
    /// wide, but for the rounding of a colour (the copy of the backdrop starts at another pixel).
    @MainActor func testBoundsCutNothingOff() throws {
        defer { GlassDraw.testWideBounds = false }
        func picture(wide: Bool, page: Color, lens: Bool = true, _ change: @escaping (inout GlassSpec) -> Void) throws -> [UInt8] {
            GlassDraw.testWideBounds = wide
            var out: [UInt8] = []
            try runComposeUiTest(size: CGSize(width: 300, height: 260)) { t in
                try t.setContent {
                    Box(Modifier.fillMaxSize().background(page)) {
                        Column { for i in 0..<13 { key(i) { Box(Modifier.fillMaxWidth().height(20)) { Text("Row \(i) of the page underneath, in both") } } } }
                        Box(Modifier.offset(x: 90, y: 90).size(120, 60).drawBehind { s in
                            var g = Glass.regular.spec(rect: CGRect(origin: .zero, size: s.size), shape: RoundedCornerShape(24), dark: false, contrast: 0)
                            change(&g); if lens { s.drawGlass(g) }
                        }) {}
                    }
                }
                let i = try XCTUnwrap(t.onRoot().captureToImage().cgImage)
                out = [UInt8](repeating: 0, count: i.width * i.height * 4)
                let c = try XCTUnwrap(CGContext(data: &out, width: i.width, height: i.height, bitsPerComponent: 8, bytesPerRow: i.width * 4,
                                                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
                c.draw(i, in: CGRect(x: 0, y: 0, width: i.width, height: i.height))
            }
            return out
        }
        let looks: [(String, (inout GlassSpec) -> Void)] = [
            ("glassEffect", { _ in }), ("bar", { $0.barShadow() }), ("strong bar", { $0.barShadow(3.5) }), ("faint", { $0.shadow = 0.003 }),
            ("menu", { $0.shadow = 0.2; $0.shadowRadius = 11; $0.shadowOffset = 5 }), ("macOS 27", { $0.tone = 2; $0.shadow = 0.03; $0.shadowRadius = 12; $0.shadowOffset = 5 }),
            ("no shadow", { $0.shadow = 0 }), ("bends past the other side", { $0.refraction = 90; $0.dispersion = 0.3 }), ("lens", { $0.contentScale = 0.7; $0.dispersion = 0.2; $0.refraction = 20 }),
        ]
        for (name, change) in looks {
            for page in [Color(1, 1, 1), Color(0.9, 0.3, 0.1)] {
                let a = try picture(wide: false, page: page, change), b = try picture(wide: true, page: page, change)
                XCTAssertEqual(a.count, b.count)
                XCTAssertNotEqual(a, try picture(wide: false, page: page, lens: false, change), "\(name): no glass is drawn")
                let side = Int((Double(a.count / 4) / (300 * 260)).squareRoot().rounded())
                var within = 0, around = 0, far = 0
                for o in stride(from: 0, to: a.count, by: 4) where a[o] != b[o] || a[o + 1] != b[o + 1] || a[o + 2] != b[o + 2] {
                    let x = CGFloat(o / 4 % (300 * side)) / CGFloat(side), y = CGFloat(o / 4 / (300 * side)) / CGFloat(side)
                    let out = max(90 - x, x - 210, 90 - y, y - 150)
                    if out <= 0 { within += 1 } else if out <= 12 { around += 1 } else { far += 1 }
                }
                print("CORNER bounds \(name): differing pixels in the glass \(within), up to 12 pt around \(around), farther \(far)")
                XCTAssertLessThanOrEqual(zip(a, b).reduce(0) { max($0, abs(Int($1.0) - Int($1.1))) }, 1, name)
            }
        }
    }

    /// Lenses that share one backdrop texture: none overlap, each keeps room around it.
    func testCellsDontOverlap() {
        for seed in 0..<200 {
            var g = Seeded(state: UInt64(seed) &* 104729 &+ 3)
            let sizes = (0..<Int.random(in: 1...20, using: &g)).map { _ in (w: Int.random(in: 1...400, using: &g), h: Int.random(in: 1...300, using: &g)) }
            let p = MetalRenderer.pack(sizes)
            let cells = zip(p.at, sizes).map { CGRect(x: $0.x - 2, y: $0.y - 2, width: $1.w + 4, height: $1.h + 4) }
            for (i, c) in cells.enumerated() {
                XCTAssertTrue(CGRect(x: 0, y: 0, width: p.w, height: p.h).contains(c))
                for o in cells[..<i] { XCTAssertFalse(o.intersects(c)) }
            }
            XCTAssertLessThan(p.w * p.h, 4 * sizes.reduce(0) { $0 + ($1.w + 4) * ($1.h + 4) } + 400 * 304)
        }
    }

    /// A lens looks the same alone and next to others that share its texture, also at the screen's edge.
    @MainActor func testSharingChangesNothing() throws {
        let spots: [(x: CGFloat, y: CGFloat, w: CGFloat, h: CGFloat)] = [(-20, 10, 90, 44), (120, 20, 160, 90), (240, 150, 80, 60), (20, 180, 60, 60), (100, 260, 180, 50)]
        func picture(_ shown: [Int]) throws -> [UInt8] {
            var out: [UInt8] = []
            try runComposeUiTest(size: CGSize(width: 300, height: 320)) { t in
                try t.setContent {
                    Box(Modifier.fillMaxSize().background(Color(1, 1, 1))) {
                        Column { for i in 0..<16 { key(i) { Box(Modifier.fillMaxWidth().height(20).background(i % 2 == 0 ? Color(0.9, 0.3, 0.1) : Color(0.1, 0.4, 0.9))) { Text("Row \(i) of the page underneath") } } } }
                        for i in shown { key(i) { Box(Modifier.offset(x: spots[i].x, y: spots[i].y).size(spots[i].w, spots[i].h).glassEffect()) {} } }
                    }
                }
                let i = try XCTUnwrap(t.onRoot().captureToImage().cgImage)
                out = [UInt8](repeating: 0, count: i.width * i.height * 4)
                let c = try XCTUnwrap(CGContext(data: &out, width: i.width, height: i.height, bitsPerComponent: 8, bytesPerRow: i.width * 4,
                                                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
                c.draw(i, in: CGRect(x: 0, y: 0, width: i.width, height: i.height))
            }
            return out
        }
        let all = try picture(Array(spots.indices))
        XCTAssertNotEqual(all, try picture([]), "no glass is drawn")
        let side = Int((Double(all.count / 4) / (300 * 320)).squareRoot().rounded())
        for i in spots.indices {
            let alone = try picture([i]), r = CGRect(x: spots[i].x, y: spots[i].y, width: spots[i].w, height: spots[i].h).intersection(CGRect(x: 0, y: 0, width: 300, height: 320))
            var worst = 0
            for y in Int(r.minY) * side..<Int(r.maxY) * side { for x in Int(r.minX) * side..<Int(r.maxX) * side { for k in 0..<3 {
                let o = (y * 300 * side + x) * 4 + k; worst = max(worst, abs(Int(all[o]) - Int(alone[o])))
            } } }
            XCTAssertLessThanOrEqual(worst, 1, "lens \(i)")
        }
    }
    private struct Seeded: RandomNumberGenerator {
        var state: UInt64
        mutating func next() -> UInt64 { state ^= state << 13; state ^= state >> 7; state ^= state << 17; return state }
    }
}
#endif
