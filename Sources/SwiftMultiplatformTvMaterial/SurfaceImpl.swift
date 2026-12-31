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
// Modified for SwiftMultiplatform: translated to Swift. The remote's centre key is heard by a node of its own instead of a `composed` modifier, and the z-order of the focused surface is read where it is
#if os(Android) || os(Linux)
import SwiftMultiplatform
import SwiftMultiplatformMaterial3
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

// placed, so neither animation composes the surface again. The layer for the content's alpha is there only when a disabled surface needs it.
// One thing differs on purpose: a long press that takes the focus away no longer swallows the next click.
func SurfaceImpl(modifier: Modifier, selected: Bool, enabled: Bool, focused: Bool, pressed: Bool, shape: Shape, color: Color, contentColor: Color, scale: CGFloat, border: Border, glow: Glow,
                 tonalElevation: CGFloat, interactionSource: MutableInteractionSource, _ file: StaticString, _ line: UInt, _ column: UInt, _ content: @escaping () -> Void) {
    let absoluteElevation = LocalAbsoluteTonalElevation.current + tonalElevation
    let z = animateFloatState(focused ? FocusedZIndex : NonFocusedZIndex, file: file, line: line, column: column &+ 1)
    let surfaceAlpha = calculateAlphaBasedOnState(enabled: enabled, focused: focused, pressed: pressed, selected: selected)
    var m = modifier.tvSurfaceScale(scale: scale, interactionSource: interactionSource, file: file, line: line, column: column)
        .tvSurfaceGlow(shape: shape, glow: glow)
        .layout(file: file, line: line, column: column) { measurable, constraints in
            let p = measurable.measure(constraints)
            return layout(p.width, p.height) { _ in p.place(x: 0, y: 0, zIndex: CGFloat(z.value)) }
        }
    if border != .None { m = m.tvSurfaceBorder(shape: shape, border: border) }
    m = m.background(calculateSurfaceColorAtElevation(color: color, elevation: absoluteElevation), shape: shape)
        .graphicsLayer(alpha: surfaceAlpha, shape: shape, clip: true)
    CompositionLocalProvider(LocalContentColor.provides(contentColor), LocalAbsoluteTonalElevation.provides(absoluteElevation), file: file, line: line, column: column) {
        Box(m, propagateMinConstraints: true) { Box(enabled ? .empty : .graphicsLayer(alpha: DisabledContentAlpha), content: content) }
    }
}

extension Modifier {
    /// Clicks and long presses of the remote's centre key, or Enter.
    __consuming func handleDPadEnter(enabled: Bool, interactionSource: MutableInteractionSource, onClick: (() -> Void)?, onLongClick: (() -> Void)?) -> Modifier {
        then(DPadEnterElement(enabled: enabled, interactionSource: interactionSource, onClick: SameClosure(f: onClick), onLongClick: SameClosure(f: onLongClick), click: onClick, longClick: onLongClick))
    }
}

private struct DPadEnterElement: ModifierNodeElement {
    let enabled: Bool, interactionSource: MutableInteractionSource, onClick: SameClosure, onLongClick: SameClosure
    let click: (() -> Void)?, longClick: (() -> Void)?
    static func == (a: Self, b: Self) -> Bool { a.enabled == b.enabled && a.interactionSource === b.interactionSource && a.onClick == b.onClick && a.onLongClick == b.onLongClick }
    func create() -> DPadEnterNode { DPadEnterNode(self) }
    func update(_ node: DPadEnterNode) { node.update(self) }
    func inspectableProperties(_ info: inout InspectorInfo) {
        info.name = "handleDPadEnter"
        info.properties.append(("enabled", enabled)); info.properties.append(("interactionSource", interactionSource))
    }
}

private final class DPadEnterNode: ModifierNode, KeyInputModifierNode, FocusEventModifierNode {
    private var spec: DPadEnterElement
    private var press: PressInteraction.Press?, isLongClick = false
    init(_ s: DPadEnterElement) { spec = s }
    func update(_ s: DPadEnterElement) {
        if s.interactionSource !== spec.interactionSource || !s.enabled { release() }
        spec = s
    }
    override func onDetach() { release(); isLongClick = false }

    private func release() {
        guard let p = press else { return }
        press = nil
        spec.interactionSource.emit(PressInteraction.Release(press: p))
    }
    func onFocusEvent(_ focusState: FocusState) { if !focusState.isFocused { release() } }
    func onKeyEvent(_ event: KeyEvent) -> Bool {
        guard spec.enabled, event.key == .DirectionCenter || event.key == .Enter || event.key == .NumPadEnter else { return KeyEventPropagation.ContinuePropagation }
        if event.type == .keyDown {
            if event.repeatCount == 0 {
                release(); isLongClick = false
                let p = PressInteraction.Press(pressPosition: .zero)
                press = p
                spec.interactionSource.emit(p)
            } else if event.repeatCount == 1, let long = spec.longClick {
                isLongClick = true
                release()
                long()
            }
        } else if event.type == .keyUp {
            if isLongClick { isLongClick = false } else { release(); spec.click?() }
        }
        return KeyEventPropagation.StopPropagation
    }
}

private func calculateAlphaBasedOnState(enabled: Bool, focused: Bool, pressed: Bool, selected: Bool) -> CGFloat {
    enabled ? 1 : pressed || focused || selected ? 0.8 : 0.6
}
func calculateSurfaceColorAtElevation(color: Color, elevation: CGFloat) -> Color {
    let scheme = LocalMaterialColorScheme.current
    return color == scheme.surface ? scheme.surfaceColorAtElevation(elevation) : color
}

private let FocusedZIndex: Float = 0.5, NonFocusedZIndex: Float = 0, DisabledContentAlpha: CGFloat = 0.8
let LocalAbsoluteTonalElevation = compositionLocalOf { CGFloat(0) }
#endif
