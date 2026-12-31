/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

// androidx.compose.ui.input.nestedscroll: NestedScrollConnection, NestedScrollDispatcher,
// Modifier.nestedScroll. Deltas and velocities use Compose's sign convention: the direction the
// finger moves (dragging the finger down gives a positive y), so collapsing-toolbar code ports as is.

/// Compose's NestedScrollSource.
public enum NestedScrollSource: Equatable {
    /// A drag, mouse wheel or keyboard scroll.
    case userInput
    /// A fling or an animated scroll.
    case sideEffect
    public static let UserInput = NestedScrollSource.userInput
    public static let SideEffect = NestedScrollSource.sideEffect
    @available(*, deprecated, renamed: "UserInput") public static let Drag = NestedScrollSource.userInput
    @available(*, deprecated, renamed: "SideEffect") public static let Fling = NestedScrollSource.sideEffect
}

/// Compose's NestedScrollConnection. Return what you consumed.
public protocol NestedScrollConnection: AnyObject {
    func onPreScroll(_ available: CGPoint, source: NestedScrollSource) -> CGPoint
    func onPostScroll(consumed: CGPoint, available: CGPoint, source: NestedScrollSource) -> CGPoint
    @MainActor func onPreFling(_ available: Velocity) async -> Velocity
    @MainActor func onPostFling(consumed: Velocity, available: Velocity) async -> Velocity
}

public extension NestedScrollConnection {
    func onPreScroll(_ available: CGPoint, source: NestedScrollSource) -> CGPoint { .zero }
    func onPostScroll(consumed: CGPoint, available: CGPoint, source: NestedScrollSource) -> CGPoint { .zero }
    @MainActor func onPreFling(_ available: Velocity) async -> Velocity { .Zero }
    @MainActor func onPostFling(consumed: Velocity, available: Velocity) async -> Velocity { .Zero }
}

/// Lets a custom scrolling component send its own deltas through the chain of ancestors
/// (Compose's NestedScrollDispatcher). Attach it with `Modifier.nestedScroll(connection, dispatcher)`.
public final class NestedScrollDispatcher {
    weak var node: NestedScrollNode?
    public init() {}

    /// Ancestor participants, innermost first (connections and scrollables above the modifier).
    var parents: [ScrollChainEntry] {
        guard let node, node.isAttached, let owner = node.owner else { return [] }
        lastKnownParents = ScrollChainEntry.ancestors(of: owner, below: node)
        return lastKnownParents
    }
    /// Who was above when this last dispatched: a fling that ends after the node has left still reaches them.
    private var lastKnownParents: [ScrollChainEntry] = []

    /// Where to launch the fling that is dispatched from here: the outermost nestedScroll above, or this node.
    /// Cancelled once the node has left.
    public var coroutineScope: TaskScope {
        guard let node, node.isAttached else {
            let cancelled = TaskScope()
            cancelled.onForgotten()
            return cancelled
        }
        var scope = node.coroutineScope, n = node.owner
        while let x = n {
            for m in x.allModifierNodes { if let s = m as? NestedScrollNode, s !== node, x !== node.owner { scope = s.coroutineScope } }
            n = x.parent
        }
        return scope
    }

    public func dispatchPreScroll(_ available: CGPoint, source: NestedScrollSource) -> CGPoint {
        ScrollChainEntry.preScroll(parents, available, source)
    }
    public func dispatchPostScroll(consumed: CGPoint, available: CGPoint, source: NestedScrollSource) -> CGPoint {
        ScrollChainEntry.postScroll(parents, consumed: consumed, available: available, source)
    }
    @MainActor public func dispatchPreFling(_ available: Velocity) async -> Velocity {
        await ScrollChainEntry.preFling(parents, available)
    }
    @MainActor public func dispatchPostFling(consumed: Velocity, available: Velocity) async -> Velocity {
        let now = parents
        return await ScrollChainEntry.postFling(node?.isAttached == true ? now : lastKnownParents, consumed: consumed, available: available,
                                                clock: (node?.owner?.rootOwner as? ComposeView)?.recomposer.frameClock)
    }
}

struct NestedScrollElement: ModifierNodeElement {
    let connection: NestedScrollConnection
    let dispatcher: NestedScrollDispatcher?
    static func == (a: Self, b: Self) -> Bool { a.connection === b.connection && a.dispatcher === b.dispatcher }
    func create() -> NestedScrollNode { let n = NestedScrollNode(); update(n); return n }
    func update(_ node: NestedScrollNode) {
        node.connection = connection
        if let old = node.dispatcher, old !== dispatcher, old.node === node { old.node = nil }      // a replaced one is detached
        node.dispatcher = dispatcher
        dispatcher?.node = node
    }
}

/// A connection under a bar that moves away: a scroller that starts at `top` goes on to the edge above it.
package protocol RaisedClipConnection: AnyObject { var top: CGFloat { get } }

package final class NestedScrollNode: ModifierNode {
    package var connection: NestedScrollConnection?
    var dispatcher: NestedScrollDispatcher?
}

/// A node to delegate to from a node of your own, as `Modifier.nestedScroll` has.
public func nestedScrollModifierNode(_ connection: NestedScrollConnection, dispatcher: NestedScrollDispatcher?) -> ModifierNode {
    NestedScrollElement(connection: connection, dispatcher: dispatcher).create()
}

public extension Modifier {
    /// Compose's `Modifier.nestedScroll(connection, dispatcher)`.
    __consuming func nestedScroll(_ connection: NestedScrollConnection, dispatcher: NestedScrollDispatcher? = nil) -> Modifier {
        then(NestedScrollElement(connection: connection, dispatcher: dispatcher))
    }
}

/// One participant in a scroll chain.
enum ScrollChainEntry {
    case scrollable(Scrollable, vertical: Bool)
    case connection(NestedScrollConnection)

    var asScrollable: Scrollable? { if case .scrollable(let s, _) = self { return s }; return nil }

    /// Entries on `node` and its ancestors, innermost first. With `below`, entries of modifier nodes
    /// before it on the same layout node (outer modifiers) are included, the ones after it are not.
    static func ancestors(of node: LayoutNode, below: ModifierNode?) -> [ScrollChainEntry] {
        var out: [ScrollChainEntry] = []
        var n: LayoutNode? = node
        var first = true
        while let cur = n {
            var entries = cur.ownScrollEntries(vertical: nil)
            // Keep only participants declared before (outside) the dispatcher's modifier.
            if first, let below { entries = cur.ownScrollEntries(vertical: nil, before: below) }
            out.append(contentsOf: entries)
            first = false
            #if os(Android) || os(Linux)
            n = cur.isOverlay ? nil : cur.parent        // a popup or dialog is a window of its own
            #else
            n = cur.parent
            #endif
        }
        return out
    }

    // MARK: Compose's dispatch order: pre outermost-first, post innermost-first.

    static func preScroll(_ parents: [ScrollChainEntry], _ available: CGPoint, _ source: NestedScrollSource) -> CGPoint {
        var consumed = CGPoint.zero
        for e in parents.reversed() {
            guard case .connection(let c) = e else { continue }
            let left = CGPoint(x: available.x - consumed.x, y: available.y - consumed.y)
            let used = c.onPreScroll(left, source: source)
            consumed.x += used.x; consumed.y += used.y
        }
        return consumed
    }

    static func postScroll(_ parents: [ScrollChainEntry], consumed: CGPoint, available: CGPoint,
                           _ source: NestedScrollSource) -> CGPoint {
        var left = available, total = CGPoint.zero
        for e in parents {
            switch e {
            case .connection(let c):
                let used = c.onPostScroll(consumed: CGPoint(x: consumed.x + total.x, y: consumed.y + total.y), available: left, source: source)
                left.x -= used.x; left.y -= used.y; total.x += used.x; total.y += used.y
            case let .scrollable(s, vertical):
                // An outer scrollable consumes its child's leftover (finger direction → scroll delta).
                let d = vertical ? left.y : left.x
                guard d != 0, !s.isScrollInProgress else { continue }      // one that scrolls by itself is left alone (performRawScroll)
                let used = -s.dispatchRawDelta(-d)
                if vertical { left.y -= used; total.y += used } else { left.x -= used; total.x += used }
            }
        }
        return total
    }

    @MainActor
    static func preFling(_ parents: [ScrollChainEntry], _ available: Velocity) async -> Velocity {
        var consumed = Velocity.Zero
        for e in parents.reversed() {
            guard case .connection(let c) = e else { continue }
            consumed = consumed + (await c.onPreFling(available - consumed))
        }
        return consumed
    }

    @MainActor
    static func postFling(_ parents: [ScrollChainEntry], consumed: Velocity, available: Velocity, clock: FrameClock? = nil) async -> Velocity {
        var left = available, total = Velocity.Zero
        for e in parents {
            switch e {
            case .connection(let c):
                let used = await c.onPostFling(consumed: consumed + total, available: left)
                left = left - used; total = total + used
            case let .scrollable(s, vertical):
                // An outer scrollable takes the leftover fling (UIScrollView hands momentum to the parent).
                let v = vertical ? left.y : left.x
                #if os(Android) || os(Linux)
                guard v != 0, s.canScrollVertically(-v) else { continue }
                // As Google's onPostFling: the parent flings to the end and takes only what it used up, so those above get the rest.
                var rest = -v
                if let clock {
                    await s.scroll { scope in rest = await ScrollableDefaults.flingBehavior().performFling(scope, initialVelocity: -v, clock: clock) }
                } else {
                    s.fling(velocity: -v); rest = 0
                }
                let used = vertical ? Velocity(0, v + rest) : Velocity(v + rest, 0)
                #else
                guard abs(v) > 50, s.canScrollVertically(-v) else { continue }     // UIScrollView: a slow rest stays where it is
                s.fling(velocity: -v)
                let used = vertical ? Velocity(0, v) : Velocity(v, 0)
                #endif
                left = left - used; total = total + used
            }
        }
        return total
    }
}

extension Scrollable {
    /// Whether a scroll delta (positive = toward the end) can move this scrollable.
    func canScrollVertically(_ delta: CGFloat) -> Bool { delta > 0 ? canScrollForward : canScrollBackward }
}

extension LayoutNode {
    /// Scroll participants declared on this node, innermost (last modifier) first.
    /// `vertical` filters scrollables by axis (nil keeps both); `before` keeps only what stands before that node.
    func ownScrollEntries(vertical: Bool?, before: ModifierNode? = nil) -> [ScrollChainEntry] {
        var out: [ScrollChainEntry] = []
        if before == nil, case .lazyColumn = kind, let host = lazyHost, vertical == nil || vertical == host.vertical,
           host.userScrollEnabled, let st = host.state {
            // Before the list itself: it doesn't hear the list's own scrolling, which starts the chain.
            if let c = st.innerConnection { out.append(.connection(c)) }
            out.append(.scrollable(st.onScreen, vertical: host.vertical))
        }
        var inside = before != nil
        for k in modifier.elements.indices.reversed() {
            if case let .scroll(state, v) = modifier.elements[k] {
                if !inside, vertical == nil || v == vertical, state.scrollEnabled { out.append(.scrollable(state.onScreen, vertical: v)) }
                continue
            }
            guard k < slots.count, let nodes = slots[k]?.custom?.flattened else { continue }
            for m in nodes.reversed() {
                if inside { if m === before { inside = false }; continue }
                if let s = m as? NestedScrollNode, let c = s.connection { out.append(.connection(c)) }
                if let s = m as? ScrollableModifierNode, s.enabled, vertical == nil || vertical == s.vertical {
                    out.append(.scrollable(s.target, vertical: s.vertical))
                }
            }
        }
        return out
    }

    /// The chain for a gesture at `p0`: the innermost scrollable on `vertical` under the point, then
    /// every connection and same-axis scrollable above it. Empty if nothing scrolls on that axis.
    func scrollChain(at p0: CGPoint, vertical: Bool) -> [ScrollChainEntry] {
        LayoutNode.scrollChain(from: scrollHit(at: p0, vertical: vertical)[vertical], vertical: vertical)
    }
    static func scrollChain(from found: ScrollHit.Found?, vertical: Bool) -> [ScrollChainEntry] {
        guard let (s, owner) = found else { return [] }
        var chain: [ScrollChainEntry] = []
        var n: LayoutNode? = owner
        var started = false
        while let cur = n {
            for e in cur.ownScrollEntries(vertical: vertical) {
                if !started {
                    // Skip participants inside the innermost scrollable (modifiers after it on its node).
                    if e.asScrollable === s { started = true } else { continue }
                }
                chain.append(e)
            }
            #if os(Android) || os(Linux)
            n = cur.isOverlay ? nil : cur.parent        // a popup or dialog is a window of its own: the page behind it stays
            #else
            n = cur.parent
            #endif
        }
        return chain
    }

    /// The node that holds `s`, from `node` outwards.
    static func owner(of s: Scrollable, from node: LayoutNode?, vertical: Bool) -> LayoutNode? {
        var n = node
        while let cur = n, !cur.ownScrollEntries(vertical: vertical).contains(where: { $0.asScrollable === s }) { n = cur.parent }
        return n
    }

    /// The layout node whose modifiers (or lazy host) hold `s`, on the hit path at `p0`.
    func owningNode(of s: Scrollable, at p0: CGPoint, vertical: Bool) -> LayoutNode? {
        if transformLayer?.props.clip == true, !frame.contains(p0) { return nil }
        let p = transformLayer.map { $0.untransform(p0) } ?? p0
        let inner = mapThroughLayers(p, upTo: modifier.elements.count)
        for ch in drawOrder.reversed() {
            if let found = ch.owningNode(of: s, at: inner, vertical: vertical) { return found }
        }
        return ownScrollEntries(vertical: vertical).contains { $0.asScrollable === s } ? self : nil
    }
}
#endif
