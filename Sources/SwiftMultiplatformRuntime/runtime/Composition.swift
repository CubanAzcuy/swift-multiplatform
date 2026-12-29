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

/// A restartable unit of composition (Compose's RecomposeScopeImpl). Lives in its restart group's
/// first slot; the anchor locates that group as the table is edited.
public final class RecomposeScope {
    weak var composition: Composition?
    var anchor: Anchor?
    var block: (() -> Void)?
    public internal(set) var isInvalid = false { didSet { computedCauses = nil } }
    /// The computed and derived states that made it invalid, while nothing else did (Compose's invalidation instances). nil: it runs.
    private var computedCauses: Set<ObjectIdentifier>?
    /// The restart group's key (tracing names the body by it when it recomposes on its own).
    var key = 0
    /// It read state or was asked for (Compose's `used`): only such a scope keeps its block and can be invalidated.
    var used = false
    /// It moved to where the composition locals are others: nothing below it skips when it runs next.
    var localsChanged = false
    /// A pausable pass put its body off, and whether the content there was being reused then: both until it runs.
    var isPaused = false
    var pausedReusing = false
    /// The scope of movable content's body.
    var isMovableBody = false
    /// Movable content that is composed only after apply, once it's known whether its state moves here.
    var awaitingInsert = false
    /// The states read by the last run, while the scope is in movable content that has left its place and not arrived.
    var movingReads: Set<ObjectIdentifier>?
    /// The states it read, each with the run that read it (Compose's trackedInstances), and the number of the last run.
    var trackedReads: ScatterTable<Int>?
    var readToken = 0
    /// The computed states the last run read, each with the question whether the value it got still stands.
    var computedValues: [ObjectIdentifier: () -> Bool]?

    init(composition: Composition, anchor: Anchor) {
        self.composition = composition
        self.anchor = anchor
    }

    /// Schedules this scope to re-run on the next recomposition (`currentRecomposeScope.invalidate()`).
    public func invalidate() { invalidate(by: nil) }

    /// `state`: what changed, nil for a call of `invalidate()`.
    func invalidate(by state: ObjectIdentifier?) {
        guard let c = composition else {
            if movingReads != nil { isInvalid = true }      // it runs where it arrives
            return
        }
        // A pass composing on another thread owns the scope flags: queue it for after that pass applies.
        if c.deferInvalidationIfComposingConcurrently(self) { return }
        // What follows is the main thread's: it moves anchors and sets these flags.
        if !onMainThread() {
            DispatchQueue.main.async { self.invalidate(by: state) }
            return
        }
        guard used, !c.isDisposed, !c.isDeactivated, let a = anchor, a.isValid else { return }
        c.currentObserver?.onScopeInvalidated(self, state)
        // A derived state is asked again as a computed one is, with the value from before this change.
        if let state, !SnapshotEngine.changedDerived.isEmpty, let holds = SnapshotEngine.changedDerived[state] {
            if let holds {
                if computedValues == nil { computedValues = [:] }
                if computedValues![state] == nil { computedValues![state] = holds }
            } else {
                computedValues?[state] = nil
            }
        }
        var computed: ObjectIdentifier?
        if computedValues != nil, let state, computedValues![state] != nil { computed = state }
        if isInvalid {                                // already queued; may be parked after an error
            if let computed { computedCauses?.insert(computed) } else { computedCauses = nil }
            c.noteNewInput()
            return
        }
        isInvalid = true
        if let computed { computedCauses = [computed] }
        c.scheduleInvalid(self)
    }

    /// Compose's isInvalidFor, asked when recomposition reaches the scope: false if only computed and derived states made it invalid and
    /// each has the value it got again.
    func stillNeedsToRun() -> Bool {
        guard let causes = computedCauses else { return true }
        return !causes.allSatisfy { computedValues?[$0]?() == true }
    }

    /// Called on apply when the group was removed: breaks every edge so nothing keeps the scope alive.
    func release() {
        if let c = composition {
            c.currentObserver?.onScopeDisposed(self)
            c.invalidScopes[ObjectIdentifier(self)] = nil
            c.observations.removeScope(self)       // by its own list: Compose looks through every observation after the apply
            if let a = anchor { c.table.releaseAnchor(a) }
        }
        anchor = nil
        block = nil
        isInvalid = false
        movingReads = nil
        computedValues = nil
        trackedReads = nil
    }
}

/// A composition's observations: state -> the scopes that read it during their last run (Compose's `observations`), with each
/// scope's side of them (RecomposeScopeImpl's trackedInstances: what it read, and in which run).
final class Observations {
    let map = ScopeMap<RecomposeScope>()

    /// RecomposeScopeImpl.recordRead with CompositionImpl.recordReadOf.
    func record(_ state: ObjectIdentifier, _ scope: RecomposeScope) {
        let tracked: ScatterTable<Int>
        if let t = scope.trackedReads { tracked = t } else { tracked = ScatterTable<Int>(); scope.trackedReads = tracked }
        if tracked.put(state, scope.readToken) != scope.readToken { map.add(state, scope) }
    }

    /// RecomposeScopeImpl.end: what an earlier run read and the last one did not is no longer observed.
    func dropStaleReads(of scope: RecomposeScope) {
        guard let tracked = scope.trackedReads else { return }
        let token = scope.readToken
        tracked.removeIf { state, read in
            if read == token { return false }
            map.remove(state, scope)
            return true
        }
    }

    /// Everything `scope` reads, now and not at the next apply: it moves somewhere else.
    func removeScope(_ scope: RecomposeScope) {
        scope.trackedReads?.forEach { state, _ in map.remove(state, scope) }
        scope.trackedReads = nil
    }

    func isRead(_ state: ObjectIdentifier) -> Bool { map.contains(state) }

    func states(of scope: RecomposeScope) -> Set<ObjectIdentifier> {
        var states = Set<ObjectIdentifier>()
        scope.trackedReads?.forEach { state, _ in states.insert(state) }
        return states
    }

    func forEachScope(of state: ObjectIdentifier, _ body: (RecomposeScope) -> Void) { map.forEachScopeOf(state, body) }

    /// Only when every scope in it is released.
    func removeAll() { map.clear() }
}

/// The result of a composition pass that has not been applied yet (Compose's ChangeList).
///
/// How to take back one thing a pass changed in place. The common ones are cases of their own: a closure for each costs a heap box.
enum Undo {
    case block(RecomposeScope, (() -> Void)?)
    case callback(Callback, () -> Void)
    case run(() -> Void)
}

/// The composer only read the slot table. Everything it decided is recorded here: slot-table ops
/// (replayed by SlotWriter, O(edits)), node insert/remove/move/update, scope releases, observation
/// updates, lambda refreshes, RememberObserver callbacks and SideEffects.
/// `abandon()` drops the ops, restores scope flags, and calls `onAbandoned` on new remembered objects.
public final class PendingComposition {
    unowned let composition: Composition
    let ops: [SlotOp]
    var changes: [Change]
    var remembered: [RememberObserver]
    let forgotten: [RememberObserver]
    let sideEffects: [() -> Void]
    let releases: [RecomposeScope]
    let ran: [RecomposeScope]
    var reads: [(ObjectIdentifier, RecomposeScope)]
    let undo: [Undo]
    var previousContent: (() -> Void)?
    var previousGeneration = 0
    /// The mutable snapshot the pass composed in: applied on `apply()`, disposed on `abandon()`, so
    /// state writes made during an abandoned pass never become visible.
    var snapshot: MutableSnapshot?
    /// Movable content of this pass that waits for state from elsewhere.
    var movableInserts: [MovableInsert] = []
    var previousDeactivated = false
    /// Set when a composable reported an error during the pass: `apply()` abandons it instead.
    public internal(set) var error: Error?
    var composeStackTrace: ComposeStackTrace?
    /// Restart scopes whose bodies a pausable pass postponed (PausedComposition).
    var pausedScopes: [RecomposeScope] = []
    /// state → scopes that read it only after this pass wrote it (no recomposition needed for that write).
    var satisfiedReads: [ObjectIdentifier: Set<ObjectIdentifier>] = [:]
    public private(set) var isResolved = false

    init(composition: Composition, ops: [SlotOp], changes: [Change], remembered: [RememberObserver],
         forgotten: [RememberObserver], sideEffects: [() -> Void], releases: [RecomposeScope],
         ran: [RecomposeScope], reads: [(ObjectIdentifier, RecomposeScope)], 
         undo: [Undo]) {
        self.composition = composition; self.ops = ops; self.changes = changes
        self.remembered = remembered; self.forgotten = forgotten; self.sideEffects = sideEffects
        self.releases = releases; self.ran = ran; self.reads = reads
        self.undo = undo
    }

    /// Table ops recorded by the pass (for tests and tooling).
    public var operationCount: Int { ops.count }
    public var hasNodeChanges: Bool { !changes.isEmpty }

    /// Applies the pass. A pass that recorded an error is abandoned instead (Compose's error recovery:
    /// the composition keeps its last applied state and stays usable); the error goes to
    /// `Composition.onError` and `Recomposer.currentErrors`.
    public func apply() {
        guard !isResolved else { return }
        isResolved = true
        if let error {
            composition.rollback(self)
            composition.recordError(error, composeStackTrace)
            return
        }
        composition.commit(self)
    }

    public func abandon() {
        guard !isResolved else { return }
        isResolved = true
        composition.rollback(self)
    }
}

/// A slot table plus the node tree it drives (Compose's CompositionImpl / ReusableComposition).
public final class Composition {
    let table = SlotTable()
    public let applier: Applier
    public let rootNode: AnyObject
    public weak var recomposer: Recomposer?
    /// CompositionLocals inherited from the parent composition (subcompositions).
    public var parentLocals: LocalMap
    /// The key hash of the composition this one is inside of, where it was made.
    package var parentKeyHash = 0
    /// Set by `init(parent:)`: what stops following the place the context was taken at, and whether that place provides other
    /// static values since the last pass, so that the next one starts at the root.
    fileprivate var unfollow: (() -> Void)?
    var parentChanged = false

    /// The mark of the parent's static locals at the last full pass (Composer.composeRoot).
    var parentStamp: AnyObject?

    var content: (() -> Void)?
    var contentGeneration = 0
    var invalidScopes: [ObjectIdentifier: RecomposeScope] = [:] { didSet { invalidOrder = nil } }
    /// `invalidScopes` by their place in the table (Compose keeps its invalidations in that order), for one state of both.
    private var invalidOrder: (version: Int, scopes: [(location: Int, scope: RecomposeScope)])?
    let observations = Observations()
    private(set) lazy var composer = Composer(composition: self)
    public private(set) var isDisposed = false
    public private(set) var isDeactivated = false
    /// Tooling (`setObserver`).
    var observer: CompositionObserver?
    /// The composition this one is inside of (`init(parent:)`), whose observer hears this one too while it has none of its own.
    weak var parentComposition: Composition?
    var currentObserver: CompositionObserver? { observer ?? parentComposition?.currentObserver }
    /// The context it was made with (`init(parent:)`).
    weak var parentContextValues: CompositionContextValues?
    /// Set once movable content was composed here; nothing looks for it in a composition that never had any.
    var hasMovableContent = false
    private lazy var ownMovableStore = MovableContentStore()
    /// Where movable state goes between leaving one place and arriving at another.
    var movableStore: MovableContentStore { recomposer?.movableStore ?? ownMovableStore }
    /// A composed-but-unapplied pass. No other pass can start until it is applied or abandoned.
    public private(set) var pending: PendingComposition?
    /// A pausable composition in progress (setPausableContent): normal passes wait for it.
    var paused: PausedComposition?
    #if os(Android) || os(Linux) || os(WASI)
    /// The frame in which the recomposer composed it last.
    var composedInFrame = 0
    #endif

    // Concurrent composition (recomposeConcurrently): main-thread flags, plus invalidations queued
    // from any thread while a pass composes elsewhere.
    public private(set) var isComposingConcurrently = false
    private let deferredLock = NSLock()
    private var deferredInvalidations: [RecomposeScope] = []
    private var disposeRequested = false, deactivateRequested = false
    private var invalidateAllRequested = false

    /// The last error reported while composing (the pass was abandoned).
    public private(set) var lastError: Error?
    /// Called on the main thread when a pass is abandoned because a composable reported an error.
    public var onError: ((Error) -> Void)?
    /// After an error, the failed scopes aren't retried until something invalidates the composition again.
    private var blockedByError = false

    public init(rootNode: AnyObject, applier: Applier, recomposer: Recomposer?, parentLocals: LocalMap = [:]) {
        self.rootNode = rootNode
        self.applier = applier
        self.recomposer = recomposer
        self.parentLocals = parentLocals
        recomposer?.register(self)
    }

    deinit { dispose() }

    /// A change of a `compositionLocalOf` value arrives by its state; another map (static or computed values) is told here.
    func follow(_ live: CompositionContextValues) {
        let listener = live.add { [weak self, unowned live] in
            guard let self, !self.isDisposed else { return }
            self.parentLocals = live.locals
            self.parentChanged = true
            self.invalidateAll()
            self.recomposer?.requestFrame()         // content that reads no state has no scope to ask for one
        }
        unfollow = { [weak live] in live?.remove(listener) }
    }

    // MARK: Content

    /// Composes and applies immediately.
    public func setContent(_ content: @escaping () -> Void) {
        precompose(content, reuse: isDeactivated).apply()        // after deactivate() everything starts anew
    }

    /// Recomposes new content over the existing table, keeping nodes but discarding remembered
    /// values and disabling skipping (Compose's `setContentWithReuse`, used by lazy lists).
    public func setContentWithReuse(_ content: @escaping () -> Void) {
        precompose(content, reuse: true).apply()
    }

    /// Composes without applying: no node, table, scope or RememberObserver side effects happen until
    /// `apply()`. Used by lazy-list prefetch (compose ahead, apply only if the item shows up).
    public func precompose(_ content: @escaping () -> Void, reuse: Bool) -> PendingComposition {
        precondition(!isDisposed, "composition is disposed")
        precondition(pending == nil, "apply or abandon the pending composition first")
        precondition(paused == nil, "apply or cancel the paused composition first")
        precondition(!isComposingConcurrently, "a concurrent pass is in progress")
        let prevContent = self.content, prevGen = contentGeneration, prevDeactivated = isDeactivated
        self.content = content
        contentGeneration &+= 1
        let snap = Snapshot.takeMutableSnapshot()
        changedDuringPass = []
        let p = snap.enter { composer.composeRoot(reusing: reuse) }
        p.snapshot = snap
        p.previousContent = prevContent
        p.previousGeneration = prevGen
        p.previousDeactivated = prevDeactivated
        pending = p
        return p
    }

    /// Forgets every remembered observer but keeps the table and nodes for later reuse.
    public func deactivate() {
        guard !isDisposed, !isDeactivated else { return }
        if isComposingConcurrently { deactivateRequested = true; return }   // done when the pass returns
        precondition(paused == nil, "Deactivate is not supported while pausable composition is in progress")
        pending?.abandon()
        releaseMovableContent()
        var observers: [RememberObserver] = []
        for k in table.slots.indices {
            if let h = rememberedHolder(table.slots[k]) {
                if h.observer is ReusableRememberObserver { continue }
                observers.append(h.observer)
                table.slots[k] = EmptySlot.value
            } else if let s = recomposeScope(table.slots[k]) {
                s.release()                     // whoever still has it can't run anything with it
                table.slots[k] = EmptySlot.value
            } else if hasLifecycleNodes, let node = table.slots[k] as? ComposeNodeLifecycleCallback {
                observers.append(LeavingNode(node, released: false))       // the node stays, for reuse
            }
        }
        applier.onBeginChanges()        // as Compose, for an applier that batches its work
        applier.onEndChanges()
        trace("Compose:deactivate") { for o in observers.reversed() { o.onForgotten() } }
        for s in invalidScopes.values { s.isInvalid = false }
        invalidScopes.removeAll()
        observations.removeAll()
        isDeactivated = true
    }

    public func dispose() {
        guard !isDisposed else { return }
        if isComposingConcurrently { disposeRequested = true; return }   // finished when the pass returns
        precondition(!composer.isComposing, "Composition is disposed while composing. If dispose is triggered by a call in a composable, wrap it in SideEffect.")
        unfollow?()
        unfollow = nil
        pending?.abandon()
        if let p = paused { paused = nil; p.cancelForDispose() }
        isDisposed = true
        var observers: [RememberObserver] = []
        for v in table.slots {
            if let h = rememberedHolder(v) {
                observers.append(h.observer)
            } else if let s = recomposeScope(v) {
                s.release()
            } else if hasLifecycleNodes, let node = v as? ComposeNodeLifecycleCallback {
                observers.append(LeavingNode(node, released: true))
            }
        }
        trace("Compose:Composer.dispose") { for o in observers.reversed() { o.onForgotten() } }
        table.reset()
        invalidScopes.removeAll()
        observations.removeAll()
        applier.onBeginChanges()
        applier.clear()
        applier.onEndChanges()
        recomposer?.unregister(self)
        content = nil
    }

    // MARK: Invalidation

    public var hasInvalidations: Bool {
        if isComposingConcurrently || paused != nil || blockedByError { return false }
        return parentChanged || !invalidScopes.isEmpty
    }

    /// Invalidates every restart scope, so the next recomposition re-runs all bodies (Compose's
    /// `ControlledComposition.invalidateAll`).
    public func invalidateAll() {
        guard !isDisposed, !isDeactivated else { return }
        if isComposingConcurrently { invalidateAllRequested = true; return }
        for v in table.slots {
            if let s = recomposeScope(v) { s.invalidate() }
        }
    }

    public func recompose() {
        guard !isDisposed, !isDeactivated, pending == nil, paused == nil, !isComposingConcurrently,
              !blockedByError, parentChanged || !invalidScopes.isEmpty else { return }
        let snap = Snapshot.takeMutableSnapshot()
        changedDuringPass = []
        let fromRoot = parentChanged
        parentChanged = false
        let p = trace("Compose:recompose") { snap.enter { fromRoot ? composer.composeRoot(reusing: false) : composer.recompose() } }
        p.snapshot = snap
        p.previousContent = content
        p.previousGeneration = contentGeneration
        pending = p
        p.apply()
        movableStore.recomposedByHand()
    }

    /// A scope a pass found it need not run: its place in the sorted list stays (it is passed over), or n such scopes would sort it n times.
    func dropSatisfied(_ scope: RecomposeScope) {
        let order = invalidOrder
        invalidScopes[ObjectIdentifier(scope)] = nil
        invalidOrder = order
    }

    func scheduleInvalid(_ scope: RecomposeScope) {
        invalidScopes[ObjectIdentifier(scope)] = scope
        blockedByError = false                  // new input: retry after an error
        recomposer?.requestFrame()
    }

    // MARK: Errors (Compose's composition error recovery)

    /// New input after a failed pass: allow a retry.
    func noteNewInput() {
        guard blockedByError else { return }
        blockedByError = false
        recomposer?.requestFrame()
    }

    func recordError(_ error: Error, _ composeStackTrace: ComposeStackTrace? = nil) {
        lastError = error
        blockedByError = true
        recomposer?.recordError(error, in: self, composeStackTrace)
        onError?(error)
    }

    // MARK: Concurrent composition

    /// True if `scope` was queued because a pass is composing on another thread.
    func deferInvalidationIfComposingConcurrently(_ scope: RecomposeScope) -> Bool {
        deferredLock.lock(); defer { deferredLock.unlock() }
        guard concurrentFlag else { return false }
        deferredInvalidations.append(scope)
        return true
    }
    /// Mirror of isComposingConcurrently read under deferredLock (any thread).
    private var concurrentFlag = false

    private func setComposingConcurrently(_ on: Bool) {
        deferredLock.lock()
        concurrentFlag = on
        deferredLock.unlock()
        isComposingConcurrently = on
    }

    /// Recomposes the invalid scopes on `queue` and applies the result on the main thread (Compose's
    /// `Recomposer.runRecomposeConcurrentlyAndApplyChanges`, per composition). The composer only reads
    /// the slot table and records changes, and the pass runs in its own mutable snapshot, so the main
    /// thread keeps running (state writes, events) while it composes. Invalidations that arrive
    /// meanwhile are queued and processed after apply. Returns true if a pass was applied.
    ///
    /// Composables must not touch main-thread-only objects while composing (node factories included).
    @MainActor
    @discardableResult
    public func recomposeConcurrently(on queue: DispatchQueue = .global(qos: .userInitiated)) async -> Bool {
        guard !isDisposed, !isDeactivated, pending == nil, paused == nil, !isComposingConcurrently,
              !blockedByError, !invalidScopes.isEmpty else { return false }
        return await runConcurrently(on: queue, previousContent: content, previousGeneration: contentGeneration,
                                     previousDeactivated: isDeactivated) { $0.recompose() }
    }

    /// `setContent` composed on `queue`, applied on the main thread.
    @MainActor
    public func setContentConcurrently(_ content: @escaping () -> Void,
                                       on queue: DispatchQueue = .global(qos: .userInitiated)) async {
        precondition(!isDisposed && pending == nil && paused == nil && !isComposingConcurrently)
        let prevContent = self.content, prevGen = contentGeneration, prevDeactivated = isDeactivated
        self.content = content
        contentGeneration &+= 1
        _ = await runConcurrently(on: queue, previousContent: prevContent, previousGeneration: prevGen,
                                  previousDeactivated: prevDeactivated) { $0.composeRoot(reusing: prevDeactivated) }
    }

    @MainActor
    private func runConcurrently(on queue: DispatchQueue, previousContent: (() -> Void)?, previousGeneration: Int,
                                 previousDeactivated: Bool,
                                 _ pass: @escaping (Composer) -> PendingComposition) async -> Bool {
        setComposingConcurrently(true)
        let snap = Snapshot.takeMutableSnapshot()
        changedDuringPass = []
        let box = UncheckedBox((composer, snap))
        let result: UncheckedBox<PendingComposition> = await withCheckedContinuation { cont in
            queue.async {
                let (composer, snap) = box.value
                let p = snap.enter { pass(composer) }
                cont.resume(returning: UncheckedBox(p))
            }
        }
        let p = result.value
        p.snapshot = snap
        p.previousContent = previousContent
        p.previousGeneration = previousGeneration
        p.previousDeactivated = previousDeactivated
        setComposingConcurrently(false)
        if disposeRequested {
            pending = p
            p.abandon()
            dispose()
            return false
        }
        pending = p
        let applied = p.error == nil
        p.apply()
        flushDeferredInvalidations()
        if deactivateRequested { deactivateRequested = false; deactivate() }
        return applied
    }

    private func flushDeferredInvalidations() {
        deferredLock.lock()
        let queued = deferredInvalidations
        deferredInvalidations.removeAll()
        deferredLock.unlock()
        for s in queued { s.invalidate() }
        if invalidateAllRequested {
            invalidateAllRequested = false
            invalidateAll()
        }
    }

    /// A pass is composed but not applied yet.
    public var hasPendingChanges: Bool { pending != nil }

    /// Invalidates the scopes that read any of these state objects (Compose's recordModificationsOf).
    public func recordModifications(of ids: Set<ObjectIdentifier>) { onStatesChanged(ids) }

    /// True if a scope of this composition read the state object in its last run.
    public func observes(_ state: StateObject) -> Bool { observations.isRead(ObjectIdentifier(state)) }

    /// State that changed since the running pass took its snapshot (nil: no pass). What the pass read is only observed once
    /// it is committed, so until then nobody else would hear of these changes.
    private var changedDuringPass: Set<ObjectIdentifier>?

    /// Ends the pass: scopes that read state which has changed since run again (Compose observes reads while composing).
    func catchUp(_ passes: [PendingComposition]) {
        let changed = changedDuringPass ?? []
        changedDuringPass = nil
        if changed.isEmpty { return }
        for p in passes {
            for (state, scope) in p.reads where changed.contains(state) && p.satisfiedReads[state]?.contains(ObjectIdentifier(scope)) != true {
                scope.invalidate()
            }
        }
    }

    func onStatesChanged(_ ids: Set<ObjectIdentifier>) {
        // Between the slices of a paused composition the change is dealt with at once: the next slice sees the new values.
        if paused?.statesChanged(ids) != true { changedDuringPass?.formUnion(ids) }
        guard !isDisposed, !isDeactivated else { return }
        for id in ids {
            let skip = suppressedInvalidations[id]
            observations.forEachScope(of: id) { scope in
                if skip?.contains(ObjectIdentifier(scope)) != true { scope.invalidate(by: id) }
            }
        }
    }
    private var suppressedInvalidations: [ObjectIdentifier: Set<ObjectIdentifier>] = [:]

    /// Pure lookup (no mutation), so an abandoned pass leaves the invalid set intact.
    func nextInvalidScope(from: Int, to: Int) -> RecomposeScope? {
        if invalidOrder?.version != table.anchorVersion {
            var found: [(location: Int, scope: RecomposeScope)] = []
            for s in invalidScopes.values { if let a = s.anchor, a.isValid { found.append((a.location, s)) } }
            found.sort { $0.location < $1.location }
            invalidOrder = (table.anchorVersion, found)
        }
        let scopes = invalidOrder!.scopes
        var low = 0, high = scopes.count
        while low < high {
            let mid = (low + high) / 2
            if scopes[mid].location < from { low = mid + 1 } else { high = mid }
        }
        while low < scopes.count, scopes[low].location < to {
            if scopes[low].scope.isInvalid { return scopes[low].scope }     // the others ran in this pass
            low += 1
        }
        return nil
    }

    func hasInvalidation(in range: Range<Int>) -> Bool {
        nextInvalidScope(from: range.lowerBound, to: range.upperBound) != nil
    }

    // MARK: Commit / rollback

    func commit(_ p: PendingComposition) {
        var snapshotConflict = false
        if let snap = p.snapshot {
            p.snapshot = nil
            // Writes made while composing become visible before effects run. A conflict (the same state
            // also changed concurrently, with no merge) keeps the concurrent value; the composition then
            // recomposes against it.
            // Apply observers run synchronously here: the write notifications of this pass skip scopes
            // that already composed with the written value.
            suppressedInvalidations = p.satisfiedReads
            if !snap.apply().succeeded { snapshotConflict = true }
            suppressedInvalidations = [:]
            snap.dispose()
        }
        defer { if snapshotConflict { invalidateAll() } }
        commitTable(p)
        commitBookkeeping(p)
        catchUp([p])
        if pending === p { pending = nil }
        applyChanges(p.changes, remembered: p.remembered, forgotten: p.forgotten, sideEffects: p.sideEffects)
        movableStore.applied(in: self)
    }

    /// Table half of a commit: replay the ops, lift removed movable content out, update the invalid set.
    /// A pausable composition runs this after each slice (the next slice reads the updated table).
    func commitTable(_ p: PendingComposition) {
        var writer = SlotWriter(table)
        writer.apply(p.ops)
        isDeactivated = false
        for s in p.ran where !s.isInvalid { invalidScopes[ObjectIdentifier(s)] = nil }
        for sub in writer.lifted { movableStore.release(sub, from: self) }
        for (id, s) in invalidScopes where s.anchor?.isValid != true { invalidScopes[id] = nil }
        // Bodies postponed by a pausable pass run in the next slice.
        for s in p.pausedScopes where s.anchor?.isValid == true {
            s.isInvalid = true
            invalidScopes[ObjectIdentifier(s)] = s
        }
    }

    /// Scope releases and read observations (deferred to the final apply when paused).
    func commitBookkeeping(_ p: PendingComposition) {
        for s in p.releases { s.release() }
        for s in p.ran { s.readToken &+= 1 }
        for (state, scope) in p.reads where scope.anchor?.isValid == true {
            observations.record(state, scope)
        }
        for s in p.ran { observations.dropStaleReads(of: s) }
        movableStore.add(p.movableInserts)
    }

    func rollback(_ p: PendingComposition) {
        changedDuringPass = nil
        p.snapshot?.dispose()
        p.snapshot = nil
        for u in p.undo.reversed() {
            switch u {
            case let .block(scope, previous): scope.block = previous
            case let .callback(callback, previous): callback.fn = previous
            case let .run(f): f()
            }
        }
        for s in p.ran where s.isInvalid { invalidScopes[ObjectIdentifier(s)] = s }
        content = p.previousContent
        contentGeneration = p.previousGeneration
        isDeactivated = p.previousDeactivated
        if pending === p { pending = nil }
        if !p.remembered.isEmpty { trace("Compose:abandons") { for o in p.remembered { o.onAbandoned() } } }
    }
    // MARK: Apply

    /// `slices`: several passes applied at once, where a later one can forget what an earlier one remembered.
    func applyChanges(_ changes: [Change], remembered: [RememberObserver],
                      forgotten: [RememberObserver], sideEffects: [() -> Void], slices: Bool = false) {
        var forgotten = forgotten
        // As in Compose, the applier hears of every pass that leaves something to do, also when no node changes.
        if !changes.isEmpty || !remembered.isEmpty || !forgotten.isEmpty || !sideEffects.isEmpty {
            applier.onBeginChanges()
            for change in changes {
                switch change {
                case let .insert(parent, index, node): applier.insertTopDown(parent: parent, index: index, node: node)
                case let .insertBottomUp(parent, index, node): applier.insertBottomUp(parent: parent, index: index, node: node)
                case let .remove(parent, index, count): applier.remove(parent: parent, index: index, count: count)
                case let .move(parent, from, to, count): applier.move(parent: parent, from: from, to: to, count: count)
                case let .update(node, f): applier.apply(node, f)
                case let .reuse(node):
                    // Deactivated by an earlier slice and used again by a later one: it hears the first before the second.
                    if slices, let i = forgotten.firstIndex(where: { ($0 as? LeavingNode)?.deactivates(node) == true }) {
                        forgotten.remove(at: i).onForgotten()
                    }
                    applier.reuse(node)
                }
            }
            applier.onEndChanges()
        }
        // As in Compose, an object that moved from one slot to another hears that it was forgotten and then remembered. Only what a
        // slice remembered and a later one dropped was never in the composition: it is abandoned.
        let rememberedIDs = slices ? Set(remembered.map { ObjectIdentifier($0) }) : []
        var abandoned = Set<ObjectIdentifier>(), abandons: [RememberObserver] = []
        if !forgotten.isEmpty {
            // Before anything hears it left: a composition disposed by its effect would take its movable content with it.
            if hasMovableContentAnywhere {
                for o in forgotten { (o as? CompositionContextValues)?.releaseMovableContent() }
            }
            trace("Compose:onForgotten") {
                for o in forgotten.reversed() {
                    let id = ObjectIdentifier(o)
                    if rememberedIDs.contains(id) { if abandoned.insert(id).inserted, !stillRemembered(o) { abandons.append(o) }; continue }
                    o.onForgotten()
                }
            }
        }
        if !remembered.isEmpty {
            trace("Compose:onRemembered") {
                for o in remembered where !abandoned.contains(ObjectIdentifier(o)) { o.onRemembered() }
            }
        }
        if !sideEffects.isEmpty { trace("Compose:sideeffects") { for f in sideEffects { f() } } }
        // Last, as Compose's dispatchAbandons.
        for o in abandons { o.onAbandoned() }
    }

    /// What a resumed slice remembered hears of it where it is in the content, not after everything the first slice reached
    /// (Compose's pausing scopes in its RememberEventDispatcher).
    func inCompositionOrder(_ observers: [RememberObserver]) -> [RememberObserver] {
        guard observers.count > 1 else { return observers }
        var places: [ObjectIdentifier: Int] = [:]
        for (i, v) in table.slots.enumerated() { if let h = rememberedHolder(v) { places[ObjectIdentifier(h.observer)] = i } }
        return observers.enumerated().sorted {
            (places[ObjectIdentifier($0.element)] ?? .max, $0.offset) < (places[ObjectIdentifier($1.element)] ?? .max, $1.offset)
        }.map(\.element)
    }

    private func stillRemembered(_ o: RememberObserver) -> Bool { table.slots.contains { rememberedHolder($0)?.observer === o } }

    // MARK: Hot reload

    /// Re-runs every body from the root with skipping disabled; remembered values are kept.
    func recomposeAllForHotReload() {
        guard !isDisposed, !isDeactivated, pending == nil, paused == nil, !isComposingConcurrently,
              let content else { return }
        composer.forceRecomposeAll = true
        defer { composer.forceRecomposeAll = false }
        blockedByError = false
        precompose(content, reuse: false).apply()
    }

    /// Set by `inheritedValuesChanged`, taken by the next full pass.
    var forcesNextPass = false

    /// Something from outside that bodies may have read without a state has changed: the next full pass skips nothing.
    package func inheritedValuesChanged() {
        forcesNextPass = true
        invalidateAll()
    }

    /// Compose's invalidateGroupsWithKey with findEffectiveRecomposeScope: what has the key runs again, through the nearest
    /// scope around it that is kept; the ones on the way down don't skip.
    func invalidateGroups(withKey key: Int) {
        guard !isDisposed, !isDeactivated, pending == nil, paused == nil, !isComposingConcurrently else { return }
        var d = 0, fromRoot = false
        var around: [(end: Int, scope: RecomposeScope)] = []
        for g in 0..<table.groupsCount {
            while let last = around.last, last.end <= g { around.removeLast() }
            let scope = table.flags[g].contains(.restart) && table.dataCounts[g] > 0 ? recomposeScope(table.slots[d]) : nil
            if table.keys[g] == key {
                if let scope, scope.used {
                    scope.invalidate()
                } else {
                    scope?.isInvalid = true
                    var found = false
                    for (_, above) in around.reversed() {
                        if above.used { above.invalidate(); found = true; break }
                        above.isInvalid = true
                    }
                    if !found { fromRoot = true }
                }
            }
            if let scope { around.append((g + table.sizes[g], scope)) }
            d += table.dataCounts[g]
        }
        if fromRoot, let content {
            blockedByError = false
            precompose(content, reuse: false).apply()
        }
    }

    /// Forgets all state and composes the content again.
    func resetForHotReload() {
        guard !isDisposed, pending == nil, paused == nil, !isComposingConcurrently, let content else { return }
        var observers: [RememberObserver] = []
        for v in table.slots {
            if let h = rememberedHolder(v) { observers.append(h.observer) } else if let s = recomposeScope(v) { s.release() }
            else if hasLifecycleNodes, let node = v as? ComposeNodeLifecycleCallback { observers.append(LeavingNode(node, released: true)) }
        }
        for o in observers.reversed() { o.onForgotten() }
        table.reset()
        invalidScopes.removeAll()
        observations.removeAll()
        applier.clear()
        blockedByError = false
        setContent(content)
    }

    // MARK: Pausable composition (Compose's PausableComposition)

    /// Starts composing `content` in slices: nothing happens until `resume(shouldPause:)`, and no node,
    /// RememberObserver or SideEffect change is visible until `apply()`. Bodies are postponed at restart
    /// group boundaries when `shouldPause` returns true (at least one body runs per slice).
    public func setPausableContent(_ content: @escaping () -> Void) -> PausedComposition {
        startPaused(content, reuse: false)
    }

    /// Pausable `setContentWithReuse` (lazy-list prefetch shape: compose a reused item over frames).
    public func setPausableContentWithReuse(_ content: @escaping () -> Void) -> PausedComposition {
        startPaused(content, reuse: true)
    }

    private func startPaused(_ content: @escaping () -> Void, reuse: Bool) -> PausedComposition {
        precondition(!isDisposed, "composition is disposed")
        precondition(pending == nil && paused == nil && !isComposingConcurrently, "another pass is in progress")
        let p = PausedComposition(composition: self, content: content, reuse: reuse || isDeactivated)
        paused = p
        changedDuringPass = []
        return p
    }

    func finishPaused(_ p: PausedComposition) { if paused === p { paused = nil } }

    // MARK: Testing

    var slotTable: SlotTable { table }
}

/// A composition being composed over several slices (Compose's PausedComposition).
public final class PausedComposition {
    unowned let composition: Composition
    private let content: () -> Void
    private let reuse: Bool
    private var slices: [PendingComposition] = []
    private var outstanding: [RecomposeScope] = []
    private var started = false
    private var previousContent: (() -> Void)?
    private var previousGeneration = 0
    public private(set) var isComplete = false
    public private(set) var isResolved = false
    public private(set) var isApplied = false
    public var isCancelled: Bool { isResolved && !isApplied }
    /// Something a slice read changed since: it composes again before it can be applied.
    private var isOutdated = false
    private var isResuming = false
    private var snapshotConflict = false

    /// Compose's markIncomplete: what was composed from a state that changes meanwhile is composed again, before apply.
    /// False while a slice runs: `catchUp` looks at what changed then.
    func statesChanged(_ ids: Set<ObjectIdentifier>) -> Bool {
        guard !isResolved, !isResuming else { return false }
        for i in slices.indices {
            let p = slices[i]
            p.reads.removeAll { state, scope in
                guard ids.contains(state), p.satisfiedReads[state]?.contains(ObjectIdentifier(scope)) != true,
                      scope.anchor?.isValid == true else { return false }
                let queued = scope.isInvalid
                scope.isInvalid = true                       // whatever computed states say: the slice is out of date
                if !queued { composition.invalidScopes[ObjectIdentifier(scope)] = scope }
                if !outstanding.contains(where: { $0 === scope }) { outstanding.append(scope) }
                isComplete = false
                isOutdated = true
                return true
            }
        }
        return true
    }

    init(composition: Composition, content: @escaping () -> Void, reuse: Bool) {
        self.composition = composition
        self.content = content
        self.reuse = reuse
    }

    /// Composes until done or until `shouldPause()` returns true at a restart group boundary.
    /// Returns `isComplete`.
    @discardableResult
    public func resume(shouldPause: @escaping () -> Bool) -> Bool {
        precondition(!isResolved, "the paused composition was applied or cancelled")
        if isComplete { return true }
        let c = composition
        let composer = c.composer
        composer.shouldPause = shouldPause
        isResuming = true
        defer { composer.shouldPause = nil; isResuming = false }
        // Each slice sees the states as they are now, as each of Compose's resumes.
        let snapshot = Snapshot.takeMutableSnapshot()
        let p: PendingComposition
        if !started {
            started = true
            previousContent = c.content
            previousGeneration = c.contentGeneration
            c.content = content
            c.contentGeneration &+= 1
            p = snapshot.enter { composer.composeRoot(reusing: reuse) }
        } else {
            p = snapshot.enter { composer.recompose() }
        }
        c.commitTable(p)
        // Before the slice is on the list: what it wrote itself is for `catchUp` to sort out.
        if p.error == nil, !snapshot.apply().succeeded { snapshotConflict = true }
        snapshot.dispose()
        slices.append(p)
        if let error = p.error {
            cancel()
            c.recordError(error, p.composeStackTrace)
            return true
        }
        // Postponed bodies still waiting: earlier ones that haven't run yet, plus this slice's.
        outstanding = outstanding.filter { $0.isInvalid && $0.anchor?.isValid == true } + p.pausedScopes
        isComplete = outstanding.isEmpty
        if isComplete { isOutdated = false }
        return isComplete
    }

    /// Applies every slice at once: node changes, RememberObserver callbacks, SideEffects.
    public func apply() {
        precondition(!isResolved, "already applied or cancelled")
        // Outdated since it was complete: composed again here, for a caller that doesn't look.
        if isOutdated { resume { false } }
        if isResolved { return }
        precondition(isComplete, "resume until isComplete before apply()")
        isResolved = true
        isApplied = true
        let c = composition
        var changes: [Change] = [], remembered: [RememberObserver] = [], forgotten: [RememberObserver] = []
        var sideEffects: [() -> Void] = []
        for p in slices {
            c.commitBookkeeping(p)
            changes += p.changes; remembered += p.remembered; forgotten += p.forgotten; sideEffects += p.sideEffects
        }
        if slices.count > 1 { remembered = c.inCompositionOrder(remembered) }
        c.catchUp(slices)
        c.finishPaused(self)
        trace("PausedComposition:applyChanges") {
            c.applyChanges(changes, remembered: remembered, forgotten: forgotten, sideEffects: sideEffects, slices: slices.count > 1)
        }
        c.movableStore.applied(in: c)
        if snapshotConflict { c.invalidateAll() }
    }

    /// Cancels the pausable composition. Slices already edited the slot table, so the composition is
    /// disposed (as in Compose: cancel only when the composition won't be used again).
    public func cancel() {
        guard !isResolved else { return }
        let c = composition
        c.finishPaused(self)
        cancelForDispose()
        c.dispose()
    }

    /// Abandons new remembered objects and forgets the old ones the slices removed. Leaves the table
    /// for `dispose()` to clear.
    func cancelForDispose() {
        guard !isResolved else { return }
        isResolved = true
        let c = composition
        var abandoned = Set<ObjectIdentifier>()
        for p in slices { for o in p.remembered { abandoned.insert(ObjectIdentifier(o)) } }
        for k in c.table.slots.indices {
            if let h = rememberedHolder(c.table.slots[k]), abandoned.contains(ObjectIdentifier(h.observer)) {
                c.table.slots[k] = EmptySlot.value
            }
        }
        for p in slices {
            for o in p.remembered { o.onAbandoned() }
            for o in p.forgotten.reversed() where !abandoned.contains(ObjectIdentifier(o)) { o.onForgotten() }
            for s in p.releases { s.release() }
        }
        slices.removeAll()
    }
}

/// Moves a non-Sendable value across a queue hop the caller has made safe.
final class UncheckedBox<T>: @unchecked Sendable {
    let value: T
    init(_ v: T) { value = v }
}

