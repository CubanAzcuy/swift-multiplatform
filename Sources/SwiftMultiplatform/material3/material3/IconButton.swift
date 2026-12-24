/*
 * Copyright 2021 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift; the eight kinds share one function.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

/// An icon button's shape, and the one it takes while pressed.
public struct IconButtonShapes: Equatable {
    public var shape, pressedShape: Shape
    public init(shape: Shape, pressedShape: Shape? = nil) { self.shape = shape; self.pressedShape = pressedShape ?? shape }
}

/// The same for one that stays on or off, which can also have a shape of its own while on.
public struct IconToggleButtonShapes: Equatable {
    public var shape, pressedShape, checkedShape: Shape
    public init(shape: Shape, pressedShape: Shape? = nil, checkedShape: Shape? = nil) { self.shape = shape; self.pressedShape = pressedShape ?? shape; self.checkedShape = checkedShape ?? shape }
}

public struct IconButtonColors: Equatable {
    public var containerColor, contentColor, disabledContainerColor, disabledContentColor: Color
    func container(_ enabled: Bool) -> Color { enabled ? containerColor : disabledContainerColor }
    func content(_ enabled: Bool) -> Color { enabled ? contentColor : disabledContentColor }
}

public struct IconToggleButtonColors: Equatable {
    public var containerColor, contentColor, disabledContainerColor, disabledContentColor, checkedContainerColor, checkedContentColor: Color
    func container(_ enabled: Bool, _ checked: Bool) -> Color { !enabled ? disabledContainerColor : checked ? checkedContainerColor : containerColor }
    func content(_ enabled: Bool, _ checked: Bool) -> Color { !enabled ? disabledContentColor : checked ? checkedContentColor : contentColor }
}

/// An icon to tap, with nothing behind it.
public func IconButton(onClick: @escaping () -> Void, modifier: Modifier = .empty, enabled: Bool = true, shape: Shape? = nil, colors: IconButtonColors? = nil,
        interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [SameClosure(f: onClick), modifier, enabled, shape as Any, colors as Any, interactionSource as Any, SameClosure(f: content)]) {
        let c = colors ?? IconButtonDefaults.iconButtonColors()
        iconButton(.click(onClick), plain: true, modifier, enabled, IconToggleButtonShapes(shape: shape ?? IconButtonDefaults.standardShape), c.container(enabled), c.content(enabled), nil, interactionSource, file, line, column, content)
    }
}

/// An icon to tap, with nothing behind it, whose corners change with what it is doing.
public func IconButton(onClick: @escaping () -> Void, shapes: IconButtonShapes, modifier: Modifier = .empty, enabled: Bool = true, colors: IconButtonColors? = nil,
        interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [SameClosure(f: onClick), shapes, modifier, enabled, colors as Any, interactionSource as Any, SameClosure(f: content)]) {
        let c = colors ?? IconButtonDefaults.iconButtonColors()
        iconButton(.click(onClick), plain: true, modifier, enabled, IconToggleButtonShapes(shape: shapes.shape, pressedShape: shapes.pressedShape), c.container(enabled), c.content(enabled), nil, interactionSource, file, line, column, content)
    }
}

/// An icon to tap, with nothing behind it that stays on or off.
public func IconToggleButton(checked: Bool, onCheckedChange: @escaping (Bool) -> Void, modifier: Modifier = .empty, enabled: Bool = true, shape: Shape? = nil, colors: IconToggleButtonColors? = nil,
        interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [checked, SameFunction(onCheckedChange), modifier, enabled, shape as Any, colors as Any, interactionSource as Any, SameClosure(f: content)]) {
        let c = colors ?? IconButtonDefaults.iconToggleButtonColors()
        iconButton(.toggle(checked, onCheckedChange), plain: true, modifier, enabled, IconToggleButtonShapes(shape: shape ?? IconButtonDefaults.standardShape), c.container(enabled, checked), c.content(enabled, checked), nil, interactionSource, file, line, column, content)
    }
}

/// An icon to tap, with nothing behind it that stays on or off, whose corners change with what it is doing.
public func IconToggleButton(checked: Bool, onCheckedChange: @escaping (Bool) -> Void, shapes: IconToggleButtonShapes, modifier: Modifier = .empty, enabled: Bool = true, colors: IconToggleButtonColors? = nil,
        interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [checked, SameFunction(onCheckedChange), shapes, modifier, enabled, colors as Any, interactionSource as Any, SameClosure(f: content)]) {
        let c = colors ?? IconButtonDefaults.iconToggleButtonVibrantColors()
        iconButton(.toggle(checked, onCheckedChange), plain: true, modifier, enabled, shapes, c.container(enabled, checked), c.content(enabled, checked), nil, interactionSource, file, line, column, content)
    }
}

/// An icon on the strongest colour.
public func FilledIconButton(onClick: @escaping () -> Void, modifier: Modifier = .empty, enabled: Bool = true, shape: Shape? = nil, colors: IconButtonColors? = nil,
        interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [SameClosure(f: onClick), modifier, enabled, shape as Any, colors as Any, interactionSource as Any, SameClosure(f: content)]) {
        let c = colors ?? IconButtonDefaults.filledIconButtonColors()
        iconButton(.click(onClick), plain: false, modifier, enabled, IconToggleButtonShapes(shape: shape ?? IconButtonDefaults.filledShape), c.container(enabled), c.content(enabled), nil, interactionSource, file, line, column, content)
    }
}

/// An icon on the strongest colour, whose corners change with what it is doing.
public func FilledIconButton(onClick: @escaping () -> Void, shapes: IconButtonShapes, modifier: Modifier = .empty, enabled: Bool = true, colors: IconButtonColors? = nil,
        interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [SameClosure(f: onClick), shapes, modifier, enabled, colors as Any, interactionSource as Any, SameClosure(f: content)]) {
        let c = colors ?? IconButtonDefaults.filledIconButtonColors()
        iconButton(.click(onClick), plain: false, modifier, enabled, IconToggleButtonShapes(shape: shapes.shape, pressedShape: shapes.pressedShape), c.container(enabled), c.content(enabled), nil, interactionSource, file, line, column, content)
    }
}

/// An icon on the strongest colour that stays on or off.
public func FilledIconToggleButton(checked: Bool, onCheckedChange: @escaping (Bool) -> Void, modifier: Modifier = .empty, enabled: Bool = true, shape: Shape? = nil, colors: IconToggleButtonColors? = nil,
        interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [checked, SameFunction(onCheckedChange), modifier, enabled, shape as Any, colors as Any, interactionSource as Any, SameClosure(f: content)]) {
        let c = colors ?? IconButtonDefaults.filledIconToggleButtonColors()
        iconButton(.toggle(checked, onCheckedChange), plain: false, modifier, enabled, IconToggleButtonShapes(shape: shape ?? IconButtonDefaults.filledShape), c.container(enabled, checked), c.content(enabled, checked), nil, interactionSource, file, line, column, content)
    }
}

/// An icon on the strongest colour that stays on or off, whose corners change with what it is doing.
public func FilledIconToggleButton(checked: Bool, onCheckedChange: @escaping (Bool) -> Void, shapes: IconToggleButtonShapes, modifier: Modifier = .empty, enabled: Bool = true, colors: IconToggleButtonColors? = nil,
        interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [checked, SameFunction(onCheckedChange), shapes, modifier, enabled, colors as Any, interactionSource as Any, SameClosure(f: content)]) {
        let c = colors ?? IconButtonDefaults.filledIconToggleButtonColors()
        iconButton(.toggle(checked, onCheckedChange), plain: false, modifier, enabled, shapes, c.container(enabled, checked), c.content(enabled, checked), nil, interactionSource, file, line, column, content)
    }
}

/// An icon on a quieter colour.
public func FilledTonalIconButton(onClick: @escaping () -> Void, modifier: Modifier = .empty, enabled: Bool = true, shape: Shape? = nil, colors: IconButtonColors? = nil,
        interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [SameClosure(f: onClick), modifier, enabled, shape as Any, colors as Any, interactionSource as Any, SameClosure(f: content)]) {
        let c = colors ?? IconButtonDefaults.filledTonalIconButtonColors()
        iconButton(.click(onClick), plain: false, modifier, enabled, IconToggleButtonShapes(shape: shape ?? IconButtonDefaults.filledShape), c.container(enabled), c.content(enabled), nil, interactionSource, file, line, column, content)
    }
}

/// An icon on a quieter colour, whose corners change with what it is doing.
public func FilledTonalIconButton(onClick: @escaping () -> Void, shapes: IconButtonShapes, modifier: Modifier = .empty, enabled: Bool = true, colors: IconButtonColors? = nil,
        interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [SameClosure(f: onClick), shapes, modifier, enabled, colors as Any, interactionSource as Any, SameClosure(f: content)]) {
        let c = colors ?? IconButtonDefaults.filledTonalIconButtonColors()
        iconButton(.click(onClick), plain: false, modifier, enabled, IconToggleButtonShapes(shape: shapes.shape, pressedShape: shapes.pressedShape), c.container(enabled), c.content(enabled), nil, interactionSource, file, line, column, content)
    }
}

/// An icon on a quieter colour that stays on or off.
public func FilledTonalIconToggleButton(checked: Bool, onCheckedChange: @escaping (Bool) -> Void, modifier: Modifier = .empty, enabled: Bool = true, shape: Shape? = nil, colors: IconToggleButtonColors? = nil,
        interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [checked, SameFunction(onCheckedChange), modifier, enabled, shape as Any, colors as Any, interactionSource as Any, SameClosure(f: content)]) {
        let c = colors ?? IconButtonDefaults.filledTonalIconToggleButtonColors()
        iconButton(.toggle(checked, onCheckedChange), plain: false, modifier, enabled, IconToggleButtonShapes(shape: shape ?? IconButtonDefaults.filledShape), c.container(enabled, checked), c.content(enabled, checked), nil, interactionSource, file, line, column, content)
    }
}

/// An icon on a quieter colour that stays on or off, whose corners change with what it is doing.
public func FilledTonalIconToggleButton(checked: Bool, onCheckedChange: @escaping (Bool) -> Void, shapes: IconToggleButtonShapes, modifier: Modifier = .empty, enabled: Bool = true, colors: IconToggleButtonColors? = nil,
        interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [checked, SameFunction(onCheckedChange), shapes, modifier, enabled, colors as Any, interactionSource as Any, SameClosure(f: content)]) {
        let c = colors ?? IconButtonDefaults.filledTonalIconToggleButtonColors()
        iconButton(.toggle(checked, onCheckedChange), plain: false, modifier, enabled, shapes, c.container(enabled, checked), c.content(enabled, checked), nil, interactionSource, file, line, column, content)
    }
}

/// An icon with a line around it.
public func OutlinedIconButton(onClick: @escaping () -> Void, modifier: Modifier = .empty, enabled: Bool = true, shape: Shape? = nil, colors: IconButtonColors? = nil,
        border: BorderStroke? = .unspecified, interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [SameClosure(f: onClick), modifier, enabled, shape as Any, colors as Any, border as Any, interactionSource as Any, SameClosure(f: content)]) {
        let c = colors ?? IconButtonDefaults.outlinedIconButtonColors()
        iconButton(.click(onClick), plain: false, modifier, enabled, IconToggleButtonShapes(shape: shape ?? IconButtonDefaults.outlinedShape), c.container(enabled), c.content(enabled), border.orDefault(IconButtonDefaults.outlinedIconButtonBorder(enabled: enabled)), interactionSource, file, line, column, content)
    }
}

/// An icon with a line around it, whose corners change with what it is doing.
public func OutlinedIconButton(onClick: @escaping () -> Void, shapes: IconButtonShapes, modifier: Modifier = .empty, enabled: Bool = true, colors: IconButtonColors? = nil,
        border: BorderStroke? = .unspecified, interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [SameClosure(f: onClick), shapes, modifier, enabled, colors as Any, border as Any, interactionSource as Any, SameClosure(f: content)]) {
        let c = colors ?? IconButtonDefaults.outlinedIconButtonColors()
        iconButton(.click(onClick), plain: false, modifier, enabled, IconToggleButtonShapes(shape: shapes.shape, pressedShape: shapes.pressedShape), c.container(enabled), c.content(enabled), border.orDefault(IconButtonDefaults.outlinedIconButtonBorder(enabled: enabled)), interactionSource, file, line, column, content)
    }
}

/// An icon with a line around it that stays on or off.
public func OutlinedIconToggleButton(checked: Bool, onCheckedChange: @escaping (Bool) -> Void, modifier: Modifier = .empty, enabled: Bool = true, shape: Shape? = nil, colors: IconToggleButtonColors? = nil,
        border: BorderStroke? = .unspecified, interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [checked, SameFunction(onCheckedChange), modifier, enabled, shape as Any, colors as Any, border as Any, interactionSource as Any, SameClosure(f: content)]) {
        let c = colors ?? IconButtonDefaults.outlinedIconToggleButtonColors()
        iconButton(.toggle(checked, onCheckedChange), plain: false, modifier, enabled, IconToggleButtonShapes(shape: shape ?? IconButtonDefaults.outlinedShape), c.container(enabled, checked), c.content(enabled, checked), border.orDefault(IconButtonDefaults.outlinedIconToggleButtonBorder(enabled: enabled, checked: checked)), interactionSource, file, line, column, content)
    }
}

/// An icon with a line around it that stays on or off, whose corners change with what it is doing.
public func OutlinedIconToggleButton(checked: Bool, onCheckedChange: @escaping (Bool) -> Void, shapes: IconToggleButtonShapes, modifier: Modifier = .empty, enabled: Bool = true, colors: IconToggleButtonColors? = nil,
        border: BorderStroke? = .unspecified, interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [checked, SameFunction(onCheckedChange), shapes, modifier, enabled, colors as Any, border as Any, interactionSource as Any, SameClosure(f: content)]) {
        let c = colors ?? IconButtonDefaults.outlinedIconToggleButtonVibrantColors()
        iconButton(.toggle(checked, onCheckedChange), plain: false, modifier, enabled, shapes, c.container(enabled, checked), c.content(enabled, checked), border.orDefault(IconButtonDefaults.outlinedIconToggleButtonVibrantBorder(enabled: enabled, checked: checked)), interactionSource, file, line, column, content)
    }
}

private enum IconAction { case click(() -> Void), toggle(Bool, (Bool) -> Void) }

private func iconButton(_ action: IconAction, plain: Bool, _ modifier: Modifier, _ enabled: Bool, _ shapes: IconToggleButtonShapes, _ container: Color, _ ink: Color, _ border: BorderStroke?,
                        _ given: MutableInteractionSource?, _ file: StaticString, _ line: UInt, _ column: UInt, _ content: @escaping () -> Void) {
    let own = remember(file: file, line: line, column: column) { MutableInteractionSource() }, source = given ?? own
    var checked = false; if case .toggle(let on, _) = action { checked = on }
    var shape = shapes.shape
    if shapes.pressedShape != shape || shapes.checkedShape != shape {
        // The default effects spring on purpose: this doesn't bounce.
        let pressed = source.collectIsPressedAsState().value
        key(EqualKey(shapes), file: file, line: line, column: column) {
            shape = rememberAnimatedShape(pressed ? shapes.pressedShape : checked ? shapes.checkedShape : shapes.shape, MotionSchemeKeyTokens.defaultEffects, file: file, line: line, column: column)
        }
    }
    func input(_ m: Modifier, _ indication: any Indication) -> Modifier {
        switch action {
        case .click(let run): return m.childSemantics(file: file, line: line, column: column).clickable(interactionSource: source, indication: indication, enabled: enabled, role: .button, file: file, line: line, column: column, onClick: run)
        case .toggle(let on, let change): return m.childSemantics(file: file, line: line, column: column).toggleable(value: on, interactionSource: source, indication: indication, enabled: enabled, role: .checkbox, file: file, line: line, column: column, onValueChange: change)
        }
    }
    let size = IconButtonDefaults.smallContainerSize()
    if plain {
        let m = modifier.minimumInteractiveComponentSize(file: file, line: line, column: column).size(size.width, size.height).clip(shape).background(container, shape: shape)
        Box(input(m, ripple()), contentAlignment: .center, file: file, line: line, column: column) {
            CompositionLocalProvider(LocalContentColor.provides(ink), content: content)
        }
    } else {
        interactiveSurface(modifier.minimumInteractiveComponentSize(file: file, line: line, column: column), shape, container, ink, 0, 0, border, { input($0, ripple(color: ink)) }, file, line, column) {
            Box(Modifier.empty.size(size.width, size.height), contentAlignment: .center, content: content)
        }
    }
}
#endif
