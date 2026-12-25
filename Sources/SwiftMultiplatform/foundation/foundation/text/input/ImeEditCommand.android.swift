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
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

// Translated to Swift from androidx.compose.foundation.text.input.internal.ImeEditCommand.android.kt (1.12.1).

/// What a keyboard may do to the text. Commands between beginBatchEdit and endBatchEdit are applied together.
final class ImeEditCommandScope {
    private unowned let field: AndroidTextField
    private var depth = 0
    private var commands: [(TextFieldBuffer) -> Void] = []
    init(_ field: AndroidTextField) { self.field = field }

    private func mapFromTransformed(_ r: TextRange) -> TextRange { (field.valueBased ? nil : field.offsetMap).map { TextRange($0.toSource(r.start), $0.toSource(r.end)) } ?? r }
    private func mapToTransformed(_ r: TextRange) -> TextRange { (field.valueBased ? nil : field.offsetMap).map { TextRange($0.toDisplay(r.start), $0.toDisplay(r.end)) } ?? r }

    func beginBatchEdit() -> Bool { depth += 1; return true }
    func edit(_ block: @escaping (TextFieldBuffer) -> Void) { _ = beginBatchEdit(); commands.append(block); _ = endBatchEdit() }
    /// True if there is still a batch ongoing.
    func endBatchEdit() -> Bool {
        depth -= 1
        if depth == 0, !commands.isEmpty {
            let run = commands; commands.removeAll()
            field.editAsUser(restartIfChanged: false) { b in run.forEach { $0(b) } }
        }
        return depth > 0
    }
    func closeConnection() { commands.removeAll(); depth = 0 }

    /// See InputConnection.commitText for the meaning of `newCursorPosition`.
    private static func cursor(_ b: TextFieldBuffer, _ length: Int, _ newCursorPosition: Int) {
        let c = b.selection.min
        let p = newCursorPosition > 0 ? c.addingReportingOverflow(newCursorPosition - 1) : c.addingReportingOverflow(newCursorPosition - length)
        b.selection = TextRange(min(max(0, p.overflow ? (newCursorPosition > 0 ? .max : 0) : p.partialValue), b.length))
    }

    func commitText(_ text: String, _ newCursorPosition: Int) {
        edit { b in
            if let c = b.composition { b.imeReplace(c.start, c.end, text) } else { b.imeReplace(b.selection.min, b.selection.max, text) }
            Self.cursor(b, text.utf16.count, newCursorPosition)
        }
    }
    func setComposingRegion(_ start: Int, _ end: Int) {
        edit { [self] b in
            b.composition = nil
            let r = mapFromTransformed(TextRange(max(0, start), max(0, end)))
            let s = min(r.min, b.length), e = min(r.max, b.length)
            if s != e { b.composition = TextRange(s, e) }
        }
    }
    func setComposingText(_ text: String, _ newCursorPosition: Int) {
        let styles = field.nextComposingStyles
        field.nextComposingStyles = []
        edit { [self] b in
            let n = text.utf16.count, from = b.composition?.start ?? b.selection.min
            if let c = b.composition { b.imeReplace(c.start, c.end, text) } else { b.imeReplace(from, b.selection.max, text) }
            if n > 0 { b.composition = TextRange(from, from + n) }
            // TextFieldBuffer.setComposition's annotations: kept with the range they are for.
            let kept = n > 0 && !styles.isEmpty ? ComposingStyles(range: TextRange(from, from + n), styles: styles) : nil
            if field.composingStyles.untrackedValue != kept { field.composingStyles.value = kept }
            Self.cursor(b, n, newCursorPosition)
        }
    }
    func deleteSurroundingText(_ before: Int, _ after: Int) {
        guard before >= 0, after >= 0 else { return }
        edit { [self] b in
            // The keyboard counts in the text it sees, which an OutputTransformation may have changed.
            func visible() -> Int { mapToTransformed(TextRange(b.length)).max }
            let sel = mapToTransformed(b.selection)
            let end = sel.max.addingReportingOverflow(after)
            let a = mapFromTransformed(TextRange(sel.max, min(end.overflow ? .max : end.partialValue, visible())))
            b.imeDelete(a.min, a.max)
            let p = mapFromTransformed(TextRange(max(0, sel.min - before), sel.min))
            b.imeDelete(p.min, p.max)
        }
    }
    func deleteSurroundingTextInCodePoints(_ before: Int, _ after: Int) {
        guard before >= 0, after >= 0 else { return }
        edit { b in
            // Read where needed: no copy of the whole text for each key.
            let u = b.text.utf16, count = u.count, sel = b.selection
            func unit(_ i: Int) -> UInt16 { u[u.index(u.startIndex, offsetBy: i)] }
            func pair(_ i: Int) -> Bool { UTF16.isLeadSurrogate(unit(i)) && UTF16.isTrailSurrogate(unit(i + 1)) }
            var back = 0, ahead = 0
            for _ in 0..<before {
                back += 1
                if sel.min > back { if pair(sel.min - back - 1) { back += 1 } } else { back = sel.min; break }
            }
            for _ in 0..<after {
                ahead += 1
                if sel.max + ahead < count { if pair(sel.max + ahead - 1) { ahead += 1 } } else { ahead = count - sel.max; break }
            }
            b.imeDelete(sel.max, sel.max + ahead)
            b.imeDelete(sel.min - back, sel.min)
        }
    }
    func finishComposingText() { edit { $0.composition = nil } }
    func setSelection(_ start: Int, _ end: Int) {
        edit { [self] b in
            let all = mapToTransformed(TextRange(0, b.length))
            b.selection = mapFromTransformed(TextRange(min(max(start, all.min), all.max), min(max(end, all.min), all.max)))
        }
    }
}

/// The looks a keyboard asked for on parts of the text it is composing (ranges from the composition's start).
struct ComposingStyles: Equatable {
    var range: TextRange
    var styles: [AnnotatedString.Range<SpanStyle>]

    /// StatelessInputConnection's toAnnotationList, as Kotlin sends it: `kind,start,end,value;`.
    static func decode(_ spans: String) -> [AnnotatedString.Range<SpanStyle>] {
        spans.split(separator: ";").compactMap { one in
            let f = one.split(separator: ",", omittingEmptySubsequences: false)
            guard f.count == 4, let kind = Int(f[0]), let start = Int(f[1]), let end = Int(f[2]), start >= 0, end > start else { return nil }
            let value = String(f[3]), number = Int32(value).map { Color(UInt32(bitPattern: $0)) }
            let style: SpanStyle
            switch kind {
            case 1: guard let number else { return nil }; style = SpanStyle(background: number)
            case 2: guard let number else { return nil }; style = SpanStyle(color: number)
            case 3: style = SpanStyle(textDecoration: .lineThrough)
            case 4:     // android.graphics.Typeface's BOLD, ITALIC and BOLD_ITALIC.
                switch value {
                case "1": style = SpanStyle(fontWeight: .bold)
                case "2": style = SpanStyle(fontStyle: .italic)
                case "3": style = SpanStyle(fontWeight: .bold, fontStyle: .italic)
                default: return nil
                }
            case 5:
                switch value {
                case "monospace": style = SpanStyle(fontFamily: .Monospace)
                case "serif": style = SpanStyle(fontFamily: .Serif)
                case "sans-serif": style = SpanStyle(fontFamily: .SansSerif)
                case "cursive": style = SpanStyle(fontFamily: .Cursive)
                default: return nil
                }
            case 6: style = SpanStyle(textDecoration: .underline)
            default: return nil
            }
            return AnnotatedString.Range(style, start: start, end: end)
        }
    }
}

extension TextFieldBuffer {
    /// Replaces a range, leaving what the old and new text have in common at both ends alone, from the left first.
    func imeReplace(_ start: Int, _ end: Int, _ text: String) {
        let lo = min(start, end), hi = max(start, end), new = Array(text.utf16), old = self.text.utf16
        var i = 0, a = lo, p = old.index(old.startIndex, offsetBy: lo)
        while a < hi, i < new.count, new[i] == old[p] { i += 1; a += 1; old.formIndex(after: &p) }
        var j = new.count, z = hi, q = old.index(old.startIndex, offsetBy: hi)
        while z > a, j > i, new[j - 1] == old[old.index(before: q)] { j -= 1; z -= 1; old.formIndex(before: &q) }
        // Swift strings hold no half surrogate pairs: never cut one in two.
        if i > 0, UTF16.isLeadSurrogate(new[i - 1]) { i -= 1; a -= 1 }
        if j < new.count, UTF16.isTrailSurrogate(new[j]) { j += 1; z += 1 }
        if a != z || i != j { replace(a, z, String(decoding: new[i..<j], as: UTF16.self)) } else { composition = nil }
        selection = TextRange(lo + new.count)
    }
    /// Deleting for the keyboard keeps its composition.
    func imeDelete(_ start: Int, _ end: Int) {
        let was = composition, lo = min(start, end), hi = max(start, end)
        delete(lo, hi)
        if let was {
            let r = adjustTextRange(was, lo, hi, 0)
            composition = r.collapsed ? nil : TextRange(r.min, r.max)
        }
    }
}

#endif
