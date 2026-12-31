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
// Modified for SwiftMultiplatform: converted to Swift by script, values unchanged.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatform

enum SheetBottomTokens {
    static func dockedContainerColor(_ c: MaterialColorScheme) -> Color { c.surfaceContainerLow }
    static func dockedContainerShape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerExtraLargeTop) }
    static func dockedDragHandleColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static var dockedDragHandleHeight: CGFloat { 4 }
    static var dockedDragHandleWidth: CGFloat { 32 }
    static func dockedMinimizedContainerShape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerNone) }
    static var dockedModalContainerElevation: CGFloat { ElevationTokens.level1 }
    static var dockedStandardContainerElevation: CGFloat { ElevationTokens.level1 }
    static func focusIndicatorColor(_ c: MaterialColorScheme) -> Color { c.secondary }
}
#endif
