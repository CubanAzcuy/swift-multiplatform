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

extension TextLayoutResult {
    /// getBidiRunDirection, except on an empty line, which always says LTR: then the paragraph's direction.
    func getTextDirectionForOffset(_ offset: Int) -> ResolvedTextDirection {
        isOffsetAnEmptyLine(offset) ? getParagraphDirection(offset) : getBidiRunDirection(offset)
    }
    private func isOffsetAnEmptyLine(_ offset: Int) -> Bool {
        let length = layoutInput.text.length
        if length == 0 { return true }
        let line = getLineForOffset(offset)
        return (offset == 0 || line != getLineForOffset(offset - 1)) && (offset == length || line != getLineForOffset(offset + 1))
    }
}
#endif
