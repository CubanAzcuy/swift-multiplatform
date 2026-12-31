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
// Modified for SwiftMultiplatform: translated to Swift.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
import SwiftMultiplatform

public enum IconButtonDefaults {
    public static func iconButtonColors(containerColor: Color? = nil, contentColor: Color? = nil, disabledContainerColor: Color? = nil, disabledContentColor: Color? = nil) -> IconButtonColors {
        let c = LocalMaterialColorScheme.current
        let ink = contentColor ?? LocalContentColor.current
        return IconButtonColors(containerColor: containerColor ?? .clear,
            contentColor: ink,
            disabledContainerColor: disabledContainerColor ?? .clear,
            disabledContentColor: disabledContentColor ?? contentColor?.copy(alpha: StandardIconButtonTokens.disabledOpacity) ?? ink.copy(alpha: StandardIconButtonTokens.disabledOpacity))
    }
    public static func iconButtonVibrantColors(containerColor: Color? = nil, contentColor: Color? = nil, disabledContainerColor: Color? = nil, disabledContentColor: Color? = nil) -> IconButtonColors {
        let c = LocalMaterialColorScheme.current
        let ink = contentColor ?? StandardIconButtonTokens.color(c)
        return IconButtonColors(containerColor: containerColor ?? .clear,
            contentColor: ink,
            disabledContainerColor: disabledContainerColor ?? .clear,
            disabledContentColor: disabledContentColor ?? contentColor?.copy(alpha: StandardIconButtonTokens.disabledOpacity) ?? StandardIconButtonTokens.disabledColor(c).copy(alpha: StandardIconButtonTokens.disabledOpacity))
    }
    public static func iconToggleButtonColors(containerColor: Color? = nil, contentColor: Color? = nil, disabledContainerColor: Color? = nil, disabledContentColor: Color? = nil, checkedContainerColor: Color? = nil, checkedContentColor: Color? = nil) -> IconToggleButtonColors {
        let c = LocalMaterialColorScheme.current
        let ink = contentColor ?? LocalContentColor.current
        return IconToggleButtonColors(containerColor: containerColor ?? .clear,
            contentColor: ink,
            disabledContainerColor: disabledContainerColor ?? .clear,
            disabledContentColor: disabledContentColor ?? contentColor?.copy(alpha: StandardIconButtonTokens.disabledOpacity) ?? ink.copy(alpha: StandardIconButtonTokens.disabledOpacity),
            checkedContainerColor: checkedContainerColor ?? .clear,
            checkedContentColor: checkedContentColor ?? StandardIconButtonTokens.selectedColor(c))
    }
    public static func iconToggleButtonVibrantColors(containerColor: Color? = nil, contentColor: Color? = nil, disabledContainerColor: Color? = nil, disabledContentColor: Color? = nil, checkedContainerColor: Color? = nil, checkedContentColor: Color? = nil) -> IconToggleButtonColors {
        let c = LocalMaterialColorScheme.current
        let ink = contentColor ?? StandardIconButtonTokens.unselectedColor(c)
        return IconToggleButtonColors(containerColor: containerColor ?? .clear,
            contentColor: ink,
            disabledContainerColor: disabledContainerColor ?? .clear,
            disabledContentColor: disabledContentColor ?? contentColor?.copy(alpha: StandardIconButtonTokens.disabledOpacity) ?? StandardIconButtonTokens.disabledColor(c).copy(alpha: StandardIconButtonTokens.disabledOpacity),
            checkedContainerColor: checkedContainerColor ?? .clear,
            checkedContentColor: checkedContentColor ?? StandardIconButtonTokens.selectedColor(c))
    }
    public static func filledIconButtonColors(containerColor: Color? = nil, contentColor: Color? = nil, disabledContainerColor: Color? = nil, disabledContentColor: Color? = nil) -> IconButtonColors {
        let c = LocalMaterialColorScheme.current
        let given = [containerColor, contentColor, disabledContainerColor, disabledContentColor].contains { $0 != nil }
        let ink = contentColor ?? containerColor.map(contentColorFor) ?? (given ? LocalContentColor.current : FilledIconButtonTokens.color(c))
        return IconButtonColors(containerColor: containerColor ?? FilledIconButtonTokens.containerColor(c),
            contentColor: ink,
            disabledContainerColor: disabledContainerColor ?? FilledIconButtonTokens.disabledContainerColor(c).copy(alpha: FilledIconButtonTokens.disabledContainerOpacity),
            disabledContentColor: disabledContentColor ?? FilledIconButtonTokens.disabledColor(c).copy(alpha: FilledIconButtonTokens.disabledOpacity))
    }
    public static func filledIconToggleButtonColors(containerColor: Color? = nil, contentColor: Color? = nil, disabledContainerColor: Color? = nil, disabledContentColor: Color? = nil, checkedContainerColor: Color? = nil, checkedContentColor: Color? = nil) -> IconToggleButtonColors {
        let c = LocalMaterialColorScheme.current
        let given = [containerColor, contentColor, disabledContainerColor, disabledContentColor, checkedContainerColor, checkedContentColor].contains { $0 != nil }
        let ink = contentColor ?? FilledIconButtonTokens.unselectedColor(c)
        return IconToggleButtonColors(containerColor: containerColor ?? FilledIconButtonTokens.unselectedContainerColor(c),
            contentColor: ink,
            disabledContainerColor: disabledContainerColor ?? FilledIconButtonTokens.disabledContainerColor(c).copy(alpha: FilledIconButtonTokens.disabledContainerOpacity),
            disabledContentColor: disabledContentColor ?? FilledIconButtonTokens.disabledColor(c).copy(alpha: FilledIconButtonTokens.disabledOpacity),
            checkedContainerColor: checkedContainerColor ?? FilledIconButtonTokens.selectedContainerColor(c),
            checkedContentColor: checkedContentColor ?? checkedContainerColor.map(contentColorFor) ?? (given ? LocalContentColor.current : FilledIconButtonTokens.selectedColor(c)))
    }
    public static func filledTonalIconButtonColors(containerColor: Color? = nil, contentColor: Color? = nil, disabledContainerColor: Color? = nil, disabledContentColor: Color? = nil) -> IconButtonColors {
        let c = LocalMaterialColorScheme.current
        let given = [containerColor, contentColor, disabledContainerColor, disabledContentColor].contains { $0 != nil }
        let ink = contentColor ?? containerColor.map(contentColorFor) ?? (given ? LocalContentColor.current : FilledTonalIconButtonTokens.color(c))
        return IconButtonColors(containerColor: containerColor ?? FilledTonalIconButtonTokens.containerColor(c),
            contentColor: ink,
            disabledContainerColor: disabledContainerColor ?? FilledTonalIconButtonTokens.disabledContainerColor(c).copy(alpha: FilledTonalIconButtonTokens.disabledContainerOpacity),
            disabledContentColor: disabledContentColor ?? FilledTonalIconButtonTokens.disabledColor(c).copy(alpha: FilledTonalIconButtonTokens.disabledOpacity))
    }
    public static func filledTonalIconToggleButtonColors(containerColor: Color? = nil, contentColor: Color? = nil, disabledContainerColor: Color? = nil, disabledContentColor: Color? = nil, checkedContainerColor: Color? = nil, checkedContentColor: Color? = nil) -> IconToggleButtonColors {
        let c = LocalMaterialColorScheme.current
        let given = [containerColor, contentColor, disabledContainerColor, disabledContentColor, checkedContainerColor, checkedContentColor].contains { $0 != nil }
        let ink = contentColor ?? containerColor.map(contentColorFor) ?? (given ? LocalContentColor.current : FilledTonalIconButtonTokens.unselectedColor(c))
        return IconToggleButtonColors(containerColor: containerColor ?? FilledTonalIconButtonTokens.unselectedContainerColor(c),
            contentColor: ink,
            disabledContainerColor: disabledContainerColor ?? FilledTonalIconButtonTokens.disabledContainerColor(c).copy(alpha: FilledTonalIconButtonTokens.disabledContainerOpacity),
            disabledContentColor: disabledContentColor ?? FilledTonalIconButtonTokens.disabledColor(c).copy(alpha: FilledTonalIconButtonTokens.disabledOpacity),
            checkedContainerColor: checkedContainerColor ?? FilledTonalIconButtonTokens.selectedContainerColor(c),
            checkedContentColor: checkedContentColor ?? checkedContainerColor.map(contentColorFor) ?? (given ? LocalContentColor.current : FilledTonalIconButtonTokens.selectedColor(c)))
    }
    public static func outlinedIconButtonColors(containerColor: Color? = nil, contentColor: Color? = nil, disabledContainerColor: Color? = nil, disabledContentColor: Color? = nil) -> IconButtonColors {
        let c = LocalMaterialColorScheme.current
        let ink = contentColor ?? LocalContentColor.current
        return IconButtonColors(containerColor: containerColor ?? .clear,
            contentColor: ink,
            disabledContainerColor: disabledContainerColor ?? .clear,
            disabledContentColor: disabledContentColor ?? contentColor?.copy(alpha: OutlinedIconButtonTokens.disabledOpacity) ?? ink.copy(alpha: OutlinedIconButtonTokens.disabledOpacity))
    }
    public static func outlinedIconButtonVibrantColors(containerColor: Color? = nil, contentColor: Color? = nil, disabledContainerColor: Color? = nil, disabledContentColor: Color? = nil) -> IconButtonColors {
        let c = LocalMaterialColorScheme.current
        let ink = contentColor ?? OutlinedIconButtonTokens.color(c)
        return IconButtonColors(containerColor: containerColor ?? .clear,
            contentColor: ink,
            disabledContainerColor: disabledContainerColor ?? .clear,
            disabledContentColor: disabledContentColor ?? contentColor?.copy(alpha: OutlinedIconButtonTokens.disabledOpacity) ?? OutlinedIconButtonTokens.disabledColor(c).copy(alpha: OutlinedIconButtonTokens.disabledOpacity))
    }
    public static func outlinedIconToggleButtonColors(containerColor: Color? = nil, contentColor: Color? = nil, disabledContainerColor: Color? = nil, disabledContentColor: Color? = nil, checkedContainerColor: Color? = nil, checkedContentColor: Color? = nil) -> IconToggleButtonColors {
        let c = LocalMaterialColorScheme.current
        let given = [containerColor, contentColor, disabledContainerColor, disabledContentColor, checkedContainerColor, checkedContentColor].contains { $0 != nil }
        let ink = contentColor ?? LocalContentColor.current
        return IconToggleButtonColors(containerColor: containerColor ?? .clear,
            contentColor: ink,
            disabledContainerColor: disabledContainerColor ?? .clear,
            disabledContentColor: disabledContentColor ?? contentColor?.copy(alpha: OutlinedIconButtonTokens.disabledOpacity) ?? ink.copy(alpha: OutlinedIconButtonTokens.disabledOpacity),
            checkedContainerColor: checkedContainerColor ?? OutlinedIconButtonTokens.selectedContainerColor(c),
            checkedContentColor: checkedContentColor ?? checkedContainerColor.map(contentColorFor) ?? (given ? LocalContentColor.current : OutlinedIconButtonTokens.selectedColor(c)))
    }
    public static func outlinedIconToggleButtonVibrantColors(containerColor: Color? = nil, contentColor: Color? = nil, disabledContainerColor: Color? = nil, disabledContentColor: Color? = nil, checkedContainerColor: Color? = nil, checkedContentColor: Color? = nil) -> IconToggleButtonColors {
        let c = LocalMaterialColorScheme.current
        let given = [containerColor, contentColor, disabledContainerColor, disabledContentColor, checkedContainerColor, checkedContentColor].contains { $0 != nil }
        let ink = contentColor ?? OutlinedIconButtonTokens.unselectedColor(c)
        return IconToggleButtonColors(containerColor: containerColor ?? .clear,
            contentColor: ink,
            disabledContainerColor: disabledContainerColor ?? .clear,
            disabledContentColor: disabledContentColor ?? contentColor?.copy(alpha: OutlinedIconButtonTokens.disabledOpacity) ?? OutlinedIconButtonTokens.disabledColor(c).copy(alpha: OutlinedIconButtonTokens.disabledOpacity),
            checkedContainerColor: checkedContainerColor ?? OutlinedIconButtonTokens.selectedContainerColor(c),
            checkedContentColor: checkedContentColor ?? checkedContainerColor.map(contentColorFor) ?? (given ? LocalContentColor.current : OutlinedIconButtonTokens.selectedColor(c)))
    }

    public static func outlinedIconButtonBorder(enabled: Bool) -> BorderStroke { border(LocalContentColor.current, enabled) }
    public static func outlinedIconButtonVibrantBorder(enabled: Bool) -> BorderStroke { border(OutlinedIconButtonTokens.outlineColor(LocalMaterialColorScheme.current), enabled) }
    public static func outlinedIconToggleButtonBorder(enabled: Bool, checked: Bool) -> BorderStroke? { checked ? nil : outlinedIconButtonBorder(enabled: enabled) }
    public static func outlinedIconToggleButtonVibrantBorder(enabled: Bool, checked: Bool) -> BorderStroke? { checked ? nil : outlinedIconButtonVibrantBorder(enabled: enabled) }
    private static func border(_ c: Color, _ enabled: Bool) -> BorderStroke { BorderStroke(SmallIconButtonTokens.outlinedOutlineWidth, enabled ? c : c.copy(alpha: OutlinedIconButtonTokens.disabledOpacity)) }

    public static var standardShape: Shape { smallRoundShape }
    public static var filledShape: Shape { smallRoundShape }
    public static var outlinedShape: Shape { smallRoundShape }
    public static var extraSmallRoundShape: Shape { XSmallIconButtonTokens.containerShapeRound(LocalMaterialShapes.current) }
    public static var extraSmallSquareShape: Shape { XSmallIconButtonTokens.containerShapeSquare(LocalMaterialShapes.current) }
    public static var extraSmallPressedShape: Shape { XSmallIconButtonTokens.pressedContainerShape(LocalMaterialShapes.current) }
    public static var extraSmallSelectedRoundShape: Shape { XSmallIconButtonTokens.selectedContainerShapeRound(LocalMaterialShapes.current) }
    public static var extraSmallSelectedSquareShape: Shape { XSmallIconButtonTokens.selectedContainerShapeSquare(LocalMaterialShapes.current) }
    public static var smallRoundShape: Shape { SmallIconButtonTokens.containerShapeRound(LocalMaterialShapes.current) }
    public static var smallSquareShape: Shape { SmallIconButtonTokens.containerShapeSquare(LocalMaterialShapes.current) }
    public static var smallPressedShape: Shape { SmallIconButtonTokens.pressedContainerShape(LocalMaterialShapes.current) }
    public static var smallSelectedRoundShape: Shape { SmallIconButtonTokens.selectedContainerShapeRound(LocalMaterialShapes.current) }
    public static var smallSelectedSquareShape: Shape { SmallIconButtonTokens.selectedContainerShapeSquare(LocalMaterialShapes.current) }
    public static var mediumRoundShape: Shape { MediumIconButtonTokens.containerShapeRound(LocalMaterialShapes.current) }
    public static var mediumSquareShape: Shape { MediumIconButtonTokens.containerShapeSquare(LocalMaterialShapes.current) }
    public static var mediumPressedShape: Shape { MediumIconButtonTokens.pressedContainerShape(LocalMaterialShapes.current) }
    public static var mediumSelectedRoundShape: Shape { MediumIconButtonTokens.selectedContainerShapeRound(LocalMaterialShapes.current) }
    public static var mediumSelectedSquareShape: Shape { MediumIconButtonTokens.selectedContainerShapeSquare(LocalMaterialShapes.current) }
    public static var largeRoundShape: Shape { LargeIconButtonTokens.containerShapeRound(LocalMaterialShapes.current) }
    public static var largeSquareShape: Shape { LargeIconButtonTokens.containerShapeSquare(LocalMaterialShapes.current) }
    public static var largePressedShape: Shape { LargeIconButtonTokens.pressedContainerShape(LocalMaterialShapes.current) }
    public static var largeSelectedRoundShape: Shape { LargeIconButtonTokens.selectedContainerShapeRound(LocalMaterialShapes.current) }
    public static var largeSelectedSquareShape: Shape { LargeIconButtonTokens.selectedContainerShapeSquare(LocalMaterialShapes.current) }
    public static var extraLargeRoundShape: Shape { XLargeIconButtonTokens.containerShapeRound(LocalMaterialShapes.current) }
    public static var extraLargeSquareShape: Shape { XLargeIconButtonTokens.containerShapeSquare(LocalMaterialShapes.current) }
    public static var extraLargePressedShape: Shape { XLargeIconButtonTokens.pressedContainerShape(LocalMaterialShapes.current) }
    public static var extraLargeSelectedRoundShape: Shape { XLargeIconButtonTokens.selectedContainerShapeRound(LocalMaterialShapes.current) }
    public static var extraLargeSelectedSquareShape: Shape { XLargeIconButtonTokens.selectedContainerShapeSquare(LocalMaterialShapes.current) }

    public static func shapes(shape: Shape? = nil, pressedShape: Shape? = nil) -> IconButtonShapes { IconButtonShapes(shape: shape ?? smallRoundShape, pressedShape: pressedShape ?? smallPressedShape) }
    public static func toggleableShapes(shape: Shape? = nil, pressedShape: Shape? = nil, checkedShape: Shape? = nil) -> IconToggleButtonShapes {
        IconToggleButtonShapes(shape: shape ?? smallRoundShape, pressedShape: pressedShape ?? smallPressedShape, checkedShape: checkedShape ?? smallSelectedRoundShape)
    }

    public static var extraSmallIconSize: CGFloat { XSmallIconButtonTokens.iconSize }
    public static var smallIconSize: CGFloat { SmallIconButtonTokens.iconSize }
    public static var mediumIconSize: CGFloat { MediumIconButtonTokens.iconSize }
    public static var largeIconSize: CGFloat { LargeIconButtonTokens.iconSize }
    public static var extraLargeIconSize: CGFloat { XLargeIconButtonTokens.iconSize }

    public enum IconButtonWidthOption { case Narrow, Uniform, Wide }
    public static func extraSmallContainerSize(_ width: IconButtonWidthOption = .Uniform) -> CGSize {
        let space = width == .Narrow ? XSmallIconButtonTokens.narrowLeadingSpace + XSmallIconButtonTokens.narrowTrailingSpace : width == .Wide ? XSmallIconButtonTokens.wideLeadingSpace + XSmallIconButtonTokens.wideTrailingSpace : XSmallIconButtonTokens.defaultLeadingSpace * 2
        return CGSize(width: XSmallIconButtonTokens.iconSize + space, height: XSmallIconButtonTokens.containerHeight)
    }
    public static func smallContainerSize(_ width: IconButtonWidthOption = .Uniform) -> CGSize {
        let space = width == .Narrow ? SmallIconButtonTokens.narrowLeadingSpace + SmallIconButtonTokens.narrowTrailingSpace : width == .Wide ? SmallIconButtonTokens.wideLeadingSpace + SmallIconButtonTokens.wideTrailingSpace : SmallIconButtonTokens.defaultLeadingSpace * 2
        return CGSize(width: SmallIconButtonTokens.iconSize + space, height: SmallIconButtonTokens.containerHeight)
    }
    public static func mediumContainerSize(_ width: IconButtonWidthOption = .Uniform) -> CGSize {
        let space = width == .Narrow ? MediumIconButtonTokens.narrowLeadingSpace + MediumIconButtonTokens.narrowTrailingSpace : width == .Wide ? MediumIconButtonTokens.wideLeadingSpace + MediumIconButtonTokens.wideTrailingSpace : MediumIconButtonTokens.defaultLeadingSpace * 2
        return CGSize(width: MediumIconButtonTokens.iconSize + space, height: MediumIconButtonTokens.containerHeight)
    }
    public static func largeContainerSize(_ width: IconButtonWidthOption = .Uniform) -> CGSize {
        let space = width == .Narrow ? LargeIconButtonTokens.narrowLeadingSpace + LargeIconButtonTokens.narrowTrailingSpace : width == .Wide ? LargeIconButtonTokens.wideLeadingSpace + LargeIconButtonTokens.wideTrailingSpace : LargeIconButtonTokens.uniformLeadingSpace * 2
        return CGSize(width: LargeIconButtonTokens.iconSize + space, height: LargeIconButtonTokens.containerHeight)
    }
    public static func extraLargeContainerSize(_ width: IconButtonWidthOption = .Uniform) -> CGSize {
        let space = width == .Narrow ? XLargeIconButtonTokens.narrowLeadingSpace + XLargeIconButtonTokens.narrowTrailingSpace : width == .Wide ? XLargeIconButtonTokens.wideLeadingSpace + XLargeIconButtonTokens.wideTrailingSpace : XLargeIconButtonTokens.defaultLeadingSpace * 2
        return CGSize(width: XLargeIconButtonTokens.iconSize + space, height: XLargeIconButtonTokens.containerHeight)
    }
}
#endif
