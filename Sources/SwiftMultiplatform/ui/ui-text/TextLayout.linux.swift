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
// Modified for SwiftMultiplatform: stands in for Android's StaticLayout in tests on Linux.
#if os(Linux)
import SwiftMultiplatformFoundation

/// A paragraph that starts with a Hebrew or Arabic letter runs from the right, all of it.
/// Every character is half an em wide, a line is the style's line height or 1.2 em, and lines break at spaces.
enum HeadlessText {
    struct Paragraph { var units: [UInt16]; var lines: [(left: Float, width: Float, top: Float, baseline: Float, bottom: Float, start: Int, end: Int)]; var char: Float, width: Float, rtl = false
        /// Where offset `a` of a line stands.
        func x(_ l: (left: Float, width: Float, top: Float, baseline: Float, bottom: Float, start: Int, end: Int), _ a: Int) -> Float {
            let d = Float(a - l.start) * char
            return rtl ? l.left + l.width - d : l.left + d
        }
    }
    nonisolated(unsafe) static var paragraphs: [Int32: Paragraph] = [:]
    nonisolated(unsafe) private static var next: Int32 = 1

    static func connect() {
        measureText = measure
        queryText = query
        querySelection = selection
    }
    /// One rectangle for each line the range touches: (line, left, right).
    private static func selection(_ id: Int32, _ start: Int32, _ end: Int32) -> [(line: Int, left: Float, right: Float)] {
        guard let p = paragraphs[id] else { return [] }
        return p.lines.enumerated().compactMap { i, l in
            let a = max(Int(start), l.start), b = min(Int(end), l.end)
            let from = p.x(l, a), to = p.x(l, b)
            return a < b ? (i, min(from, to), max(from, to)) : nil
        }
    }
    private static func measure(_ s: String, _ size: Float, _ weight: Int32, _ italic: Bool, _ width: Int32, _ maxLines: Int32, _ ellipsis: Bool, _ face: Int32, _ spans: [Int32], _ look: ParagraphLook) -> MeasuredText {
        let px = size * (look.fontScale > 0 ? look.fontScale : Float(TextLayouter.shared.fontScale)), char = px / 2
        let height = look.lineHeight > 0 ? look.lineHeight : px * 1.2
        let u = Array(s.utf16), most = width >= 0 ? max(1, Int(Float(width) / char)) : Int.max
        var breaks: [(start: Int, end: Int, shown: Int)] = [], start = 0, wrapped = false
        repeat {
            var end = start
            while end < u.count && u[end] != 10 { end += 1 }
            if end - start <= most {
                breaks.append((start, min(end + 1, u.count), end - start))
                if end == u.count { break }
                start = end + 1
                if start == u.count { breaks.append((start, start, 0)); break }
            } else {
                var cut = start + most
                while cut > start && u[cut] != 32 { cut -= 1 }
                let atSpace = u[cut] == 32
                if !atSpace { cut = start + most }
                breaks.append((start, atSpace ? cut + 1 : cut, cut - start))
                start = atSpace ? cut + 1 : cut; wrapped = true
                if start >= u.count { break }
            }
        } while true
        let exceeded = breaks.count > Int(maxLines)
        if exceeded { breaks.removeLast(breaks.count - Int(maxLines)) }
        var widest = breaks.map { Float($0.shown) * char }.max() ?? 0
        if wrapped && width >= 0 { widest = Float(width) }
        let rtl = u.first { $0 >= 0x41 && !(0x2000...0x2FFF).contains($0) }.map { (0x590...0x8FF).contains($0) } ?? false
        var align = look.bits >> 8 & 7
        if rtl && align < 2 { align = 3 }
        if align > 1 { widest = max(widest, Float(look.minWidth)); if width >= 0 { widest = min(widest, Float(width)) } }
        let lines = breaks.enumerated().map { i, b in
            let w = Float(b.shown) * char, top = Float(i) * height
            let left: Float = align == 4 ? (widest - w) / 2 : align == 3 || align == 6 ? widest - w : 0
            return (left: left, width: w, top: top, baseline: top + height * 0.8, bottom: top + height, start: b.start, end: b.end)
        }
        let id = next; next += 1
        paragraphs[id] = Paragraph(units: u, lines: lines, char: char, width: widest, rtl: rtl)
        return MeasuredText(id: id, width: widest, lines: lines, exceeded: exceeded)
    }
    private static func query(_ id: Int32, _ what: TextQuery, _ a: Int32, _ x: Float) -> Float {
        guard let p = paragraphs[id] else { return 0 }
        let a = Int(a), n = p.units.count
        func letter(_ i: Int) -> Bool { p.units[i] != 32 && p.units[i] != 10 }
        switch what {
        case .horizontal, .handle:
            guard let l = p.lines.last(where: { $0.start <= a }) else { return 0 }
            return p.x(l, a)
        case .offsetAt:
            guard p.lines.indices.contains(a) else { return 0 }
            let l = p.lines[a], end = l.end > l.start && p.units[l.end - 1] == 10 ? l.end - 1 : l.end
            return Float(min(max(l.start + Int(((p.rtl ? l.left + l.width - x : x - l.left) / p.char).rounded()), l.start), end))
        case .wordStart:
            var i = min(a, n)
            while i > 0 && letter(i - 1) { i -= 1 }
            return Float(i)
        case .wordEnd:
            var i = min(a, n)
            while i < n && letter(i) { i += 1 }
            return Float(i)
        case .width: return p.width
        case .rtl: return p.rtl ? 1 : 0
        case .longestWord:
            var most = 0, run = 0
            for u in p.units { run = u == 32 || u == 10 ? 0 : run + 1; most = max(most, run) }
            return Float(most) * p.char
        case .boxLeft, .boxRight:
            guard let l = p.lines.last(where: { $0.start <= a }) else { return 0 }
            return p.x(l, min(a + ((what == .boxRight) != p.rtl ? 1 : 0), l.end))
        }
    }
}
#endif
