/*
 * Copyright 2026 The Android Open Source Project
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
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// Compose's `CapturedAnimatedVisibility(visible, modifier, enter, exit, label, content)`: like AnimatedVisibility, but what leaves is
/// a picture taken of it: the content leaves the composition at once, and the exit moves the picture.
public func CapturedAnimatedVisibility(_ visible: Bool, modifier: Modifier = .empty,
                                       enter: EnterTransition = fadeIn() + expandIn(), exit: ExitTransition = shrinkOut() + fadeOut(),
                                       label: String = "CapturedAnimatedVisibility",
                                       file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                                       content: () -> Void) {
    guard let c = Composer.current else { preconditionFailure("CapturedAnimatedVisibility outside composition") }
    let state = c.rememberImpl(siteKey(file, line, column), keys: []) { MutableTransitionState(visible) }
    if state.targetState != visible { state.targetState = visible }
    CapturedAnimatedVisibility(visibleState: state, modifier: modifier, enter: enter, exit: exit, label: label,
                               file: file, line: line, column: column, content: content)
}

/// Compose's `CapturedAnimatedVisibility(visibleState, ...)`.
public func CapturedAnimatedVisibility(visibleState: MutableTransitionState<Bool>, modifier: Modifier = .empty,
                                       enter: EnterTransition = fadeIn() + expandIn(), exit: ExitTransition = shrinkOut() + fadeOut(),
                                       label: String = "CapturedAnimatedVisibility",
                                       file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                                       content: () -> Void) {
    let transition = rememberTransition(visibleState, label: label, file: file, line: line, column: column)
    guard transition.targetState || transition.currentState, let c = Composer.current else { return }
    let child = transition.createChildTransition(label: "EnterExitTransition", file: file, line: line, column: column) {
        state -> EnterExitState in
        state ? .visible : transition.currentState ? .postExit : .preEnter
    }
    let exiting = child.targetState == .postExit
    let layer = rememberGraphicsLayer(file: file, line: line, column: column)
    let box = c.rememberImpl(siteKey(file, line, column) &+ 11, keys: []) { CapturedSize() }
    let built = modifier.lookaheadAware().layout { measurable, constraints in
        let p = measurable.measure(constraints)
        let gone = exiting && (measurable as? LayoutNode.ChainMeasurable)?.ctx.lookahead == true
        return SwiftMultiplatform.layout(gone ? 0 : p.width, gone ? 0 : p.height) { _ in p.place(.zero) }
    }
    .then(enterExitModifier(child, enter: enter, exit: exit, label: "CapturedBuiltIn", site: siteKey(file, line, column) &+ 12))
    .drawWithContent { scope in
        if !exiting { layer.record(scope) { _ in scope.drawContent() } }
        scope.drawLayer(layer)
    }
    Layout(built, file: file, line: line, column: column, content: { if !exiting { content() } }) { measurables, constraints in
        if exiting {
            return SwiftMultiplatform.layout(box.size.width, box.size.height) { _ in }
        }
        let placed = measurables.map { $0.measure(constraints) }
        let size = CGSize(width: placed.map(\.width).max() ?? 0, height: placed.map(\.height).max() ?? 0)
        // Kept as it is placed: a question about intrinsic sizes measures with stand-ins and places nothing.
        return SwiftMultiplatform.layout(size.width, size.height) { _ in
            box.size = size
            for p in placed { p.place(.zero) }
        }
    }
}

private final class CapturedSize { var size = CGSize.zero }
#endif
