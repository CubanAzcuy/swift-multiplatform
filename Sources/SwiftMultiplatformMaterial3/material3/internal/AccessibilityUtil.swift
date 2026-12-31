/*
 * Copyright 2024 The Android Open Source Project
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
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatform

extension Modifier {
    __consuming func increaseVerticalSemanticsBounds() -> Modifier { increaseSemanticsBounds(vertical: true) }
    /// A frame 10 bigger at both ends for screen readers, without taking more room.
    __consuming func increaseSemanticsBounds(vertical: Bool) -> Modifier {
        layout { measurable, c in
            let pad = PixelGrid.dimension(10) * 2, w = vertical ? 0 : pad, h = vertical ? pad : 0
            let p = measurable.measure(Constraints(minW: c.minW + w, maxW: c.maxW + w, minH: c.minH + h, maxH: c.maxH + h))
            return SwiftMultiplatform.layout(p.width - w, p.height - h) { _ in p.place(x: -w / 2, y: -h / 2) }
        }.semantics(mergeDescendants: true) { _ in }.padding(horizontal: vertical ? 0 : 10, vertical: vertical ? 10 : 0)
    }
}
#endif
