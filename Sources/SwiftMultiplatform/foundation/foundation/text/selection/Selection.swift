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
// Modified for SwiftMultiplatform: translated to Swift. 
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// Which handle of a selection (the cursor alone, or an end of it).
enum TextHandleKind: Int32 { case cursor = 0, start, end }

/// Information about the current Selection.
struct Selection: Equatable {
    /// Information about an anchor of the selection: the character at `offset` in the selectable `selectableId`.
    struct AnchorInfo: Equatable {
        var direction: ResolvedTextDirection
        var offset: Int
        var selectableId: Int64
    }
    var start: AnchorInfo
    var end: AnchorInfo
    /// The handles are crossed: `start` comes after `end` in the text.
    var handlesCrossed = false

    func merge(_ other: Selection?) -> Selection {
        guard let other else { return self }
        // If we have at least one handle crossed, the merged selection is crossed too.
        if handlesCrossed || other.handlesCrossed {
            return Selection(start: other.handlesCrossed ? other.start : other.end, end: handlesCrossed ? end : start, handlesCrossed: true)
        }
        return Selection(start: start, end: other.end, handlesCrossed: false)
    }
    func toTextRange() -> TextRange { TextRange(start.offset, end.offset) }
}
#endif
