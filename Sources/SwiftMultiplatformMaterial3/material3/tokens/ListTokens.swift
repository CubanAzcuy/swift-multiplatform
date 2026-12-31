/*
 * Copyright 2022 The Android Open Source Project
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

enum ListTokens {
    static func containerShape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerLarge) }
    static var dividerBottomSpace: CGFloat { 0 }
    static var dividerLeadingSpace: CGFloat { 16 }
    static var dividerTopSpace: CGFloat { 0 }
    static var dividerTrailingSpace: CGFloat { 16 }
    static func focusIndicatorColor(_ c: MaterialColorScheme) -> Color { c.secondary }
    static var itemBetweenSpace: CGFloat { 12 }
    static var itemBottomSpace: CGFloat { 10 }
    static func itemContainerColor(_ c: MaterialColorScheme) -> Color { c.surface }
    static var itemContainerElevation: CGFloat { ElevationTokens.level0 }
    static func itemContainerExpressiveShape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerExtraSmall) }
    static func itemContainerShape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerNone) }
    static func itemDisabledContainerExpressiveShape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerExtraSmall) }
    static func itemDisabledLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static var itemDisabledLabelTextOpacity: Float { 0.38 }
    static func itemDisabledLeadingIconColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static var itemDisabledLeadingIconOpacity: Float { 0.38 }
    static func itemDisabledOverlineColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static var itemDisabledOverlineOpacity: Float { 0.38 }
    static var itemDisabledStateLayerOpacity: Float { 0.1 }
    static func itemDisabledSupportingTextColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static var itemDisabledSupportingTextOpacity: Float { 0.38 }
    static func itemDisabledTrailingIconColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static var itemDisabledTrailingIconOpacity: Float { 0.38 }
    static var itemDraggedContainerElevation: CGFloat { ElevationTokens.level4 }
    static func itemDraggedContainerExpressiveShape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerLarge) }
    static func itemDraggedLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static func itemDraggedLeadingIconIconColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func itemDraggedTrailingIconIconColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func itemFocusLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static func itemFocusLeadingIconIconColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func itemFocusTrailingIconIconColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func itemFocusedContainerExpressiveShape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerLarge) }
    static func itemHoverLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static func itemHoverLeadingIconIconColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func itemHoverTrailingIconIconColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func itemHoveredContainerExpressiveShape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerMedium) }
    static func itemLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static func itemLabelTextFont(_ t: MaterialTypography) -> TextStyle { t.bodyLarge }
    static var itemLargeLeadingVideoHeight: CGFloat { 64 }
    static var itemLargeLeadingVideoWidth: CGFloat { 114 }
    static func itemLeadingAvatarColor(_ c: MaterialColorScheme) -> Color { c.primaryContainer }
    static func itemLeadingAvatarLabelColor(_ c: MaterialColorScheme) -> Color { c.onPrimaryContainer }
    static func itemLeadingAvatarLabelFont(_ t: MaterialTypography) -> TextStyle { t.titleMedium }
    static func itemLeadingAvatarShape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerFull) }
    static var itemLeadingAvatarSize: CGFloat { 40 }
    static func itemLeadingIconColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static var itemLeadingIconExpressiveSize: CGFloat { 20 }
    static var itemLeadingIconSize: CGFloat { 24 }
    static func itemLeadingImageExpressiveShape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerSmall) }
    static var itemLeadingImageHeight: CGFloat { 56 }
    static func itemLeadingImageShape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerNone) }
    static var itemLeadingImageWidth: CGFloat { 56 }
    static var itemLeadingSpace: CGFloat { 16 }
    static func itemLeadingVideoShape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerSmall) }
    static var itemLeadingVideoWidth: CGFloat { 100 }
    static var itemOneLineContainerHeight: CGFloat { 56 }
    static func itemOverlineColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func itemOverlineFont(_ t: MaterialTypography) -> TextStyle { t.labelSmall }
    static func itemPressedContainerExpressiveShape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerLarge) }
    static func itemPressedLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static func itemPressedLeadingIconIconColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func itemPressedTrailingIconIconColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func itemSegmentedContainerColor(_ c: MaterialColorScheme) -> Color { c.surface }
    static func itemSelectedContainerColor(_ c: MaterialColorScheme) -> Color { c.secondaryContainer }
    static func itemSelectedContainerExpressiveShape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerLarge) }
    static func itemSelectedContainerShape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerLarge) }
    static func itemSelectedDisabledContainerColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static func itemSelectedDisabledContainerExpressiveShape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerLarge) }
    static var itemSelectedDisabledContainerOpacity: Float { 0.38 }
    static func itemSelectedDisabledLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static var itemSelectedDisabledLabelTextOpacity: Float { 0.38 }
    static func itemSelectedDisabledLeadingIconColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static var itemSelectedDisabledLeadingIconOpacity: Float { 0.38 }
    static func itemSelectedDisabledOverlineColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static var itemSelectedDisabledOverlineOpacity: Float { 0.38 }
    static var itemSelectedDisabledStateLayerOpacity: Float { 0.1 }
    static func itemSelectedDisabledSupportingTextColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static var itemSelectedDisabledSupportingTextOpacity: Float { 0.38 }
    static func itemSelectedDisabledTrailingIconColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static var itemSelectedDisabledTrailingIconOpacity: Float { 0.38 }
    static func itemSelectedDisabledTrailingSupportingTextColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static var itemSelectedDisabledTrailingSupportingTextOpacity: Float { 0.38 }
    static func itemSelectedDraggedContainerExpressiveShape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerLarge) }
    static func itemSelectedDraggedLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSecondaryContainer }
    static func itemSelectedDraggedLeadingIconColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static func itemSelectedDraggedTrailingIconColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static func itemSelectedFocusLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSecondaryContainer }
    static func itemSelectedFocusLeadingIconColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static func itemSelectedFocusTrailingIconColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static func itemSelectedFocusedContainerExpressiveShape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerLarge) }
    static func itemSelectedHoverLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSecondaryContainer }
    static func itemSelectedHoverLeadingIconColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static func itemSelectedHoverTrailingIconColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static func itemSelectedHoveredContainerExpressiveShape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerLarge) }
    static func itemSelectedLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSecondaryContainer }
    static func itemSelectedLeadingIconColor(_ c: MaterialColorScheme) -> Color { c.onSecondaryContainer }
    static func itemSelectedOverlineColor(_ c: MaterialColorScheme) -> Color { c.onSecondaryContainer }
    static func itemSelectedPressedContainerExpressiveShape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerLarge) }
    static func itemSelectedPressedLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onSecondaryContainer }
    static func itemSelectedPressedLeadingIconColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static func itemSelectedPressedTrailingIconColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static func itemSelectedSupportingTextColor(_ c: MaterialColorScheme) -> Color { c.onSecondaryContainer }
    static func itemSelectedTrailingIconColor(_ c: MaterialColorScheme) -> Color { c.onSecondaryContainer }
    static func itemSelectedTrailingSupportingTextColor(_ c: MaterialColorScheme) -> Color { c.onSecondaryContainer }
    static var itemSmallLeadingVideoHeight: CGFloat { 56 }
    static var itemSmallLeadingVideoWidth: CGFloat { 100 }
    static func itemSupportingTextColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func itemSupportingTextFont(_ t: MaterialTypography) -> TextStyle { t.bodyMedium }
    static var itemThreeLineContainerHeight: CGFloat { 88 }
    static var itemTopSpace: CGFloat { 10 }
    static func itemTrailingIconColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static var itemTrailingIconExpressiveSize: CGFloat { 20 }
    static var itemTrailingIconSize: CGFloat { 24 }
    static var itemTrailingSpace: CGFloat { 16 }
    static func itemTrailingSupportingTextColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func itemTrailingSupportingTextFont(_ t: MaterialTypography) -> TextStyle { t.labelSmall }
    static var itemTwoLineContainerHeight: CGFloat { 72 }
    static func itemUnselectedTrailingIconColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static var segmentedGap: CGFloat { 2 }
}
#endif
