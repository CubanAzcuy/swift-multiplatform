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
// Modified for SwiftMultiplatform: translated to Swift.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
import SwiftMultiplatform

/// The tonal elevation so far: what each Surface's colour is tinted by.
public let LocalAbsoluteTonalElevation = compositionLocalOf { CGFloat(0) }

/// A sheet of material: a shape with a colour, the content colour that goes with it, a shadow and a border. It keeps touches from what is behind it.
@_disfavoredOverload
public func Surface(_ modifier: Modifier = .empty, shape: Shape = .rectangle, color: Color? = nil, contentColor: Color? = nil, tonalElevation: CGFloat = 0,
                    shadowElevation: CGFloat = 0, border: BorderStroke? = nil,
                    file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [modifier, shape, color as Any, contentColor as Any, tonalElevation, shadowElevation, border as Any, SameClosure(f: content)]) {
        interactiveSurface(modifier, shape, color, contentColor, tonalElevation, shadowElevation, border, { $0.semantics { $0.isTraversalGroup = true }.pointerInput(true) { _ in } }, file, line, column, content)
    }
}

/// A bar's sheet whose colour changes while it is drawn. No shape, no content colour of its own, and touches go through.
func Surface(backgroundColor: @escaping () -> Color, modifier: Modifier, tonalElevation: CGFloat = 0, shadowElevation: CGFloat = 0,
             file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    let elevation = LocalAbsoluteTonalElevation.current + tonalElevation, tinted = LocalTonalElevationEnabled.current, scheme = LocalMaterialColorScheme.current
    var m = modifier
    if shadowElevation > 0 { var g = GraphicsLayerScope(); g.shadowElevation = shadowElevation; m = m.graphicsLayer(g) }
    m = m.drawBehind {
        let color = backgroundColor()
        $0.drawRect(color == scheme.surface && tinted ? scheme.surfaceColorAtElevation(tonalElevation) : color)
    }
    CompositionLocalProvider(LocalAbsoluteTonalElevation.provides(elevation), file: file, line: line, column: column) {
        Box(m, content: content)
    }
}

/// A sheet of material that can be clicked.
@_disfavoredOverload
public func Surface(onClick: @escaping () -> Void, modifier: Modifier = .empty, enabled: Bool = true, shape: Shape = .rectangle, color: Color? = nil, contentColor: Color? = nil,
                    tonalElevation: CGFloat = 0, shadowElevation: CGFloat = 0, border: BorderStroke? = nil, interactionSource: MutableInteractionSource? = nil,
                    file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [SameClosure(f: onClick), modifier, enabled, shape, color as Any, contentColor as Any, tonalElevation, shadowElevation, border as Any, interactionSource as Any, SameClosure(f: content)]) {
        clickableSurface(onClick, modifier, enabled, nil, shape, color, contentColor, tonalElevation, shadowElevation, border, interactionSource, file, line, column, content)
    }
}

/// A sheet of material that is one of several choices.
@_disfavoredOverload
public func Surface(selected: Bool, onClick: @escaping () -> Void, modifier: Modifier = .empty, enabled: Bool = true, shape: Shape = .rectangle, color: Color? = nil, contentColor: Color? = nil,
                    tonalElevation: CGFloat = 0, shadowElevation: CGFloat = 0, border: BorderStroke? = nil, interactionSource: MutableInteractionSource? = nil,
                    file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [selected, SameClosure(f: onClick), modifier, enabled, shape, color as Any, contentColor as Any, tonalElevation, shadowElevation, border as Any, interactionSource as Any, SameClosure(f: content)]) {
        let own = remember(file: file, line: line, column: column) { MutableInteractionSource() }
        let ink = contentColor ?? contentColorFor(color ?? LocalMaterialColorScheme.current.surface)
        interactiveSurface(focusRingUnderBorder(modifier.minimumInteractiveComponentSize(file: file, line: line, column: column), interactionSource ?? own, shape), shape, color, ink, tonalElevation, shadowElevation, border, {
            $0.childSemantics(file: file, line: line, column: column).selectable(selected: selected, interactionSource: interactionSource ?? own, indication: ripple(color: LocalRippleConfiguration.current?.color ?? ink, focusRingShape: shape, enableFocusIndication: !isInsetFocusRingTheme), enabled: enabled, file: file, line: line, column: column, onClick: onClick)
        }, file, line, column, content)
    }
}

/// A sheet of material that is on or off.
@_disfavoredOverload
public func Surface(checked: Bool, onCheckedChange: @escaping (Bool) -> Void, modifier: Modifier = .empty, enabled: Bool = true, shape: Shape = .rectangle, color: Color? = nil, contentColor: Color? = nil,
                    tonalElevation: CGFloat = 0, shadowElevation: CGFloat = 0, border: BorderStroke? = nil, interactionSource: MutableInteractionSource? = nil,
                    file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [checked, SameFunction(onCheckedChange), modifier, enabled, shape, color as Any, contentColor as Any, tonalElevation, shadowElevation, border as Any, interactionSource as Any, SameClosure(f: content)]) {
        let own = remember(file: file, line: line, column: column) { MutableInteractionSource() }
        let ink = contentColor ?? contentColorFor(color ?? LocalMaterialColorScheme.current.surface)
        interactiveSurface(focusRingUnderBorder(modifier.minimumInteractiveComponentSize(file: file, line: line, column: column), interactionSource ?? own, shape), shape, color, ink, tonalElevation, shadowElevation, border, {
            $0.childSemantics(file: file, line: line, column: column).toggleable(value: checked, interactionSource: interactionSource ?? own, indication: ripple(color: LocalRippleConfiguration.current?.color ?? ink, focusRingShape: shape, enableFocusIndication: !isInsetFocusRingTheme), enabled: enabled, file: file, line: line, column: column, onValueChange: onCheckedChange)
        }, file, line, column, content)
    }
}

func clickableSurface(_ onClick: @escaping () -> Void, _ modifier: Modifier, _ enabled: Bool, _ role: Role?, _ shape: Shape, _ color: Color?, _ contentColor: Color?,
                      _ tonalElevation: CGFloat, _ shadowElevation: CGFloat, _ border: BorderStroke?, _ source: MutableInteractionSource?,
                      _ file: StaticString, _ line: UInt, _ column: UInt, _ content: @escaping () -> Void) {
    let own = remember(file: file, line: line, column: column) { MutableInteractionSource() }
    let ink = contentColor ?? contentColorFor(color ?? LocalMaterialColorScheme.current.surface)
    interactiveSurface(focusRingUnderBorder(modifier.minimumInteractiveComponentSize(file: file, line: line, column: column), source ?? own, shape), shape, color, ink, tonalElevation, shadowElevation, border, {
        $0.childSemantics(file: file, line: line, column: column).clickable(interactionSource: source ?? own, indication: ripple(color: LocalRippleConfiguration.current?.color ?? ink, focusRingShape: shape, enableFocusIndication: !isInsetFocusRingTheme), enabled: enabled, role: role, file: file, line: line, column: column, onClick: onClick)
    }, file, line, column, content)
}

/// Under the inset ring theme the focus ring is an indication of its own, ahead of the border, which would paint over it.
func focusRingUnderBorder(_ m: Modifier, _ source: MutableInteractionSource, _ shape: Shape) -> Modifier {
    guard isInsetFocusRingTheme else { return m }
    return m.indication(source, ripple(focusRingShape: shape, enablePressIndication: false, enableHoverIndication: false, enableDragIndication: false))
}

/// The caller's `input` goes after the shape's clip.
func interactiveSurface(_ modifier: Modifier, _ shape: Shape, _ color: Color?, _ contentColor: Color?, _ tonal: CGFloat, _ shadow: CGFloat, _ border: BorderStroke?,
                     _ input: (Modifier) -> Modifier, _ file: StaticString, _ line: UInt, _ column: UInt, _ content: @escaping () -> Void) {
    let scheme = LocalMaterialColorScheme.current, c = color ?? scheme.surface, elevation = LocalAbsoluteTonalElevation.current + tonal
    var m = modifier
    if shadow > 0 { var g = GraphicsLayerScope(); g.shadowElevation = shadow; g.shape = shape; m = m.graphicsLayer(g) }
    if let border { m = m.border(border.width, border.brush, shape: shape) }
    m = input(m.background(c == scheme.surface && LocalTonalElevationEnabled.current ? scheme.surfaceColorAtElevation(elevation) : c, shape: shape).clip(shape))
    CompositionLocalProvider(LocalContentColor.provides(contentColor ?? contentColorFor(c)), LocalAbsoluteTonalElevation.provides(elevation), file: file, line: line, column: column) {
        Box(m, propagateMinConstraints: true, content: content)
    }
}
#endif
