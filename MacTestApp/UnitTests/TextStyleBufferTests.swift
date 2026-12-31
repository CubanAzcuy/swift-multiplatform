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
// Modified for SwiftMultiplatform: translated to Swift (XCTest); handles in place of TrackedRange, invalid ones answer nothing instead of throwing; seeded random numbers of our own; tests of our own for what iPhone answers.

#if canImport(UIKit) || os(Android) || os(Linux)
import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

final class TextStyleBufferTests: XCTestCase {
    private typealias R = IntervalRange
    private typealias Buffer = TextStyleBuffer<String>

    private func all<T>(_ buffer: TextStyleBuffer<T>) -> [IntervalRange<T>] {
        buffer.getAllStyles().map { IntervalRange($0.item, $0.start, $0.end) }
    }

    private func range<T>(_ buffer: TextStyleBuffer<T>, _ handle: IntervalHandle) -> [Int]? {
        buffer.entry(handle).map { [$0.start, $0.end] }
    }

    private func buffer(_ ranges: (String, Interval)...) -> Buffer {
        let buffer = Buffer()
        for (item, interval) in ranges { buffer.addStyle(item, interval) }
        return buffer
    }

    func testBasicAddAndGet() {
        let buffer = buffer(("style1", Interval(0, 10)), ("style2", Interval(5, 15)))
        XCTAssertEqual(all(buffer), [R("style1", 0, 10), R("style2", 5, 15)])
    }

    func testRemoveStyle() {
        let buffer = Buffer()
        let handle = buffer.addStyle("a", Interval(0, 10))
        buffer.removeStyle(handle)
        XCTAssertEqual(all(buffer), [])
    }

    func testOrderIsPreserved() {
        let buffer = TextStyleBuffer<Int>()
        buffer.addStyle(1, Interval(10, 20))
        buffer.addStyle(2, Interval(0, 30))
        buffer.addStyle(3, Interval(5, 15))
        XCTAssertEqual(buffer.getStyles(0, 30).map(\.item), [1, 2, 3])
    }

    func testEqualsAndHashCode() {
        let buffer1 = buffer(("a", Interval(0, 10)), ("b", Interval(10, 20)))
        let buffer2 = buffer(("a", Interval(0, 10)), ("b", Interval(10, 20)))
        let buffer3 = buffer(("b", Interval(10, 20)), ("a", Interval(0, 10)))
        XCTAssertTrue(buffer1 == buffer2)
        // Order matters for equality because it affects the rendered result.
        XCTAssertFalse(buffer1 == buffer3)
        // An insert at the gap only moves the gap, which equality counts.
        buffer1.replaceText(buffer1.gapStart, buffer1.gapStart, 1)
        XCTAssertFalse(buffer1 == buffer2)
    }

    func testCopy_isEqualAndIndependent() {
        let original = buffer(("a", Interval(0, 10)))
        let copy = Buffer(original)
        XCTAssertTrue(copy == original)
        copy.addStyle("b", Interval(10, 20))
        XCTAssertFalse(copy == original)
        XCTAssertEqual(all(original).count, 1)
        XCTAssertEqual(all(copy).count, 2)
    }

    func testClear() {
        let buffer = buffer(("a", Interval(0, 10)))
        buffer.clear()
        XCTAssertEqual(all(buffer), [])
    }

    func testReplaceText_noOverlap() {
        let buffer = buffer(("style", Interval(10, 20)))
        buffer.replaceText(0, 5, 10)
        XCTAssertEqual(all(buffer), [R("style", 15, 25)])
        buffer.replaceText(30, 40, 0)
        XCTAssertEqual(all(buffer), [R("style", 15, 25)])
    }

    func testReplaceText_overlappingStart() {
        let buffer = buffer(("style", Interval(10, 20)))
        buffer.replaceText(8, 12, 4)
        XCTAssertEqual(all(buffer), [R("style", 12, 20)])
    }

    func testReplaceText_overlappingEnd() {
        let buffer = buffer(("style", Interval(10, 20, false, true)))
        buffer.replaceText(18, 22, 4)
        XCTAssertEqual(all(buffer), [R("style", 10, 22)])
    }

    func testReplaceText_fullyContained() {
        let buffer = buffer(("style", Interval(10, 20)))
        buffer.replaceText(12, 18, 10)
        XCTAssertEqual(all(buffer), [R("style", 10, 24)])
    }

    func testReplaceText_fullyCovering() {
        let buffer = buffer(("style", Interval(10, 20)))
        buffer.replaceText(5, 25, 5)
        XCTAssertEqual(all(buffer), [])
    }

    func testReplaceText_exactlyCovering() {
        let buffer = buffer(("style", Interval(10, 20)))
        buffer.replaceText(10, 20, 5)
        XCTAssertEqual(all(buffer), [])
    }

    func testReplaceText_boundaryBehavior() {
        let buffer = buffer(("style", Interval(10, 20, false, true)))
        buffer.replaceText(10, 10, 5)
        XCTAssertEqual(all(buffer), [R("style", 15, 25)])
        buffer.replaceText(25, 25, 5)
        XCTAssertEqual(all(buffer), [R("style", 15, 30)])
    }

    func testReplaceText_expandFlags_atStart() {
        let buffer = buffer(("style", Interval(10, 20, true, false)))
        buffer.replaceText(10, 10, 5)
        XCTAssertEqual(all(buffer), [R("style", 10, 25)])
    }

    func testReplaceText_expandFlags_none() {
        let buffer = buffer(("style", Interval(10, 20, false, false)))
        buffer.replaceText(10, 10, 5)
        XCTAssertEqual(all(buffer), [R("style", 15, 25)])
        buffer.replaceText(25, 25, 5)
        XCTAssertEqual(all(buffer), [R("style", 15, 25)])
    }

    func testReplaceText_expandFlags_both() {
        let buffer = buffer(("style", Interval(10, 20, true, true)))
        buffer.replaceText(10, 10, 5)
        XCTAssertEqual(all(buffer), [R("style", 10, 25)])
        buffer.replaceText(25, 25, 5)
        XCTAssertEqual(all(buffer), [R("style", 10, 30)])
    }

    func testReplaceText_multipleStyles() {
        let buffer = buffer(("a", Interval(10, 20)), ("b", Interval(15, 25)))
        buffer.replaceText(12, 18, 2)
        XCTAssertEqual(all(buffer), [R("a", 10, 16), R("b", 14, 21)])
    }

    /// Compose's ReferenceTextStyleBuffer.
    private struct Reference {
        var textLength: Int
        var styles: [(item: Int, interval: Interval, handle: IntervalHandle)] = []

        func getStyles(_ start: Int, _ end: Int) -> [IntervalRange<Int>] {
            styles.filter { $0.interval.overlaps(start, end) }.map { IntervalRange($0.item, $0.interval.start, $0.interval.end) }
        }
        func getAllStyles() -> [IntervalRange<Int>] { styles.map { IntervalRange($0.item, $0.interval.start, $0.interval.end) } }

        mutating func replaceText(_ start: Int, _ end: Int, _ newLength: Int) {
            styles = styles.compactMap { style in
                let interval = style.interval
                func afterDeletion(_ index: Int) -> Int { index < start ? index : index < end ? start : index - (end - start) }
                let s = afterDeletion(interval.start), e = afterDeletion(interval.end)
                if s >= e { return nil }
                // A replace deletes [start, end) and then inserts newLength characters at start.
                let newStart = s < start || s == start && interval.flag1 ? s : s + newLength
                let newEnd = e < start || e == start && !interval.flag2 ? e : e + newLength
                return (style.item, Interval(newStart, newEnd, interval.flag1, interval.flag2), style.handle)
            }
            textLength += newLength - (end - start)
        }
    }

    func testStressTest() {
        var random = TreeTestRandom(42)
        let buffer = TextStyleBuffer<Int>()
        var reference = Reference(textLength: 1000)

        for _ in 0..<5000 {
            switch random.nextInt(3) {
            case 0: // addStyle
                let start = reference.textLength == 0 ? 0 : random.nextInt(reference.textLength + 1)
                let end = reference.textLength == start ? start : random.nextInt(start, reference.textLength + 1)
                if start < end {
                    let style = random.nextInt(100)
                    let interval = Interval(start, end, random.nextBoolean(), random.nextBoolean())
                    reference.styles.append((style, interval, buffer.addStyle(style, interval)))
                }
            case 1: // removeStyle
                if !reference.styles.isEmpty {
                    let index = random.nextInt(reference.styles.count)
                    XCTAssertTrue(buffer.removeStyle(reference.styles[index].handle))
                    reference.styles.remove(at: index)
                }
            default: // replaceText
                let start = reference.textLength == 0 ? 0 : random.nextInt(reference.textLength + 1)
                let end = reference.textLength == start ? start : random.nextInt(start, reference.textLength + 1)
                let newLength = random.nextInt(20)
                buffer.replaceText(start, end, newLength)
                reference.replaceText(start, end, newLength)

                // query styles right at the gap to surface any bugs related to gap logic
                let gapIndex = start + newLength
                let actual = buffer.getStyles(gapIndex, gapIndex).map { R($0.item, $0.start, $0.end) }
                XCTAssertEqual(actual, reference.getStyles(gapIndex, gapIndex))
            }
            verifyIntegrity(buffer.intervalTree)
            XCTAssertEqual(all(buffer), reference.getAllStyles())
        }
    }

    func testTransitions_aroundGap() {
        let buffer = buffer(("a", Interval(0, 10)), ("b", Interval(20, 30)))
        XCTAssertEqual(buffer.nextTransition(0, 40), 10)
        XCTAssertEqual(buffer.nextTransition(10, 40), 20)
        XCTAssertEqual(buffer.nextTransition(20, 40), 30)
        buffer.replaceText(15, 15, 10)
        XCTAssertEqual(buffer.nextTransition(0, 50), 10)
        XCTAssertEqual(buffer.nextTransition(10, 50), 30)
        XCTAssertEqual(buffer.nextTransition(30, 50), 40)
        XCTAssertEqual(buffer.previousTransition(50, 0), 40)
        XCTAssertEqual(buffer.previousTransition(40, 0), 30)
        XCTAssertEqual(buffer.previousTransition(30, 0), 10)
        XCTAssertEqual(buffer.previousTransition(10, 0), 0)
    }

    private func checkInsideGap(_ interval: Interval, _ at: Int, _ next: [(Int, Int)], _ previous: [(Int, Int)]) {
        let buffer = buffer(("a", interval))
        buffer.replaceText(at, at, 10)
        for (from, expected) in next { XCTAssertEqual(buffer.nextTransition(from, 30), expected) }
        for (from, expected) in previous { XCTAssertEqual(buffer.previousTransition(from, 0), expected) }
    }

    func testTransitions_insideGap() {
        checkInsideGap(Interval(0, 10), 5, [(0, 20), (5, 20)], [(30, 20), (20, 0)])
    }

    func testTransitions_insideGap_startExpands() {
        checkInsideGap(Interval(0, 10, true, false), 0, [(0, 20), (5, 20)], [(30, 20), (20, 0)])
    }

    func testTransitions_insideGap_endExpands() {
        checkInsideGap(Interval(0, 10, false, true), 10, [(0, 20), (5, 20)], [(30, 20), (20, 0)])
    }

    func testTransitions_insideGap_noExpand() {
        checkInsideGap(Interval(0, 10), 0, [(0, 10), (10, 20)], [(30, 20), (20, 10)])
    }

    func testTrackedRange_throwsIfUsedOutsideCreator() {
        let buffer1 = Buffer()
        let handle = buffer1.addStyle("style", Interval(10, 20))
        let buffer2 = Buffer()
        XCTAssertFalse(buffer2.isValid(handle))
        XCTAssertFalse(buffer2.removeStyle(handle))
        XCTAssertNil(buffer2.entry(handle))
    }

    func testTrackedRange_getRange() {
        let buffer = Buffer()
        let handle = buffer.addStyle("style", Interval(10, 20))
        XCTAssertEqual(range(buffer, handle), [10, 20])
    }

    func testTrackedRange_setRange() {
        let buffer = Buffer()
        let handle = buffer.addStyle("style", Interval(10, 20))
        buffer.setRange(handle, 15, 25)
        XCTAssertEqual(range(buffer, handle), [15, 25])
        XCTAssertEqual(all(buffer), [R("style", 15, 25)])
    }

    func testTrackedRange_getExpandPolicy() {
        let buffer = Buffer()
        for (start, end) in [(false, false), (true, false), (false, true), (true, true)] {
            let handle = buffer.addStyle("style", Interval(10, 20, start, end))
            XCTAssertEqual(buffer.entry(handle)?.startExpands, start)
            XCTAssertEqual(buffer.entry(handle)?.endExpands, end)
        }
    }

    func testTrackedRange_setExpandPolicy() {
        let buffer = Buffer()
        let handle = buffer.addStyle("style", Interval(10, 20))
        buffer.setExpandPolicy(handle, true, true)
        XCTAssertEqual(buffer.entry(handle)?.startExpands, true)
        XCTAssertEqual(buffer.entry(handle)?.endExpands, true)
    }

    func testTrackedRange_getItem() {
        let buffer = Buffer()
        let handle = buffer.addStyle("style", Interval(10, 20))
        XCTAssertEqual(buffer.entry(handle)?.item, "style")
    }

    func testTrackedRange_setItem() {
        let buffer = Buffer()
        let handle = buffer.addStyle("style", Interval(10, 20))
        buffer.setItem(handle, "new_style")
        XCTAssertEqual(buffer.entry(handle)?.item, "new_style")
        XCTAssertEqual(all(buffer), [R("new_style", 10, 20)])
    }

    func testTrackedRange_exists() {
        let buffer = Buffer()
        let handle = buffer.addStyle("style", Interval(10, 20))
        XCTAssertTrue(buffer.isValid(handle))
        buffer.removeStyle(handle)
        XCTAssertFalse(buffer.isValid(handle))
    }

    private func checkRange(_ interval: Interval, _ replacements: [(Int, Int, Int)], _ expected: [Int]?, policy: (Bool, Bool)? = nil,
                            gapAt: Int? = nil, file: StaticString = #filePath, line: UInt = #line) {
        let buffer = Buffer()
        if let gapAt { buffer.replaceText(gapAt, gapAt, 0) }
        let handle = buffer.addStyle("style", interval)
        if let policy { buffer.setExpandPolicy(handle, policy.0, policy.1) }
        for r in replacements { buffer.replaceText(r.0, r.1, r.2) }
        XCTAssertEqual(range(buffer, handle), expected, file: file, line: line)
    }

    func testTrackedRange_updatesAfterReplaceText_beforeRange() { checkRange(Interval(10, 20), [(0, 5, 10)], [15, 25]) }
    func testTrackedRange_updatesAfterReplaceText_insideRange() { checkRange(Interval(10, 20), [(12, 18, 10)], [10, 24]) }
    func testTrackedRange_updatesAfterReplaceText_afterRange() { checkRange(Interval(10, 20), [(30, 40, 0)], [10, 20]) }
    func testTrackedRange_updatesAfterReplaceText_removedWhenFullyDeleted() { checkRange(Interval(10, 20), [(5, 25, 0)], nil) }
    func testTrackedRange_updatesAfterReplaceText_expandAtStart() {
        checkRange(Interval(10, 20, true, false), [(10, 10, 5)], [10, 25])
    }
    func testTrackedRange_updatesAfterReplaceText_expandAtEnd() {
        checkRange(Interval(10, 20, false, true), [(20, 20, 5)], [10, 25])
    }
    func testTrackedRange_updatesAfterReplaceText_expandAtBoth() {
        checkRange(Interval(10, 20, true, true), [(10, 10, 5), (25, 25, 5)], [10, 30])
    }
    func testTrackedRange_updatesAfterReplaceText_expandInsideOnly() {
        checkRange(Interval(10, 20), [(10, 10, 5), (25, 25, 5)], [15, 25])
    }
    func testTrackedRange_updatesAfterReplaceText_withChangedExpandPolicy() {
        checkRange(Interval(10, 20), [(10, 10, 5), (25, 25, 5)], [10, 30], policy: (true, true))
    }
    func testTrackedRange_updatesAfterReplaceText_withChangedExpandPolicy_atGap() {
        checkRange(Interval(5, 15, true, false), [(5, 5, 5)], [10, 20], policy: (false, false), gapAt: 5)
    }
    func testTrackedRange_updatesAfterReplaceText_withChangedExpandPolicy_atGap_endBoundary() {
        checkRange(Interval(5, 15, false, true), [(15, 15, 5)], [5, 15], policy: (false, false), gapAt: 15)
    }

    func testSaver_savesAndRestoresCorrectly_mutable() {
        let original = TextFieldStyleBuffer()
        original.addStyle(AnyHashable(SpanStyle(color: .red)), Interval(0, 10))
        original.addStyle(AnyHashable(ParagraphStyle(textAlign: .center)), Interval(10, 20))
        original.replaceText(5, 5, 0)

        let restored = TextFieldStyleBuffer(saved: original.saved)
        XCTAssertEqual(all(restored), all(original))
        restored.addStyle(AnyHashable(SpanStyle(color: .blue)), Interval(20, 30))
        XCTAssertEqual(all(restored), all(original) + [R(AnyHashable(SpanStyle(color: .blue)), 20, 30)])
    }

    /// Text longer than the gap, typed in one go (Compose's gap does not grow enough for it).
    func testOwn_longPaste() {
        for length in [600, 1500, 5000] {
            let buffer = buffer(("before", Interval(0, 5)), ("after", Interval(10, 20)))
            buffer.replaceText(7, 7, 990)
            buffer.replaceText(7, 7, length)
            XCTAssertEqual(all(buffer), [R("before", 0, 5), R("after", 1000 + length, 1010 + length)])
        }
    }

    /// A range that only touches the query where the last edit was is in the answer when it would grow there, as Compose's
    /// (originalIndexToGapBuffer puts the edges of the query around the gap).
    func testOwn_touchingAtTheGapIsAnsweredWhenItGrows() {
        let still = buffer(("before", Interval(0, 5)), ("after", Interval(5, 10)))
        still.replaceText(5, 5, 0)
        XCTAssertEqual(still.getStyles(0, 5).map(\.item), ["before"])
        XCTAssertEqual(still.getStyles(5, 10).map(\.item), ["after"])
        let growing = buffer(("before", Interval(0, 5, false, true)), ("after", Interval(5, 10, true, false)))
        growing.replaceText(5, 5, 0)
        XCTAssertEqual(growing.getStyles(0, 5).map(\.item), ["before", "after"])
        XCTAssertEqual(growing.getStyles(5, 10).map(\.item), ["before", "after"])
    }

    #if !(os(Android) || os(Linux))
    /// Empty ranges are kept: asked for, moved by edits, and one that expands at both ends grows around typed text.
    func testOwn_emptyRanges() {
        let buffer = Buffer()
        let atEnd = buffer.addStyle("atEnd", Interval(3, 3, false, true))
        let both = buffer.addStyle("both", Interval(3, 3, true, true))
        let none = buffer.addStyle("none", Interval(8, 8))
        XCTAssertEqual(buffer.getStyles(3, 3).map(\.item), ["atEnd", "both"])
        XCTAssertEqual(all(buffer), [R("atEnd", 3, 3), R("both", 3, 3), R("none", 8, 8)])
        buffer.replaceText(3, 3, 2)
        XCTAssertEqual(all(buffer), [R("atEnd", 5, 5), R("both", 3, 5), R("none", 10, 10)])
        XCTAssertEqual(buffer.getStyles(0, 4).map(\.item), ["both"])
        buffer.replaceText(9, 11, 0)
        XCTAssertFalse(buffer.isValid(none))
        XCTAssertTrue(buffer.isValid(atEnd) && buffer.isValid(both))
        XCTAssertEqual(range(Buffer(buffer), atEnd), [5, 5])
    }
    #endif

    /// A range one field's text gave is not removed through another's, although both number their styles alike.
    func testTrackedRange_ofAnotherFieldIsNotRemoved() {
        let a = TextFieldState(initialText: "Hello world"), b = TextFieldState(initialText: "Hello world")
        var tracked: TrackedRange<SpanStyle>?
        a.edit { tracked = $0.addStyle(SpanStyle(fontWeight: .bold), range: TextRange(0, 5), expandPolicy: .AtEnd) }
        b.edit {
            _ = $0.addStyle(SpanStyle(fontWeight: .bold), range: TextRange(0, 5), expandPolicy: .AtEnd)
            XCTAssertFalse($0.removeStyle(tracked!))
        }
    }
}
#endif
