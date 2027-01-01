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
// Modified for SwiftMultiplatform: translated to Swift.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
import SwiftMultiplatform

/// The colours of a card and its content, enabled and not.
public struct CardColors: Equatable {
    public var containerColor, contentColor, disabledContainerColor, disabledContentColor: Color
    public init(containerColor: Color, contentColor: Color, disabledContainerColor: Color, disabledContentColor: Color) {
        self.containerColor = containerColor; self.contentColor = contentColor; self.disabledContainerColor = disabledContainerColor; self.disabledContentColor = disabledContentColor
    }
    public func copy(containerColor: Color? = nil, contentColor: Color? = nil, disabledContainerColor: Color? = nil, disabledContentColor: Color? = nil) -> CardColors {
        CardColors(containerColor: containerColor ?? self.containerColor, contentColor: contentColor ?? self.contentColor,
                   disabledContainerColor: disabledContainerColor ?? self.disabledContainerColor, disabledContentColor: disabledContentColor ?? self.disabledContentColor)
    }
}

/// A filled card.
@_disfavoredOverload
public func Card(_ modifier: Modifier = .empty, shape: Shape? = nil, colors: CardColors? = nil, elevation: ComponentElevation? = nil, border: BorderStroke? = nil,
                 file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [modifier, shape as Any, colors as Any, elevation as Any, border as Any, SameClosure(f: content)]) {
        let c = colors ?? CardDefaults.cardColors(), e = elevation ?? CardDefaults.cardElevation()
        Surface(modifier, shape: shape ?? CardDefaults.shape, color: c.containerColor, contentColor: c.contentColor, shadowElevation: e.defaultElevation,
                border: border, file: file, line: line, column: column) { Column(content: content) }
    }
}
/// A filled card. It can be clicked.
@_disfavoredOverload
public func Card(onClick: @escaping () -> Void, modifier: Modifier = .empty, enabled: Bool = true, shape: Shape? = nil, colors: CardColors? = nil, elevation: ComponentElevation? = nil, border: BorderStroke? = nil,
                 interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [SameClosure(f: onClick), modifier, enabled, shape as Any, colors as Any, elevation as Any, border as Any, interactionSource as Any, SameClosure(f: content)]) {
        let own = remember(file: file, line: line, column: column) { MutableInteractionSource() }, source = interactionSource ?? own
        let c = colors ?? CardDefaults.cardColors(), e = elevation ?? CardDefaults.cardElevation()
        Surface(onClick: onClick, modifier: modifier, enabled: enabled, shape: shape ?? CardDefaults.shape, color: enabled ? c.containerColor : c.disabledContainerColor,
                contentColor: enabled ? c.contentColor : c.disabledContentColor, shadowElevation: e.shadowElevation(enabled: enabled, source, file: file, line: line, column: column),
                border: border, interactionSource: source, file: file, line: line, column: column) { Column(content: content) }
    }
}

/// A card with a shadow.
public func ElevatedCard(_ modifier: Modifier = .empty, shape: Shape? = nil, colors: CardColors? = nil, elevation: ComponentElevation? = nil, border: BorderStroke? = nil,
                         file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [modifier, shape as Any, colors as Any, elevation as Any, border as Any, SameClosure(f: content)]) {
        let c = colors ?? CardDefaults.elevatedCardColors(), e = elevation ?? CardDefaults.elevatedCardElevation()
        Surface(modifier, shape: shape ?? CardDefaults.elevatedShape, color: c.containerColor, contentColor: c.contentColor, shadowElevation: e.defaultElevation,
                border: border, file: file, line: line, column: column) { Column(content: content) }
    }
}
/// A card with a shadow. It can be clicked.
public func ElevatedCard(onClick: @escaping () -> Void, modifier: Modifier = .empty, enabled: Bool = true, shape: Shape? = nil, colors: CardColors? = nil, elevation: ComponentElevation? = nil, border: BorderStroke? = nil,
                         interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [SameClosure(f: onClick), modifier, enabled, shape as Any, colors as Any, elevation as Any, border as Any, interactionSource as Any, SameClosure(f: content)]) {
        let own = remember(file: file, line: line, column: column) { MutableInteractionSource() }, source = interactionSource ?? own
        let c = colors ?? CardDefaults.elevatedCardColors(), e = elevation ?? CardDefaults.elevatedCardElevation()
        Surface(onClick: onClick, modifier: modifier, enabled: enabled, shape: shape ?? CardDefaults.elevatedShape, color: enabled ? c.containerColor : c.disabledContainerColor,
                contentColor: enabled ? c.contentColor : c.disabledContentColor, shadowElevation: e.shadowElevation(enabled: enabled, source, file: file, line: line, column: column),
                border: border, interactionSource: source, file: file, line: line, column: column) { Column(content: content) }
    }
}

/// A card with a line around it.
public func OutlinedCard(_ modifier: Modifier = .empty, shape: Shape? = nil, colors: CardColors? = nil, elevation: ComponentElevation? = nil, border: BorderStroke? = nil,
                         file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [modifier, shape as Any, colors as Any, elevation as Any, border as Any, SameClosure(f: content)]) {
        let c = colors ?? CardDefaults.outlinedCardColors(), e = elevation ?? CardDefaults.outlinedCardElevation()
        Surface(modifier, shape: shape ?? CardDefaults.outlinedShape, color: c.containerColor, contentColor: c.contentColor, shadowElevation: e.defaultElevation,
                border: border ?? CardDefaults.outlinedCardBorder(enabled: true), file: file, line: line, column: column) { Column(content: content) }
    }
}
/// A card with a line around it. It can be clicked.
public func OutlinedCard(onClick: @escaping () -> Void, modifier: Modifier = .empty, enabled: Bool = true, shape: Shape? = nil, colors: CardColors? = nil, elevation: ComponentElevation? = nil, border: BorderStroke? = nil,
                         interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [SameClosure(f: onClick), modifier, enabled, shape as Any, colors as Any, elevation as Any, border as Any, interactionSource as Any, SameClosure(f: content)]) {
        let own = remember(file: file, line: line, column: column) { MutableInteractionSource() }, source = interactionSource ?? own
        let c = colors ?? CardDefaults.outlinedCardColors(), e = elevation ?? CardDefaults.outlinedCardElevation()
        Surface(onClick: onClick, modifier: modifier, enabled: enabled, shape: shape ?? CardDefaults.outlinedShape, color: enabled ? c.containerColor : c.disabledContainerColor,
                contentColor: enabled ? c.contentColor : c.disabledContentColor, shadowElevation: e.shadowElevation(enabled: enabled, source, file: file, line: line, column: column),
                border: border ?? CardDefaults.outlinedCardBorder(enabled: enabled), interactionSource: source, file: file, line: line, column: column) { Column(content: content) }
    }
}

public enum CardDefaults {
    public static var shape: Shape { FilledCardTokens.containerShape(LocalMaterialShapes.current) }
    public static var elevatedShape: Shape { ElevatedCardTokens.containerShape(LocalMaterialShapes.current) }
    public static var outlinedShape: Shape { OutlinedCardTokens.containerShape(LocalMaterialShapes.current) }

    public static func cardElevation(defaultElevation: CGFloat? = nil, pressedElevation: CGFloat? = nil, focusedElevation: CGFloat? = nil, hoveredElevation: CGFloat? = nil, draggedElevation: CGFloat? = nil, disabledElevation: CGFloat? = nil) -> ComponentElevation {
        ComponentElevation(defaultElevation: defaultElevation ?? FilledCardTokens.containerElevation,
                           pressedElevation: pressedElevation ?? FilledCardTokens.pressedContainerElevation,
                           focusedElevation: focusedElevation ?? FilledCardTokens.focusContainerElevation,
                           hoveredElevation: hoveredElevation ?? FilledCardTokens.hoverContainerElevation,
                           draggedElevation: draggedElevation ?? FilledCardTokens.draggedContainerElevation,
                           disabledElevation: disabledElevation ?? FilledCardTokens.disabledContainerElevation)
    }
    public static func elevatedCardElevation(defaultElevation: CGFloat? = nil, pressedElevation: CGFloat? = nil, focusedElevation: CGFloat? = nil, hoveredElevation: CGFloat? = nil, draggedElevation: CGFloat? = nil, disabledElevation: CGFloat? = nil) -> ComponentElevation {
        ComponentElevation(defaultElevation: defaultElevation ?? ElevatedCardTokens.containerElevation,
                           pressedElevation: pressedElevation ?? ElevatedCardTokens.pressedContainerElevation,
                           focusedElevation: focusedElevation ?? ElevatedCardTokens.focusContainerElevation,
                           hoveredElevation: hoveredElevation ?? ElevatedCardTokens.hoverContainerElevation,
                           draggedElevation: draggedElevation ?? ElevatedCardTokens.draggedContainerElevation,
                           disabledElevation: disabledElevation ?? ElevatedCardTokens.disabledContainerElevation)
    }
    public static func outlinedCardElevation(defaultElevation: CGFloat? = nil, pressedElevation: CGFloat? = nil, focusedElevation: CGFloat? = nil, hoveredElevation: CGFloat? = nil, draggedElevation: CGFloat? = nil, disabledElevation: CGFloat? = nil) -> ComponentElevation {
        ComponentElevation(defaultElevation: defaultElevation ?? OutlinedCardTokens.containerElevation,
                           pressedElevation: pressedElevation ?? defaultElevation ?? OutlinedCardTokens.containerElevation,
                           focusedElevation: focusedElevation ?? defaultElevation ?? OutlinedCardTokens.containerElevation,
                           hoveredElevation: hoveredElevation ?? defaultElevation ?? OutlinedCardTokens.containerElevation,
                           draggedElevation: draggedElevation ?? OutlinedCardTokens.draggedContainerElevation,
                           disabledElevation: disabledElevation ?? OutlinedCardTokens.disabledContainerElevation)
    }
    public static func cardColors(containerColor: Color? = nil, contentColor: Color? = nil, disabledContainerColor: Color? = nil, disabledContentColor: Color? = nil) -> CardColors {
        let c = LocalMaterialColorScheme.current
        return CardColors(containerColor: containerColor ?? FilledCardTokens.containerColor(c), 
                          contentColor: contentColor ?? defaultContentColor(containerColor, FilledCardTokens.containerColor(c), [contentColor, disabledContainerColor, disabledContentColor]), 
                          disabledContainerColor: disabledContainerColor ?? FilledCardTokens.disabledContainerColor(c).copy(alpha: FilledCardTokens.disabledContainerOpacity).compositeOver(FilledCardTokens.containerColor(c)), 
                          disabledContentColor: disabledContentColor ?? (contentColor ?? defaultContentColor(containerColor, FilledCardTokens.containerColor(c), [disabledContainerColor])).copy(alpha: 0.38))
    }
    public static func elevatedCardColors(containerColor: Color? = nil, contentColor: Color? = nil, disabledContainerColor: Color? = nil, disabledContentColor: Color? = nil) -> CardColors {
        let c = LocalMaterialColorScheme.current
        return CardColors(containerColor: containerColor ?? ElevatedCardTokens.containerColor(c), 
                          contentColor: contentColor ?? defaultContentColor(containerColor, ElevatedCardTokens.containerColor(c), [contentColor, disabledContainerColor, disabledContentColor]), 
                          disabledContainerColor: disabledContainerColor ?? ElevatedCardTokens.disabledContainerColor(c).copy(alpha: ElevatedCardTokens.disabledContainerOpacity).compositeOver(ElevatedCardTokens.disabledContainerColor(c)), 
                          disabledContentColor: disabledContentColor ?? (contentColor ?? defaultContentColor(containerColor, ElevatedCardTokens.containerColor(c), [disabledContainerColor])).copy(alpha: 0.38))
    }
    public static func outlinedCardColors(containerColor: Color? = nil, contentColor: Color? = nil, disabledContainerColor: Color? = nil, disabledContentColor: Color? = nil) -> CardColors {
        let c = LocalMaterialColorScheme.current
        return CardColors(containerColor: containerColor ?? OutlinedCardTokens.containerColor(c), 
                          contentColor: contentColor ?? defaultContentColor(containerColor, OutlinedCardTokens.containerColor(c), [contentColor, disabledContainerColor, disabledContentColor]), 
                          disabledContainerColor: disabledContainerColor ?? OutlinedCardTokens.containerColor(c), 
                          disabledContentColor: disabledContentColor ?? defaultContentColor(containerColor, OutlinedCardTokens.containerColor(c), [contentColor, disabledContainerColor]).copy(alpha: 0.38))
    }
    // Compose's defaults: the no-argument overload takes the token container's content colour; with any argument
    // given, a container that isn't gives LocalContentColor.
    private static func defaultContentColor(_ container: Color?, _ token: Color, _ others: [Color?]) -> Color {
        if let container { return SwiftMultiplatformMaterial3.contentColorFor(container) }
        return others.allSatisfy { $0 == nil } ? SwiftMultiplatformMaterial3.contentColorFor(token) : LocalContentColor.current
    }
    public static func outlinedCardBorder(enabled: Bool = true) -> BorderStroke {
        let c = LocalMaterialColorScheme.current
        return BorderStroke(OutlinedCardTokens.outlineWidth, enabled ? OutlinedCardTokens.outlineColor(c)
            : OutlinedCardTokens.disabledOutlineColor(c).copy(alpha: OutlinedCardTokens.disabledOutlineOpacity).compositeOver(ElevatedCardTokens.containerColor(c)))
    }
}
#endif
