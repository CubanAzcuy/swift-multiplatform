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

enum FabMenuBaselineTokens {
    static var closeButtonBetweenSpace: CGFloat { 8 }
    static var closeButtonContainerElevation: CGFloat { ElevationTokens.level3 }
    static var closeButtonContainerHeight: CGFloat { 56 }
    static func closeButtonContainerShape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerFull) }
    static var closeButtonContainerWidth: CGFloat { 56 }
    static var closeButtonIconSize: CGFloat { 20 }
    static var listItemBetweenSpace: CGFloat { 4 }
    static var listItemContainerElevation: CGFloat { ElevationTokens.level3 }
    static var listItemContainerHeight: CGFloat { 56 }
    static func listItemContainerShape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerFull) }
    static var listItemIconLabelSpace: CGFloat { 8 }
    static var listItemIconSize: CGFloat { 24 }
    static var listItemLeadingSpace: CGFloat { 24 }
    static var listItemTrailingSpace: CGFloat { 24 }
}
#endif
