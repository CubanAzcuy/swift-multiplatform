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

/// The styles of a TextFieldState's text (`TextFieldState.textStyles`).
public struct TextFieldTextStyles: Equatable {
    let buffer: TextFieldStyleBuffer?
    let length: Int
    private func inRange(_ range: TextRange) -> [TextFieldStyleBuffer.Entry] {
        buffer?.getStyles(min(max(0, range.min), length), min(max(0, range.max), length)) ?? []
    }
    public func getSpanStyles(_ range: TextRange) -> [AnnotatedString.Range<SpanStyle>] {
        inRange(range).compactMap { e in (e.item as? SpanStyle).map { AnnotatedString.Range($0, start: e.start, end: e.end) } }
    }
    public func getParagraphStyles(_ range: TextRange) -> [AnnotatedString.Range<ParagraphStyle>] {
        inRange(range).compactMap { e in (e.item as? ParagraphStyle).map { AnnotatedString.Range($0, start: e.start, end: e.end) } }
    }
    public static func == (a: Self, b: Self) -> Bool {
        #if os(Android) || os(Linux)
        a.length == b.length && a.buffer == b.buffer
        #else
        // By the ranges in the text: where the last edit was is not a change of the styles.
        a.length == b.length && (a.buffer?.getAllStyles() ?? []) == (b.buffer?.getAllStyles() ?? [])
        #endif
    }
}
#endif
