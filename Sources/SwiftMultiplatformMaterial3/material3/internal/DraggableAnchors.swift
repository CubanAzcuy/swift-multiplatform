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
// Modified for SwiftMultiplatform: translated to Swift, without lookahead.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatform

extension Modifier {
    /// Sets the state's anchors from this layout's size and the room it has, and moves it to where the state is.
    __consuming func draggableAnchors<T: Hashable>(_ state: AnchoredDraggableState<T>, orientation: Orientation, anchors: @escaping (CGSize, Constraints) -> (DraggableAnchors<T>, T),
                                       file: StaticString, line: UInt, column: UInt) -> Modifier {
        let rtl = LocalLayoutDirection.current == .rtl
        return layout(file: file, line: line, column: column) { m, k in
            let p = m.measure(k), (new, target) = anchors(CGSize(width: p.width, height: p.height), k)
            state.updateAnchors(new, newTarget: target)
            // Without an offset yet (no anchors) the content isn't placed.
            return SwiftMultiplatform.layout(p.width, p.height) { _ in if !state.offset.isNaN { p.place(x: 0, y: 0) } }
        }.absoluteOffset {
            let o = state.offset.isNaN ? 0 : state.offset
            return orientation == .horizontal ? CGPoint(x: rtl ? -o : o, y: 0) : CGPoint(x: 0, y: o)
        }
    }
}
#endif
