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

enum LargeIconButtonTokens {
    static var containerHeight: CGFloat { 96 }
    static func containerShapeRound(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerFull) }
    static func containerShapeSquare(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerExtraLarge) }
    static var iconSize: CGFloat { 32 }
    static var narrowLeadingSpace: CGFloat { 16 }
    static var narrowTrailingSpace: CGFloat { 16 }
    static var outlinedOutlineWidth: CGFloat { 2 }
    static func pressedContainerShape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerLarge) }
    static func selectedContainerShapeRound(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerExtraLarge) }
    static func selectedContainerShapeSquare(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerFull) }
    static var uniformLeadingSpace: CGFloat { 32 }
    static var uniformTrailingSpace: CGFloat { 32 }
    static var wideLeadingSpace: CGFloat { 48 }
    static var wideTrailingSpace: CGFloat { 48 }
}
#endif
