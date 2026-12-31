@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
import UIKit
import XCTest

/// What the system's accessibility settings change, against values read from SwiftUI and UIKit on iPadOS 26.5.
final class AccessibilitySettingsTests: XCTestCase {
    private func hex(_ c: Color) -> String { [c.red, c.green, c.blue].map { String(format: "%02x", Int(($0 * 255).rounded())) }.joined() }

    /// Increase Contrast strengthens the tint a step in a stack's slider, two in a list, three in a list's slider, four in a list in a navigation stack.
    @MainActor func testTintSteps() throws {
        #if !targetEnvironment(macCatalyst)
        var ran = false
        try runComposeUiTest(size: CGSize(width: 100, height: 100)) { t in try t.setContent {      // the steps read the platform, which only a composition knows
        ran = true
        for (dark, steps) in [(false, ["1e6ef4", "1858c3", "13469c", "0f387d"]), (true, ["5cb8ff", "85caff", "a3d7ff", "bae1ff"])] {
            var s = ColorScheme.resolve(UITraitCollection(userInterfaceStyle: dark ? .dark : .light), elevated: false, highContrast: true)
            for i in 0..<4 {
                XCTAssertEqual(self.hex(s.tint), steps[i], "step \(i), dark \(dark)")
                s = s.deeper
            }
            // A slider or progress bar takes one more step than what it stands in.
            s = ColorScheme.resolve(UITraitCollection(userInterfaceStyle: dark ? .dark : .light), elevated: false, highContrast: true)
            XCTAssertEqual(self.hex(s.controlTint(s.tint)), steps[1])
            XCTAssertEqual(self.hex(s.insideContainer.controlTint(s.insideContainer.tint)), steps[2])
        }
        } }
        XCTAssertTrue(ran)
        #else
        throw XCTSkip("the Mac has its own tints")
        #endif
    }

    /// Bold Text is one step of UIKit's: regular becomes semibold, not bold.
    func testBoldText() throws {
        #if targetEnvironment(macCatalyst)
        throw XCTSkip("the Mac's headline is bold already, and it has no bold text setting for apps")
        #endif
        let bold = UITraitCollection(legibilityWeight: .bold)
        for style in [UIFont.TextStyle.body, .headline, .caption1, .largeTitle] {
            let traits = UITraitCollection(traitsFrom: [bold, UITraitCollection(preferredContentSizeCategory: .large)])
            let native = UIFont.preferredFont(forTextStyle: style, compatibleWith: traits)
            let plain = UIFont.preferredFont(forTextStyle: style, compatibleWith: UITraitCollection(preferredContentSizeCategory: .large))
            let weight: FontWeight = style == .headline ? .semiBold : .normal
            BoldText.use(bold); defer { BoldText.use(UITraitCollection(legibilityWeight: .regular)) }
            let ours = systemUIFont(size: plain.pointSize, weight: BoldText.weight(weight, .default), italic: false, design: .default)
            func width(_ f: UIFont) -> CGFloat { ("Toggle Hamburg" as NSString).size(withAttributes: [.font: f]).width }
            XCTAssertEqual(width(ours), width(native), accuracy: 0.05, style.rawValue)
        }
    }

    func testBarTextSize() {
        let want: [(UIContentSizeCategory, CGFloat)] = [(.extraSmall, 17), (.small, 17), (.large, 17), (.extraLarge, 19), (.extraExtraLarge, 21), (.accessibilityExtraExtraExtraLarge, 21)]
        for (c, size) in want { XCTAssertEqual(BarText.size(c), size, c.rawValue) }
    }

    /// The same glass as it comes out on the screen: the middle of a capsule, against the numbers the next test holds to the system's.
    @MainActor func testNearlySolidGlassAsDrawn() throws {
        func drawn(_ dark: Bool, _ contrast: Bool, _ ground: Color) throws -> [Int] {
            var px = [UInt8](repeating: 0, count: 4)
            try runComposeUiTest(size: CGSize(width: 200, height: 100)) { t in
                var g = LiquidGlass.covered(Glass.regular.spec(rect: CGRect(x: 20, y: 20, width: 160, height: 60), shape: .capsule, dark: dark, contrast: 1), contrast: contrast)
                g.adaptsToSetting = false
                try t.setContent { Box(Modifier.size(200, 100).background(ground).testTag("box")) { Box(Modifier.size(200, 100).drawBehind { $0.recorder.addGlass(g) }) {} } }
                try t.waitForIdle()
                let img = try t.onNodeWithTag("box").captureToImage().cgImage!
                let c = CGContext(data: &px, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
                c.draw(img.cropping(to: CGRect(x: img.width / 2, y: img.height / 2, width: 1, height: 1))!, in: CGRect(x: 0, y: 0, width: 1, height: 1))
            }
            return px[0..<3].map { Int($0) }
        }
        for (dark, contrast, ground, want) in [(false, true, Color.white, [249, 249, 249]), (false, true, Color.black, [231, 232, 235]), (true, true, Color(red: 128, green: 128, blue: 128), [22, 22, 22]),
                                               (false, false, .black, [242, 242, 242]), (true, false, .black, [20, 20, 20]), (false, true, Color(red: 255, green: 140, blue: 26), [255, 241, 223])] {
            let got = try drawn(dark, contrast, ground)
            for (a, e) in zip(got, want) { XCTAssertEqual(a, e, accuracy: 8, "dark \(dark), contrast \(contrast): \(got) for \(want)") }
        }
    }

    /// Glass over white, gray, black and orange under Increase Contrast and Reduce Transparency.
    func testNearlySolidGlass() {
        typealias RGB = (Float, Float, Float)
        let grounds: [RGB] = [(255, 255, 255), (128, 128, 128), (0, 0, 0), (255, 140, 26)]
        func over(_ g: GlassSpec, _ b: RGB) -> [Float] {
            let l = 0.2126 * b.0 + 0.7152 * b.1 + 0.0722 * b.2
            return [(b.0, g.tint.red), (b.1, g.tint.green), (b.2, g.tint.blue)].map { min(255, max(0, (l + ($0 - l) * g.saturation) * (1 - g.tint.alpha) + $1 * g.tint.alpha * 255)) }
        }
        func check(_ glass: Glass, dark: Bool, contrast: Bool, side: CGFloat = 60, _ want: [RGB?], line: UInt = #line) {
            let g = LiquidGlass.covered(glass.spec(rect: CGRect(x: 0, y: 0, width: 160, height: side), shape: .capsule, dark: dark, contrast: 1), contrast: contrast)
            for (b, w) in zip(grounds, want) {
                guard let w else { continue }
                for (a, e) in zip(over(g, b), [w.0, w.1, w.2]) { XCTAssertEqual(a, e, accuracy: 7, "\(b)", line: line) }
            }
        }
        check(.regular, dark: false, contrast: true, [(249, 249, 249), (242, 242, 242), (231, 232, 235), (255, 241, 223)])
        check(.regular, dark: true, contrast: true, [nil, (22, 22, 22), (20, 20, 20), (50, 18, 0)])
        check(.regular, dark: true, contrast: true, side: 160, [(62, 65, 67), (37, 41, 44), (12, 16, 19), nil])
        check(.regular, dark: false, contrast: false, [(242, 242, 242), (242, 242, 242), (242, 242, 242), (255, 240, 220)])
        check(.regular, dark: true, contrast: false, [(20, 20, 20), (20, 20, 20), (20, 20, 20), (47, 15, 0)])
        check(.clear, dark: false, contrast: true, [(198, 198, 198), (109, 109, 109), (19, 19, 19), (205, 116, 27)])
        check(.clear, dark: false, contrast: false, [(195, 195, 195), (131, 131, 131), (66, 66, 66), (197, 136, 76)])
        check(.clear, dark: true, contrast: false, [(126, 126, 126), (69, 69, 69), (11, 11, 11), (122, 75, 28)])
    }
}
