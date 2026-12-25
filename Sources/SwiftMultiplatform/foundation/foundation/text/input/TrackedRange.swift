/*
 * Copyright 2025 The Android Open Source Project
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

/// A style added with `addStyle(_:range:expandPolicy:)`, which moves with the text. Good inside the edit that made it.
public final class TrackedRange<T: Hashable> {
    let buffer: TextFieldStyleBuffer
    let handle: IntervalHandle
    init(_ buffer: TextFieldStyleBuffer, _ handle: IntervalHandle) { self.buffer = buffer; self.handle = handle }

    /// False once its text is deleted or `removeStyle` took it.
    public var isValid: Bool { buffer.isValid(handle) }
    /// Zero when it is not valid. Setting one that is not valid does nothing; an empty or reversed range is an error.
    public var textRange: TextRange {
        get { buffer.entry(handle).map { TextRange($0.start, $0.end) } ?? TextRange(0) }
        set {
            precondition(newValue.start < newValue.end, "TrackedRange's textRange cannot be collapsed or reversed, but was \(newValue)")
            if !buffer.sealed { buffer.setRange(handle, newValue.start, newValue.end) }
        }
    }
    public var expandPolicy: ExpandPolicy {
        get { buffer.entry(handle).map { ExpandPolicy($0.startExpands, $0.endExpands) } ?? .InsideOnly }
        set { if !buffer.sealed { buffer.setExpandPolicy(handle, newValue.startExpands, newValue.endExpands) } }
    }
}
public extension TrackedRange where T == SpanStyle {
    var spanStyle: SpanStyle {
        get { buffer.entry(handle)?.item as? SpanStyle ?? SpanStyle() }
        set { if !buffer.sealed { buffer.setItem(handle, AnyHashable(newValue)) } }
    }
}
public extension TrackedRange where T == ParagraphStyle {
    var paragraphStyle: ParagraphStyle {
        get { buffer.entry(handle)?.item as? ParagraphStyle ?? ParagraphStyle() }
        set { if !buffer.sealed { buffer.setItem(handle, AnyHashable(newValue)) } }
    }
}

/// Whether text typed at an end of a styled range takes the style.
public struct ExpandPolicy: Equatable, Sendable {
    let startExpands: Bool, endExpands: Bool
    init(_ startExpands: Bool, _ endExpands: Bool) { self.startExpands = startExpands; self.endExpands = endExpands }
    public static let InsideOnly = ExpandPolicy(false, false)
    public static let AtStart = ExpandPolicy(true, false)
    public static let AtEnd = ExpandPolicy(false, true)
    public static let AtBoth = ExpandPolicy(true, true)
}
#endif
