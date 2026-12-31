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
// Modified for SwiftMultiplatform: translated to Swift, with the interaction list of ButtonElevation and CardElevation.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
import SwiftMultiplatform

/// How high a component is at rest and in each state.
public struct ComponentElevation: Equatable {
    public var defaultElevation, pressedElevation, focusedElevation, hoveredElevation, draggedElevation, disabledElevation: CGFloat
    public init(defaultElevation: CGFloat = 0, pressedElevation: CGFloat = 0, focusedElevation: CGFloat = 0, hoveredElevation: CGFloat = 0, draggedElevation: CGFloat = 0, disabledElevation: CGFloat = 0) {
        self.defaultElevation = defaultElevation; self.pressedElevation = pressedElevation; self.focusedElevation = focusedElevation
        self.hoveredElevation = hoveredElevation; self.draggedElevation = draggedElevation; self.disabledElevation = disabledElevation
    }
    /// Compose's ButtonElevation only follows presses, hovers and focus.
    private var followsDrags = true
    func ignoringDrags() -> ComponentElevation { var e = self; e.followsDrags = false; return e }
    private enum Kind { case none, press, hover, focus, drag }
    /// The component's interactions, the latest last.
    private final class Interactions {
        var list: [(id: ObjectIdentifier, kind: Kind)] = [], token: Int?
        let latest = mutableStateOf(Kind.none)
        var drags = true
        func take(_ i: Interaction) {
            func add(_ o: AnyObject, _ k: Kind) { list.append((ObjectIdentifier(o), k)) }
            func remove(_ o: AnyObject) { list.removeAll { $0.id == ObjectIdentifier(o) } }
            switch i {
            case let p as PressInteraction.Press: add(p, .press)
            case let p as PressInteraction.Release: remove(p.press)
            case let p as PressInteraction.Cancel: remove(p.press)
            case let p as HoverInteraction.Enter: add(p, .hover)
            case let p as HoverInteraction.Exit: remove(p.enter)
            case let p as FocusInteraction.Focus: add(p, .focus)
            case let p as FocusInteraction.Unfocus: remove(p.focus)
            case let p as DragInteraction.Start: if drags { add(p, .drag) }
            case let p as DragInteraction.Stop: remove(p.start)
            case let p as DragInteraction.Cancel: remove(p.start)
            default: return
            }
            let k = list.last?.kind ?? .none
            if latest.untrackedValue != k { latest.value = k }
        }
        /// The elevation last animated to, and how.
        var to: CGFloat?, spec = AnimationSpec.snap()
    }
    /// As animateElevation: what it leaves is told by the elevation it was going to, and with neither it snaps.
    private func specTo(enabled: Bool, _ kind: Kind, from last: CGFloat?) -> AnimationSpec {
        if !enabled { return .snap() }
        if kind != .none { return .tween(durationMillis: 120, easing: FastOutSlowInEasing) }
        let easing = CubicBezierEasing(0.4, 0, 0.6, 1)
        if last == pressedElevation { return .tween(durationMillis: 150, easing: easing) }
        if last == hoveredElevation { return .tween(durationMillis: 120, easing: easing) }
        if last == focusedElevation || (followsDrags && last == draggedElevation) { return .tween(durationMillis: 150, easing: easing) }
        return .snap()
    }
    /// The elevation now, animated between states.
    func shadowElevation(enabled: Bool, _ source: InteractionSource, file: StaticString, line: UInt, column: UInt) -> CGFloat {
        let followed = [pressedElevation, focusedElevation, hoveredElevation, disabledElevation] + (followsDrags ? [draggedElevation] : [])
        if followed.allSatisfy({ $0 == defaultElevation }) { return defaultElevation }
        let i = remember(file: file, line: line, column: column) { Interactions() }
        i.drags = followsDrags
        DisposableEffect(ObjectIdentifier(source), file: file, line: line, column: column) {
            let token = source.addObserver { [weak i] in i?.take($0) }
            return { source.removeObserver(token) }
        }
        let kind = i.latest.value
        let target: CGFloat
        switch kind { case _ where !enabled: target = disabledElevation; case .press: target = pressedElevation; case .hover: target = hoveredElevation
                      case .focus: target = focusedElevation; case .drag: target = draggedElevation; case .none: target = defaultElevation }
        if target != i.to {
            i.spec = specTo(enabled: enabled, kind, from: i.to)
            i.to = target
        }
        return animateDpAsState(target, animationSpec: i.spec, file: file, line: line, column: column)
    }
}
#endif
