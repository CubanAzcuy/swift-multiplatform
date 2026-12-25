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
    private var entries: [ObjectIdentifier: [Entry]] = [:]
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
        let id = ObjectIdentifier(state)
        var list = entries[id] ?? []
        guard !list.contains(where: { $0.target === now.target && $0.kind == now.kind }) else { return }
        list.append(Entry(target: now.target, kind: now.kind, action: now.action))
        entries[id] = list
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
        entries = entries.compactMapValues { l in let live = l.filter { $0.target != nil }; return live.isEmpty ? nil : live }
        pruneAt = max(512, entries.count * 2)
    }

    private func onChanged(_ ids: Set<ObjectIdentifier>) {
        for id in ids {
            guard let list = entries.removeValue(forKey: id) else { continue }   // re-registered on next read
            for e in list { if let t = e.target { e.action(t) } }
        }
    }
}
#endif
