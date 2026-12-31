import XCTest
import SwiftMultiplatformRuntime
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
@testable import SwiftMultiplatformGlass

/// Haze on Apple: an element's own content blurred, masks, and gradients that aren't vertical.
@MainActor
final class HazeAppleTests: XCTestCase {
    /// The pixels of what stands in a square of 100 points, by place in points.
    private func picture(_ content: @escaping () -> Void) throws -> (_ x: Int, _ y: Int) -> SIMD3<Int> {
        var px: [UInt8] = [], width = 0, scale = 1
        try runComposeUiTest { t in
            try t.setContent { Box(Modifier.size(100).background(.black).testTag("box")) { content() } }
            try t.waitForIdle()
            let img = try t.onNodeWithTag("box").captureToImage().cgImage!
            width = img.width; scale = img.width / 100
            px = [UInt8](repeating: 0, count: width * img.height * 4)
            CGContext(data: &px, width: width, height: img.height, bitsPerComponent: 8, bytesPerRow: width * 4,
                      space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
                .draw(img, in: CGRect(x: 0, y: 0, width: width, height: img.height))
        }
        return { x, y in
            let i = (y * scale * width + x * scale) * 4
            return SIMD3(Int(px[i]), Int(px[i + 1]), Int(px[i + 2]))
        }
    }
    /// White on the left, black on the right.
    private func Halves(_ modifier: Modifier) {
        Row(modifier.size(100)) { Box(Modifier.size(50, 100).background(.white)) {}; Box(Modifier.size(50, 100).background(.black)) {} }
    }
    private func style(_ radius: CGFloat, _ more: @escaping (HazeBlurStyleScope) -> Void = { _ in }) -> HazeBlurStyle {
        HazeBlurStyle { $0.blurRadius(radius); $0.noiseFactor(0); more($0) }
    }

    func testOwnContentIsBlurred() throws {
        let sharp = try picture { self.Halves(Modifier.hazeBlur(.content, style: self.style(0))) }
        XCTAssertEqual(sharp(46, 50).x, 255); XCTAssertEqual(sharp(54, 50).x, 0)
        let soft = try picture { self.Halves(Modifier.hazeBlur(.content, style: self.style(12))) }
        XCTAssertGreaterThan(soft(5, 50).x, 240); XCTAssertLessThan(soft(95, 50).x, 15)
        XCTAssertLessThan(soft(46, 50).x, 230); XCTAssertGreaterThan(soft(54, 50).x, 25)
        let tinted = try picture { self.Halves(Modifier.hazeBlur(.content, style: self.style(12) { $0.colorEffects([.tint(Color(1, 0, 0, 0.5))]) })) }
        XCTAssertGreaterThan(tinted(95, 50).x, 110); XCTAssertLessThan(tinted(95, 50).y, 15)
    }

    func testOwnContentBlurThatGrowsAndAMask() throws {
        // Sharp at the top, blurred at the bottom.
        let grows = try picture { self.Halves(Modifier.hazeBlur(.content, style: self.style(12) { $0.progressive(.verticalGradient(easing: LinearEasing)) })) }
        XCTAssertLessThan(grows(56, 2).x, 25); XCTAssertGreaterThan(grows(56, 95).x, grows(56, 2).x + 20)
        let masked = try picture { self.Halves(Modifier.hazeBlur(.content, style: self.style(4) { $0.mask(.verticalGradient([.black, .clear])) })) }
        XCTAssertGreaterThan(masked(10, 4).x, 220); XCTAssertLessThan(masked(10, 96).x, 35, "the black page behind it")
    }

    /// A red veil over the page: as strong as the mask or the gradient says.
    private func veil(_ more: @escaping (HazeBlurStyleScope) -> Void) throws -> (Int, Int) -> SIMD3<Int> {
        try picture {
            let state = rememberHazeState()
            Box(Modifier.size(100).hazeSource(state).background(.white)) {}
            Box(Modifier.size(100).hazeBlur(state, style: self.style(4) { $0.colorEffects([.tint(Color(1, 0, 0, 1))]); more($0) })) {}
        }
    }
    func testMasksAndGradientsOverAPage() throws {
        let whole = try veil { _ in }
        XCTAssertLessThan(whole(5, 5).y, 20); XCTAssertLessThan(whole(95, 95).y, 20)
        let across = try veil { $0.mask(.horizontalGradient([.black, .clear])) }
        XCTAssertLessThan(across(3, 50).y, 40); XCTAssertGreaterThan(across(97, 50).y, 215); XCTAssertEqual(across(50, 5).y, across(50, 95).y, accuracy: 3)
        XCTAssertEqual(across(50, 50).y, 128, accuracy: 30)
        let round = try veil { $0.progressive(.radialGradient(easing: LinearEasing)) }
        XCTAssertLessThan(round(50, 50).y, 40); XCTAssertGreaterThan(round(3, 3).y, 235); XCTAssertGreaterThan(round(97, 50).y, 215)
        let down = try veil { $0.progressive(.verticalGradient()) }
        XCTAssertGreaterThan(down(50, 3).y, 215); XCTAssertLessThan(down(50, 97).y, 40)
        let half = try veil { $0.progressive(.verticalGradient(easing: LinearEasing, startY: 50)) }
        XCTAssertGreaterThan(half(50, 45).y, 235, "starts in the middle"); XCTAssertLessThan(half(50, 97).y, 40)
        let both = try veil { $0.mask(.horizontalGradient([.black, .clear])); $0.progressive(.horizontalGradient(easing: LinearEasing)) }
        XCTAssertGreaterThan(both(3, 50).y, 215); XCTAssertGreaterThan(both(97, 50).y, 215); XCTAssertLessThan(both(50, 50).y, 215)
    }
}
