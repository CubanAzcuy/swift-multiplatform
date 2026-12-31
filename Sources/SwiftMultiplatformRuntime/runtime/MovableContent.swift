/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
#if os(Android) || os(Linux) || os(WASI)
import SwiftMultiplatformFoundation
#else
import Foundation
#endif

// Modified for SwiftMultiplatform: rewritten in Swift for this runtime's composer.

/// Compose's movable content: composable content whose state (remembered values, effects, scopes)
/// and nodes move with it when it is invoked at a different place in the same composition, instead
/// of being disposed at the old place and recreated at the new one.
///
/// ```swift
/// let video = remember { movableContentOf { VideoPlayer(url) } }
/// if isFullscreen { Box(.fillMaxSize()) { video() } } else { Card { video() } }
/// ```
///
/// State also moves between compositions of one `Recomposer`, such as from a screen into a lazy list
/// item or a `SubcomposeLayout` slot and back; `MovableContentStore` says when.
public final class MovableContent<Args>: Hashable {
    let content: (Args) -> Void
    /// Body scopes of the places this content is composed at (guarded by the store's lock).
    var instances: [WeakScope] = []

    public init(_ content: @escaping (Args) -> Void) { self.content = content }

    public static func == (a: MovableContent, b: MovableContent) -> Bool { a === b }
    public func hash(into h: inout Hasher) { h.combine(ObjectIdentifier(self)) }

    public func callAsFunction(_ args: Args) {
        let c = composer()
        c.startGroup(Composer.movableKey, objectKey: AnyHashable(self))
        movableBody(c.movableParameter(args))
        c.endGroup()
    }

    /// Restart group whose parameters are the ones of the place it is at: after a move the group re-runs
    /// from the block made there, with that place's arguments.
    private func movableBody(_ parameter: MovableParameter<Args>) {
        let c = composer()
        // Not part of it where it is called from: after a move it runs again from another place, and has to find the same group.
        let scope = withCallSiteValue(0) { c.startRestartGroup(Composer.movableBodyKey) }
        scope.used = true           // moved content is run again from its block
        if !scope.isMovableBody {
            // New here. If the content is composed elsewhere, its state may be on the way: wait for apply.
            scope.isMovableBody = true
            c.composition.hasMovableContent = true
            hasMovableContentAnywhere = true
            let store = c.composition.movableStore
            if store.register(scope, of: self) {
                scope.awaitingInsert = true
                c.recordMovableInsert(MovableInsert(scope: scope, content: .other(AnyHashable(self))))
            }
        }
        if scope.awaitingInsert {
            c.leaveForMovableInsert(scope)
        } else {
            let changed = Args.self == Void.self ? c.changed(0) : c.changed(parameter.value as Any)
            if !changed && c.canSkip(scope) {
                c.skipToGroupEnd()
            } else {
                // Content keys must not depend on where it is invoked, or its groups wouldn't match after a move.
                c.runBody(scope) { withCallSiteValue(0) { self.content(parameter.value) } }
            }
        }
        c.endRestartGroup(scope) { [unowned self] in self.movableBody(parameter) }
    }
}

/// Where movable content was invoked.
class MovablePlace {
    /// The composition locals there.
    var locals: LocalMap = [:]

    func hasLocals(of other: MovablePlace) -> Bool {
        isSameLocalMap(locals, other.locals) || locals.count == other.locals.count && locals.allSatisfy { id, value in other.locals[id].map { areEqual($0, value) } ?? false }
    }
}

/// What one invocation of movable content was called with.
final class MovableParameter<Args>: MovablePlace {
    var value: Args
    init(_ value: Args) { self.value = value }
}

public extension MovableContent where Args == Void {
    func callAsFunction() {
        callAsFunction(Void())
    }
}

public extension MovableContent {
    func callAsFunction<P1, P2>(_ p1: P1, _ p2: P2) where Args == (P1, P2) { callAsFunction((p1, p2)) }
    func callAsFunction<P1, P2, P3>(_ p1: P1, _ p2: P2, _ p3: P3) where Args == (P1, P2, P3) { callAsFunction((p1, p2, p3)) }
    func callAsFunction<P1, P2, P3, P4>(_ p1: P1, _ p2: P2, _ p3: P3, _ p4: P4) where Args == (P1, P2, P3, P4) {
        callAsFunction((p1, p2, p3, p4))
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

public func movableContentOf<P1, P2>(_ content: @escaping (P1, P2) -> Void) -> MovableContent<(P1, P2)> {
    MovableContent { (a: (P1, P2)) in content(a.0, a.1) }
}
public func movableContentOf<P1, P2, P3>(_ content: @escaping (P1, P2, P3) -> Void) -> MovableContent<(P1, P2, P3)> {
    MovableContent { (a: (P1, P2, P3)) in content(a.0, a.1, a.2) }
}
public func movableContentOf<P1, P2, P3, P4>(_ content: @escaping (P1, P2, P3, P4) -> Void) -> MovableContent<(P1, P2, P3, P4)> {
    MovableContent { (a: (P1, P2, P3, P4)) in content(a.0, a.1, a.2, a.3) }
}

public func movableContentWithReceiverOf<R>(_ content: @escaping (R) -> Void) -> MovableContent<R> {
    MovableContent(content)
}
public func movableContentWithReceiverOf<R, P1, P2>(_ content: @escaping (R, P1, P2) -> Void) -> MovableContent<(R, P1, P2)> {
    MovableContent { (a: (R, P1, P2)) in content(a.0, a.1, a.2) }
}
public func movableContentWithReceiverOf<R, P1, P2, P3>(_ content: @escaping (R, P1, P2, P3) -> Void) -> MovableContent<(R, P1, P2, P3)> {
    MovableContent { (a: (R, P1, P2, P3)) in content(a.0, a.1, a.2, a.3) }
}

/// Compose's `movableContentWithReceiverOf`: the receiver is the first parameter here.
public func movableContentWithReceiverOf<R, P>(_ content: @escaping (R, P) -> Void) -> MovableContent<(R, P)> {
    MovableContent { (args: (R, P)) in content(args.0, args.1) }
}
