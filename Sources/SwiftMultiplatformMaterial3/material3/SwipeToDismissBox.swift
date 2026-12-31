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
// Modified for SwiftMultiplatform: translated to Swift. The deprecated confirmValueChange forms are left out; content closures have no RowScope.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
import SwiftMultiplatform

/// Where a swiped item can rest.
public enum SwipeToDismissBoxValue: Int, Hashable { case startToEnd, endToStart, settled }

private let dismissVelocityThreshold: CGFloat = 125

/// The state of a `SwipeToDismissBox`.
public final class SwipeToDismissBoxState: RestorableValue {
    let anchoredDraggableState: AnchoredDraggableState<SwipeToDismissBoxValue>

    public init(initialValue: SwipeToDismissBoxValue, positionalThreshold: @escaping (CGFloat) -> CGFloat) {
        anchoredDraggableState = AnchoredDraggableState(initialValue: initialValue, positionalThreshold: positionalThreshold,
                                                        velocityThreshold: { dismissVelocityThreshold }, snapAnimationSpec: tween())
    }

    @available(*, deprecated, message: "Rather than vetoing a change, leave the value out of the anchors.")
    public convenience init(initialValue: SwipeToDismissBoxValue, confirmValueChange: @escaping (SwipeToDismissBoxValue) -> Bool, positionalThreshold: @escaping (CGFloat) -> CGFloat) {
        self.init(initialValue: initialValue, positionalThreshold: positionalThreshold)
        anchoredDraggableState.confirmValueChange = confirmValueChange
    }

    public static func Saver(positionalThreshold: @escaping (CGFloat) -> CGFloat) -> Saver<SwipeToDismissBoxState, Int> {
        SwiftMultiplatformRuntime.Saver(save: { $0.currentValue.rawValue },
            restore: { SwipeToDismissBoxValue(rawValue: $0).map { SwipeToDismissBoxState(initialValue: $0, positionalThreshold: positionalThreshold) } })
    }

    var offset: CGFloat { anchoredDraggableState.offset }
    public func requireOffset() -> CGFloat { anchoredDraggableState.requireOffset() }
    public var currentValue: SwipeToDismissBoxValue { anchoredDraggableState.currentValue }
    public var targetValue: SwipeToDismissBoxValue { anchoredDraggableState.targetValue }
    public var settledValue: SwipeToDismissBoxValue { anchoredDraggableState.settledValue }
    public var progress: CGFloat { anchoredDraggableState.progress(from: settledValue, to: targetValue) }
    /// Which way the content is off its place (start to end is positive, also right to left).
    public var dismissDirection: SwipeToDismissBoxValue {
        offset == 0 || offset.isNaN ? .settled : offset > 0 ? .startToEnd : .endToStart
    }

    @MainActor public func snapTo(_ targetValue: SwipeToDismissBoxValue) { anchoredDraggableState.snapTo(targetValue) }
    @MainActor public func reset() async { await anchoredDraggableState.animateTo(.settled) }
    @MainActor public func dismiss(_ direction: SwipeToDismissBoxValue) async { await anchoredDraggableState.animateTo(direction) }

    public var savedValue: Any { currentValue.rawValue }
    public func restore(from saved: Any) {
        if let raw = saved as? Int, let value = SwipeToDismissBoxValue(rawValue: raw) {
            MainActor.assumeIsolated { anchoredDraggableState.snapTo(value) }
        }
    }
}

public func rememberSwipeToDismissBoxState(initialValue: SwipeToDismissBoxValue = .settled,
                                           positionalThreshold: @escaping (CGFloat) -> CGFloat = SwipeToDismissBoxDefaults.positionalThreshold,
                                           file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> SwipeToDismissBoxState {
    rememberSaveable(file: file, line: line, column: column) {
        SwipeToDismissBoxState(initialValue: initialValue, positionalThreshold: positionalThreshold)
    }
}

@available(*, deprecated, message: "Rather than vetoing a change, leave the value out of the anchors.")
public func rememberSwipeToDismissBoxState(initialValue: SwipeToDismissBoxValue = .settled, confirmValueChange: @escaping (SwipeToDismissBoxValue) -> Bool,
                                           positionalThreshold: @escaping (CGFloat) -> CGFloat = SwipeToDismissBoxDefaults.positionalThreshold,
                                           file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> SwipeToDismissBoxState {
    let state = rememberSwipeToDismissBoxState(initialValue: initialValue, positionalThreshold: positionalThreshold, file: file, line: line, column: column)
    state.anchoredDraggableState.confirmValueChange = confirmValueChange
    return state
}

/// Content that can be swiped aside to dismiss it, over `backgroundContent`.
public func SwipeToDismissBox(state: SwipeToDismissBoxState, backgroundContent: @escaping () -> Void, modifier: Modifier = .empty,
                              enableDismissFromStartToEnd: Bool = true, enableDismissFromEndToStart: Bool = true,
                              gesturesEnabled: Bool = true, onDismiss: @escaping (SwipeToDismissBoxValue) -> Void = { _ in },
                              file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [state, SameClosure(f: backgroundContent), modifier, enableDismissFromStartToEnd, enableDismissFromEndToStart, gesturesEnabled, SameFunction(onDismiss), SameClosure(f: content)]) {
        let drag = state.anchoredDraggableState, rtl = LocalLayoutDirection.current == .rtl, enabled = gesturesEnabled && state.settledValue == .settled
        #if os(Android) || os(Linux)
        // Compose's: always the tween to the anchor, no decay.
        let swipe = modifier.anchoredDraggable(drag, orientation: .horizontal, enabled: enabled, reverseDirection: rtl,
                                               flingBehavior: AnchoredDraggableDefaults.flingBehavior(drag, positionalThreshold: drag.positionalThreshold),
                                               file: file, line: line, column: column)
        #else
        // Apple's swipe is tuned by hand.
        let swipe = modifier.anchoredDraggable(drag, orientation: .horizontal, enabled: enabled, reverseDirection: rtl, file: file, line: line, column: column)
        #endif
        Box(swipe,
            propagateMinConstraints: true, file: file, line: line, column: column) {
            Row(Modifier.empty.matchParentSize(), content: backgroundContent)
            Row(Modifier.empty.draggableAnchors(state.anchoredDraggableState, orientation: .horizontal, anchors: { size, _ in
                var anchors = DraggableAnchors<SwipeToDismissBoxValue>()
                anchors.at(.settled, 0)
                if enableDismissFromStartToEnd { anchors.at(.startToEnd, size.width) }
                if enableDismissFromEndToStart { anchors.at(.endToStart, -size.width) }
                let initialized = state.anchoredDraggableState.anchors.size > 0
                let previous = state.currentValue, target = state.targetValue
                let newTarget = !initialized && anchors.hasAnchorFor(previous) ? previous : anchors.hasAnchorFor(target) ? target : .settled
                return (anchors, newTarget)
            }, file: file, line: line, column: column), content: content)
        }
        LaunchedEffect(state.settledValue, file: file, line: line, column: column) { _ in
            if state.settledValue != .settled { onDismiss(state.dismissDirection) }
        }
    }
}

public enum SwipeToDismissBoxDefaults {
    public static let positionalThreshold: (CGFloat) -> CGFloat = { _ in 56 }
}
#endif
