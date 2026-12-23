/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import ComposeFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// Tracks state reads made outside composition (Compose's OwnerSnapshotObserver):
/// layout-phase reads re-measure/re-place a node, draw-phase reads re-record a layer, and reads in a
/// graphicsLayer lambda only redraw the frame. Targets are held weakly; entries die with their nodes.
final class OwnerObserver {
    private struct Entry {
        weak var target: AnyObject?
        let action: (AnyObject) -> Void
    }
    private var entries: [ObjectIdentifier: [Entry]] = [:]
    private var handle: ApplyObserverHandle?

    init() {
        handle = Snapshot.registerApplyObserver { [weak self] changed in self?.onChanged(changed) }
    }

    /// Runs `block`, attributing every state read inside it to `target`.
    func observe<R>(_ target: AnyObject, action: @escaping (AnyObject) -> Void, _ block: () -> R) -> R {
        Snapshot.observeReads({ [weak self, weak target] state in
            guard let self, let target else { return }
            let id = ObjectIdentifier(state)
            var list = self.entries[id] ?? []
            if !list.contains(where: { $0.target === target }) {
                list.append(Entry(target: target, action: action))
                self.entries[id] = list
            }
        }, block)
    }

    func layout<R>(_ node: LayoutNode, _ block: () -> R) -> R {
        observe(node, action: { ($0 as? LayoutNode)?.requestLayout() }, block)
    }

    func draw<R>(_ layer: RenderNode, _ block: () -> R) -> R {
        observe(layer, action: { ($0 as? RenderNode)?.markDirty() }, block)
    }

    func layerProps<R>(_ layer: RenderNode, _ block: () -> R) -> R {
#if os(Android) || os(Linux)
        observe(layer, action: { let l = $0 as? RenderNode; l?.resolved = nil; l?.node?.requestDraw() }, block)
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

    private func onChanged(_ ids: Set<ObjectIdentifier>) {
        for id in ids {
            guard let list = entries.removeValue(forKey: id) else { continue }   // re-registered on next read
            for e in list { if let t = e.target { e.action(t) } }
        }
    }
}
#endif
