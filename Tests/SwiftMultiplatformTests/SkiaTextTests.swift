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
// Modified for SwiftMultiplatform: the answers of the Skia text, where the headless tests use a made-up font.
#if os(Linux) && canImport(SwiftMultiplatformSkia)
import XCTest
import SwiftMultiplatformSkia
@testable import SwiftMultiplatform
import SwiftMultiplatformMaterial3

@MainActor
final class SkiaTextTests: XCTestCase {
    private func measured(_ s: String, width: Int32 = -1, maxLines: Int32 = Int32.max, ellipsis: Bool = false) -> MeasuredText {
        SkiaPlayer.connect()
        return measureText(s, 32, 400, false, width, maxLines, ellipsis, 0, [], ParagraphLook(TextStyle(), minWidth: 0, 1))
    }
    func testLinesCountUTF16UnitsAndKeepTheirNewline() {
        let m = measured("é😀 ab\nשלום\n")
        XCTAssertEqual(m.lines.map(\.start), [0, 7, 12])
        XCTAssertEqual(m.lines.map(\.end), [7, 12, 12])
        XCTAssertEqual(measured("").lines.count, 1)
        // Every line is as high as the next: whole pixels of the ascent and descent of the font the system gives (Roboto,
        // or Noto Sans where there is no Roboto), read from the font itself.
        let line = sc_font_line_height(32)
        XCTAssertGreaterThan(line, 32)
        XCTAssertEqual(measured("a\nb").lines.map(\.bottom), [line, 2 * line])
    }
    func testCaretOffsetsAndTrailingSpace() {
        let m = measured("Hello world ")
        let x = (0...12).map { queryText(m.id, .horizontal, Int32($0), 0) }
        XCTAssertEqual(x[0], 0)
        XCTAssertEqual(x, x.sorted())
        XCTAssertGreaterThan(x[12], x[11])
        XCTAssertGreaterThanOrEqual(m.width, x[12])
        for i in 0...12 { XCTAssertEqual(queryText(m.id, .offsetAt, 0, x[i]), Float(i), "offset \(i)") }
        XCTAssertEqual(queryText(m.id, .wordStart, 8, 0), 6)
        XCTAssertEqual(queryText(m.id, .wordEnd, 8, 0), 11)
    }
    /// A text whose colour alone changes takes the new one, plain or underlined, and its letters stay where they are.
    func testAnotherColourShowsAtOnce() {
        for underlined in [false, true] {
            let color = mutableStateOf(Color.red)
            let host = SkiaHost(width: 200, height: 60, density: 1) {
                Box(Modifier.empty.size(200, 60).background(.white)) {
                    SwiftMultiplatformMaterial3.Text("HHHH HHHH", style: TextStyle(color: color.value, fontSize: 40.sp, textDecoration: underlined ? .underline : nil))
                }
            }
            defer { host.close() }
            /// The pixels that aren't white, and how many of them are more red, green or blue than the rest.
            func look() -> (places: Set<Int>, red: Int, blue: Int) {
                var places: Set<Int> = [], red = 0, blue = 0
                let page = host.rgba().bytes
                for y in 0..<60 { for x in 0..<200 {
                    let at = (y * 200 + x) * 4, r = page[at], g = page[at + 1], b = page[at + 2]
                    if r == 255, g == 255, b == 255 { continue }
                    places.insert(y * 200 + x)
                    if r > b { red += 1 } else if b > r { blue += 1 }
                } }
                return (places, red, blue)
            }
            host.advance(100)
            let first = look()
            XCTAssertGreaterThan(first.red, 200); XCTAssertEqual(first.blue, 0)
            color.value = .blue; host.advance(100)
            let second = look()
            XCTAssertEqual(second.red, 0, "underlined: \(underlined)"); XCTAssertEqual(second.places, first.places)
            color.value = .red; host.advance(100)
            XCTAssertEqual(look().blue, 0, "underlined: \(underlined)")
        }
    }
    func testSelectionOverWrappedLines() {
        let m = measured("aaaa bbbb cccc", width: 100)
        XCTAssertEqual(m.lines.count, 3)
        // A line can have several rectangles, one beside the other.
        let r = querySelection(m.id, 2, 12), lines = (0...2).map { i in r.filter { $0.line == i }.sorted { $0.left < $1.left } }
        XCTAssertEqual(Set(r.map(\.line)), [0, 1, 2])
        XCTAssertEqual(lines[0].map(\.right).max(), 100); XCTAssertEqual(lines[1].map(\.left).min(), 0)
        XCTAssertEqual(lines[1].map(\.right).max(), 100); XCTAssertEqual(lines[2].map(\.left).min(), 0)
        for line in lines { for (a, b) in zip(line, line.dropFirst()) { XCTAssertEqual(a.right, b.left, accuracy: 0.5, "no gap") } }
    }
    func testEllipsisSaysSo() {
        let m = measured("one two three four five", width: 120, maxLines: 1, ellipsis: true)
        XCTAssertEqual(m.lines.count, 1)
        XCTAssertTrue(m.exceeded)
        XCTAssertLessThanOrEqual(m.width, 120)
    }
    /// The same questions of a text read from the right: positions fall as offsets grow, and each is found again.
    func testCaretAndSelectionInTextReadFromTheRight() {
        let m = measured("שלום עולם")
        let x = (0...9).map { queryText(m.id, .horizontal, Int32($0), 0) }
        XCTAssertEqual(x, x.sorted(by: >), "\(x)")
        XCTAssertGreaterThan(x[0], x[9] + 60)
        for i in 0...9 { XCTAssertEqual(queryText(m.id, .offsetAt, 0, x[i]), Float(i), "offset \(i)") }
        XCTAssertEqual(queryText(m.id, .wordStart, 6, 0), 5)
        XCTAssertEqual(queryText(m.id, .wordEnd, 6, 0), 9)
        let r = querySelection(m.id, 1, 3)
        XCTAssertEqual(r.count, 1)
        XCTAssertEqual(Double(r[0].left), Double(x[3]), accuracy: 1); XCTAssertEqual(Double(r[0].right), Double(x[1]), accuracy: 1)
    }
}
#endif
