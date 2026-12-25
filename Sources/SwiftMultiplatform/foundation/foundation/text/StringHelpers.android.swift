/*
 * Copyright 2021 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift. Swift's grapheme clusters stand in for BreakIterator; no EmojiCompat.
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

extension String {
    /// The start of the grapheme before `index`; -1 at the start.
    func findPrecedingBreak(_ index: Int) -> Int {
        guard index > 0 else { return -1 }
        // The cluster that holds the unit before: from inside one, its own start.
        let i = String.Index(utf16Offset: Swift.min(index, utf16.count) - 1, in: self)
        return self.index(before: self.index(after: i)).utf16Offset(in: self)
    }
    /// The end of the grapheme at `index`; -1 at the end.
    func findFollowingBreak(_ index: Int) -> Int {
        let i = String.Index(utf16Offset: index, in: self)
        guard i < endIndex else { return -1 }
        return self.index(after: i).utf16Offset(in: self)
    }
    /// Backspace takes a whole emoji, but only the last code point of anything else (a letter's accent).
    func findCodePointOrEmojiStartBefore(_ index: Int, _ ifNotFound: Int) -> Int {
        guard index > 0 else { return ifNotFound }
        let from = findPrecedingBreak(index), c = self[String.Index(utf16Offset: from, in: self)]
        // A joined emoji has one of these; a joiner alone also stands in Indic conjuncts, which go a code point at a time.
        if c.unicodeScalars.contains(where: { $0.properties.isEmojiPresentation || $0.value == 0xFE0F }) { return from }
        return index - (c.unicodeScalars.last.map { $0.value > 0xFFFF ? 2 : 1 } ?? 1)
    }
}
#endif
