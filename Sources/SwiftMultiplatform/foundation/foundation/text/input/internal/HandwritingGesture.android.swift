/*
 * Copyright 2024 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift. Kotlin hands over the gesture's kind and its areas in the view's pixels.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

#if os(Android) || os(Linux)
/// Android 14's handwriting gestures on a text field. The numbers are Kotlin's StatelessInputConnection's.
struct HandwritingGestureData {
    enum Kind: Int { case select = 0, delete, selectRange, deleteRange, joinOrSplit, insert, removeSpace }
    var kind: Kind
    var granularity = TextGranularity.Character
    /// Areas as left, top, right, bottom, and points as x, y; in root coordinates.
    var areas: [CGFloat]
    var text = ""
    var fallbackText: String?
}

/// What Kotlin answers the keyboard with.
enum HandwritingGestureResult: Int { case failed = 0, success = 1, fallback = 2 }

extension AndroidTextField {
    func performHandwritingGesture(_ g: HandwritingGestureData) -> HandwritingGestureResult {
        clearGesturePreview()
        guard editable, layout != nil, gesturesSeeTheValue else { return .failed }
        switch g.kind {
        case .select, .selectRange:
            let r = rangeForGesture(g)
            if r.collapsed { return fallback(g) }
            select(TextRange(s(r.min), s(r.max)))
            ui.toolbar = .selection
            return .success
        case .delete, .deleteRange:
            var r = rangeForGesture(g)
            if r.collapsed { return fallback(g) }
            if g.granularity == .Word { r = adjustHandwritingDeleteGestureRange(r, shownText) }
            replaceForGesture(r, "")
            return .success
        case .joinOrSplit:
            if !valueBased && offsetMap != nil { return .failed }
            let o = offsetForGesture(CGPoint(x: g.areas[0], y: g.areas[1]))
            guard o >= 0, let l = layout, !isBidiBoundary(l, o) else { return fallback(g) }
            let spaces = rangeOfWhitespaces(shownText, o)
            replaceForGesture(spaces, spaces.collapsed ? " " : "")
            return .success
        case .insert:
            let o = offsetForGesture(CGPoint(x: g.areas[0], y: g.areas[1]))
            // Only a value-based field asks for a change of direction there (Compose).
            guard o >= 0, let l = layout, !(valueBased && isBidiBoundary(l, o)) else { return fallback(g) }
            replaceForGesture(TextRange(o), g.text)
            return .success
        case .removeSpace:
            let range = rangeForRemoveSpace(CGPoint(x: g.areas[0], y: g.areas[1]), CGPoint(x: g.areas[2], y: g.areas[3]))
            if range.collapsed { return fallback(g) }
            guard let (span, new) = removingWhitespace(shownText, range) else { return fallback(g) }
            replaceForGesture(span, new)
            return .success
        }
    }

    /// Compose's value-based field takes no gesture while its VisualTransformation shows other text than the value's.
    private var gesturesSeeTheValue: Bool { !valueBased || shownText.sameCharacters(state.text) }

    /// The highlight of what a gesture would take, until it is done or given up.
    func previewHandwritingGesture(_ g: HandwritingGestureData) -> Bool {
        guard editable, layout != nil, gesturesSeeTheValue, [.select, .delete, .selectRange, .deleteRange].contains(g.kind) else { return false }
        let r = rangeForGesture(g)
        gesturePreview.value = r.collapsed ? nil : GesturePreview(range: r, deletion: g.kind == .delete || g.kind == .deleteRange)
        return true
    }
    func clearGesturePreview() { if gesturePreview.untrackedValue != nil { gesturePreview.value = nil } }

    private func fallback(_ g: HandwritingGestureData) -> HandwritingGestureResult {
        guard let text = g.fallbackText else { return .failed }
        editAsUser(restartIfChanged: false) { b in
            let at = b.selection
            b.composition = nil
            b.replace(at.min, at.max, text); b.selection = TextRange(at.min + text.utf16.count)
        }
        return .fallback
    }
    /// `range` is of the text as shown.
    private func replaceForGesture(_ range: TextRange, _ text: String) {
        let a = s(range.min), b = s(range.max)
        editAsUser(restartIfChanged: false) { buffer in
            buffer.replace(a, b, text); buffer.selection = TextRange(a + text.utf16.count)
        }
    }

    /// Root coordinates → the text's own.
    private func local(_ p: CGPoint) -> CGPoint {
        let q = textCoordinates?.unshown(p) ?? p
        return CGPoint(x: q.x - textOrigin.x, y: q.y - textOrigin.y)
    }
    private func rectRange(_ a: ArraySlice<CGFloat>, _ granularity: TextGranularity) -> TextRange {
        guard let l = layout, a.count == 4 else { return TextRange(0) }
        let i = a.startIndex
        let from = local(CGPoint(x: a[i], y: a[i + 1])), to = local(CGPoint(x: a[i + 2], y: a[i + 3]))
        return l.getRangeForRect(CGRect(x: from.x, y: from.y, width: to.x - from.x, height: to.y - from.y), granularity, .ContainsCenter)
    }
    private func rangeForGesture(_ g: HandwritingGestureData) -> TextRange {
        if g.kind == .select || g.kind == .delete { return rectRange(g.areas[...], g.granularity) }
        guard g.areas.count == 8 else { return TextRange(0) }
        let start = rectRange(g.areas[0..<4], g.granularity), end = rectRange(g.areas[4..<8], g.granularity)
        if start.collapsed || end.collapsed { return TextRange(0) }
        return TextRange(start.start, end.end)
    }
    /// The line a gesture at `p` (text coordinates) is on, or -1: further off than the margin.
    private func line(_ l: TextLayoutResult, _ p: CGPoint) -> Int {
        let margin = handwritingLineMargin, line = l.getLineForVerticalPosition(p.y)
        if p.y < l.getLineTop(line) - margin || p.y > l.getLineBottom(line) + margin { return -1 }
        if p.x < -margin || p.x > l.size.width + margin { return -1 }
        return line
    }
    private func offsetForGesture(_ root: CGPoint) -> Int {
        guard let l = layout else { return -1 }
        let p = local(root), n = line(l, p)
        if n == -1 { return -1 }
        return l.getOffsetForPosition(CGPoint(x: p.x, y: (l.getLineTop(n) + l.getLineBottom(n)) / 2))
    }
    private func rangeForRemoveSpace(_ start: CGPoint, _ end: CGPoint) -> TextRange {
        guard let l = layout else { return TextRange(0) }
        let a = local(start), b = local(end), first = line(l, a), last = line(l, b)
        if first == -1 && last == -1 { return TextRange(0) }
        let n = first == -1 ? last : last == -1 ? first : Swift.min(first, last)
        let middle = (l.getLineTop(n) + l.getLineBottom(n)) / 2
        return l.getRangeForRect(CGRect(x: Swift.min(a.x, b.x), y: middle - 0.1, width: abs(b.x - a.x), height: 0.2), .Character, .AnyOverlap)
    }
    private func isBidiBoundary(_ l: TextLayoutResult, _ offset: Int) -> Bool {
        let n = l.getLineForOffset(offset)
        if offset == l.getLineStart(n) || offset == l.getLineEnd(n) { return l.getParagraphDirection(offset) != l.getBidiRunDirection(offset) }
        return l.getBidiRunDirection(offset) != l.getBidiRunDirection(offset - 1)
    }
}
#endif

// What the gestures do with the string alone.
private func isNewline(_ c: Unicode.Scalar) -> Bool { c == "\n" || c == "\u{2028}" || c == "\u{2029}" }
/// Java's `Character.isWhitespace` and the no-break space, as Compose has it: the narrow and figure spaces stay.
private func isSpace(_ c: Unicode.Scalar) -> Bool {
    switch c.value {
    case 0x2007, 0x202F, 0x85: return false
    case 0x1C...0x1F: return true
    default: return c.properties.isWhitespace
    }
}
private func isSpaceExceptNewline(_ c: Unicode.Scalar) -> Bool { isSpace(c) && !isNewline(c) }
private func isPunctuation(_ c: Unicode.Scalar) -> Bool {
    switch c.properties.generalCategory {
    case .connectorPunctuation, .dashPunctuation, .closePunctuation, .finalPunctuation, .initialPunctuation, .otherPunctuation, .openPunctuation: return true
    default: return false
    }
}
/// The code point that ends before the UTF-16 offset `i`, and the one that starts there.
private func scalar(before i: Int, _ u: [UInt16]) -> Unicode.Scalar {
    if i >= 2, UTF16.isTrailSurrogate(u[i - 1]), UTF16.isLeadSurrogate(u[i - 2]) { return String(decoding: u[(i - 2)..<i], as: UTF16.self).unicodeScalars.first! }
    return Unicode.Scalar(u[i - 1]) ?? "\u{FFFD}"
}
private func scalar(at i: Int, _ u: [UInt16]) -> Unicode.Scalar {
    if i + 1 < u.count, UTF16.isLeadSurrogate(u[i]), UTF16.isTrailSurrogate(u[i + 1]) { return String(decoding: u[i...(i + 1)], as: UTF16.self).unicodeScalars.first! }
    return Unicode.Scalar(u[i]) ?? "\u{FFFD}"
}

/// A deleted word takes the spaces that would be left doubled or before punctuation.
func adjustHandwritingDeleteGestureRange(_ range: TextRange, _ text: String) -> TextRange {
    let u = Array(text.utf16)
    var start = range.start, end = range.end
    var before: Unicode.Scalar = start > 0 ? scalar(before: start, u) : "\n"
    var after: Unicode.Scalar = end < u.count ? scalar(at: end, u) : "\n"
    if isSpaceExceptNewline(before) && (isSpace(after) || isPunctuation(after)) {
        repeat {
            start -= before.utf16.count
            if start == 0 { break }
            before = scalar(before: start, u)
        } while isSpaceExceptNewline(before)
        return TextRange(start, end)
    }
    if isSpaceExceptNewline(after) && (isSpace(before) || isPunctuation(before)) {
        repeat {
            end += after.utf16.count
            if end == u.count { break }
            after = scalar(at: end, u)
        } while isSpaceExceptNewline(after)
        return TextRange(start, end)
    }
    return range
}

func rangeOfWhitespaces(_ text: String, _ offset: Int) -> TextRange {
    let u = Array(text.utf16)
    var start = offset, end = offset
    while start > 0 {
        let c = scalar(before: start, u)
        if !isSpace(c) { break }
        start -= c.utf16.count
    }
    while end < u.count {
        let c = scalar(at: end, u)
        if !isSpace(c) { break }
        end += c.utf16.count
    }
    return TextRange(start, end)
}

/// The part of `range` from its first space to its last, and what is left of it without them; nil: there are none.
func removingWhitespace(_ text: String, _ range: TextRange) -> (TextRange, String)? {
    let u = Array(text.utf16)
    var first = -1, last = -1, kept: [UInt16] = []
    for i in range.min..<range.max {
        if let c = Unicode.Scalar(u[i]), isSpace(c) {
            if first == -1 { first = i }
            last = i + 1
        } else if first != -1 {
            kept.append(u[i])
        }
    }
    guard first != -1 else { return nil }
    // What follows the last space stays outside the replaced part.
    kept.removeLast(range.max - last)
    return (TextRange(first, last), String(decoding: kept, as: UTF16.self))
}
#endif
