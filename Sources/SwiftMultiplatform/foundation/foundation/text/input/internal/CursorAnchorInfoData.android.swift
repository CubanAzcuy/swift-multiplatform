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
// Modified for SwiftMultiplatform: the Swift half of LegacyCursorAnchorInfoBuilder: what the field knows, as words for
// Kotlin's builder. Lengths are pixels, in the text's own coordinates.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation

extension AndroidTextField {
    /// Selection, composition, the field's and the decoration box's visible
    /// bounds, the insertion marker, the composing characters' boxes, the visible lines and, last, the square the matrix is made of.
    func cursorAnchorWords() -> [Int32] {
        guard let l = layout, textCoordinates != nil else { return [] }
        let px = textScale
        func f(_ v: CGFloat) -> Int32 { Int32(bitPattern: Float(v).bitPattern) }
        func local(_ r: CGRect) -> [Int32] {
            r.isNull || r.isEmpty ? [0, 0, 0, 0]
                : [f((r.minX - textOrigin.x) * px), f((r.minY - textOrigin.y) * px), f((r.maxX - textOrigin.x) * px), f((r.maxY - textOrigin.y) * px)]
        }
        let sel = TextRange(d(state.selection.min), d(state.selection.max))
        let comp = state.composition.map { TextRange(d($0.min), d($0.max)) }
        // What the keyboard counts in; the places are those of the text as shown (LegacyCursorAnchorInfoBuilder).
        let own = state.composition.map { TextRange(k($0.min), k($0.max)) }
        var out: [Int32] = [Int32(k(state.selection.min)), Int32(k(state.selection.max)), Int32(own?.min ?? -1), Int32(own?.max ?? -1)]
        out += local(visibleText)
        out += local(CGRect(origin: outerOrigin, size: outerSize))
        let cursor = l.getCursorRect(sel.min)
        let x = Swift.min(Swift.max(cursor.minX, 0), l.size.width)
        out += [f(x * px), f(cursor.minY * px), f(cursor.maxY * px), l.getBidiRunDirection(sel.min) == .rtl ? 1 : 0]
        let composing = valueBased ? own?.length ?? 0 : comp.map { Swift.min($0.max, l.length) - Swift.min($0.min, l.length) } ?? 0
        let count = Swift.min(Swift.max(composing, 0), 1000)
        out.append(Int32(count))
        if let comp {
            for i in 0..<count {
                let at = valueBased ? Swift.min(d((own?.min ?? 0) + i), Swift.max(l.length - 1, 0)) : comp.min + i, r = l.getBoundingBox(at)
                out += [f(r.minX * px), f(r.minY * px), f(r.maxX * px), f(r.maxY * px), l.getBidiRunDirection(at) == .rtl ? 1 : 0]
            }
        }
        var lines: [Int32] = []
        let shows = visibleText
        if !shows.isNull, !shows.isEmpty, l.lineCount > 0 {
            let first = l.getLineForVerticalPosition(shows.minY - textOrigin.y), last = l.getLineForVerticalPosition(shows.maxY - textOrigin.y)
            for i in first...Swift.max(first, Swift.min(last, first + 500)) {
                lines += [f(l.getLineLeft(i) * px), f(l.getLineTop(i) * px), f(l.getLineRight(i) * px), f(l.getLineBottom(i) * px)]
            }
        }
        out.append(Int32(lines.count / 4))
        // Where the layers around the field put a square at the text's origin, turned or slanted as they are: its side, then
        // its corners, top left, top right, bottom left, bottom right.
        var square = [f(100 * px)]
        for corner in [CGPoint(x: 0, y: 0), CGPoint(x: 100, y: 0), CGPoint(x: 0, y: 100), CGPoint(x: 100, y: 100)] {
            let at = shown(CGPoint(x: textOrigin.x + corner.x, y: textOrigin.y + corner.y))
            square += [f(at.x * px), f(at.y * px)]
        }
        return out + lines + square
    }
}
#endif
