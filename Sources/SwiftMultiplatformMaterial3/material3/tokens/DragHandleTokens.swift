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
// Modified for SwiftMultiplatform: converted to Swift by script, values unchanged.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatform

enum DragHandleTokens {
    static func color(_ c: MaterialColorScheme) -> Color { c.outline }
    static var containerWidth: CGFloat { 24 }
    static func draggedColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static var draggedElevation: CGFloat { ElevationTokens.level0 }
    static var draggedHeight: CGFloat { 52 }
    static func draggedShape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerMedium) }
    static var draggedWidth: CGFloat { 12 }
    static var elevation: CGFloat { ElevationTokens.level0 }
    static var height: CGFloat { 48 }
    static func pressedColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static var pressedElevation: CGFloat { ElevationTokens.level0 }
    static var pressedHeight: CGFloat { 52 }
    static func pressedShape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerMedium) }
    static var pressedWidth: CGFloat { 12 }
    static func shape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerFull) }
    static var width: CGFloat { 4 }
}
#endif
