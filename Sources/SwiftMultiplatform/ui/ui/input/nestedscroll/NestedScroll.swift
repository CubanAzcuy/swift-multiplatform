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
    var parents: [ScrollChainEntry] { node?.owner.map { ScrollChainEntry.ancestors(of: $0, below: node) } ?? [] }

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
        await ScrollChainEntry.postFling(parents, consumed: consumed, available: available)
    }
}

struct NestedScrollElement: ModifierNodeElement {
    let connection: NestedScrollConnection
    let dispatcher: NestedScrollDispatcher?
    static func == (a: Self, b: Self) -> Bool { a.connection === b.connection && a.dispatcher === b.dispatcher }
    func create() -> NestedScrollNode { let n = NestedScrollNode(); update(n); return n }
    func update(_ node: NestedScrollNode) {
        node.connection = connection
        node.dispatcher = dispatcher
        dispatcher?.node = node
    }
}

final class NestedScrollNode: ModifierNode {
    var connection: NestedScrollConnection?
    var dispatcher: NestedScrollDispatcher?
}

public extension Modifier {
    /// Compose's `Modifier.nestedScroll(connection, dispatcher)`.
    func nestedScroll(_ connection: NestedScrollConnection, dispatcher: NestedScrollDispatcher? = nil) -> Modifier {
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
            if first, let below, let idx = cur.allModifierNodes.firstIndex(where: { $0 === below }) {
                // Keep only participants declared before (outside) the dispatcher's modifier.
                entries = cur.ownScrollEntries(vertical: nil, beforeNodeIndex: idx)
            }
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
                guard d != 0 else { continue }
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
    static func postFling(_ parents: [ScrollChainEntry], consumed: Velocity, available: Velocity) async -> Velocity {
        var left = available, total = Velocity.Zero
        for e in parents {
            switch e {
            case .connection(let c):
                let used = await c.onPostFling(consumed: consumed + total, available: left)
                left = left - used; total = total + used
            case let .scrollable(s, vertical):
                // An outer scrollable takes the leftover fling (UIScrollView hands momentum to the parent).
                let v = vertical ? left.y : left.x
                guard abs(v) > 50, vertical ? s.canScrollVertically(-v) : s.canScrollVertically(-v) else { continue }
                s.fling(velocity: -v)
                let used = vertical ? Velocity(0, v) : Velocity(v, 0)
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
    /// `vertical` filters scrollables by axis (nil keeps both); `beforeNodeIndex` keeps only
    /// custom modifier nodes before that index in `allModifierNodes`.
    func ownScrollEntries(vertical: Bool?, beforeNodeIndex: Int? = nil) -> [ScrollChainEntry] {
        var out: [ScrollChainEntry] = []
        if beforeNodeIndex == nil, case .lazyColumn = kind, let host = lazyHost, vertical == nil || vertical == host.vertical,
           host.userScrollEnabled, let st = host.state {
            // Before the list itself: it doesn't hear the list's own scrolling, which starts the chain.
            if let c = st.innerConnection { out.append(.connection(c)) }
            out.append(.scrollable(st.onScreen, vertical: host.vertical))
        }
        let nodes = allModifierNodes
        for (i, m) in nodes.enumerated().reversed() {
            if let limit = beforeNodeIndex, i >= limit { continue }
            if let s = m as? NestedScrollNode, let c = s.connection { out.append(.connection(c)) }
            if let s = m as? ScrollableModifierNode, s.enabled, vertical == nil || vertical == s.vertical {
                out.append(.scrollable(s.target, vertical: s.vertical))
            }
        }
        if beforeNodeIndex == nil {
            for e in modifier.elements.reversed() {
                if case let .scroll(state, v) = e, vertical == nil || v == vertical, state.scrollEnabled {
                    out.append(.scrollable(state.onScreen, vertical: v))
                }
            }
        }
        return out
    }

    /// The chain for a gesture at `p0`: the innermost scrollable on `vertical` under the point, then
    /// every connection and same-axis scrollable above it. Empty if nothing scrolls on that axis.
    func scrollChain(at p0: CGPoint, vertical: Bool) -> [ScrollChainEntry] {
        guard let s = scrollable(at: p0, vertical: vertical), let owner = owningNode(of: s, at: p0, vertical: vertical) else { return [] }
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

    /// The layout node whose modifiers (or lazy host) hold `s`, on the hit path at `p0`.
    func owningNode(of s: Scrollable, at p0: CGPoint, vertical: Bool) -> LayoutNode? {
        if isolationLayer?.props.clip == true, !frame.contains(p0) { return nil }
        let p = isolationLayer.map { $0.untransform(p0) } ?? p0
        let inner = mapThroughLayers(p, upTo: modifier.elements.count)
        for ch in drawOrder.reversed() {
            if let found = ch.owningNode(of: s, at: inner, vertical: vertical) { return found }
        }
        return ownScrollEntries(vertical: vertical).contains { $0.asScrollable === s } ? self : nil
    }
}
#endif
