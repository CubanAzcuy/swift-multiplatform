import XCTest
import Metal
#if canImport(UIKit)
import UIKit
#else
import SwiftMultiplatformFoundation
#endif
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
@testable import SwiftMultiplatformRuntime

/// Drawing, text and platform findings of the second audit of 2026-12-25; the numbers are its own.
@MainActor
final class AuditFindings2DrawingTests: XCTestCase {
    /// 035-2
    func testTwoCustomActionsOfTheSameLabelAndFunctionAreEqual() {
        let action: () -> Bool = { true }
        XCTAssertEqual(CustomAccessibilityAction(label: "Open", action: action), CustomAccessibilityAction(label: "Open", action: action))
        XCTAssertNotEqual(CustomAccessibilityAction(label: "Open", action: action), CustomAccessibilityAction(label: "Close", action: action))
    }

    /// 035-10
    func testAnImagesRectIsMirroredRightToLeft() {
        let rect = imageContentsRect(src: CGSize(width: 10, height: 10), dst: CGSize(width: 40, height: 10), contentScale: .fit,
                                     alignment: .topStart, layoutDirection: .rtl)
        XCTAssertEqual(rect.minX, 0.75, accuracy: 0.001)
    }

    /// 026-22
    func testAnEmojiOfAOneLineTextKeepsItsColours() throws {
        let device = try XCTUnwrap(MTLCreateSystemDefaultDevice()), atlas = GlyphAtlas(device: device)
        let line = atlas.shapeLine(text: "a😀", role: .regular, sizePt: 17, scale: 2)
        XCTAssertEqual(line.colorGlyphs.count, 1)
        XCTAssertEqual(line.glyphs.count, 1)
    }

    /// The theme's styles name "sans-serif" on Android; a design asked for on top of it was drawn in those letters.
    func testADesignTakesTheFamilysPlace() {
        let named = TextStyle(fontSize: 14.sp, fontFamily: .SansSerif), own = TextStyle(fontSize: 14.sp, fontFamily: FontFamily(Font("Georgia")))
        for style in [named, own] {
            var asked = style
            asked.role = .mono
            XCTAssertNil(asked.fontFamily); XCTAssertEqual(asked.role.design, .monospaced)
            let copied = style.copy(design: .monospaced)
            XCTAssertNil(copied.fontFamily); XCTAssertEqual(copied.role.design, .monospaced)
        }
        var bold = own
        bold.role = .bold
        XCTAssertEqual(bold.fontFamily, own.fontFamily, "a weight leaves the family")
        XCTAssertEqual(named.copy(design: .monospaced, fontFamily: own.fontFamily).fontFamily, own.fontFamily)
    }
}
