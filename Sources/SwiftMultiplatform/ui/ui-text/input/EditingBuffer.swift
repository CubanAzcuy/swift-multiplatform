/*
 * Copyright 2019 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift: an array of UTF-16 units stands for the gap buffer.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// The text a keyboard's commands edit: the text, the selection and the part being composed. Offsets are UTF-16.
public final class EditingBuffer: CustomStringConvertible {
    static let NOWHERE = -1
    private var units: [UInt16]
    private(set) var selectionStart: Int
    private(set) var selectionEnd: Int
    private(set) var compositionStart = EditingBuffer.NOWHERE
    private(set) var compositionEnd = EditingBuffer.NOWHERE

    public init(text: AnnotatedString, selection: TextRange) {
        units = Array(text.text.utf16)
        selectionStart = selection.min; selectionEnd = selection.max
        precondition(selection.min >= 0 && selection.max <= units.count, "selection is outside of the text region \(units.count)")
    }
    convenience init(text: String, selection: TextRange) { self.init(text: AnnotatedString(text), selection: selection) }

    func hasComposition() -> Bool { compositionStart != Self.NOWHERE }
    var composition: TextRange? { hasComposition() ? TextRange(compositionStart, compositionEnd) : nil }
    var selection: TextRange { TextRange(selectionStart, selectionEnd) }
    var cursor: Int {
        get { selectionStart == selectionEnd ? selectionEnd : -1 }
        set { setSelection(newValue, newValue) }
    }
    subscript(index: Int) -> UInt16 { units[index] }
    var length: Int { units.count }

    private func check(_ start: Int, _ end: Int) {
        precondition(start >= 0 && start <= units.count, "start (\(start)) offset is outside of text region \(units.count)")
        precondition(end >= 0 && end <= units.count, "end (\(end)) offset is outside of text region \(units.count)")
    }
    func replace(_ start: Int, _ end: Int, _ text: String) {
        check(start, end)
        precondition(start <= end, "Do not set reversed range: \(start) > \(end)")
        let new = Array(text.utf16)
        units.replaceSubrange(start..<end, with: new)
        selectionStart = start + new.count; selectionEnd = start + new.count
        compositionStart = Self.NOWHERE; compositionEnd = Self.NOWHERE
    }
    func delete(_ start: Int, _ end: Int) {
        let deleted = TextRange(start, end)
        units.removeSubrange(deleted.min..<deleted.max)
        let newSelection = updateRangeAfterDelete(selection, deleted)
        selectionStart = newSelection.min; selectionEnd = newSelection.max
        if hasComposition() {
            let c = updateRangeAfterDelete(TextRange(compositionStart, compositionEnd), deleted)
            if c.collapsed { commitComposition() } else { compositionStart = c.min; compositionEnd = c.max }
        }
    }
    func setSelection(_ start: Int, _ end: Int) {
        check(start, end)
        precondition(start <= end, "Do not set reversed range: \(start) > \(end)")
        selectionStart = start; selectionEnd = end
    }
    func setComposition(_ start: Int, _ end: Int) {
        check(start, end)
        precondition(start < end, "Do not set reversed or empty range: \(start) > \(end)")
        compositionStart = start; compositionEnd = end
    }
    func cancelComposition() {
        replace(compositionStart, compositionEnd, "")
        compositionStart = Self.NOWHERE; compositionEnd = Self.NOWHERE
    }
    func commitComposition() { compositionStart = Self.NOWHERE; compositionEnd = Self.NOWHERE }
    public var description: String { String(decoding: units, as: UTF16.self) }
    func toAnnotatedString() -> AnnotatedString { AnnotatedString(description) }
}

func updateRangeAfterDelete(_ target: TextRange, _ deleted: TextRange) -> TextRange {
    var targetMin = target.min, targetMax = target.max
    if deleted.intersects(target) {
        if deleted.contains(target) { targetMin = deleted.min; targetMax = targetMin }
        else if target.contains(deleted) { targetMax -= deleted.length }
        else if deleted.contains(targetMin) { targetMin = deleted.min; targetMax -= deleted.length }
        else { targetMax = deleted.min }
    } else if targetMax > deleted.min {
        targetMin -= deleted.length; targetMax -= deleted.length
    }
    return TextRange(targetMin, targetMax)
}
#endif
