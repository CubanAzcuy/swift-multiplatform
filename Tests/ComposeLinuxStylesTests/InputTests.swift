/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
// Modified for MetalCompose: the controls under a desktop's mouse, wheel and keys, through LinuxInput as the window sends them.
#if os(Linux)
import ComposeFoundation
import MetalComposeRuntime
import XCTest
@testable import ComposeLinuxStyles
@testable import MetalCompose

private final class Desk: WindowSystem {
    var focused = true
    func setCursor(_ icon: Int32) {}
    func textInput(_ on: Bool) {}
    func textArea(_ caret: CGRect) {}
    func clipboard(primary: Bool) -> String? { nil }
    func setClipboard(_ text: String, primary: Bool) {}
    func openUri(_ uri: String) {}
    func describe() -> AndroidWindow { AndroidWindow(width: 400, height: 500, density: 1, fontScale: 1) }
}

@MainActor
private struct Windowed {
    let host: HeadlessHost, desk: Desk, input: LinuxInput
    init(_ look: LinuxStyle, _ content: @escaping () -> Void) {
        host = HeadlessHost(width: 400, height: 500) { LinuxTheme(style: look, dark: false) { content() } }
        desk = Desk()
        input = LinuxInput(view: host.view, system: desk)
        settle()
    }
    func settle() { host.advance(100); host.settle() }
    func send(_ events: WindowEvent...) { for e in events { input.handle(e); host.frame() }; settle() }
    func click(_ x: Float, _ y: Float) {
        send(.move(x: x, y: y, buttons: 0, meta: 0, time: host.now), .button(down: true, x: x, y: y, buttons: 1, meta: 0, time: host.now),
             .button(down: false, x: x, y: y, buttons: 0, meta: 0, time: host.now + 60))
    }
    func wheel(_ notches: CGFloat, _ x: Float, _ y: Float) { send(.wheel(x: x, y: y, notchesX: 0, notchesY: notches, meta: 0)) }
    func press(_ code: Int32) { send(.key(down: true, code: code, meta: 0, unicode: 0), .key(down: false, code: code, meta: 0, unicode: 0)) }
}

/// Android's key codes, which the window sends.
private let right: Int32 = 22, down: Int32 = 20, enter: Int32 = 66, pageDown: Int32 = 93

@MainActor
final class InputTests: XCTestCase {
    func testMouseClicksASwitch() {
        var on = false
        let w = Windowed(.breeze) { LinuxSwitch(on) { on = $0 } }
        w.click(18, 9)
        XCTAssertTrue(on)
        w.host.close()
    }

    func testWheelAndArrowsOverANumberField() {
        let value = mutableStateOf(5)
        let w = Windowed(.breeze) { LinuxNumberField(value.value, in: 0...6, label: "copies") { value.value = $0 } }
        w.wheel(-1, 20, 15)
        XCTAssertEqual(value.value, 6, "a notch away from the user adds one")
        w.wheel(-1, 20, 15)
        XCTAssertEqual(value.value, 6, "not past the end")
        w.wheel(1, 20, 15); w.wheel(1, 20, 15)
        XCTAssertEqual(value.value, 4)
        w.click(20, 15)
        w.press(down)
        XCTAssertEqual(value.value, 3)
        w.host.close()
    }

    func testArrowsAndEnterInTheCalendar() {
        var picked: [LinuxDate] = []
        let w = Windowed(.adwaita) { LinuxCalendar(LinuxDate(2026, 12, 23), today: LinuxDate(2026, 12, 23), focusSelected: true) { picked.append($0) } }
        w.press(right)
        w.press(enter)
        XCTAssertEqual(picked.last, LinuxDate(2026, 12, 24))
        w.press(down)
        w.press(enter)
        XCTAssertEqual(picked.last, LinuxDate(2026, 12, 31))
        w.host.close()
    }

    func testWheelAndPageDownChangeTheMonth() {
        var picked: [LinuxDate] = []
        let w = Windowed(.adwaita) { LinuxCalendar(LinuxDate(2026, 12, 23), today: LinuxDate(2026, 12, 23), focusSelected: true) { picked.append($0) } }
        // The first cell, under the head (34), a gap (6), the weekdays (22) and a gap.
        w.wheel(1, 100, 150)
        w.click(18, 86)
        XCTAssertEqual(picked.last, LinuxDate(2026, 12, 28), "January 2027 starts in the week of 28 December")
        w.press(pageDown)
        w.click(18, 86)
        XCTAssertEqual(picked.last, LinuxDate(2027, 2, 1))
        w.host.close()
    }
}
#endif
