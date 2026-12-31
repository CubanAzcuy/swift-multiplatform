/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
// Modified for SwiftMultiplatform: the controls under a desktop's mouse, wheel and keys, through LinuxInput as the window sends them.
#if os(Linux)
import Glibc
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
import XCTest
@testable import SwiftMultiplatformLinuxStyles
@testable import SwiftMultiplatform

private final class Desk: WindowSystem {
    var focused = true
    func setCursor(_ icon: Int32) {}
    func textInput(_ on: Bool) {}
    func resetComposition() {}
    func textArea(_ caret: CGRect) {}
    func clipboard(primary: Bool) -> String? { nil }
    func setClipboard(_ text: String, primary: Bool) {}
    func dragPicture(_ image: Int32?) {}
    func moveDragPicture(x: Float, y: Float) {}
    func openUri(_ uri: String) -> Bool { true }
    func describe() -> AndroidWindow { AndroidWindow(width: 400, height: 600, density: 1, fontScale: 1) }
}

@MainActor
private struct Windowed {
    let host: HeadlessHost, desk: Desk, input: LinuxInput
    init(_ look: LinuxStyle, width: Int = 400, _ content: @escaping () -> Void) {
        // A desktop is in keyboard mode from its start, before anything is composed.
        InputModeManager.shared.set(.keyboard)
        host = HeadlessHost(width: Double(width), height: 600) { LinuxTheme(style: look, dark: false) { Box(Modifier.empty) { content() } } }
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
    /// The bounds of what a screen reader would name so, popups included.
    func node(_ name: String) -> CGRect? {
        var left = host.view.rootNode.semanticsNodes() + host.view.overlayNodes.flatMap { $0.semanticsNodes() }
        while let n = left.popLast() {
            if n.config.contentDescription == name || n.config.text.contains(name) { return n.boundsInRoot }
            left += n.children
        }
        return nil
    }
    func click(_ name: String, file: StaticString = #filePath, line: UInt = #line) {
        guard let r = node(name) else { return XCTFail("no \(name)", file: file, line: line) }
        click(Float(r.midX), Float(r.midY))
    }
    func press(_ code: Int32) { send(.key(down: true, code: code, meta: 0, unicode: 0), .key(down: false, code: code, meta: 0, unicode: 0)) }
}

/// Android's key codes, which the window sends.
private let right: Int32 = 22, down: Int32 = 20, enter: Int32 = 66, pageDown: Int32 = 93

@MainActor
final class InputTests: XCTestCase {
    override func setUp() async throws { await MainActor.run { LinuxDate.firstWeekday = 0 } }

    /// `Windowed` sets keyboard mode on the process's manager: the tests after these get touch mode back.
    override func tearDown() async throws { InputModeManager.shared.set(.touch) }

    func testSliderRightToLeft() {
        var picked = -1.0
        let w = Windowed(.breeze) { CompositionLocalProvider(LocalLayoutDirection.provides(.rtl)) { LinuxSlider(0.5, label: "volume") { picked = $0 } } }
        guard let r = w.node("volume") else { return XCTFail("no slider") }
        w.click(Float(r.minX + 10), Float(r.midY))
        XCTAssertGreaterThan(picked, 0.9, "the left end is the upper bound")
        w.host.close()
    }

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

    func testAWeekStartsWithTheSystemsDay() {
        LinuxDate.firstWeekday = 6
        var picked: [LinuxDate] = []
        let w = Windowed(.adwaita) { LinuxCalendar(LinuxDate(2026, 12, 23), today: LinuxDate(2026, 12, 23)) { picked.append($0) } }
        w.click(18, 86)
        XCTAssertEqual(picked.last, LinuxDate(2026, 11, 29), "December 2026 starts in the week of Sunday, 29 November")
        w.host.close()
        XCTAssertEqual(LinuxDate.systemFirstWeekday("C"), 6)
        // Only where the system has these languages.
        for (name, day) in [("en_US.UTF-8", 6), ("de_DE.UTF-8", 0), ("ar_EG.UTF-8", 5)] {
            guard let there = newlocale(1 << LC_TIME, name, nil) else { continue }
            freelocale(there)
            XCTAssertEqual(LinuxDate.systemFirstWeekday(name), day, name)
        }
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

    func testTheNextButtonIsInsideThePopupAndWorks() {
        for look in LinuxStyle.allCases {
            for width in [400, 1100] {
                let next = look == .breeze ? "Next" : "Next month", what = "\(look) \(width)"
                let w = Windowed(look, width: width) { LinuxDateField(LinuxDate(2026, 12, 23), label: "date", open: true, today: LinuxDate(2026, 12, 23)) { _ in } }
                guard let r = w.node(next), let first = w.node("Monday 2026-11-30"), let last = w.node("Sunday 2027-01-03") else { XCTFail("no calendar, \(what)"); w.host.close(); continue }
                XCTAssertGreaterThanOrEqual(r.width, 20, what)
                XCTAssertGreaterThanOrEqual(first.minX, 0, what)
                // A day is clickable inside its 2 of padding.
                XCTAssertLessThanOrEqual(r.maxX, last.maxX + 3, "not past the days, \(what)")
                XCTAssertLessThanOrEqual(r.maxX, CGFloat(width), what)
                w.click(next)
                XCTAssertNotNil(w.node("Friday 2027-01-01"), what)
                XCTAssertNotNil(w.node("Sunday 2027-02-07"), what)
                if look == .breeze {
                    w.click("Months")
                    w.click(next)
                    XCTAssertNotNil(w.node("2028"), "a year on, \(what)")
                    w.click("Years")
                    w.click(next)
                    XCTAssertNotNil(w.node("2030 - 2039"), "ten years on, \(what)")
                }
                w.host.close()
            }
        }
    }
}
#endif
