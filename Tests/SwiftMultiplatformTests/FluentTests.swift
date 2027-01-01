// The Fluent look's values and state logic.
#if os(Linux) || canImport(UIKit)
import XCTest
@testable import SwiftMultiplatform

private let contrast = FluentContrast(window: Color(0xFF000001), windowText: Color(0xFF000002), buttonFace: Color(0xFF000003), buttonText: Color(0xFF000004),
                                      highlight: Color(0xFF000005), highlightText: Color(0xFF000006), grayText: Color(0xFF000007), hotlight: Color(0xFF000008))

final class FluentTests: XCTestCase {
    func testStateOrder() {
        XCTAssertEqual(FluentControlState(enabled: false, hovered: true, pressed: true), .disabled)
        XCTAssertEqual(FluentControlState(enabled: true, hovered: true, pressed: true), .pressed)
        XCTAssertEqual(FluentControlState(enabled: true, hovered: true, pressed: false), .pointerOver)
        XCTAssertEqual(FluentControlState(enabled: true, hovered: false, pressed: false), .normal)
    }

    func testAccentShadeFollowsTheTheme() {
        let a = FluentAccent.windowsDefault
        XCTAssertEqual(FluentColors(dark: false).accentDefault, a.dark1)
        XCTAssertEqual(FluentColors(dark: true).accentDefault, a.light2)
        XCTAssertEqual(FluentColors(dark: false).accentSecondary, a.dark1.copy(alpha: 0.9))
        XCTAssertEqual(FluentColors(dark: false).textPrimary, Color(0xE4000000))
        XCTAssertEqual(FluentColors(dark: true).textPrimary, Color(0xFFFFFFFF))
    }

    func testButtonOutlineIsLitFromBelowInLightAndFromAboveInDark() {
        let light = FluentLook(dark: false).button(.standard, .normal), dark = FluentLook(dark: true).button(.standard, .normal)
        XCTAssertEqual(light.borderBottom, FluentColors(dark: false).controlStrokeSecondary)
        XCTAssertEqual(light.borderTop, FluentColors(dark: false).controlStrokeDefault)
        XCTAssertEqual(dark.borderTop, FluentColors(dark: true).controlStrokeSecondary)
        XCTAssertEqual(dark.borderBottom, FluentColors(dark: true).controlStrokeDefault)
        let pressed = FluentLook().button(.standard, .pressed)
        XCTAssertEqual(pressed.borderTop, pressed.borderBottom)
        XCTAssertEqual(pressed.ink, FluentColors(dark: false).textSecondary)
    }

    func testContrastThemeUsesOnlyTheUsersColours() {
        let look = FluentLook(contrast: contrast)
        XCTAssertEqual(look.colors.textPrimary, contrast.buttonText)
        XCTAssertEqual(look.colors.accentDefault, contrast.highlight)
        XCTAssertEqual(look.button(.standard, .pointerOver).fill, contrast.highlightText)
        XCTAssertEqual(look.button(.standard, .pointerOver).ink, contrast.highlight)
        XCTAssertEqual(look.button(.standard, .disabled).ink, contrast.grayText)
        XCTAssertEqual(look.toggle(on: true, .normal).fill, contrast.highlight)
        XCTAssertEqual(look.toggle(on: true, .normal).knob, contrast.highlightText)
        XCTAssertEqual(look.radio(selected: true, .normal).glyph, contrast.highlight)
        XCTAssertEqual(look.slider(.pressed).thumb, contrast.hotlight)
        XCTAssertEqual(look.textBox(.normal, focused: true).bottom, contrast.highlight)
    }

    func testCheckedAndUncheckedFills() {
        let look = FluentLook(), c = look.colors
        XCTAssertEqual(look.checkBox(on: true, .normal).fill, c.accentDefault)
        XCTAssertEqual(look.checkBox(on: false, .normal).stroke, c.controlStrongStrokeDefault)
        XCTAssertEqual(look.checkBox(on: false, .pressed).stroke, c.controlStrongStrokeDisabled)
        XCTAssertEqual(look.toggle(on: false, .normal).strokeWidth, 1)
        XCTAssertEqual(look.toggle(on: true, .normal).strokeWidth, 0)
    }

    func testTextBoxBottomLine() {
        let look = FluentLook(), c = look.colors
        XCTAssertEqual(look.textBox(.normal, focused: false).bottom, c.controlStrongStrokeDefault)
        XCTAssertEqual(look.textBox(.pointerOver, focused: true).bottom, c.accentDefault)
        XCTAssertEqual(look.textBox(.pointerOver, focused: true).bottomWidth, 2)
        XCTAssertEqual(look.textBox(.disabled, focused: true).bottomWidth, 1)
    }

    func testToggleKnob() {
        let off = fluentToggleKnob(on: false, .normal), on = fluentToggleKnob(on: true, .normal)
        XCTAssertEqual(off.minX, 4); XCTAssertEqual(off.width, 12)
        XCTAssertEqual(on.minX, 24)
        XCTAssertEqual(fluentToggleKnob(on: false, .pointerOver).width, 14)
        let held = fluentToggleKnob(on: false, .pressed), heldOn = fluentToggleKnob(on: true, .pressed)
        XCTAssertEqual(held.minX, 3); XCTAssertEqual(held.width, 17); XCTAssertEqual(held.height, 14)
        XCTAssertEqual(heldOn.maxX, 37)
    }

    func testRadioDot() {
        XCTAssertEqual(fluentRadioDot(selected: false, .normal), 0)
        XCTAssertEqual(fluentRadioDot(selected: false, .pressed), 10)
        XCTAssertEqual(fluentRadioDot(selected: true, .normal), 12)
        XCTAssertEqual(fluentRadioDot(selected: true, .pointerOver), 14)
        XCTAssertEqual(fluentRadioDot(selected: true, .pressed), 10)
    }

    func testSliderPointer() {
        // 118 wide leaves the thumb's centre a run of 100, from 9 to 109.
        XCTAssertEqual(fluentSliderValue(atX: 0, width: 118, in: 0...1, step: 0, rightToLeft: false), 0)
        XCTAssertEqual(fluentSliderValue(atX: 34, width: 118, in: 0...1, step: 0, rightToLeft: false), 0.25, accuracy: 1e-9)
        XCTAssertEqual(fluentSliderValue(atX: 34, width: 118, in: 0...1, step: 0, rightToLeft: true), 0.75, accuracy: 1e-9)
        XCTAssertEqual(fluentSliderValue(atX: 37, width: 118, in: 0...100, step: 10, rightToLeft: false), 30)
        XCTAssertEqual(fluentSliderValue(atX: 500, width: 118, in: 0...1, step: 0, rightToLeft: false), 1)
        XCTAssertEqual(fluentSliderValue(atX: 5, width: 0, in: 2...3, step: 0, rightToLeft: false), 2)
    }

    func testSliderKeys() {
        XCTAssertEqual(fluentSliderValue(50, after: .increase, in: 0...100, step: 0), 51)
        XCTAssertEqual(fluentSliderValue(50, after: .pageDown, in: 0...100, step: 0), 40)
        XCTAssertEqual(fluentSliderValue(50, after: .pageUp, in: 0...100, step: 25), 75)
        XCTAssertEqual(fluentSliderValue(100, after: .increase, in: 0...100, step: 0), 100)
        XCTAssertEqual(fluentSliderValue(50, after: .home, in: 10...100, step: 0), 10)
        XCTAssertEqual(fluentSliderValue(50, after: .end, in: 10...100, step: 0), 100)
    }

    func testProgressBarsCrossTheTrack() {
        let start = fluentProgressBars(at: 0, width: 100), end = fluentProgressBars(at: 2, width: 100)
        XCTAssertEqual(Double(start[0].width), 40, accuracy: 1e-6); XCTAssertEqual(Double(start[1].width), 60, accuracy: 1e-6)
        XCTAssertEqual(Double(start[0].x), -40, accuracy: 1e-4); XCTAssertEqual(Double(start[1].x), -90, accuracy: 1e-4)
        XCTAssertEqual(Double(end[0].x), 120, accuracy: 1e-4); XCTAssertEqual(Double(end[1].x), 99.6, accuracy: 1e-4)
    }

    func testRingGrowsThenShrinks() {
        XCTAssertEqual(fluentRingArc(at: 0).sweep, 0)
        XCTAssertEqual(fluentRingArc(at: 0.5).sweep, 180)
        XCTAssertEqual(fluentRingArc(at: 0.5).start, 360)
        XCTAssertEqual(fluentRingArc(at: 1).sweep, 0)
    }

    func testTypeRamp() {
        XCTAssertEqual(FluentTextStyle.body.size, 14)
        XCTAssertEqual(FluentTextStyle.body.lineHeight, 20)
        XCTAssertTrue(FluentTextStyle.title.semiBold)
        XCTAssertEqual(FluentTextStyle.caption.family, "Segoe UI Variable Small")
    }
}
#endif
