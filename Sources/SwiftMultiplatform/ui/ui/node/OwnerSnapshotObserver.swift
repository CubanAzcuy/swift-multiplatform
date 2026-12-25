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

/// Tracks state reads made outside composition (Compose's OwnerSnapshotObserver):
/// layout-phase reads re-measure/re-place a node, draw-phase reads re-record a layer, and reads in a
/// graphicsLayer lambda only redraw the frame. Targets are held weakly; entries die with their nodes.
final class OwnerObserver {
    private struct Entry {
        weak var target: AnyObject?
        /// A target reads states for more than one thing (a layer for its drawing and its properties, a node for its layout and its
        /// semantics); each has its own action.
        var kind = 0
        let action: (AnyObject) -> Void
    }
    /// Who read one state, in the order they came.
    private struct Readers {
        private struct Key: Hashable { let target: ObjectIdentifier; let kind: Int }
        private(set) var list: [Entry] = []
        private var keys: [ObjectIdentifier] = []
        /// Where each is in `list`, once there are too many to look through.
        private var places: [Key: Int] = [:]
        private var pruneAt = 32

        mutating func add(_ target: AnyObject, _ kind: Int, _ action: @escaping (AnyObject) -> Void) {
            let id = ObjectIdentifier(target), key = Key(target: id, kind: kind)
            let place = places.isEmpty ? list.indices.first { keys[$0] == id && list[$0].kind == kind } : places[key]
            if let place {
                // Another object may live where one that is gone did.
                if list[place].target !== target { list[place] = Entry(target: target, kind: kind, action: action) }
                return
            }
            list.append(Entry(target: target, kind: kind, action: action)); keys.append(id)
            if !places.isEmpty { places[key] = list.count - 1 }
            guard list.count > 8, places.isEmpty || list.count > pruneAt else { return }
            if list.count > pruneAt { dropDead() }
            for i in list.indices { places[Key(target: keys[i], kind: list[i].kind)] = i }
        }
        /// Compose's clearInvalidObservations.
        mutating func dropDead() {
            let live = list.indices.filter { list[$0].target != nil }
            if live.count != list.count { list = live.map { list[$0] }; keys = live.map { keys[$0] } }
            places = [:]; pruneAt = max(32, list.count * 2)
        }
    }
    private var entries: [ObjectIdentifier: Readers] = [:]
    /// How many read `state`, for tests.
    func readers(of state: StateObject) -> Int { entries[ObjectIdentifier(state)]?.list.count ?? 0 }
    private var handle: ApplyObserverHandle?

    init() {
        // What reads the states lives on the main thread; a state may be written on another.
        handle = Snapshot.registerApplyObserver { [weak self] changed in
            if Thread.isMainThread { self?.onChanged(changed) } else { DispatchQueue.main.async { self?.onChanged(changed) } }
        }
    }

    /// Runs `block`, attributing every state read inside it to `target`.
    func observe<R>(_ target: AnyObject, kind: Int = 0, action: @escaping (AnyObject) -> Void, _ block: () -> R) -> R {
        // Held strongly, only while the block runs: an object that was ever referenced weakly counts its references slowly from then on.
        // And one closure for all reads: this runs for every element that is measured or drawn.
        reading.append((target, kind, action))
        defer { reading.removeLast() }
        return Snapshot.holdingNotifications { Snapshot.observeReads(onRead, block) }
    }
    /// What the blocks that run now belong to, the innermost last.
    private var reading: [(target: AnyObject, kind: Int, action: (AnyObject) -> Void)] = []
    private lazy var onRead: (StateObject) -> Void = { [unowned self] state in self.wasRead(state) }

    private func wasRead(_ state: StateObject) {
        guard let now = reading.last else { return }
        entries[ObjectIdentifier(state), default: Readers()].add(now.target, now.kind, now.action)
        prune()
    }

    /// A read of the lookahead pass of a `LookaheadScope` asks for both passes; one only the approach pass made, for that pass alone.
    func layout<R>(_ node: LayoutNode, _ block: () -> R) -> R {
        if let l = node.look, l.swapped {
            return observe(l, action: { ($0 as? LookaheadPassDelegate)?.node?.requestLayout() }, block)
        }
        return observe(node, action: {
            guard let n = $0 as? LayoutNode else { return }
            n.requestLayout(approachOnly: n.look?.twoPass == true && n.approachInSubtree)
        }, block)
    }

    /// The state a popup's position provider reads, apart from what measuring the same node read.
    func popupPosition<R>(_ node: LayoutNode, _ block: () -> R) -> R {
        observe(node, kind: 4, action: { ($0 as? LayoutNode)?.requestLayout() }, block)
    }

    /// What only the placement reads: it places again and measures nothing (Compose's observeLayoutSnapshotReads).
    func placement<R>(_ node: LayoutNode, _ block: () -> R) -> R {
        if node.look != nil { return layout(node, block) }
        return observe(node, kind: 3, action: { ($0 as? LayoutNode)?.requestPlacement() }, block)
    }

    /// What a `semantics { }` block reads: assistive technology and tests hear that it changed (Compose's observeSemanticsReads).
    func semantics(_ node: LayoutNode, _ block: () -> Void) {
        observe(node, kind: 2, action: {
            guard let n = $0 as? LayoutNode else { return }
            n.invalidateSemantics()
            n.rootOwner?.onSemanticsChanged()
            n.requestDraw()
        }, block)
    }

    func draw<R>(_ layer: RenderNode, _ block: () -> R) -> R {
        observe(layer, action: { ($0 as? RenderNode)?.markDirty() }, block)
    }

    func layerProps<R>(_ layer: RenderNode, _ block: () -> R) -> R {
#if os(Android) || os(Linux)
        observe(layer, kind: 1, action: { let l = $0 as? RenderNode; l?.resolved = nil; l?.node?.requestDraw() }, block)
#else
        observe(layer, action: { ($0 as? RenderNode)?.node?.requestDraw() }, block)
#endif
    }

    func drawCache<R>(_ cache: DrawCacheState, layer: RenderNode, _ block: () -> R) -> R {
        observe(cache, action: { [weak layer] c in
            (c as? DrawCacheState)?.valid = false
            layer?.markDirty()
        }, block)
    }

    /// Forgets what is no longer there (Compose's clearInvalidObservations), each time as many states again have been read.
    private var pruneAt = 512
    private func prune() {
        guard entries.count > pruneAt else { return }
        entries = entries.compactMapValues { r in var r = r; r.dropDead(); return r.list.isEmpty ? nil : r }
        pruneAt = max(512, entries.count * 2)
    }

    private func onChanged(_ ids: Set<ObjectIdentifier>) {
        for id in ids {
            guard let list = entries.removeValue(forKey: id)?.list else { continue }   // re-registered on next read
            for e in list { if let t = e.target { e.action(t) } }
        }
    }
}
#endif
