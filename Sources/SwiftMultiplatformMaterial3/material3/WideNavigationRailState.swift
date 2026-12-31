/*
 * Copyright 2024 The Android Open Source Project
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

public enum WideNavigationRailValue: String, Hashable {
    case collapsed, expanded
    var isExpanded: Bool { self == .expanded }
}

/// State of a wide navigation rail: collapsed, expanded, or on the way.
public protocol WideNavigationRailState: AnyObject {
    var isAnimating: Bool { get }
    var targetValue: WideNavigationRailValue { get }
    var currentValue: WideNavigationRailValue { get }
    @MainActor func expand() async
    @MainActor func collapse() async
    @MainActor func toggle() async
    @MainActor func snapTo(_ targetValue: WideNavigationRailValue)
}

/// Kept over rotation, as in Compose.
public func rememberWideNavigationRailState(initialValue: WideNavigationRailValue = .collapsed,
                                            file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> WideNavigationRailState {
    let spec = MotionSchemeKeyTokens.defaultSpatial
    return rememberSaveable(saver: Saver<WideNavigationRailStateImpl, String>(
        save: { $0.targetValue.rawValue },
        restore: { WideNavigationRailValue(rawValue: $0).map { WideNavigationRailStateImpl($0, spec) } }),
        file: file, line: line, column: column) { WideNavigationRailStateImpl(initialValue, spec) }
}

final class WideNavigationRailStateImpl: WideNavigationRailState {
    private let animationSpec: AnimationSpec
    private let internalState: Animatable<Float>
    private let target: MutableState<WideNavigationRailValue>

    init(_ initialValue: WideNavigationRailValue, _ animationSpec: AnimationSpec) {
        self.animationSpec = animationSpec
        internalState = Animatable(initialValue.isExpanded ? 1 : 0, converter: .float)
        target = mutableStateOf(initialValue)
    }

    var isAnimating: Bool { internalState.isRunning }
    var targetValue: WideNavigationRailValue { target.value }
    // Derived: what reads it composes again when the value flips, not on every frame of the animation.
    private lazy var current = derivedStateOf { [internalState] () -> WideNavigationRailValue in internalState.value == 1 ? .expanded : .collapsed }
    var currentValue: WideNavigationRailValue { current.value }

    @MainActor private func animate(to value: WideNavigationRailValue) async {
        target.value = value
        _ = await internalState.animateTo(value.isExpanded ? 1 : 0, animationSpec: animationSpec)
    }
    @MainActor func expand() async { await animate(to: .expanded) }
    @MainActor func collapse() async { await animate(to: .collapsed) }
    @MainActor func toggle() async { await animate(to: targetValue.isExpanded ? .collapsed : .expanded) }
    @MainActor func snapTo(_ targetValue: WideNavigationRailValue) {
        target.value = targetValue
        internalState.snapTo(targetValue.isExpanded ? 1 : 0)
    }
}

/// The modal rail's own state: the rail's position can be dragged.
final class ModalWideNavigationRailState: WideNavigationRailState {
    let animationSpec: AnimationSpec
    let anchoredDraggableState: AnchoredDraggableState<WideNavigationRailValue>

    init(_ state: WideNavigationRailState, _ animationSpec: AnimationSpec) {
        self.animationSpec = animationSpec
        anchoredDraggableState = AnchoredDraggableState(initialValue: state.targetValue)
        anchoredDraggableState.snapAnimationSpec = animationSpec
    }

    var currentValue: WideNavigationRailValue { anchoredDraggableState.settledValue }
    var targetValue: WideNavigationRailValue { anchoredDraggableState.targetValue }
    var isAnimating: Bool { anchoredDraggableState.isAnimationRunning }
    var currentOffset: CGFloat { anchoredDraggableState.offset }

    @MainActor func expand() async { await anchoredDraggableState.animateTo(.expanded, animationSpec: animationSpec) }
    @MainActor func collapse() async { await anchoredDraggableState.animateTo(.collapsed, animationSpec: animationSpec) }
    @MainActor func toggle() async { if targetValue.isExpanded { await collapse() } else { await expand() } }
    @MainActor func snapTo(_ targetValue: WideNavigationRailValue) { anchoredDraggableState.snapTo(targetValue) }
}
#endif
