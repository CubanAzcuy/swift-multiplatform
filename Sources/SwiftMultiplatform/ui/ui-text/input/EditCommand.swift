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
// Modified for SwiftMultiplatform: translated to Swift.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// One thing a keyboard does to the text.
public protocol EditCommand {
    func applyTo(_ buffer: EditingBuffer)
}

/// Where the cursor goes after `text` was put in: `newCursorPosition` counts from the text's end, or back from its start.
private func placeCursor(_ buffer: EditingBuffer, _ length: Int, _ newCursorPosition: Int) {
    let newCursor = buffer.cursor
    let at = newCursorPosition > 0 ? newCursor + newCursorPosition - 1 : newCursor + newCursorPosition - length
    buffer.cursor = min(max(at, 0), buffer.length)
}

public struct CommitTextCommand: EditCommand, Hashable, CustomStringConvertible {
    public let annotatedString: AnnotatedString
    public let newCursorPosition: Int
    public init(_ annotatedString: AnnotatedString, _ newCursorPosition: Int) { self.annotatedString = annotatedString; self.newCursorPosition = newCursorPosition }
    public init(_ text: String, _ newCursorPosition: Int) { self.init(AnnotatedString(text), newCursorPosition) }
    public var text: String { annotatedString.text }
    public func applyTo(_ buffer: EditingBuffer) {
        if buffer.hasComposition() { buffer.replace(buffer.compositionStart, buffer.compositionEnd, text) }
        else { buffer.replace(buffer.selectionStart, buffer.selectionEnd, text) }
        placeCursor(buffer, text.utf16.count, newCursorPosition)
    }
    public var description: String { "CommitTextCommand(text='\(text)', newCursorPosition=\(newCursorPosition))" }
}

public struct SetComposingRegionCommand: EditCommand, Hashable {
    public let start, end: Int
    public init(_ start: Int, _ end: Int) { self.start = start; self.end = end }
    public func applyTo(_ buffer: EditingBuffer) {
        if buffer.hasComposition() { buffer.commitComposition() }
        let a = min(max(start, 0), buffer.length), b = min(max(end, 0), buffer.length)
        if a != b { buffer.setComposition(min(a, b), max(a, b)) }
    }
}

public struct SetComposingTextCommand: EditCommand, Hashable, CustomStringConvertible {
    public let annotatedString: AnnotatedString
    public let newCursorPosition: Int
    public init(_ annotatedString: AnnotatedString, _ newCursorPosition: Int) { self.annotatedString = annotatedString; self.newCursorPosition = newCursorPosition }
    public init(_ text: String, _ newCursorPosition: Int) { self.init(AnnotatedString(text), newCursorPosition) }
    public var text: String { annotatedString.text }
    public func applyTo(_ buffer: EditingBuffer) {
        let length = text.utf16.count
        let start = buffer.hasComposition() ? buffer.compositionStart : buffer.selectionStart
        if buffer.hasComposition() { buffer.replace(buffer.compositionStart, buffer.compositionEnd, text) }
        else { buffer.replace(buffer.selectionStart, buffer.selectionEnd, text) }
        if length > 0 { buffer.setComposition(start, start + length) }
        placeCursor(buffer, length, newCursorPosition)
    }
    public var description: String { "SetComposingTextCommand(text='\(text)', newCursorPosition=\(newCursorPosition))" }
}

public struct DeleteSurroundingTextCommand: EditCommand, Hashable {
    public let lengthBeforeCursor, lengthAfterCursor: Int
    public init(_ lengthBeforeCursor: Int, _ lengthAfterCursor: Int) {
        precondition(lengthBeforeCursor >= 0 && lengthAfterCursor >= 0, "Expected lengthBeforeCursor and lengthAfterCursor to be non-negative")
        self.lengthBeforeCursor = lengthBeforeCursor; self.lengthAfterCursor = lengthAfterCursor
    }
    public func applyTo(_ buffer: EditingBuffer) {
        let (end, overflow) = buffer.selectionEnd.addingReportingOverflow(lengthAfterCursor)
        buffer.delete(buffer.selectionEnd, overflow ? buffer.length : min(end, buffer.length))
        buffer.delete(max(0, buffer.selectionStart - lengthBeforeCursor), buffer.selectionStart)
    }
}

public struct DeleteSurroundingTextInCodePointsCommand: EditCommand, Hashable {
    public let lengthBeforeCursor, lengthAfterCursor: Int
    public init(_ lengthBeforeCursor: Int, _ lengthAfterCursor: Int) {
        precondition(lengthBeforeCursor >= 0 && lengthAfterCursor >= 0, "Expected lengthBeforeCursor and lengthAfterCursor to be non-negative")
        self.lengthBeforeCursor = lengthBeforeCursor; self.lengthAfterCursor = lengthAfterCursor
    }
    public func applyTo(_ buffer: EditingBuffer) {
        func isPair(_ high: UInt16, _ low: UInt16) -> Bool { UTF16.isLeadSurrogate(high) && UTF16.isTrailSurrogate(low) }
        var before = 0
        for _ in 0..<min(lengthBeforeCursor, buffer.length) {
            before += 1
            if buffer.selectionStart > before {
                if isPair(buffer[buffer.selectionStart - before - 1], buffer[buffer.selectionStart - before]) { before += 1 }
            } else {
                before = buffer.selectionStart
                break
            }
        }
        var after = 0
        for _ in 0..<min(lengthAfterCursor, buffer.length) {
            after += 1
            if buffer.selectionEnd + after < buffer.length {
                if isPair(buffer[buffer.selectionEnd + after - 1], buffer[buffer.selectionEnd + after]) { after += 1 }
            } else {
                after = buffer.length - buffer.selectionEnd
                break
            }
        }
        buffer.delete(buffer.selectionEnd, buffer.selectionEnd + after)
        buffer.delete(buffer.selectionStart - before, buffer.selectionStart)
    }
}

public struct SetSelectionCommand: EditCommand, Hashable {
    public let start, end: Int
    public init(_ start: Int, _ end: Int) { self.start = start; self.end = end }
    public func applyTo(_ buffer: EditingBuffer) {
        let a = min(max(start, 0), buffer.length), b = min(max(end, 0), buffer.length)
        buffer.setSelection(min(a, b), max(a, b))
    }
}

public struct FinishComposingTextCommand: EditCommand, Hashable {
    public init() {}
    public func applyTo(_ buffer: EditingBuffer) { buffer.commitComposition() }
}

/// The offsets where graphemes begin and end around `at`, at least one on each side where the text has one. Only the piece
/// between two sure breaks is walked (between two ASCII units other than CR LF there always is one), so a key in a long text is cheap.
private func graphemeBreaks(_ buffer: EditingBuffer, around at: Int) -> [Int] {
    func sure(_ i: Int) -> Bool { i <= 0 || i >= buffer.length || buffer[i - 1] < 128 && buffer[i] < 128 && !(buffer[i - 1] == 13 && buffer[i] == 10) }
    var from = max(0, at - 1), to = min(buffer.length, at + 1)
    while !sure(from) { from -= 1 }
    while !sure(to) { to += 1 }
    var units: [UInt16] = []
    for i in from..<to { units.append(buffer[i]) }
    var breaks = [from]
    for c in String(decoding: units, as: UTF16.self) { breaks.append(breaks[breaks.count - 1] + c.utf16.count) }
    return breaks
}

public struct BackspaceCommand: EditCommand, Hashable {
    public init() {}
    public func applyTo(_ buffer: EditingBuffer) {
        if buffer.hasComposition() { buffer.delete(buffer.compositionStart, buffer.compositionEnd); return }
        if buffer.cursor == -1 {
            let start = buffer.selectionStart, end = buffer.selectionEnd
            buffer.cursor = buffer.selectionStart
            buffer.delete(start, end)
            return
        }
        if buffer.cursor == 0 { return }
        let previous = graphemeBreaks(buffer, around: buffer.cursor).last { $0 < buffer.cursor } ?? 0
        buffer.delete(previous, buffer.cursor)
    }
}

public struct MoveCursorCommand: EditCommand, Hashable {
    public let amount: Int
    public init(_ amount: Int) { self.amount = amount }
    public func applyTo(_ buffer: EditingBuffer) {
        if buffer.cursor == -1 { buffer.cursor = buffer.selectionStart }
        var cursor = buffer.selectionStart
        for _ in 0..<min(abs(amount), buffer.length + 1) {
            let breaks = graphemeBreaks(buffer, around: cursor)
            guard let next = amount > 0 ? breaks.first(where: { $0 > cursor }) : breaks.last(where: { $0 < cursor }) else { break }
            cursor = next
        }
        buffer.cursor = cursor
    }
}

public struct DeleteAllCommand: EditCommand, Hashable {
    public init() {}
    public func applyTo(_ buffer: EditingBuffer) { buffer.replace(0, buffer.length, "") }
}
#endif
