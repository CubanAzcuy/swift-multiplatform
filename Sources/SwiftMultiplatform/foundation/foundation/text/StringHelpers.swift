/*
 * Copyright 2020 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift. Offsets are UTF-16.
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

extension String {
    func findParagraphStart(_ startIndex: Int) -> Int {
        let u = utf16
        var index = Swift.min(startIndex, u.count)
        while index >= 1 {
            if u[u.index(u.startIndex, offsetBy: index - 1)] == 10 { return index }
            index -= 1
        }
        return 0
    }
    func findParagraphEnd(_ startIndex: Int) -> Int {
        var index = 0
        for c in utf16 {
            if index >= startIndex && c == 10 { return index }
            index += 1
        }
        return index
    }
    func getParagraphBoundary(_ index: Int) -> TextRange { TextRange(findParagraphStart(index), findParagraphEnd(index)) }
}
#endif
