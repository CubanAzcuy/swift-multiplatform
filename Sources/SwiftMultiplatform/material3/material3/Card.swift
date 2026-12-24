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

/// The colours of a card and its content, enabled and not.
public struct CardColors: Equatable {
    public var containerColor, contentColor, disabledContainerColor, disabledContentColor: Color
    public init(containerColor: Color, contentColor: Color, disabledContainerColor: Color, disabledContentColor: Color) {
        self.containerColor = containerColor; self.contentColor = contentColor; self.disabledContainerColor = disabledContainerColor; self.disabledContentColor = disabledContentColor
    }
}

/// A filled card.
public func Card(_ modifier: Modifier = .empty, shape: Shape? = nil, colors: CardColors? = nil, elevation: ComponentElevation? = nil, border: BorderStroke? = nil,
                 file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [modifier, shape as Any, colors as Any, elevation as Any, border as Any, SameClosure(f: content)]) {
        let c = colors ?? CardDefaults.cardColors(), e = elevation ?? CardDefaults.cardElevation()
        Surface(modifier, shape: shape ?? CardDefaults.shape, color: c.containerColor, contentColor: c.contentColor, shadowElevation: e.defaultElevation,
                border: border, file: file, line: line, column: column) { Column(content: content) }
    }
}
/// A filled card. It can be clicked.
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

    public static func cardElevation() -> ComponentElevation {
        ComponentElevation(defaultElevation: FilledCardTokens.containerElevation,
                           pressedElevation: FilledCardTokens.pressedContainerElevation,
                           focusedElevation: FilledCardTokens.focusContainerElevation,
                           hoveredElevation: FilledCardTokens.hoverContainerElevation,
                           draggedElevation: FilledCardTokens.draggedContainerElevation,
                           disabledElevation: FilledCardTokens.disabledContainerElevation)
    }
    public static func elevatedCardElevation() -> ComponentElevation {
        ComponentElevation(defaultElevation: ElevatedCardTokens.containerElevation,
                           pressedElevation: ElevatedCardTokens.pressedContainerElevation,
                           focusedElevation: ElevatedCardTokens.focusContainerElevation,
                           hoveredElevation: ElevatedCardTokens.hoverContainerElevation,
                           draggedElevation: ElevatedCardTokens.draggedContainerElevation,
                           disabledElevation: ElevatedCardTokens.disabledContainerElevation)
    }
    public static func outlinedCardElevation() -> ComponentElevation {
        ComponentElevation(defaultElevation: OutlinedCardTokens.containerElevation,
                           pressedElevation: OutlinedCardTokens.containerElevation,
                           focusedElevation: OutlinedCardTokens.containerElevation,
                           hoveredElevation: OutlinedCardTokens.containerElevation,
                           draggedElevation: OutlinedCardTokens.draggedContainerElevation,
                           disabledElevation: OutlinedCardTokens.disabledContainerElevation)
    }
    public static func cardColors(containerColor: Color? = nil, contentColor: Color? = nil, disabledContainerColor: Color? = nil, disabledContentColor: Color? = nil) -> CardColors {
        let c = LocalMaterialColorScheme.current
        return CardColors(containerColor: containerColor ?? FilledCardTokens.containerColor(c), 
                          contentColor: contentColor ?? SwiftMultiplatform.contentColorFor(containerColor ?? FilledCardTokens.containerColor(c)), 
                          disabledContainerColor: disabledContainerColor ?? FilledCardTokens.disabledContainerColor(c).copy(alpha: FilledCardTokens.disabledContainerOpacity).compositeOver(FilledCardTokens.containerColor(c)), 
                          disabledContentColor: disabledContentColor ?? (contentColor ?? SwiftMultiplatform.contentColorFor(containerColor ?? FilledCardTokens.containerColor(c))).copy(alpha: 0.38))
    }
    public static func elevatedCardColors(containerColor: Color? = nil, contentColor: Color? = nil, disabledContainerColor: Color? = nil, disabledContentColor: Color? = nil) -> CardColors {
        let c = LocalMaterialColorScheme.current
        return CardColors(containerColor: containerColor ?? ElevatedCardTokens.containerColor(c), 
                          contentColor: contentColor ?? SwiftMultiplatform.contentColorFor(containerColor ?? ElevatedCardTokens.containerColor(c)), 
                          disabledContainerColor: disabledContainerColor ?? ElevatedCardTokens.disabledContainerColor(c).copy(alpha: ElevatedCardTokens.disabledContainerOpacity).compositeOver(ElevatedCardTokens.disabledContainerColor(c)), 
                          disabledContentColor: disabledContentColor ?? (contentColor ?? SwiftMultiplatform.contentColorFor(containerColor ?? ElevatedCardTokens.containerColor(c))).copy(alpha: 0.38))
    }
    public static func outlinedCardColors(containerColor: Color? = nil, contentColor: Color? = nil, disabledContainerColor: Color? = nil, disabledContentColor: Color? = nil) -> CardColors {
        let c = LocalMaterialColorScheme.current
        return CardColors(containerColor: containerColor ?? OutlinedCardTokens.containerColor(c), 
                          contentColor: contentColor ?? SwiftMultiplatform.contentColorFor(containerColor ?? OutlinedCardTokens.containerColor(c)), 
                          disabledContainerColor: disabledContainerColor ?? OutlinedCardTokens.containerColor(c), 
                          disabledContentColor: disabledContentColor ?? (contentColor ?? SwiftMultiplatform.contentColorFor(containerColor ?? OutlinedCardTokens.containerColor(c))).copy(alpha: 0.38))
    }
    public static func outlinedCardBorder(enabled: Bool = true) -> BorderStroke {
        let c = LocalMaterialColorScheme.current
        return BorderStroke(OutlinedCardTokens.outlineWidth, enabled ? OutlinedCardTokens.outlineColor(c)
            : OutlinedCardTokens.disabledOutlineColor(c).copy(alpha: OutlinedCardTokens.disabledOutlineOpacity).compositeOver(ElevatedCardTokens.containerColor(c)))
    }
}
#endif
