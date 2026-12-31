/*
 * Copyright 2026 The Android Open Source Project
 *
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *      http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 */
// Modified for SwiftMultiplatform: dragging a text field's handles from the end of its text, on Linux.
#if os(Linux)
import XCTest
import SwiftMultiplatformRuntime
@testable import SwiftMultiplatform

private typealias CGFloat = Double

/// The last overlays Swift asked Kotlin to show.
private final class Shown {
    var words: [Int32] = []
    /// The handle's place in pixels; 0 cursor, 1 start, 2 end.
    func handle(_ k: Int) -> (x: Double, y: Double)? {
        guard words.count > 12, words[1 + k * 4] != 0 else { return nil }
        return (Double(words[2 + k * 4]), Double(words[3 + k * 4]))
    }
}

final class HeadlessTextHandleTests: XCTestCase {
    private func field(_ state: TextFieldState, _ limits: TextFieldLineLimits = .SingleLine, width: Double = 200, height: Double = 40, density: Double = 1,
                       _ body: @MainActor (HeadlessHost, Shown) -> Void) {
        MainActor.assumeIsolated {
            let h = HeadlessHost(density: density) { Box(Modifier.empty) { BasicTextField(state: state, modifier: Modifier.empty.size(width, height), lineLimits: limits) } }
            let shown = Shown()
            h.view.showOverlays = { shown.words = $0 }
            body(h, shown)
            h.close()
        }
    }
    /// Takes handle `k` a little below its point, as a finger does, and moves it by `dx`, `dy` pixels.
    @MainActor private func drag(_ h: HeadlessHost, _ shown: Shown, _ k: Int, dx: Double, dy: Double = 0, file: StaticString = #filePath, line: UInt = #line) {
        guard let at = shown.handle(k) else { XCTFail("handle \(k) isn't shown", file: file, line: line); return }
        let x = at.x + 4, y = at.y + 12
        func send(_ action: Int32, _ t: Double) { h.view.handleTouch(Int32(k), action, xPx: Float(x + dx * t), yPx: Float(y + dy * t), slopPx: 8); h.frame() }
        send(0, 0)
        for i in 1...8 { send(2, Double(i) / 8) }
        send(1, 1); h.settle()
    }

    func testCursorHandleAtTheEndOfShortText() {
        let state = TextFieldState(initialText: "hello world")
        field(state) { h, shown in
            h.tap(180, 10)
            XCTAssertEqual(state.selection, TextRange(11))
            drag(h, shown, 0, dx: -40)
            XCTAssertEqual(state.selection, TextRange(7))
        }
    }
    func testCursorHandleAtTheEndOfTextThatFillsTheField() {
        for density in [1.0, 2.625, 2.75] {
            let state = TextFieldState(initialText: String(repeating: "abcde ", count: 8) + "end")
            field(state, width: 201, density: density) { h, shown in
                // Focus, bring the end into view, then tap there.
                h.tap(199, 10); h.advance(600)
                state.edit { $0.placeCursorAtEnd() }; h.settle()
                h.tap(199, 10); h.advance(600)
                let n = state.text.utf16.count
                XCTAssertEqual(state.selection, TextRange(n), "density \(density)")
                drag(h, shown, 0, dx: -40 * density)
                XCTAssertLessThan(state.selection.start, n - 2, "density \(density)")
            }
        }
    }
    func testCursorHandleAtTheEndOfTheLastLine() {
        let state = TextFieldState(initialText: "first line\nlast")
        field(state, .MultiLine(), height: 80) { h, shown in
            h.tap(180, 30)
            XCTAssertEqual(state.selection, TextRange(15))
            drag(h, shown, 0, dx: -24)
            XCTAssertEqual(state.selection, TextRange(13))
        }
    }
    func testEndHandleAtTheEndAfterSelectAll() {
        for (text, density) in [("hello world", 1.0), (String(repeating: "abcde ", count: 8) + "end", 1.0), (String(repeating: "abcde ", count: 8) + "end", 2.75)] {
            let state = TextFieldState(initialText: text)
            field(state, width: 201, density: density) { h, shown in
                h.tap(199, 10)
                h.view.menu(TextMenuItem.selectAll.rawValue); h.settle()
                let n = state.text.utf16.count
                XCTAssertEqual(state.selection, TextRange(0, n))
                drag(h, shown, 2, dx: -48 * density)
                XCTAssertEqual(state.selection.start, 0, "\(text) \(density)")
                XCTAssertLessThan(state.selection.end, n - 2, "\(text) \(density)")
            }
        }
    }
    /// Fields at odd places and densities: the end of the text is the edge of the field, and both handles must be there.
    func testHandlesShowAtTheEdgeWherePositionsAreNotWholePoints() {
        MainActor.assumeIsolated {
            var missing: [String] = []
            for density in [1.5, 2.625, 2.75, 3.5] {
                for pad in 0..<24 {
                    let state = TextFieldState(initialText: String(repeating: "abcde ", count: 8) + "end")
                    let h = HeadlessHost(density: density) {
                        Box(Modifier.empty) { BasicTextField(state: state, modifier: Modifier.empty.padding(start: Double(pad) * 0.7, top: Double(pad) * 0.3, end: 0, bottom: 0).size(201.3, 40.7), lineLimits: .SingleLine) }
                    }
                    let shown = Shown()
                    h.view.showOverlays = { shown.words = $0 }
                    let y = Double(pad) * 0.3 + 10
                    h.tap(190, y); h.advance(600)
                    state.edit { $0.placeCursorAtEnd() }; h.settle()
                    h.tap(Double(pad) * 0.7 + 200, y); h.advance(600)
                    XCTAssertEqual(state.selection, TextRange(state.text.utf16.count), "the tap puts the cursor at the end, \(density) \(pad)")
                    if shown.handle(0) == nil { missing.append("cursor \(density) \(pad)") }
                    // From a cursor at the start, so that the field follows the end.
                    state.edit { $0.selection = TextRange(0) }; h.settle()
                    h.view.menu(TextMenuItem.selectAll.rawValue); h.settle()
                    if shown.handle(2) == nil { missing.append("end \(density) \(pad)") }
                    h.close()
                }
            }
            XCTAssertEqual(missing, [])
        }
    }
    /// A finger held in the empty space after the text and moved back over it takes the cursor along, as in Android's own fields (Compose
    /// selects words); held on a word it selects.
    func testHoldingAfterTheTextAndOnIt() {
        let state = TextFieldState(initialText: "alpha beta")
        field(state) { h, _ in
            h.tap(20, 10); h.advance(600)
            h.touch(.down, 150, 10); h.advance(800)
            XCTAssertEqual(state.selection, TextRange(10), "held after the text")
            for x in stride(from: 140.0, through: 20, by: -10) { h.touch(.move, x, 10); h.frame() }
            h.touch(.up, 20, 10); h.settle()
            XCTAssertEqual(state.selection, TextRange(3), "and moved into the first word")
            h.advance(600)
            h.touch(.down, 52, 10); h.advance(800)
            XCTAssertEqual(state.selection, TextRange(6, 10), "held on the second word")
            for x in stride(from: 45.0, through: 20, by: -5) { h.touch(.move, x, 10); h.frame() }
            h.touch(.up, 20, 10); h.settle()
            XCTAssertEqual(state.selection.min, 0); XCTAssertEqual(state.selection.max, 10)
        }
    }
    /// Hebrew reads from the right: the start handle is right of the end handle, and dragging it left takes letters away from the start.
    func testHandlesOfTextReadFromTheRight() {
        let state = TextFieldState(initialText: "שלום עולם טוב")
        field(state) { h, shown in
            h.tap(100, 10)
            h.view.menu(TextMenuItem.selectAll.rawValue); h.settle()
            let n = state.text.utf16.count
            XCTAssertEqual(state.selection, TextRange(0, n))
            guard let start = shown.handle(1), let end = shown.handle(2) else { XCTFail("both handles are shown"); return }
            XCTAssertGreaterThan(start.x, end.x + 40)
            drag(h, shown, 1, dx: -24)
            XCTAssertGreaterThan(state.selection.min, 0); XCTAssertEqual(state.selection.max, n)
        }
    }
}
#endif
