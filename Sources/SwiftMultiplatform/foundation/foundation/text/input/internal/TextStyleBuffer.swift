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
// Modified for SwiftMultiplatform: translated to Swift; handles in place of TrackedRange, no immutable copies, and styles are saved as ranges of the text. iPhone, iPad, Mac and Apple TV keep empty ranges and answer a query with what meets it in the text; the gap grows enough for a long paste everywhere.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

private let DEFAULT_GAP_LENGTH = 1000

#if !(os(Android) || os(Linux))
/// Where the nodes of empty ranges wait in the tree: beyond any text, so no query or edit reaches them.
private let PARKED = 1 << 30
#endif

/// The styles on a text and how they move when it is edited. The ranges are kept in "gap buffer" positions, so that an edit where the last
/// one was moves nothing: the text after the gap is `gapLength` further on than in the text.
final class TextStyleBuffer<T: Equatable>: Equatable {
    struct Entry: Equatable {
        let handle: IntervalHandle
        var item: T
        var start: Int, end: Int
        var startExpands: Bool, endExpands: Bool
        static func == (a: Entry, b: Entry) -> Bool {
            a.handle.id == b.handle.id && a.item == b.item && a.start == b.start && a.end == b.end
                && a.startExpands == b.startExpands && a.endExpands == b.endExpands
        }
    }

    let intervalTree: IntIntervalTree<T>
    private(set) var gapStart: Int
    private(set) var gapEnd: Int
    private var gapLength: Int { gapEnd - gapStart }

    #if !(os(Android) || os(Linux))
    /// The empty ranges, by their node's id, with their place in the text. Compose drops them; an app here may add one, ask for it, and
    /// see it grow when text is typed into one that expands at both ends.
    private var collapsed: [Int: (handle: IntervalHandle, at: Int)] = [:]
    #endif

    init() {
        intervalTree = IntIntervalTree()
        gapStart = 0
        gapEnd = DEFAULT_GAP_LENGTH
    }

    init(_ source: TextStyleBuffer<T>) {
        intervalTree = source.intervalTree.copy()
        gapStart = source.gapStart
        gapEnd = source.gapEnd
        #if !(os(Android) || os(Linux))
        collapsed = source.collapsed
        #endif
    }

    func copy() -> TextStyleBuffer<T> { TextStyleBuffer(self) }

    func syncTo(_ other: TextStyleBuffer<T>) {
        gapStart = other.gapStart
        gapEnd = other.gapEnd
        intervalTree.syncTo(other.intervalTree)
        #if !(os(Android) || os(Linux))
        collapsed = other.collapsed
        #endif
    }

    var isEmpty: Bool { intervalTree.isEmpty() }

    /// `interval` is in text positions; its flags say where it expands. Compose's (Android, Linux) drops an empty one.
    @discardableResult
    func addStyle(_ style: T, _ interval: Interval) -> IntervalHandle {
        #if !(os(Android) || os(Linux))
        if interval.start == interval.end {
            let handle = intervalTree.addInterval(style, Interval(PARKED, PARKED + 1, interval.flag1, interval.flag2))
            collapsed[handle.id] = (handle, interval.start)
            return handle
        }
        #endif
        let startInBuffer = originalIndexToGapBuffer(interval.start, isStart: true, expand: interval.flag1)
        let endInBuffer = originalIndexToGapBuffer(interval.end, isStart: false, expand: interval.flag2)
        return intervalTree.addInterval(style, Interval(startInBuffer, endInBuffer, interval.flag1, interval.flag2))
    }

    @discardableResult
    func removeStyle(_ handle: IntervalHandle) -> Bool {
        #if !(os(Android) || os(Linux))
        collapsed[handle.id] = nil
        #endif
        return intervalTree.removeInterval(handle)
    }

    /// The styles that meet `start..<end`, in the order they were added. Android and Linux answer as Compose does, which also counts a
    /// range that only touches the query where the last edit was.
    func getStyles(_ start: Int, _ end: Int) -> [Entry] {
        if start > end { return [] }
        let (bufferStart, bufferEnd) = originalToGapBufferForGetStyle(start, end)
        var result: [Entry] = []
        intervalTree.findIntervalsInRange(bufferStart, bufferEnd) { handle in
            guard let e = entry(handle) else { return }
            #if !(os(Android) || os(Linux))
            guard meets(e, start, end) else { return }
            #endif
            result.append(e)
        }
        #if !(os(Android) || os(Linux))
        if !collapsed.isEmpty {
            for c in collapsed.values {
                if let e = entry(c.handle), meets(e, start, end) { result.append(e) }
            }
            result.sort { $0.handle.id < $1.handle.id }
        }
        #endif
        return result
    }

    #if !(os(Android) || os(Linux))
    private func meets(_ e: Entry, _ start: Int, _ end: Int) -> Bool {
        (start == end || e.start == e.end) && start == e.start || start < e.end && e.start < end
    }
    #endif

    private func entry(_ handle: IntervalHandle, _ item: T, _ interval: Interval) -> Entry {
        var start = gapBufferToOriginalIndex(interval.start), end = gapBufferToOriginalIndex(interval.end)
        #if !(os(Android) || os(Linux))
        if let c = collapsed[handle.id] { start = c.at; end = c.at }
        #endif
        return Entry(handle: handle, item: item, start: start, end: end, startExpands: interval.flag1, endExpands: interval.flag2)
    }

    /// nil when the range is gone.
    func entry(_ handle: IntervalHandle) -> Entry? {
        let current = intervalTree.refreshIntervalHandle(handle)
        guard current != IntervalHandle.Invalid, let item = intervalTree.getItem(current) else { return nil }
        return entry(current, item, intervalTree.getInterval(current))
    }

    func getAllStyles() -> [Entry] {
        var result: [Entry] = []
        intervalTree.forAllNodes { handle, item, interval in result.append(entry(handle, item, interval)) }
        return result
    }

    func isValid(_ handle: IntervalHandle) -> Bool { intervalTree.refreshIntervalHandle(handle) != IntervalHandle.Invalid }

    /// Does nothing when the range is gone.
    func setRange(_ handle: IntervalHandle, _ start: Int, _ end: Int) {
        precondition(start < end, "Reversed or collapsed range is not accepted.")
        guard isValid(handle) else { return }
        let interval = intervalTree.getInterval(handle)
        #if !(os(Android) || os(Linux))
        collapsed[handle.id] = nil
        #endif
        let s = originalIndexToGapBuffer(start, isStart: true, expand: interval.flag1)
        let e = originalIndexToGapBuffer(end, isStart: false, expand: interval.flag2)
        intervalTree.updateInterval(handle, Interval(s, e, interval.flag1, interval.flag2))
    }

    func setExpandPolicy(_ handle: IntervalHandle, _ startExpands: Bool, _ endExpands: Bool) {
        guard isValid(handle) else { return }
        let interval = intervalTree.getInterval(handle)
        #if !(os(Android) || os(Linux))
        if collapsed[handle.id] != nil {
            intervalTree.updateInterval(handle, Interval(interval.start, interval.end, startExpands, endExpands))
            return
        }
        #endif
        let start = originalIndexToGapBuffer(gapBufferToOriginalIndex(interval.start), isStart: true, expand: startExpands)
        let end = originalIndexToGapBuffer(gapBufferToOriginalIndex(interval.end), isStart: false, expand: endExpands)
        intervalTree.updateInterval(handle, Interval(start, end, startExpands, endExpands))
    }

    func setItem(_ handle: IntervalHandle, _ item: T) { intervalTree.updateItem(handle, item) }

    /// `start..<end` became `newLength` characters.
    @discardableResult
    func replaceText(_ start: Int, _ end: Int, _ newLength: Int) -> Bool {
        if intervalTree.isEmpty() { return false }
        enlargeGapIfNeeded(newLength - (end - start))
        deleteText(start, end)
        gapStart += newLength
        #if !(os(Android) || os(Linux))
        if !collapsed.isEmpty { moveCollapsed(start, end, newLength) }
        #endif
        return true
    }

    #if !(os(Android) || os(Linux))
    private func moveCollapsed(_ start: Int, _ end: Int, _ length: Int) {
        let deleted = end - start
        for (id, c) in collapsed {
            // Deleting what is around it takes it.
            if deleted > 0 && c.at >= start && c.at <= end { removeStyle(c.handle); continue }
            let flags = intervalTree.getInterval(c.handle)
            var a = c.at < start ? c.at : c.at <= end ? start : c.at - deleted
            var b = a
            if a > start || a == start && !flags.flag1 { a += length }
            if b > start || b == start && flags.flag2 { b += length }
            if a < b {
                collapsed[id] = nil
                let s = originalIndexToGapBuffer(a, isStart: true, expand: flags.flag1)
                let e = originalIndexToGapBuffer(b, isStart: false, expand: flags.flag2)
                intervalTree.updateInterval(c.handle, Interval(s, e, flags.flag1, flags.flag2))
            } else {
                collapsed[id] = (c.handle, a)
            }
        }
    }
    #endif

    func nextTransition(_ start: Int, _ limit: Int) -> Int {
        precondition(limit >= start, "limit (\(limit)) cannot be less than start (\(start))")
        if start == limit { return limit }
        let startInBuffer = start < gapStart ? start : start + gapLength
        let limitInBuffer = limit < gapStart ? limit : limit + gapLength
        return gapBufferToOriginalIndex(intervalTree.nextTransition(startInBuffer, limitInBuffer))
    }

    func previousTransition(_ start: Int, _ limit: Int) -> Int {
        precondition(limit <= start, "limit (\(limit)) cannot be greater than start (\(start))")
        if start == limit { return limit }
        let startInBuffer = start <= gapStart ? start : start + gapLength
        let limitInBuffer = limit <= gapStart ? limit : limit + gapLength
        return gapBufferToOriginalIndex(intervalTree.previousTransition(startInBuffer, limitInBuffer))
    }

    private func originalIndexToGapBuffer(_ index: Int, isStart: Bool, expand: Bool) -> Int {
        if index < gapStart { return index }
        if index == gapStart { return isStart != expand ? index + gapLength : index }
        return index + gapLength
    }

    private func gapBufferToOriginalIndex(_ index: Int) -> Int { index <= gapStart ? index : index - gapLength }

    private func originalToGapBufferForGetStyle(_ start: Int, _ end: Int) -> (Int, Int) {
        if start == end && start == gapStart { return (gapEnd, gapEnd) }
        return (originalIndexToGapBuffer(start, isStart: true, expand: true),
                originalIndexToGapBuffer(end, isStart: false, expand: true))
    }

    private func deleteText(_ start: Int, _ end: Int) {
        if start < gapStart && end <= gapStart {
            moveGapLeft(gapStart - end)
            deleteBeforeGap(end - start)
        } else if start < gapStart && end >= gapStart {
            let deleteCountBeforeGap = gapStart - start
            let deleteCountAfterGap = end - gapStart
            deleteBeforeGap(deleteCountBeforeGap)
            deleteAfterGap(deleteCountAfterGap)
        } else {
            moveGapRight(start - gapStart)
            deleteAfterGap(end - start)
        }
    }

    private func moveGapLeft(_ count: Int) {
        if count == 0 { return }
        let newGapStart = gapStart - count, gapStart = self.gapStart, gapLength = self.gapLength
        intervalTree.mapIntervals(newGapStart, gapStart) { interval in
            var moved = interval
            if !(interval.start == newGapStart && interval.flag1) && interval.start >= newGapStart && interval.start <= gapStart {
                moved.start = interval.start + gapLength
            }
            if !(interval.end == newGapStart && !interval.flag2) && interval.end >= newGapStart && interval.end <= gapStart {
                moved.end = interval.end + gapLength
            }
            return moved
        }
        self.gapStart -= count
        gapEnd -= count
    }

    private func moveGapRight(_ count: Int) {
        if count == 0 { return }
        let newGapEnd = gapEnd + count, gapEnd = self.gapEnd, gapLength = self.gapLength
        intervalTree.mapIntervals(gapEnd, newGapEnd) { interval in
            var moved = interval
            if interval.start == newGapEnd && interval.flag1 || interval.start >= gapEnd && interval.start < newGapEnd {
                moved.start = interval.start - gapLength
            }
            if interval.end == newGapEnd && !interval.flag2 || interval.end >= gapEnd && interval.end < newGapEnd {
                moved.end = interval.end - gapLength
            }
            return moved
        }
        gapStart += count
        self.gapEnd += count
    }

    private func deleteBeforeGap(_ count: Int) {
        if count == 0 { return }
        let newGapStart = gapStart - count, gapStart = self.gapStart, gapEnd = self.gapEnd
        intervalTree.mapIntervals(newGapStart, gapStart) { interval in
            let newStart = interval.start == gapStart ? newGapStart
                : interval.start >= newGapStart && interval.start < gapStart ? (interval.flag1 ? newGapStart : gapEnd)
                : interval.start
            let newEnd = interval.end == gapStart ? newGapStart
                : interval.end >= newGapStart && interval.end < gapStart ? (interval.flag2 ? gapEnd : newGapStart)
                : interval.end
            if newStart >= newEnd || (newStart == newGapStart && newEnd == gapEnd) { return Interval(newStart, newStart) }
            return Interval(newStart, newEnd, interval.flag1, interval.flag2)
        }
        self.gapStart -= count
    }

    private func deleteAfterGap(_ count: Int) {
        if count == 0 { return }
        let newGapEnd = gapEnd + count, gapStart = self.gapStart, gapEnd = self.gapEnd
        intervalTree.mapIntervals(gapEnd, newGapEnd) { interval in
            let newStart = interval.start == gapEnd ? newGapEnd
                : interval.start >= gapEnd && interval.start <= newGapEnd ? (interval.flag1 ? gapStart : newGapEnd)
                : interval.start
            let newEnd = interval.end == gapEnd ? newGapEnd
                : interval.end >= gapEnd && interval.end <= newGapEnd ? (interval.flag2 ? newGapEnd : gapStart)
                : interval.end
            if newStart >= newEnd || (newStart == gapStart && newEnd == newGapEnd) { return Interval(newStart, newStart) }
            return Interval(newStart, newEnd, interval.flag1, interval.flag2)
        }
        self.gapEnd += count
    }

    private func enlargeGapIfNeeded(_ requiredSize: Int) {
        if intervalTree.isEmpty() || gapLength >= requiredSize { return }
        // Compose has `gapLength - requiredSize`, which leaves the gap too small for a long paste (or turns it inside out) and
        // loses the styles after it.
        let offset = requiredSize - gapLength + DEFAULT_GAP_LENGTH, gapStart = self.gapStart
        intervalTree.mapIntervals(gapStart, Int.max) { interval in
            var moved = interval
            if interval.start > gapStart { moved.start += offset }
            if interval.end > gapStart { moved.end += offset }
            return moved
        }
        gapEnd += offset
    }

    func clear() {
        intervalTree.clear()
        #if !(os(Android) || os(Linux))
        collapsed.removeAll()
        #endif
    }

    /// Compose's equals: the same ranges around the same gap.
    static func == (a: TextStyleBuffer<T>, b: TextStyleBuffer<T>) -> Bool {
        a === b || a.gapStart == b.gapStart && a.gapEnd == b.gapEnd && a.intervalTree == b.intervalTree
    }
}

/// The buffer of a TextFieldState's text: SpanStyles and ParagraphStyles.
typealias TextFieldStyleBuffer = TextStyleBuffer<AnyHashable>

extension TextStyleBuffer where T == AnyHashable {
    /// TextStyleBuffer.Saver: [start, end, startExpands, endExpands, the style as a saved AnnotatedString] for each.
    var saved: [Any] {
        getAllStyles().map { e in
            let span = (e.item.base as? SpanStyle).map { [AnnotatedString.Range($0, start: 0, end: 0)] } ?? []
            let paragraph = (e.item.base as? ParagraphStyle).map { [AnnotatedString.Range($0, start: 0, end: 0)] } ?? []
            let carrier = AnnotatedString("", spanStyles: span, paragraphStyles: paragraph)
            return [e.start, e.end, e.startExpands, e.endExpands, saveAnnotatedString(carrier)] as [Any]
        }
    }
    convenience init(saved: [Any]) {
        self.init()
        for entry in saved {
            guard let a = entry as? [Any], a.count == 5, let start = a[0] as? Int, let end = a[1] as? Int,
                  let startExpands = a[2] as? Bool, let endExpands = a[3] as? Bool, let carrier = restoreAnnotatedString(a[4]),
                  let item = carrier.spanStyles.first.map({ AnyHashable($0.item) }) ?? carrier.paragraphStyles.first.map({ AnyHashable($0.item) }),
                  start >= 0, start <= end
            else { continue }
            addStyle(item, Interval(start, end, startExpands, endExpands))
        }
    }
}
#endif
