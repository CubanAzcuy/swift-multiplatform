/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

// androidx.compose.animation.AnimatedVisibility: content that enters and exits with EnterTransition /
// ExitTransition. The content stays composed while it exits, and leaves the composition when the exit ends.

/// Compose's AnimatedVisibilityScope: `transition` drives the enter/exit; children can add their own with
/// `animateEnterExit`.
public class AnimatedVisibilityScope {
    public let transition: Transition<EnterExitState>
    init(_ t: Transition<EnterExitState>) { transition = t }

    /// Compose's `Modifier.animateEnterExit(enter, exit, label)` for a child of AnimatedVisibility.
    public func animateEnterExit(enter: EnterTransition = fadeIn(), exit: ExitTransition = fadeOut(), label: String = "animateEnterExit",
                                 file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> Modifier {
        enterExitModifier(transition, enter: enter, exit: exit, label: label, site: siteKey(file, line, column))
    }
}

public extension Modifier {
    /// Compose's `Modifier.animateEnterExit` (pass the AnimatedVisibilityScope).
    func animateEnterExit(_ scope: AnimatedVisibilityScope, enter: EnterTransition = fadeIn(), exit: ExitTransition = fadeOut(),
                          label: String = "animateEnterExit",
                          file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> Modifier {
        then(scope.animateEnterExit(enter: enter, exit: exit, label: label, file: file, line: line, column: column))
    }
}

private final class VisibilityFlag { var hasBeenVisible = false }

/// Shared implementation: a child Transition<EnterExitState> of any transition, the enter/exit modifier on a
/// Box around the content, and composition only while visible or animating.
func animatedEnterExitImpl<T: Equatable>(_ transition: Transition<T>, visible: (T) -> Bool, modifier: Modifier,
                                         enter: EnterTransition, exit: ExitTransition, label: String, site: Int,
                                         content: (AnimatedVisibilityScope) -> Void) {
    key(AnyHashable(site)) {
        guard let c = Composer.current else { return }
        let flag = c.rememberImpl(siteKey(#fileID, #line, #column), keys: []) { VisibilityFlag() }
        if visible(transition.currentState) { flag.hasBeenVisible = true }
        let child = transition.createChildTransition(label: "EnterExitTransition") { state -> EnterExitState in
            if visible(state) { return .visible }
            return flag.hasBeenVisible ? .postExit : .preEnter
        }
        let composed = child.currentState == .visible || child.targetState == .visible || child.currentState != child.targetState
        if composed {
            let scope = c.rememberImpl(siteKey(#fileID, #line, #column), keys: []) { AnimatedVisibilityScope(child) }
            Box(modifier.then(enterExitModifier(child, enter: enter, exit: exit, label: label, site: site))) {
                content(scope)
            }
        } else {
            // It starts anew: the next time it enters, not from where it left to.
            flag.hasBeenVisible = false
            child.starts(at: .preEnter); child.setTarget(.preEnter)
        }
    }
}

/// Compose's `AnimatedVisibility(visible, modifier, enter, exit, label, content)`.
/// Defaults: `fadeIn() + expandIn()` / `shrinkOut() + fadeOut()` (use `expandVertically` / `shrinkVertically`
/// in a Column, `expandHorizontally` / `shrinkHorizontally` in a Row, as Compose's scoped overloads do).
public func AnimatedVisibility(_ visible: Bool, modifier: Modifier = .empty,
                               enter: EnterTransition = fadeIn() + expandIn(), exit: ExitTransition = shrinkOut() + fadeOut(),
                               label: String = "AnimatedVisibility",
                               file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                               content: (AnimatedVisibilityScope) -> Void) {
    let site = siteKey(file, line, column)
    let t = updateTransition(visible, label: label, file: file, line: line, column: column)
    animatedEnterExitImpl(t, visible: { $0 }, modifier: modifier, enter: enter, exit: exit, label: label, site: site &+ 7, content: content)
}

/// Compose's `AnimatedVisibility(visibleState: MutableTransitionState<Boolean>, ...)`: set
/// `visibleState.targetState` to animate; `MutableTransitionState(false)` with target true animates in on appear.
public func AnimatedVisibility(visibleState: MutableTransitionState<Bool>, modifier: Modifier = .empty,
                               enter: EnterTransition = fadeIn() + expandIn(), exit: ExitTransition = shrinkOut() + fadeOut(),
                               label: String = "AnimatedVisibility",
                               file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                               content: (AnimatedVisibilityScope) -> Void) {
    let site = siteKey(file, line, column)
    let t = rememberTransition(visibleState, label: label, file: file, line: line, column: column)
    animatedEnterExitImpl(t, visible: { $0 }, modifier: modifier, enter: enter, exit: exit, label: label, site: site &+ 7, content: content)
}

public extension Transition {
    /// Compose's `Transition<T>.AnimatedVisibility(visible: (T) -> Boolean, ...)`.
    func AnimatedVisibility(visible: (S) -> Bool, modifier: Modifier = .empty,
                            enter: EnterTransition = fadeIn() + expandIn(), exit: ExitTransition = shrinkOut() + fadeOut(),
                            file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                            content: (AnimatedVisibilityScope) -> Void) {
        animatedEnterExitImpl(self, visible: visible, modifier: modifier, enter: enter, exit: exit, label: "AnimatedVisibility",
                              site: siteKey(file, line, column), content: content)
    }
}
#endif
