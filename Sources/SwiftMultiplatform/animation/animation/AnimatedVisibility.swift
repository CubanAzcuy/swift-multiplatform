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
    /// What a gesture does to the content while its transition is deferred.
    var mutableTransformState: SharedMutableTransformState?
    init(_ t: Transition<EnterExitState>) { transition = t }

    /// Compose's `Modifier.animateEnterExit(enter, exit, label)` for a child of AnimatedVisibility.
    public func animateEnterExit(enter: EnterTransition = fadeIn(), exit: ExitTransition = fadeOut(), label: String = "animateEnterExit",
                                 file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> Modifier {
        enterExitModifier(transition, enter: enter, exit: exit, label: label, site: siteKey(file, line, column))
    }
}

public extension Modifier {
    /// Compose's `Modifier.animateEnterExit` (pass the AnimatedVisibilityScope).
    __consuming func animateEnterExit(_ scope: AnimatedVisibilityScope, enter: EnterTransition = fadeIn(), exit: ExitTransition = fadeOut(),
                          label: String = "animateEnterExit",
                          file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> Modifier {
        then(scope.animateEnterExit(enter: enter, exit: exit, label: label, file: file, line: line, column: column))
    }
}

private final class VisibilityFlag { var hasBeenVisible = false }

/// Shared implementation: a child Transition<EnterExitState> of any transition, the enter/exit modifier on a
/// Box around the content, and composition only while visible or animating.
func animatedEnterExitImpl<T: Equatable>(_ transition: Transition<T>, visible: (T) -> Bool, modifier: Modifier,
                                         enter: EnterTransition, exit: ExitTransition, label: String, site: Int, keepsAfterExit: Bool = false,
                                         mutableTransform: MutableTransform? = nil, content: (AnimatedVisibilityScope) -> Void) {
    key(AnyHashable(site)) {
        guard let c = Composer.current else { return }
        let flag = c.rememberImpl(siteKey(#fileID, #line, #column), keys: []) { VisibilityFlag() }
        // As Compose, a sought segment says by its two ends alone whether the content leaves or has not come yet.
        if transition.isSeekable && !transition.isSettled { flag.hasBeenVisible = visible(transition.currentState) }
        else if visible(transition.currentState) { flag.hasBeenVisible = true }
        // A deferred transition composes what it has prepared, ready to enter.
        let comes = transition.pendingTargetState.map(visible) ?? false
        if comes { flag.hasBeenVisible = true }
        let isTarget = visible(transition.targetState)
        let child = transition.createChildTransition(label: "EnterExitTransition") { state -> EnterExitState in
            if visible(state) { return .visible }
            if comes && !isTarget { return .preEnter }
            return flag.hasBeenVisible ? .postExit : .preEnter
        }
        let composed = child.currentState == .visible || child.targetState == .visible || child.currentState != child.targetState
            || comes || (keepsAfterExit && child.currentState == .postExit)
        if composed {
            let scope = c.rememberImpl(siteKey(#fileID, #line, #column), keys: []) { AnimatedVisibilityScope(child) }
            let tracker: EnterExitTransitionTracker? = child.isDeferred
                ? c.rememberImpl(siteKey(#fileID, #line, #column), keys: []) { EnterExitTransitionTracker() } : nil
            scope.mutableTransformState = tracker?.transformState
            #if os(Android) || os(Linux)
            // Compose: leaving content has no size in the lookahead pass, and its content gets the minimum constraints.
            let leaving = !visible(transition.targetState)
            let outer = modifier.lookaheadAware().layout { measurable, constraints in
                let p = measurable.measure(constraints)
                let gone = leaving && (measurable as? LayoutNode.ChainMeasurable)?.ctx.lookahead == true
                return SwiftMultiplatform.layout(gone ? 0 : p.width, gone ? 0 : p.height) { _ in p.place(.zero) }
            }
            Box(outer.then(enterExitModifier(child, enter: enter, exit: exit, label: label, site: site, mutableTransform: mutableTransform, tracker: tracker)), propagateMinConstraints: true) {
                content(scope)
            }
            #else
            Box(modifier.then(enterExitModifier(child, enter: enter, exit: exit, label: label, site: site, mutableTransform: mutableTransform, tracker: tracker))) {
                content(scope)
            }
            #endif
        } else {
            // It starts anew: the next time it enters, not from where it left to.
            flag.hasBeenVisible = false
            child.starts(at: .preEnter); child.setTarget(.preEnter)
        }
    }
}

/// Whether what is emitted now goes straight into a Row or a Column (Compose knows it from the RowScope or ColumnScope around the call).
private func stacked() -> (row: Bool, column: Bool) {
    switch (Composer.current?.parentNode as? LayoutNode)?.kind {
    case .row?: return (true, false)
    case .column?: return (false, true)
    default: return (false, false)
    }
}
private func scopedEnter() -> EnterTransition {
    let s = stacked()
    return fadeIn() + (s.row ? expandHorizontally() : s.column ? expandVertically() : expandIn())
}
private func scopedExit() -> ExitTransition {
    let s = stacked()
    return fadeOut() + (s.row ? shrinkHorizontally() : s.column ? shrinkVertically() : shrinkOut())
}

/// Compose's `AnimatedVisibility(visible, modifier, enter, exit, label, content)`.
/// Defaults: `fadeIn() + expandIn()` / `shrinkOut() + fadeOut()`; directly in a Column only the height changes and directly in a Row only
/// the width, as with Compose's overloads for those scopes.
public func AnimatedVisibility(_ visible: Bool, modifier: Modifier = .empty,
                               enter: EnterTransition? = nil, exit: ExitTransition? = nil,
                               label: String = "AnimatedVisibility",
                               file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                               content: (AnimatedVisibilityScope) -> Void) {
    let site = siteKey(file, line, column)
    let t = updateTransition(visible, label: label, file: file, line: line, column: column)
    animatedEnterExitImpl(t, visible: { $0 }, modifier: modifier, enter: enter ?? scopedEnter(), exit: exit ?? scopedExit(), label: label, site: site &+ 7, content: content)
}

/// Compose's `AnimatedVisibility(visibleState: MutableTransitionState<Boolean>, ...)`: set
/// `visibleState.targetState` to animate; `MutableTransitionState(false)` with target true animates in on appear.
public func AnimatedVisibility(visibleState: MutableTransitionState<Bool>, modifier: Modifier = .empty,
                               enter: EnterTransition? = nil, exit: ExitTransition? = nil,
                               label: String = "AnimatedVisibility",
                               file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                               content: (AnimatedVisibilityScope) -> Void) {
    let site = siteKey(file, line, column)
    let t = rememberTransition(visibleState, label: label, file: file, line: line, column: column)
    animatedEnterExitImpl(t, visible: { $0 }, modifier: modifier, enter: enter ?? scopedEnter(), exit: exit ?? scopedExit(), label: label, site: site &+ 7, content: content)
}

public extension DeferredTransition {
    /// Compose's `DeferredTransition<T>.DeferredAnimatedVisibility(visible, ..., mutableTransform)`: while the transition is
    /// deferred, `mutableTransform` moves the content; `animateTo` goes on from there.
    func DeferredAnimatedVisibility(visible: (S) -> Bool, modifier: Modifier = .empty,
                                    enter: EnterTransition = fadeIn() + expandIn(), exit: ExitTransition = shrinkOut() + fadeOut(),
                                    mutableTransform: MutableTransform? = nil,
                                    file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                                    content: (AnimatedVisibilityScope) -> Void) {
        animatedEnterExitImpl(self, visible: visible, modifier: modifier, enter: enter, exit: exit, label: "AnimatedVisibility",
                              site: siteKey(file, line, column), mutableTransform: mutableTransform, content: content)
    }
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
    /// `keepsAfterExit`: AnimatedContent keeps what has left until everything has finished (KeepUntilTransitionsFinished).
    internal func animatedVisibility(visible: (S) -> Bool, modifier: Modifier, enter: EnterTransition, exit: ExitTransition, keepsAfterExit: Bool,
                                     mutableTransform: MutableTransform? = nil,
                                     file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                                     content: (AnimatedVisibilityScope) -> Void) {
        animatedEnterExitImpl(self, visible: visible, modifier: modifier, enter: enter, exit: exit, label: "AnimatedVisibility",
                              site: siteKey(file, line, column), keepsAfterExit: keepsAfterExit, mutableTransform: mutableTransform,
                              content: content)
    }
}
#endif
