#if DEBUG   // @testable needs a testable (Debug) build
import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
@testable import SwiftMultiplatformLab

/// "The bottom quarter turned black after tapping a color option, switching the bottom tab and coming back."
final class TintTabTests: XCTestCase {
    private func pixels(_ img: CGImage, _ w: Int = 164, _ h: Int = 236) -> [UInt8] {
        var px = [UInt8](repeating: 0, count: w * h * 4)
        let c = CGContext(data: &px, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpaceCreateDeviceRGB(),
                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        c.interpolationQuality = .none
        c.draw(img, in: CGRect(x: 0, y: 0, width: w, height: h))
        return px
    }

    private func run(_ size: CGSize, light: Bool, swatch: Int, scroll: CGFloat) throws {
        try runComposeUiTest(size: size) { t in
            let content = LabScreen.cupertino.content
            try t.setContent { content() }
            t.view?.overrideUserInterfaceStyle = light ? .light : .dark
            try t.waitForIdle()
            let name = "\(Int(size.width))-\(light ? "light" : "dark")-\(swatch)-\(Int(scroll))"
            func shot(_ s: String, all: Bool = false) throws -> [UInt8] {
                let img = try XCTUnwrap(t.view?.captureImage(redrawAll: all))
                if let dir = ProcessInfo.processInfo.environment["MC_SHOTS"] {
                    try? UIImage(cgImage: img).pngData()?.write(to: URL(fileURLWithPath: "\(dir)/tint-\(name)-\(s).png"))
                }
                return pixels(img)
            }
            func tab(_ n: String) throws {
                try t.onAllNodes(hasContentDescription(n).and(hasClickAction())).onFirst().performClick()
                try t.waitForIdle()
            }
            if scroll != 0 {
                let x = size.width / 2, y = size.height * 0.6
                try t.onRoot().performTouchInput { $0.swipe(start: CGPoint(x: x, y: y), end: CGPoint(x: x, y: y - scroll), durationMillis: 400) }
                try t.waitForIdle()
            }
            // The swatches are the clickable 26 pt circles left of the row's end.
            let row = try t.onAllNodesWithText("Accent Tint").onFirst().getBoundsInRoot()
            let all = try t.onAllNodes(hasClickAction()).fetchSemanticsNodes().map(\.boundsInRoot).filter { abs($0.width - 26) < 1 && abs($0.midY - row.midY) < 12 }.sorted { $0.minX < $1.minX }
            XCTAssertEqual(all.count, 5)
            let at = all[swatch]
            let untinted = try shot("rest")
            try t.onRoot().performTouchInput { $0.click(CGPoint(x: at.midX, y: at.midY)) }
            try t.waitForIdle()
            let before = try shot("0-tinted")
            XCTAssertNotEqual(before, untinted, "the click changed the tint")
            for other in ["Controls", "Present", "More"] {
                try tab(other)
                _ = try shot("1-\(other)")
                try tab("Settings")
                let live = try shot("2-back-\(other)")
                func off(_ a: [UInt8], _ b: [UInt8]) -> Int { var n = 0; for i in 0..<a.count where abs(Int(a[i]) - Int(b[i])) > 24 { n += 1 }; return n }
                XCTAssertLessThan(off(live, before), live.count / 200, "\(name): Settings looks different after \(other)")
                let fresh = try shot("3-fresh-\(other)", all: true)
                XCTAssertLessThan(off(live, fresh), live.count / 200, "\(name): stale layers after \(other)")
            }
        }
    }

    func testPadPortraitDark() throws { try run(CGSize(width: 820, height: 1180), light: false, swatch: 1, scroll: 0) }
    func testPadPortraitLight() throws { try run(CGSize(width: 820, height: 1180), light: true, swatch: 2, scroll: 0) }
    func testPadLandscapeDark() throws { try run(CGSize(width: 1180, height: 820), light: false, swatch: 3, scroll: 60) }
    func testPadLandscapeLight() throws { try run(CGSize(width: 1180, height: 820), light: true, swatch: 4, scroll: 60) }
    func testDetailPane() throws { try run(CGSize(width: 860, height: 820), light: true, swatch: 1, scroll: 30) }
}
#endif
