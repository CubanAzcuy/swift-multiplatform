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
// Modified for SwiftMultiplatform: translated to Swift. The handles themselves are Kotlin's (AndroidTextFieldOverlays), so only the sizes and sides are here.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

let HandleWidth: CGFloat = 25, HandleHeight: CGFloat = 25

/// Just above the handle's point, which is the bottom of its line: inside the line.
func getAdjustedCoordinates(_ position: CGPoint) -> CGPoint { CGPoint(x: position.x, y: position.y - 1 / textScale) }

func isLeftSelectionHandle(_ isStartHandle: Bool, _ direction: ResolvedTextDirection, _ areHandlesCrossed: Bool) -> Bool {
    let ltr = direction == .ltr && !areHandlesCrossed || direction == .rtl && areHandlesCrossed
    return isStartHandle ? ltr : !ltr
}
#endif
