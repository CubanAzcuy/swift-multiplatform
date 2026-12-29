/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
// Modified for SwiftMultiplatform: the movable content parts of Recomposer and Composition, in Swift for this slot table.
#if os(Android) || os(Linux) || os(WASI)
import SwiftMultiplatformFoundation
#else
import Foundation
#endif

/// An applier whose nodes can be taken out on their way to another composition, without being told they left.
public protocol MovableNodeApplier: Applier {
    func unlinkForMove(parent: AnyObject, index: Int, count: Int)
}

/// A node taken out with `unlinkForMove` that nobody took in the end.
public protocol MovableContentNode: AnyObject {
    func movableContentDiscarded()
}

struct WeakScope { weak var value: RecomposeScope? }

/// Whether movable content was ever composed: until then nothing looks for some below what leaves a composition.
nonisolated(unsafe) var hasMovableContentAnywhere = false

/// A place whose movable content waits for state (Compose's MovableContentStateReference for an insert).
struct MovableInsert {
    let scope: RecomposeScope
    let content: ObjectKey
}

/// Movable state that left its place and has not arrived at another (Compose's MovableContentState).
private struct ReleasedMovable {
    var table: SlotTable.Subtree
    /// Nodes taken out with `unlinkForMove`.
    let unlinked: [AnyObject]
    var content: ObjectKey { table.objectKeys[0]! }

    /// The first movable group of `content` below the root.
    func nested(_ content: ObjectKey) -> Int? {
        table.keys.indices.dropFirst().first { g in
            table.keys[g] == Composer.movableKey && table.objectKeys[g] == content && table.holdsMovableState(at: g)
        }
    }
}

/// What a `Recomposer` holds between movable content leaving one composition and arriving in another.
///
/// The order within a frame is Compose's:
///  1. A pass that removes movable content lifts its slot groups out on apply and `release`s them here. One
///     that adds content which is composed elsewhere (or lies here) leaves the place empty and `add`s it.
///  2. After every invalid composition has recomposed, `insertMoved` moves the released state to the waiting
///     places. A composition made during layout (a lazy item, a SubcomposeLayout slot) does the same for its
///     own places as soon as it is applied, so it is measured with its content.
///  3. After layout, `finish` moves what is left, composes anew what still waits, and forgets the state that
///     nobody took.
final class MovableContentStore {
    /// Guards `released` and `MovableContent.instances` (which several recomposers may share): a concurrent pass asks
    /// from another thread.
    private static let lock = NSLock()
    private var released: [ReleasedMovable] = []
    private var inserts: [MovableInsert] = []
    private var busy = false
    private var holding = false
    /// Something waits for the end of the frame.
    var onWork: (() -> Void)?

    var hasWork: Bool {
        !released.isEmpty || inserts.contains { insert in
            insert.scope.awaitingInsert && insert.scope.composition.map { !$0.isDisposed && !$0.isDeactivated } == true
        }
    }

    /// Notes a new place of `content`. True if it has to wait: the content is composed somewhere already, or its
    /// state has left and not arrived.
    func register<Args>(_ scope: RecomposeScope, of content: MovableContent<Args>) -> Bool {
        MovableContentStore.lock.lock(); defer { MovableContentStore.lock.unlock() }
        content.instances.removeAll { $0.value == nil }
        let key = ObjectKey.other(AnyHashable(content))
        let elsewhere = released.contains { $0.content == key || $0.nested(key) != nil } || content.instances.contains {
            guard let s = $0.value, !s.awaitingInsert, s.anchor?.isValid == true, let c = s.composition else { return false }
            return !c.isDisposed && !c.isDeactivated && c.movableStore === self
        }
        content.instances.append(WeakScope(value: scope))
        return elsewhere
    }

    /// State changed that content on its way has read: that part runs again where it arrives.
    func statesChanged(_ ids: Set<ObjectIdentifier>) {
        MovableContentStore.lock.lock(); defer { MovableContentStore.lock.unlock() }
        for state in released {
            for v in state.table.slots {
                if let scope = recomposeScope(v), scope.movingReads?.isDisjoint(with: ids) == false { scope.isInvalid = true }
            }
        }
    }

    /// Takes state out of `composition`: nothing there keeps or wakes it, and it keeps nothing of the composition. The scopes
    /// remember what they read and whether they were to run again (Compose's `MovableContentStateReference.invalidations`).
    func release(_ table: SlotTable.Subtree, from composition: Composition, unlinked: [AnyObject] = []) {
        for v in table.slots {
            guard let scope = recomposeScope(v) else { continue }
            scope.movingReads = composition.observations.states(of: scope)
            composition.observations.removeScope(scope)
            composition.invalidScopes[ObjectIdentifier(scope)] = nil
            scope.composition = nil
        }
        MovableContentStore.lock.lock()
        released.append(ReleasedMovable(table: table, unlinked: unlinked))
        MovableContentStore.lock.unlock()
        onWork?()
    }

    func add(_ new: [MovableInsert]) {
        if new.isEmpty { return }
        inserts += new
        onWork?()
    }

    /// While `body` runs, applied compositions don't take state yet: others still have theirs to release.
    func holdingInserts(_ body: () -> Void) {
        let previous = holding
        holding = true
        defer { holding = previous }
        body()
    }

    /// A composition was applied outside the recomposer's loop (during layout, or by hand).
    func applied(in composition: Composition) {
        if busy || holding || (inserts.isEmpty && released.isEmpty) { return }
        // Without a recomposer there is no frame to wait for.
        if composition.recomposer == nil { _ = finish() } else { _ = insert(only: composition, anew: false) }
    }

    /// `Composition.recompose()` called by hand (not by the recomposer): that was the whole frame.
    func recomposedByHand() {
        if !holding { _ = finish() }
    }

    /// Moves released state to the places that wait for it.
    func insertMoved() -> Bool {
        inserts.isEmpty ? false : insert(only: nil, anew: false)
    }

    /// The end of the frame. Returns true if something was composed.
    func finish() -> Bool {
        if busy || (inserts.isEmpty && released.isEmpty) { return false }
        var composed = false
        // Forgetting can release more (a lazy list inside discarded content).
        repeat {
            if insert(only: nil, anew: true) { composed = true }
            busy = true
            discard()
            busy = false
        } while !released.isEmpty
        return composed
    }

    /// The recomposer is going away: nothing will arrive.
    func discardAll() {
        inserts.removeAll()
        while !released.isEmpty { discard() }
    }

    /// Moved state goes first, one place at a time: composing it again, or composing anew, can release more.
    private func insert(only: Composition?, anew: Bool) -> Bool {
        if busy { return false }
        busy = true
        defer { busy = false }
        var composed = false
        while true {
            inserts.removeAll { i in
                guard i.scope.awaitingInsert, i.scope.anchor?.isValid == true else { return true }
                return i.scope.composition.map { $0.isDisposed || $0.isDeactivated } ?? false
            }
            func ready(_ i: MovableInsert) -> Composition? {
                guard let c = i.scope.composition, only == nil || c === only, c.canCompose else { return nil }
                return c
            }
            var next: (index: Int, composition: Composition, state: ReleasedMovable?)?
            var detach: (node: AnyObject, index: Int, count: Int)?
            for (k, i) in inserts.enumerated() {
                if let c = ready(i), let s = released.lastIndex(where: { $0.content == i.content }) {
                    next = (k, c, take(s))
                    break
                }
            }
            if next == nil, anew {
                // Content nested in state that nobody wants as a whole comes out of it.
                for (k, i) in inserts.enumerated() {
                    guard let c = ready(i) else { continue }
                    next = (k, c, takeNested(i.content, detaching: &detach))
                    break
                }
            }
            guard let (index, composition, state) = next else { return composed }
            let scope = inserts.remove(at: index).scope
            scope.awaitingInsert = false
            if let detach {          // still under a node of the state it was taken out of
                composition.applier.onBeginChanges()
                if let movable = composition.applier as? MovableNodeApplier {
                    movable.unlinkForMove(parent: detach.node, index: detach.index, count: detach.count)
                } else {
                    composition.applier.remove(parent: detach.node, index: detach.index, count: detach.count)
                }
                composition.applier.onEndChanges()
            }
            trace("Compose:insertMovableContent") {
                if let state { composition.adopt(state.table, at: scope) } else { scope.invalidate() }
                composition.recompose()
            }
            composed = true
        }
    }

    private func take(_ index: Int) -> ReleasedMovable {
        MovableContentStore.lock.lock(); defer { MovableContentStore.lock.unlock() }
        return released.remove(at: index)
    }

    private func takeNested(_ content: ObjectKey, detaching: inout (node: AnyObject, index: Int, count: Int)?) -> ReleasedMovable? {
        MovableContentStore.lock.lock(); defer { MovableContentStore.lock.unlock() }
        for k in released.indices.reversed() {
            // A container that still has a place to go to takes its content with it.
            if inserts.contains(where: { $0.content == released[k].content }) { continue }
            if let g = released[k].nested(content) {
                if released[k].table.nodeCounts[g] > 0, let place = released[k].table.nodePlace(of: g) {
                    detaching = (place.node, place.index, released[k].table.nodeCounts[g])
                }
                return ReleasedMovable(table: released[k].table.extract(g), unlinked: [])
            }
        }
        return nil
    }

    private func discard() {
        MovableContentStore.lock.lock()
        let gone = released
        released.removeAll()
        MovableContentStore.lock.unlock()
        for state in gone {
            var observers: [RememberObserver] = []
            for v in state.table.slots {
                if let h = rememberedHolder(v) {
                    observers.append(h.observer)
                } else if let s = recomposeScope(v) {
                    s.release()
                } else if hasLifecycleNodes, let node = v as? ComposeNodeLifecycleCallback {
                    observers.append(LeavingNode(node, released: true))
                }
            }
            for (a, _) in state.table.anchors { a.location = -1 }
            for o in observers.reversed() { o.onForgotten() }
            for n in state.unlinked { (n as? MovableContentNode)?.movableContentDiscarded() }
        }
    }
}

extension Composition {
    var canCompose: Bool {
        !isDisposed && !isDeactivated && pending == nil && paused == nil && !isComposingConcurrently && !composer.isComposing
    }

    /// Whether group `g` (data at `d`) is movable content with state of its own: composed, and not just waiting for it.
    func holdsMovableState(at g: Int, data d: Int) -> Bool {
        guard table.keys[g] == Composer.movableKey, !isDeactivated, table.sizes[g] > 1,
              let scope = recomposeScope(table.slots[d + table.dataCounts[g]]) else { return false }
        return !scope.awaitingInsert
    }

    /// Lifts all movable content out, for content that is being recycled or torn down and may be wanted elsewhere in
    /// this frame (Compose's `reportAllMovableContent`). What nobody takes is forgotten at the end of the frame.
    public func releaseMovableContent() {
        guard hasMovableContent, !isDisposed, !isDeactivated, pending == nil, paused == nil, !isComposingConcurrently else {
            return
        }
        var found: [Int] = []
        var g = 0, d = 0
        while g < table.groupsCount {
            if holdsMovableState(at: g, data: d) {
                found.append(g)
                d += table.dataSizes[g]
                g += table.sizes[g]
            } else {
                d += table.dataCounts[g]
                g += 1
            }
        }
        if found.isEmpty { return }
        var lifted: [(SlotTable.Subtree, [AnyObject])] = []
        for g in found.reversed() {              // later ones first, so earlier positions stay valid
            let (ds, ancestors, node, index) = table.locate(g, rootNode: rootNode)
            let n = table.sizes[g], dataSize = table.dataSizes[g], count = table.nodeCounts[g]
            var nodes: [AnyObject] = []
            if count > 0 {
                applier.onBeginChanges()
                if let movable = applier as? MovableNodeApplier {
                    nodes = table.topNodes(g, ds)
                    movable.unlinkForMove(parent: node, index: index, count: count)
                } else {
                    applier.remove(parent: node, index: index, count: count)
                }
                applier.onEndChanges()
            }
            let sub = table.extract(g, n, dataAt: ds, dataCount: dataSize)
            table.settleAnchors()
            table.resize(ancestors, groups: -n, data: -dataSize, nodes: -count)
            lifted.append((sub, nodes))
        }
        for (sub, nodes) in lifted.reversed() { movableStore.release(sub, from: self, unlinked: nodes) }
    }

    /// `dispose()` for a subcomposition whose movable content may be wanted elsewhere.
    public func disposeReleasingMovableContent() {
        pending?.abandon()
        releaseMovableContent()
        dispose()
    }

    /// Puts moved state where `placeholder`'s movable group is and lets it compose with what is around it now (Compose's
    /// `insertMovableContentReferences`): its body runs, and below that what would have run at the old place too. All of it
    /// runs only if the composition locals are others here.
    func adopt(_ sub: SlotTable.Subtree, at placeholder: RecomposeScope) {
        guard let body = placeholder.anchor?.location, body > 0 else { return }
        let g = body - 1                         // the body is the movable group's only child
        let (ds, ancestors, node, index) = table.locate(g, rootNode: rootNode)
        let n = table.sizes[g], d = table.dataSizes[g], oldNodes = table.nodeCounts[g]
        // The arguments and the block stay the ones of this place.
        var sub = sub
        let sameLocals = (sub.slots[0] as? MovablePlace).flatMap { old in (table.slots[ds] as? MovablePlace)?.hasLocals(of: old) } ?? false
        sub.slots[0] = table.slots[ds]
        let block = placeholder.block
        for k in ds..<(ds + d) { recomposeScope(table.slots[k])?.release() }
        table.removeGroups(at: g, count: n, dataAt: ds, dataCount: d)
        table.insertSubtree(at: g, dataAt: ds, sub)
        table.settleAnchors()
        let newNodes = sub.nodeCounts[0]
        table.resize(ancestors, groups: sub.groupCount - n, data: sub.slots.count - d, nodes: newNodes - oldNodes)
        hasMovableContent = true
        let bodyScope = recomposeScope(table.slots[ds + sub.dataCounts[0]])
        bodyScope?.block = block
        if !sameLocals { bodyScope?.localsChanged = true }
        if oldNodes > 0 || newNodes > 0 {
            applier.onBeginChanges()
            if oldNodes > 0 { applier.remove(parent: node, index: index, count: oldNodes) }
            for (k, moved) in table.topNodes(g, ds).enumerated() {
                applier.insertTopDown(parent: node, index: index + k, node: moved)
                applier.insertBottomUp(parent: node, index: index + k, node: moved)    // already built
            }
            applier.onEndChanges()
        }
        for k in ds..<(ds + sub.slots.count) {
            guard let s = recomposeScope(table.slots[k]) else { continue }
            s.composition = self
            for state in s.movingReads ?? [] { observations.record(state, s) }
            s.movingReads = nil
            let runs = s.isInvalid || s === bodyScope || !sameLocals
            s.isInvalid = false
            if runs { s.invalidate() }
        }
    }
}
