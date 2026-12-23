/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
#if os(Android) || os(Linux)
import ComposeFoundation
#else
import Foundation
#endif

/// Compose's movable content: composable content whose state (remembered values, effects, scopes)
/// and nodes move with it when it is invoked at a different place in the same composition, instead
/// of being disposed at the old place and recreated at the new one.
///
/// ```swift
/// let video = remember { movableContentOf { VideoPlayer(url) } }
/// if isFullscreen { Box(.fillMaxSize()) { video() } } else { Card { video() } }
/// ```
///
/// Mechanism: when the group leaves its old location it is stashed rather than forgotten; if the same
/// content is inserted elsewhere in that pass, the stashed subtree is swapped in on apply and its scopes
/// recompose with the latest arguments. Otherwise it is removed normally. Moves between different
/// compositions (e.g. into a lazy item) are not supported yet: there the content starts fresh.
public final class MovableContent<Args>: Hashable {
    let content: (Args) -> Void
    var latest: Args?

    public init(_ content: @escaping (Args) -> Void) { self.content = content }

    public static func == (a: MovableContent, b: MovableContent) -> Bool { a === b }
    public func hash(into h: inout Hasher) { h.combine(ObjectIdentifier(self)) }

    public func callAsFunction(_ args: Args) {
        let c = composer()
        latest = args
        c.startGroup(Composer.movableKey, objectKey: AnyHashable(self))
        movableBody()
        c.endGroup()
    }

    /// Restart group whose parameters are always the latest invocation's: after a move the group
    /// re-runs from its stashed block, which must not carry the arguments captured where it was.
    private func movableBody() {
        let c = composer()
        let scope = c.startRestartGroup(Composer.movableBodyKey)
        let changed = Args.self == Void.self ? c.changed(0) : c.changed(latest! as Any)
        if !changed && c.canSkip(scope) {
            c.skipToGroupEnd()
        } else {
            // Content keys must not depend on where it is invoked, or its groups wouldn't match after a move.
            c.runBody(scope) { withCallSiteValue(0) { self.content(self.latest!) } }
        }
        c.endRestartGroup(scope) { [unowned self] in self.movableBody() }
    }
}

public extension MovableContent where Args == Void {
    func callAsFunction() {
        callAsFunction(Void())
    }
}

/// `movableContentOf { ... }`. Remember the result: `remember { movableContentOf { ... } }`.
public func movableContentOf(_ content: @escaping () -> Void) -> MovableContent<Void> {
    MovableContent { (_: Void) in content() }
}

/// Movable content with a parameter (use a tuple for several).
public func movableContentOf<P>(_ content: @escaping (P) -> Void) -> MovableContent<P> {
    MovableContent(content)
}

/// Compose's `movableContentWithReceiverOf`: the receiver is the first parameter here.
public func movableContentWithReceiverOf<R, P>(_ content: @escaping (R, P) -> Void) -> MovableContent<(R, P)> {
    MovableContent { (args: (R, P)) in content(args.0, args.1) }
}
