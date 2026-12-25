/*
 * Copyright 2023 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift. Offsets are of the shown text; the field maps them to its state.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation

/// The column that up and down keep to.
struct TextFieldPreparedSelectionState {
    var cachedX: CGFloat?
    mutating func resetCachedX() { cachedX = nil }
}

/// What a hardware key moves, selects or deletes (TextFieldPreparedSelection).
final class SelectionMovementDeletionContext {
    private let field: AndroidTextField
    private let textLayoutResult: TextLayoutResult?
    private let visibleTextLayoutHeight: CGFloat
    let initialValue: TextRange
    var selection: TextRange
    /// The side of added text the cursor came to stand on (true: after it); nil: as it was.
    private(set) var wedgeEnd: Bool?
    private let text: String
    private let length: Int

    private let soft: Bool
    init(_ field: AndroidTextField, soft: Bool = false) {
        self.field = field; self.soft = soft; textLayoutResult = field.layout
        visibleTextLayoutHeight = field.innerBounds.height
        // The value-based field moves through its own text and maps only for the layout (TextFieldPreparedSelection).
        text = field.keyboardText; length = text.utf16.count
        let n = length, s = field.state.selection
        initialValue = TextRange(Swift.min(field.k(s.start), n), Swift.min(field.k(s.end), n))
        selection = initialValue
    }

    @discardableResult
    private func applyIfNotEmpty(resetCachedX: Bool = true, _ block: () -> Void) -> SelectionMovementDeletionContext {
        if resetCachedX { field.preparedSelectionState.resetCachedX() }
        if !text.isEmpty { block() }
        return self
    }

    @discardableResult func selectAll() -> SelectionMovementDeletionContext { applyIfNotEmpty { selection = TextRange(0, length) } }
    @discardableResult func deselect() -> SelectionMovementDeletionContext { applyIfNotEmpty { selection = TextRange(selection.end) } }
    @discardableResult func moveCursorLeftByChar() -> SelectionMovementDeletionContext { isLtr() ? moveCursorPrevByChar() : moveCursorNextByChar() }
    @discardableResult func moveCursorRightByChar() -> SelectionMovementDeletionContext { isLtr() ? moveCursorNextByChar() : moveCursorPrevByChar() }
    @discardableResult func collapseLeftOr(_ or: () -> Void) -> SelectionMovementDeletionContext {
        applyIfNotEmpty { if selection.collapsed { or() } else { selection = TextRange(isLtr() ? selection.min : selection.max) } }
    }
    @discardableResult func collapseRightOr(_ or: () -> Void) -> SelectionMovementDeletionContext {
        applyIfNotEmpty { if selection.collapsed { or() } else { selection = TextRange(isLtr() ? selection.max : selection.min) } }
    }

    /// `proposed` of -1 leaves the cursor where it is.
    private func moveCursorTo(resetCachedX: Bool = true, _ proposed: () -> Int) -> SelectionMovementDeletionContext {
        applyIfNotEmpty(resetCachedX: resetCachedX) {
            let old = selection.end, p = proposed()
            var new = p < 0 ? old : p
            // Around text an OutputTransformation added or replaced, the cursor goes past it or changes sides.
            if let map = field.offsetMap, !field.valueBased, new != old {
                let next = map.nextCursor(new, from: old)
                new = next.cursor
                wedgeEnd = next.end ?? wedgeEnd
            }
            if new != old || !selection.collapsed { selection = TextRange(new) }
        }
    }

    @discardableResult func moveCursorPrevByCodePointOrEmoji() -> SelectionMovementDeletionContext { moveCursorTo { text.findCodePointOrEmojiStartBefore(selection.end, -1) } }
    @discardableResult func moveCursorPrevByChar() -> SelectionMovementDeletionContext { moveCursorTo { text.findPrecedingBreak(selection.end) } }
    @discardableResult func moveCursorNextByChar() -> SelectionMovementDeletionContext { moveCursorTo { text.findFollowingBreak(selection.end) } }
    @discardableResult func moveCursorToHome() -> SelectionMovementDeletionContext { moveCursorTo { 0 } }
    @discardableResult func moveCursorToEnd() -> SelectionMovementDeletionContext { moveCursorTo { length } }
    @discardableResult func moveCursorLeftByWord() -> SelectionMovementDeletionContext { isLtr() ? moveCursorPrevByWord() : moveCursorNextByWord() }
    @discardableResult func moveCursorRightByWord() -> SelectionMovementDeletionContext { isLtr() ? moveCursorNextByWord() : moveCursorPrevByWord() }
    @discardableResult func moveCursorNextByWord() -> SelectionMovementDeletionContext { moveCursorTo { getNextWordOffsetForLayout() } }
    @discardableResult func moveCursorPrevByWord() -> SelectionMovementDeletionContext { moveCursorTo { getPrevWordOffsetForLayout() } }
    @discardableResult func moveCursorPrevByParagraph() -> SelectionMovementDeletionContext {
        moveCursorTo {
            var start = text.findParagraphStart(selection.min)
            if start == selection.min && start != 0 { start = text.findParagraphStart(start - 1) }
            return start
        }
    }
    @discardableResult func moveCursorNextByParagraph() -> SelectionMovementDeletionContext {
        moveCursorTo {
            var end = text.findParagraphEnd(selection.max)
            if end == selection.max && end != length { end = text.findParagraphEnd(end + 1) }
            return end
        }
    }
    @discardableResult func moveCursorUpByLine() -> SelectionMovementDeletionContext {
        let target = jumpByLinesOffset(-1)
        return moveCursorTo(resetCachedX: target == Int.min) { Swift.max(target, 0) }
    }
    @discardableResult func moveCursorDownByLine() -> SelectionMovementDeletionContext {
        let target = jumpByLinesOffset(1)
        return moveCursorTo(resetCachedX: target == Int.max) { Swift.min(target, length) }
    }
    @discardableResult func moveCursorToLineLeftSide() -> SelectionMovementDeletionContext { isLtr() ? moveCursorToLineStart() : moveCursorToLineEnd() }
    @discardableResult func moveCursorToLineRightSide() -> SelectionMovementDeletionContext { isLtr() ? moveCursorToLineEnd() : moveCursorToLineStart() }
    @discardableResult func moveCursorToLineStart() -> SelectionMovementDeletionContext {
        moveCursorTo { textLayoutResult.map { fromLayout($0.getLineStart($0.getLineForOffset(inLayout(selection.min)))) } ?? 0 }
    }
    @discardableResult func moveCursorToLineEnd() -> SelectionMovementDeletionContext {
        moveCursorTo { textLayoutResult.map { fromLayout($0.getLineEnd($0.getLineForOffset(inLayout(selection.max)), visibleEnd: true)) } ?? length }
    }
    @discardableResult func moveCursorUpByPage() -> SelectionMovementDeletionContext { moveCursorTo(resetCachedX: false) { jumpByPagesOffset(-1) } }
    @discardableResult func moveCursorDownByPage() -> SelectionMovementDeletionContext { moveCursorTo(resetCachedX: false) { jumpByPagesOffset(1) } }
    @discardableResult func selectMovement() -> SelectionMovementDeletionContext {
        applyIfNotEmpty(resetCachedX: false) { selection = TextRange(initialValue.start, selection.end) }
    }
    @discardableResult func deleteMovement() -> SelectionMovementDeletionContext {
        applyIfNotEmpty(resetCachedX: false) {
            let r = initialValue.collapsed ? TextRange(initialValue.start, selection.end) : initialValue
            // All of what a shown replacement stands for, not a place in the middle of it.
            let a = field.valueBased ? r.min : field.offsetMap?.toSourceRange(r.min).min ?? r.min
            let b = field.valueBased ? r.max : field.offsetMap?.toSourceRange(r.max).max ?? r.max
            field.editAsUser(restartIfChanged: !soft) { buffer in buffer.composition = nil; buffer.delete(a, b); buffer.selection = TextRange(a) }
            let now = field.state.selection
            selection = TextRange(field.k(now.start), field.k(now.end))
            wedgeEnd = false
        }
    }

    /// An offset moved through here, as the layout counts it, and back.
    private func inLayout(_ o: Int) -> Int { field.valueBased ? field.d(o) : o }
    private func fromLayout(_ o: Int) -> Int { field.valueBased ? field.s(o) : o }
    private func isLtr() -> Bool {
        guard let l = textLayoutResult, l.lineCount > 0 else { return true }
        return l.getParagraphDirection(inLayout(selection.end)) != .rtl
    }
    private func charOffset(_ offset: Int) -> Int { Swift.min(offset, length - 1) }
    private func getNextWordOffsetForLayout() -> Int {
        guard let l = textLayoutResult else { return length }
        var current = inLayout(selection.end)
        while current < length {
            let word = l.getWordBoundary(charOffset(current))
            if word.end > current { return fromLayout(word.end) }
            current += 1
        }
        return length
    }
    private func getPrevWordOffsetForLayout() -> Int {
        guard let l = textLayoutResult else { return 0 }
        var current = inLayout(selection.end)
        while current > 0 {
            let word = l.getWordBoundary(charOffset(current))
            if word.start < current { return fromLayout(word.start) }
            current -= 1
        }
        return 0
    }
    private func jumpByLinesOffset(_ lines: Int) -> Int {
        guard let l = textLayoutResult else { return lines < 0 ? Int.min : Int.max }
        let current = inLayout(selection.end)
        let x = field.preparedSelectionState.cachedX ?? l.getCursorRect(current).minX
        field.preparedSelectionState.cachedX = x
        let target = l.getLineForOffset(current) + lines
        if target < 0 { return Int.min }
        if target >= l.lineCount { return Int.max }
        let y = l.getLineBottom(target) - 1 / textScale
        if isLtr() && x >= l.getLineRight(target) || !isLtr() && x <= l.getLineLeft(target) { return fromLayout(l.getLineEnd(target, visibleEnd: true)) }
        return fromLayout(l.getOffsetForPosition(CGPoint(x: x, y: y)))
    }
    private func jumpByPagesOffset(_ pages: Int) -> Int {
        guard let l = textLayoutResult, l.lineCount > 0 else { return initialValue.end }
        let r = l.getCursorRect(inLayout(initialValue.end)).offsetBy(dx: 0, dy: CGFloat(pages) * visibleTextLayoutHeight)
        let separator = l.getLineBottom(l.getLineForVerticalPosition(r.minY))
        return fromLayout(l.getOffsetForPosition(CGPoint(x: r.minX, y: abs(r.minY - separator) > abs(r.maxY - separator) ? r.minY : r.maxY)))
    }
}
#endif
