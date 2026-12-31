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
// Modified for SwiftMultiplatform: converted to Swift by script, values unchanged.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatform

enum SegmentedMenuTokens {
    static var activeContainerShape: CGFloat { 24 }
    static var containerElevation: CGFloat { ElevationTokens.level2 }
    static func containerShape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerLarge) }
    static func groupContainerColor(_ c: MaterialColorScheme) -> Color { c.surfaceContainerLow }
    static var groupPadding: CGFloat { 4 }
    static func groupShape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerSmall) }
    static var horizontalContainerBottomSpace: CGFloat { 8 }
    static var horizontalContainerTopSpace: CGFloat { 8 }
    static var horizontalIconOnlyItemBottomSpace: CGFloat { 16 }
    static var horizontalIconOnlyItemLeadingSpace: CGFloat { 16 }
    static func horizontalIconOnlyItemSelectedShape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerFull) }
    static var horizontalIconOnlyItemTopSpace: CGFloat { 16 }
    static var horizontalIconOnlyItemTrailingSpace: CGFloat { 16 }
    static var horizontalIconOnlySegmentedGap: CGFloat { 4 }
    static var horizontalItemBetweenSpace: CGFloat { 12 }
    static var horizontalItemBottomSpace: CGFloat { 6 }
    static func horizontalItemFocusedShape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerMedium) }
    static func horizontalItemHoveredShape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerMedium) }
    static var horizontalItemLeadingSpace: CGFloat { 12 }
    static func horizontalItemPressedShape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerMedium) }
    static func horizontalItemSelectedFocusedShape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerFull) }
    static func horizontalItemSelectedHoveredShape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerFull) }
    static func horizontalItemSelectedPressedShape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerFull) }
    static var horizontalItemTopSpace: CGFloat { 6 }
    static var horizontalItemTrailingSpace: CGFloat { 12 }
    static var horizontalSegmentedGap: CGFloat { 2 }
    static func inactiveContainerShape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerSmall) }
    static var item: CGFloat { 44 }
    static var itemBetweenSpace: CGFloat { 12 }
    static var itemBottomSpace: CGFloat { 8 }
    static func itemFirstChildInnerCornerCornerSize(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerExtraSmall) }
    static func itemFirstChildShape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerMedium) }
    static func itemFocusIndicatorColor(_ c: MaterialColorScheme) -> Color { c.secondary }
    static func itemLabelTextFont(_ t: MaterialTypography) -> TextStyle { t.bodyLarge }
    static func itemLastChildInnerCornerCornerSize(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerExtraSmall) }
    static func itemLastChildShape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerMedium) }
    static var itemLeadingIconSize: CGFloat { 20 }
    static var itemLeadingSpace: CGFloat { 16 }
    static func itemSelectedShape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerMedium) }
    static func itemShape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerExtraSmall) }
    static func itemSupportingTextFont(_ t: MaterialTypography) -> TextStyle { t.bodyMedium }
    static var itemTopSpace: CGFloat { 8 }
    static var itemTrailingIconSize: CGFloat { 20 }
    static var itemTrailingSpace: CGFloat { 16 }
    static func itemTrailingSupportingTextFont(_ t: MaterialTypography) -> TextStyle { t.labelSmall }
    static var segmentedGap: CGFloat { 2 }
}
#endif
