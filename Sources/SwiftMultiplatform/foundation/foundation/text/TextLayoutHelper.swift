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
// Modified for SwiftMultiplatform: translated to Swift: isPositionInsideSelection (the rest of the file is in BasicText and TextLayout).
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

extension TextLayoutResult {
    /// Whether `position`, in the text's coordinates, is on a selected character.
    func isPositionInsideSelection(_ position: CGPoint, _ selectionRange: TextRange?) -> Bool {
        guard let range = selectionRange, !range.collapsed else { return false }
        let length = layoutInput.text.length
        func isOffsetSelectedAndContainsPosition(_ offset: Int) -> Bool {
            offset >= range.min && offset < range.max && offset >= 0 && offset < length && getBoundingBox(offset).contains(position)
        }
        let offset = getOffsetForPosition(position)
        return isOffsetSelectedAndContainsPosition(offset) || isOffsetSelectedAndContainsPosition(offset - 1)
    }
}
#endif
