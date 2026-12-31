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
// Modified for SwiftMultiplatform: translated to Swift.
#if os(Android) || os(Linux)
import SwiftMultiplatform
import SwiftMultiplatformMaterial3
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

extension CardDefaults {
    public static let ScrimBrush = Brush.verticalGradient([Color(28 / 255, 27 / 255, 31 / 255, 0), Color(28 / 255, 27 / 255, 31 / 255, 204 / 255)])
}

/// A card the remote can click, with content of your own.
public func Card(onClick: @escaping () -> Void, modifier: Modifier = .empty, onLongClick: (() -> Void)? = nil, shape: CardShape? = nil, colors: CardColors? = nil, scale: CardScale? = nil, border: CardBorder? = nil,
                 glow: CardGlow? = nil, interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [SameClosure(f: onClick), modifier, SameClosure(f: onLongClick), shape as Any, colors as Any, scale as Any, border as Any, glow as Any, interactionSource as Any,
                                              SameClosure(f: content)]) {
        Surface(onClick: onClick, modifier: modifier, onLongClick: onLongClick, shape: (shape ?? CardDefaults.shape()).toClickableSurfaceShape(), colors: (colors ?? CardDefaults.colors()).toClickableSurfaceColors(),
                scale: (scale ?? CardDefaults.scale()).toClickableSurfaceScale(), border: (border ?? CardDefaults.border()).toClickableSurfaceBorder(), glow: (glow ?? CardDefaults.glow()).toClickableSurfaceGlow(),
                interactionSource: interactionSource, file: file, line: line, column: column) { Column(content: content) }
    }
}

/// The picture above its title.
public func ClassicCard(onClick: @escaping () -> Void, image: @escaping () -> Void, title: @escaping () -> Void, modifier: Modifier = .empty, onLongClick: (() -> Void)? = nil,
                        subtitle: @escaping () -> Void = {}, description: @escaping () -> Void = {}, shape: CardShape? = nil, colors: CardColors? = nil, scale: CardScale? = nil, border: CardBorder? = nil,
                        glow: CardGlow? = nil, contentPadding: EdgeInsets = EdgeInsets(), interactionSource: MutableInteractionSource? = nil,
                        file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    Card(onClick: onClick, modifier: modifier, onLongClick: onLongClick, shape: shape, colors: colors, scale: scale, border: border, glow: glow, interactionSource: interactionSource,
         file: file, line: line, column: column) {
        Column(.padding(contentPadding)) {
            Box(contentAlignment: CardDefaults.ContentImageAlignment, content: image)
            Column { CardContent(title, subtitle, description) }
        }
    }
}

/// The title over the lower part of the picture, which gets darker there.
public func CompactCard(onClick: @escaping () -> Void, image: @escaping () -> Void, title: @escaping () -> Void, modifier: Modifier = .empty, onLongClick: (() -> Void)? = nil,
                        subtitle: @escaping () -> Void = {}, description: @escaping () -> Void = {}, shape: CardShape? = nil, colors: CardColors? = nil, scale: CardScale? = nil, border: CardBorder? = nil,
                        glow: CardGlow? = nil, scrimBrush: Brush = CardDefaults.ScrimBrush, interactionSource: MutableInteractionSource? = nil,
                        file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    Card(onClick: onClick, modifier: modifier, onLongClick: onLongClick, shape: shape, colors: colors ?? CardDefaults.compactCardColors(), scale: scale, border: border, glow: glow,
         interactionSource: interactionSource, file: file, line: line, column: column) {
        Box(contentAlignment: .bottomStart) {
            Box(.drawWithContent { $0.drawContent(); $0.drawRect(scrimBrush) }, contentAlignment: CardDefaults.ContentImageAlignment, content: image)
            Column { CardContent(title, subtitle, description) }
        }
    }
}

/// The picture beside its title.
public func WideClassicCard(onClick: @escaping () -> Void, image: @escaping () -> Void, title: @escaping () -> Void, modifier: Modifier = .empty, onLongClick: (() -> Void)? = nil,
                            subtitle: @escaping () -> Void = {}, description: @escaping () -> Void = {}, shape: CardShape? = nil, colors: CardColors? = nil, scale: CardScale? = nil, border: CardBorder? = nil,
                            glow: CardGlow? = nil, contentPadding: EdgeInsets = EdgeInsets(), interactionSource: MutableInteractionSource? = nil,
                            file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    Card(onClick: onClick, modifier: modifier, onLongClick: onLongClick, shape: shape, colors: colors, scale: scale, border: border, glow: glow, interactionSource: interactionSource,
         file: file, line: line, column: column) {
        Row(.padding(contentPadding)) {
            Box(contentAlignment: CardDefaults.ContentImageAlignment, content: image)
            Column { CardContent(title, subtitle, description) }
        }
    }
}

func CardContent(_ title: @escaping () -> Void, _ subtitle: @escaping () -> Void, _ description: @escaping () -> Void) {
    ProvideTextStyle(MaterialThemeValues.typography.titleMedium) { title() }
    ProvideTextStyle(MaterialThemeValues.typography.bodySmall) { Box(.graphicsLayer(alpha: SubtitleAlpha)) { subtitle() } }
    ProvideTextStyle(MaterialThemeValues.typography.bodySmall) { Box(.graphicsLayer(alpha: DescriptionAlpha)) { description() } }
}
private let SubtitleAlpha: CGFloat = 0.6, DescriptionAlpha: CGFloat = 0.8

public enum CardDefaults {
    static let ContentImageAlignment = Alignment.center
    static let ContainerShape = RoundedCornerShape(8)
    public static let SquareImageAspectRatio: CGFloat = 1
    public static let VerticalImageAspectRatio: CGFloat = 2 / 3
    public static let HorizontalImageAspectRatio: CGFloat = 16 / 9
    public static func shape(shape: Shape? = nil, focusedShape: Shape? = nil, pressedShape: Shape? = nil) -> CardShape {
        let shape = shape ?? ContainerShape
        let focusedShape = focusedShape ?? shape
        let pressedShape = pressedShape ?? shape
        return CardShape(shape: shape, focusedShape: focusedShape, pressedShape: pressedShape)
    }
    public static func colors(containerColor: Color? = nil, contentColor: Color? = nil, focusedContainerColor: Color? = nil, focusedContentColor: Color? = nil,
            pressedContainerColor: Color? = nil, pressedContentColor: Color? = nil) -> CardColors {
        let containerColor = containerColor ?? MaterialThemeValues.colorScheme.surfaceVariant
        let contentColor = contentColor ?? contentColorFor(containerColor)
        let focusedContainerColor = focusedContainerColor ?? containerColor
        let focusedContentColor = focusedContentColor ?? contentColorFor(focusedContainerColor)
        let pressedContainerColor = pressedContainerColor ?? focusedContainerColor
        let pressedContentColor = pressedContentColor ?? contentColorFor(pressedContainerColor)
        return CardColors(containerColor: containerColor, contentColor: contentColor, focusedContainerColor: focusedContainerColor, focusedContentColor: focusedContentColor,
                pressedContainerColor: pressedContainerColor, pressedContentColor: pressedContentColor)
    }
    public static func compactCardColors(containerColor: Color? = nil, contentColor: Color = Color.white, focusedContainerColor: Color? = nil, focusedContentColor: Color? = nil,
            pressedContainerColor: Color? = nil, pressedContentColor: Color? = nil) -> CardColors {
        let containerColor = containerColor ?? MaterialThemeValues.colorScheme.surfaceVariant
        let focusedContainerColor = focusedContainerColor ?? containerColor
        let focusedContentColor = focusedContentColor ?? contentColor
        let pressedContainerColor = pressedContainerColor ?? focusedContainerColor
        let pressedContentColor = pressedContentColor ?? focusedContentColor
        return CardColors(containerColor: containerColor, contentColor: contentColor, focusedContainerColor: focusedContainerColor, focusedContentColor: focusedContentColor,
                pressedContainerColor: pressedContainerColor, pressedContentColor: pressedContentColor)
    }
    public static func scale(scale: CGFloat = 1, focusedScale: CGFloat = 1.1, pressedScale: CGFloat? = nil) -> CardScale {
        let pressedScale = pressedScale ?? scale
        return CardScale(scale: scale, focusedScale: focusedScale, pressedScale: pressedScale)
    }
    public static func border(border: Border = Border.None, focusedBorder: Border? = nil, pressedBorder: Border? = nil) -> CardBorder {
        let focusedBorder = focusedBorder ?? Border(border: BorderStroke(3, MaterialThemeValues.colorScheme.border), shape: ContainerShape)
        let pressedBorder = pressedBorder ?? focusedBorder
        return CardBorder(border: border, focusedBorder: focusedBorder, pressedBorder: pressedBorder)
    }
    public static func glow(glow: Glow = Glow.None, focusedGlow: Glow? = nil, pressedGlow: Glow? = nil) -> CardGlow {
        let focusedGlow = focusedGlow ?? glow
        let pressedGlow = pressedGlow ?? glow
        return CardGlow(glow: glow, focusedGlow: focusedGlow, pressedGlow: pressedGlow)
    }
}

extension CardColors {
    func toClickableSurfaceColors() -> ClickableSurfaceColors {
        return ClickableSurfaceColors(containerColor: containerColor, contentColor: contentColor, focusedContainerColor: focusedContainerColor,
                focusedContentColor: focusedContentColor, pressedContainerColor: pressedContainerColor, pressedContentColor: pressedContentColor,
                disabledContainerColor: containerColor, disabledContentColor: contentColor)
    }
}

extension CardShape {
    func toClickableSurfaceShape() -> ClickableSurfaceShape {
        return ClickableSurfaceShape(shape: shape, focusedShape: focusedShape, pressedShape: pressedShape, disabledShape: shape, focusedDisabledShape: shape)
    }
}

extension CardScale {
    func toClickableSurfaceScale() -> ClickableSurfaceScale {
        return ClickableSurfaceScale(scale: scale, focusedScale: focusedScale, pressedScale: pressedScale, disabledScale: scale, focusedDisabledScale: scale)
    }
}

extension CardBorder {
    func toClickableSurfaceBorder() -> ClickableSurfaceBorder {
        return ClickableSurfaceBorder(border: border, focusedBorder: focusedBorder, pressedBorder: pressedBorder, disabledBorder: border, focusedDisabledBorder: border)
    }
}

extension CardGlow {
    func toClickableSurfaceGlow() -> ClickableSurfaceGlow { ClickableSurfaceGlow(glow: glow, focusedGlow: focusedGlow, pressedGlow: pressedGlow) }
}
#endif
