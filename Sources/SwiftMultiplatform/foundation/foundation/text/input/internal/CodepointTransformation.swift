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
// Modified for SwiftMultiplatform: translated to Swift, as the two transformations the fields use.
#if canImport(UIKit) || os(Android) || os(Linux)

/// PasswordCodepointTransformation: one `mask` for every code point but the one at UTF-16 offset `reveal`, which shows.
/// The map is nil where offsets stay as they are (no surrogate pairs hidden).
func passwordCodepointTransformation(_ raw: String, _ mask: Character, reveal: Int) -> (String, OffsetMap?) {
    let dot = Array(String(mask).utf16)     // all of it: an emoji takes two units, some characters more
    var units: [UInt16] = [], edits: [(start: Int, old: Int, new: Int)] = []
    var i = 0
    for c in raw.unicodeScalars {
        let width = c.value > 0xFFFF ? 2 : 1
        if reveal >= i && reveal < i + width { units.append(contentsOf: String(c).utf16) }
        else {
            if width != dot.count { edits.append((units.count, width, dot.count)) }
            units.append(contentsOf: dot)
        }
        i += width
    }
    return (String(decoding: units, as: UTF16.self), edits.isEmpty ? nil : OffsetMap(edits: edits))
}

/// SingleLineCodepointTransformation: a line feed shows as a space, a carriage return as nothing (U+FEFF).
func singleLineCodepointTransformation(_ s: String) -> String {
    s.utf16.contains { $0 == 10 || $0 == 13 } ? String(decoding: s.utf16.map { $0 == 10 ? 32 : $0 == 13 ? 0xFEFF : $0 }, as: UTF16.self) : s
}
#endif
