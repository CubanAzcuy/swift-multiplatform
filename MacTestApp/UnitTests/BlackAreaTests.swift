#if DEBUG   // @testable needs a testable (Debug) build
import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
@testable import SwiftMultiplatformLab

/// A user saw the lower part of the iPad's screen turn black. Drives the real screens at iPad size in light mode with
/// random scrolls and taps and looks for a black band after each step. `MC_SEED` repeats a run.
final class BlackAreaTests: XCTestCase {
    func testBars() throws { try drive(.bars) }
    func testCupertino() throws { try drive(.cupertino) }
    func testCompare() throws { try drive(.compare) }
    func testGlass() throws { try drive(.glass) }
    func testBasics() throws { try drive(.basics) }

    private struct RNG: RandomNumberGenerator {
        var s: UInt64
        mutating func next() -> UInt64 { s &+= 0x9E3779B97F4A7C15; var z = s; z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9; z = (z ^ (z >> 27)) &* 0x94D049BB133111EB; return z ^ (z >> 31) }
    }

    private func drive(_ screen: LabScreen, steps: Int = 24) throws {
        let seed = ProcessInfo.processInfo.environment["MC_SEED"].flatMap(UInt64.init) ?? 7
        var g = RNG(s: seed)
        let size = CGSize(width: 820, height: 1180)
        try runComposeUiTest(size: size) { t in
            let content = screen.content
            try t.setContent { content() }
            t.view?.overrideUserInterfaceStyle = .light
            try t.waitForIdle()
            var log: [String] = []
            for step in 0..<steps {
                let p = CGPoint(x: .random(in: 40..<780, using: &g), y: .random(in: 80..<1160, using: &g))
                if Int.random(in: 0..<3, using: &g) == 0 {
                    log.append("tap \(Int(p.x)),\(Int(p.y))")
                    try t.onRoot().performTouchInput { $0.click(p) }
                } else {
                    let dy = CGFloat.random(in: -700..<700, using: &g), end = CGPoint(x: p.x, y: min(1170, max(10, p.y + dy)))
                    log.append("swipe \(Int(p.x)),\(Int(p.y)) > \(Int(end.y))")
                    try t.onRoot().performTouchInput { $0.swipe(start: p, end: end, durationMillis: 120) }
                }
                // As the next frame on screen would draw it: a full redraw would hide a stale layer.
                try t.waitForIdle()
                guard let img = t.view?.captureImage(redrawAll: false) else { return XCTFail("no pixels") }
                if let band = blackBand(img) {
                    add(XCTAttachment(image: UIImage(cgImage: img)))
                    XCTFail("\(screen) step \(step): black from \(band) (seed \(seed)): \(log.suffix(6))")
                    return
                }
            }
        }
    }

    /// The first run of rows, at least 8 % of the height, that are black over 40 % of their width.
    private func blackBand(_ img: CGImage) -> ClosedRange<Int>? {
        let w = 164, h = 236
        var px = [UInt8](repeating: 0, count: w * h * 4)
        let c = CGContext(data: &px, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpaceCreateDeviceRGB(),
                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        c.interpolationQuality = .none
        c.draw(img, in: CGRect(x: 0, y: 0, width: w, height: h))
        var run = 0
        for y in 0..<h {
            let n = (0..<w).filter { x in let i = (y * w + x) * 4; return max(px[i], px[i + 1], px[i + 2]) < 10 }.count
            run = n > w * 2 / 5 ? run + 1 : 0
            if run >= h * 8 / 100 { return (y - run + 1) * 5 ... y * 5 }
        }
        return nil
    }
}
#endif
