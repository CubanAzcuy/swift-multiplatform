/*
 * Copyright 2021 The Android Open Source Project
 *
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 * http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 */
// Modified for SwiftMultiplatform: translated to Swift. Not here yet: the alignment lines of the part that is seen.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

/// The smallest size of something to touch; 0 turns it off.
public let LocalMinimumInteractiveComponentSize = staticCompositionLocalOf { CGFloat(48) }

public extension Modifier {
    /// At least 48 dp of room around something to touch, with it in the middle.
    func minimumInteractiveComponentSize(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> Modifier {
        let least = LocalMinimumInteractiveComponentSize.current
        guard least > 0 else { return self }
        return layout(file: file, line: line, column: column) { m, c in
            let p = m.measure(c), w = max(p.width, PixelGrid.round(least)), h = max(p.height, PixelGrid.round(least))
            return SwiftMultiplatform.layout(w, h, alignmentLines: [MinimumInteractiveLeftAlignmentLine: max(0, PixelGrid.round((PixelGrid.round(least) - p.width) / 2)),
                                                              MinimumInteractiveTopAlignmentLine: max(0, PixelGrid.round((PixelGrid.round(least) - p.height) / 2))]) { _ in p.place(x: PixelGrid.round((w - p.width) / 2), y: PixelGrid.round((h - p.height) / 2)) }
        }
    }
}

/// How far below the top, and right of the left edge, the visible part starts when `minimumInteractiveComponentSize` added space.
public let MinimumInteractiveTopAlignmentLine = HorizontalAlignmentLine(merger: { min($0, $1) })
public let MinimumInteractiveLeftAlignmentLine = VerticalAlignmentLine(merger: { min($0, $1) })
#endif
