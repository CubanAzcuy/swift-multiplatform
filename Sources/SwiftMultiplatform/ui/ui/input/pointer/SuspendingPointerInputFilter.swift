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

// Compose's `Modifier.pointerInput(keys) { awaitPointerEventScope { awaitPointerEvent() } }`.
//
// Kotlin resumes the handler coroutine synchronously while an event is dispatched, so what it consumes
// is visible to the next handler in the same pass. Swift continuations resume on an executor, so
// pointer handlers run on `PointerInputActor`, whose executor is drained synchronously on the main
// thread during dispatch: same ordering as Compose. That holds from iOS 18, tvOS 18 and macOS 15: on 17 and 14 a resume
// takes a thread hop, and what a handler consumes is seen after the dispatch.

/// Serial executor drained on the main thread during pointer dispatch (and soon after any other resume).
final class PointerInputExecutor: SerialExecutor, @unchecked Sendable {
    static let shared = PointerInputExecutor()
    private let lock = NSLock()
    private var queue: [() -> Void] = []
    private var scheduled = false
    private var draining = false

    func enqueue(_ job: consuming ExecutorJob) {
        let j = UnownedJob(job)
        push { j.runSynchronously(on: self.asUnownedSerialExecutor()) }
    }

    fileprivate func push(_ job: @escaping () -> Void) {
        lock.lock()
        queue.append(job)
        let schedule = !scheduled && !draining
        if schedule { scheduled = true }
        lock.unlock()
        if schedule { DispatchQueue.main.async { self.drain() } }
    }

    func asUnownedSerialExecutor() -> UnownedSerialExecutor { UnownedSerialExecutor(ordinary: self) }

    /// Test teardown: drops queued jobs and any stale draining flag so the next test's
    /// `startIfNeeded()` always reaches `claimGestures` synchronously (order-dependent flake fix).
    func resetForTests() {
        lock.lock()
        queue.removeAll()
        scheduled = false
        draining = false
        lock.unlock()
    }

    /// A `drain` follows at once: what is queued until then needs none posted to the main queue.
    func drainComes() { lock.lock(); scheduled = true; lock.unlock() }

    /// Runs queued pointer-handler work now, until every handler is suspended again.
    func drain() {
        lock.lock()
        scheduled = false
        if draining { lock.unlock(); return }
        draining = true
        lock.unlock()
        while true {
            lock.lock()
            guard !queue.isEmpty else { draining = false; lock.unlock(); return }
            let job = queue.removeFirst()
            lock.unlock()
            job()
        }
    }
}

/// The same queue as the handlers' preferred task executor. Swift resumes a suspended task on the task's generic
/// executor first and only then switches to its actor. Without this the generic one is the background pool, so
/// every event reached its handler a thread hop late, after the dispatch (often after the frame) it belonged to.
@available(iOS 18.0, macOS 15.0, tvOS 18.0, *)
final class PointerInputTaskExecutor: TaskExecutor, @unchecked Sendable {
    static let shared = PointerInputTaskExecutor()
    func enqueue(_ job: consuming ExecutorJob) {
        let j = UnownedJob(job)
        PointerInputExecutor.shared.push { j.runSynchronously(on: self.asUnownedTaskExecutor()) }
    }
}

/// Isolation of pointer input handlers (`Modifier.pointerInput` blocks and gesture detectors).
@globalActor public actor PointerInputActor {
    public static let shared = PointerInputActor()
    public nonisolated var unownedExecutor: UnownedSerialExecutor {
        PointerInputExecutor.shared.asUnownedSerialExecutor()
    }
}

/// `MainActor.assumeIsolated` for async pointer handlers. They already run on the main thread (see
/// `PointerInputExecutor`), so main-actor state is touched synchronously, in the same frame as the touch;
/// an `await` would hop and lose the dispatch ordering. Traps off the main thread.
package func assumeMainActor<T: Sendable>(_ body: @MainActor () throws -> T) rethrows -> T {
    try MainActor.assumeIsolated(body)
}

/// Thrown by `withTimeout` when the time runs out (Compose's PointerEventTimeoutCancellationException).
public struct PointerEventTimeoutCancellationException: Error {}

/// Compose's ViewConfiguration, with each platform's own values: touch slop, long-press and double-tap timeouts.
public struct ViewConfiguration: Equatable {
    #if os(Android) || os(Linux)
    public var longPressTimeoutMillis: Int64 = 400
    #else
    public var longPressTimeoutMillis: Int64 = 500
    #endif
    public var doubleTapTimeoutMillis: Int64 = 300
    public var doubleTapMinTimeMillis: Int64 = 40
    /// How far a pointer goes before it drags: a mouse hardly at all (Compose's pointerSlop).
    public func pointerSlop(_ type: PointerType) -> CGFloat { type == .mouse ? touchSlop * 0.125 / 18 : touchSlop }
    /// Smaller than UIKit's pan threshold (10 pt) so a drag detector claims the gesture first.
    public var touchSlop: CGFloat = 8
    /// A finger beside something smaller than this still touches it.
    #if os(Android) || os(Linux)
    public var minimumTouchTargetSize = CGSize(width: 48, height: 48)
    #else
    public var minimumTouchTargetSize = CGSize(width: 44, height: 44)
    #endif
    public var maximumFlingVelocity: CGFloat = 8000
    /// Slower than this isn't a fling.
    public var minimumFlingVelocity: CGFloat = 0
    /// How far a pen goes before it writes, and how far from a line its gestures still count for the line.
    public var handwritingSlop: CGFloat = 2, handwritingGestureLineMargin: CGFloat = 16
    public init() {}
}

public let LocalViewConfiguration = staticCompositionLocalOf { ViewConfiguration() }

/// tan 30°: how steep a drag may be and still be a horizontal `draggable`'s when something around it waits for a vertical one.
let steepTangent: CGFloat = 0.57735

/// Which gestures a pointerInput handler will take over from an enclosing scroll (UIKit's pan recognizer).
/// Compose arbitrates by consumption, child first; on iOS the host's pan recognizer sees touches before
/// our handlers run, so handlers declare up front what they claim and the pan doesn't start for it.
public struct GestureClaim: OptionSet, Sendable {
    public let rawValue: Int
    public init(rawValue: Int) { self.rawValue = rawValue }
    public static let horizontal = GestureClaim(rawValue: 1)
    public static let vertical = GestureClaim(rawValue: 2)
    /// Two-finger gestures (pinch, rotate).
    public static let multiTouch = GestureClaim(rawValue: 4)
    public static let drag: GestureClaim = [.horizontal, .vertical]
    /// The claim gives way to a scroll container under the finger that can still scroll in the drag's
    /// direction (iOS 26's content back-swipe: a carousel or horizontal list scrolls first; at its start, the
    /// page pops). Without it a claim always wins, as a slider's.
    public static let yieldsToScroll = GestureClaim(rawValue: 8)
    /// The handler is a `draggable`: what is inside waits before it shows a press (GestureNode).
    static let connection = GestureClaim(rawValue: 16)
}

/// Receiver of a `pointerInput` block (Compose's PointerInputScope).
@PointerInputActor
public final class PointerInputScope {
    package nonisolated(unsafe) unowned let node: SuspendingPointerInputNode
    init(node: SuspendingPointerInputNode) { self.node = node }

    /// Declares that this handler takes these gestures over from enclosing scroll containers. The drag and
    /// transform detectors, `draggable` and `transformable` call it; custom handlers that drag should too.
    public nonisolated func claimGestures(_ claim: GestureClaim) { node.addClaim(claim) }
    /// The claims count only while this says so: a pan that has nowhere to go is left to what is around.
    nonisolated func claimsOnly(while condition: @escaping () -> Bool) { node.claimsWhile = condition }

    /// Whether a scroll container under `position` (this element's coordinates) can scroll in a drag's
    /// direction: `GestureClaim.yieldsToScroll` handlers check it before taking a drag, since they cross
    /// touch slop before UIKit's pan recognizes.
    public func scrollContainerCanScroll(at position: CGPoint, horizontal: Bool, fingerTowardStart: Bool) -> Bool {
        MainActor.assumeIsolated {
            guard var root = node.owner else { return false }
            let origin = root.frame.origin
            while let p = root.parent { root = p }
            let p = CGPoint(x: position.x + origin.x, y: position.y + origin.y)
            guard let s = root.scrollable(at: p, vertical: !horizontal) else { return false }
            return fingerTowardStart ? s.canScrollBackward : s.canScrollForward
        }
    }

    /// Whether a scroll container of this direction is under `position`, able to scroll or not.
    func isOverScrollContainer(_ position: CGPoint, horizontal: Bool) -> Bool {
        MainActor.assumeIsolated {
            guard var root = node.owner else { return false }
            let origin = root.frame.origin
            while let p = root.parent { root = p }
            return root.scrollable(at: CGPoint(x: position.x + origin.x, y: position.y + origin.y), vertical: !horizontal) != nil
        }
    }

    /// Whether another handler under `position` takes two fingers for itself.
    package func multiTouchIsTaken(at position: CGPoint) -> Bool {
        MainActor.assumeIsolated {
            guard var root = node.owner else { return false }
            let origin = root.frame.origin
            while let p = root.parent { root = p }
            return root.pointerHitPath(CGPoint(x: position.x + origin.x, y: position.y + origin.y)).contains {
                if case .node(let n) = $0.kind, let s = n as? SuspendingPointerInputNode, s !== node { return s.claims.contains(.multiTouch) }
                return false
            }
        }
    }

    /// A Density, as Compose's scope is. Positions here are in points, as in drawing, so a point is the scope's pixel.
    public var density: Density { Density(density: 1, fontScale: node.fontScale) }
    public func toPx(_ dp: CGFloat) -> CGFloat { density.toPx(dp) }
    public func toDp(_ px: CGFloat) -> CGFloat { density.toDp(px) }
    public func roundToPx(_ dp: CGFloat) -> Int { density.roundToPx(dp) }
    /// Size of the element.
    public var size: CGSize { node.boundsSize }
    public var viewConfiguration: ViewConfiguration { node.viewConfiguration }
    /// Extra touch area so the element meets the minimum touch target size.
    public var extendedTouchPadding: CGSize {
        let min = viewConfiguration.minimumTouchTargetSize
        return CGSize(width: max(0, (min.width - size.width) / 2), height: max(0, (min.height - size.height) / 2))
    }
    /// Whether a touch outside this element that lands on a child of it (one that lies past the edge) comes here too.
    public nonisolated var interceptOutOfBoundsChildEvents: Bool {
        get { node.interceptOutOfBoundsChildEvents }
        set { node.interceptOutOfBoundsChildEvents = newValue }
    }

    /// Runs `block` with access to the event stream (Compose's `awaitPointerEventScope`).
    public func awaitPointerEventScope<R>(_ block: (AwaitPointerEventScope) async throws -> R) async throws -> R {
        try Task.checkCancellation()      // a removed node's handler ends here, before it looks at the node
        let node = self.node
        node.openScopes += 1; node.scopeHasRun = true
        defer { node.openScopes -= 1; if node.openScopes == 0 { node.dropBuffered() } }
        let scope = AwaitPointerEventScope(node: node)
        return try await block(scope)
    }
}

/// Time base for pointer timeouts (long press, double-tap windows). Real time normally; ui-test drives it
/// from the virtual MainTestClock so `advanceEventTime` fires timeouts, as Compose's test dispatcher does.
public enum PointerTimeoutClock {
    private static let lock = NSLock()
    nonisolated(unsafe) private static var virtualSeconds: Double?
    nonisolated(unsafe) private static var pending: [(due: Double, fire: () -> Void)] = []

    static func now() -> Double {
        lock.lock(); defer { lock.unlock() }
        return virtualSeconds ?? CACurrentMediaTime()
    }

    static func schedule(_ due: Double, _ fire: @escaping () -> Void) {
        lock.lock()
        if virtualSeconds != nil {
            pending.append((due, fire))
            lock.unlock()
            return
        }
        lock.unlock()
        DispatchQueue.main.asyncAfter(deadline: .now() + max(0, due - CACurrentMediaTime())) { fire() }
    }

    /// Switches to virtual time at `seconds` (nil: back to real time, dropping virtual timers).
    public static func setVirtual(_ seconds: Double?) {
        lock.lock(); virtualSeconds = seconds; if seconds == nil { pending.removeAll() }; lock.unlock()
    }

    /// Advances virtual time and fires every timeout that is due, in order.
    public static func advance(to seconds: Double) {
        lock.lock()
        guard virtualSeconds != nil else { lock.unlock(); return }
        virtualSeconds = seconds
        let due = pending.filter { $0.due <= seconds }.sorted { $0.due < $1.due }
        pending.removeAll { $0.due <= seconds }
        lock.unlock()
        for d in due { d.fire() }
    }
}

/// Compose's AwaitPointerEventScope.
@PointerInputActor
public final class AwaitPointerEventScope {
    unowned let node: SuspendingPointerInputNode
    var deadline: CFTimeInterval?
    init(node: SuspendingPointerInputNode) { self.node = node }

    public var density: Density { Density(density: 1, fontScale: node.fontScale) }
    public func toPx(_ dp: CGFloat) -> CGFloat { density.toPx(dp) }
    public func toDp(_ px: CGFloat) -> CGFloat { density.toDp(px) }
    public func roundToPx(_ dp: CGFloat) -> Int { density.roundToPx(dp) }
    public var currentEvent: PointerEvent { node.currentEvent }
    public var size: CGSize { node.boundsSize }
    public var viewConfiguration: ViewConfiguration { node.viewConfiguration }
    public var extendedTouchPadding: CGSize {
        let min = viewConfiguration.minimumTouchTargetSize
        return CGSize(width: max(0, (min.width - size.width) / 2), height: max(0, (min.height - size.height) / 2))
    }

    /// Suspends until the next event reaches this element in `pass`.
    public func awaitPointerEvent(_ pass: PointerEventPass = .main) async throws -> PointerEvent {
        try Task.checkCancellation()
        let deadline = self.deadline
        nonisolated(unsafe) let node = self.node
        let id = node.newAwaiterID()
        // Cancelling the task wakes it at once, as `suspendCancellableCoroutine` does.
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { (cont: CheckedContinuation<PointerEvent, Error>) in
                node.addAwaiter(id, pass, deadline, cont)
                // One timer a deadline: every move resumes the handler, which waits again.
                if let deadline, node.timerDue != deadline || deadline <= PointerTimeoutClock.now() {
                    node.timerDue = deadline
                    PointerTimeoutClock.schedule(deadline) { node.timeOutWaiting(deadline) }
                }
            }
        } onCancel: {
            PointerInputExecutor.shared.push { node.cancelAwaiter(id) }
        }
    }

    /// Runs `block`; returns nil if it doesn't finish within `timeMillis` (pointer events only).
    public func withTimeoutOrNull<T>(_ timeMillis: Int64, _ block: (AwaitPointerEventScope) async throws -> T) async throws -> T? {
        do { return try await withTimeout(timeMillis, block) } catch is PointerEventTimeoutCancellationException { return nil }
    }

    public func withTimeout<T>(_ timeMillis: Int64, _ block: (AwaitPointerEventScope) async throws -> T) async throws -> T {
        let saved = deadline
        let d = PointerTimeoutClock.now() + Double(timeMillis) / 1000
        deadline = min(saved ?? .infinity, d)
        defer { deadline = saved }
        if timeMillis <= 0 { throw PointerEventTimeoutCancellationException() }
        return try await block(self)
    }
}

/// The node behind `Modifier.pointerInput` (Compose's SuspendingPointerInputModifierNode).
public final class SuspendingPointerInputNode: ModifierNode, PointerInputModifierNode, CompositionLocalConsumerModifierNode {
    typealias Handler = @PointerInputActor (PointerInputScope) async throws -> Void
    var keys: [AnyHashable]
    var site = 0
    /// Set by `draggable`: what the indirect pointer drags when the element has the focus.
    nonisolated(unsafe) var indirectDrag: IndirectPointerInputDragCycleDetector?
    var handler: Handler
    public var sharePointerInputWithSiblings: Bool
    public var touchBoundsExpansion = TouchBoundsExpansion.None
    public var interceptOutOfBoundsChildEvents = false
    /// The handler asks for sizes in these: a gesture under way starts over when they change.
    public override func onDensityChange() { resetPointerInputHandler() }
    public func onViewConfigurationChange() { resetPointerInputHandler() }
    private var job: Task<Void, Never>?
    private var awaiters: [(id: Int, pass: PointerEventPass, deadline: CFTimeInterval?, cont: CheckedContinuation<PointerEvent, Error>)] = []
    private var nextAwaiter = 0
    /// The deadline a timer was last started for.
    var timerDue: CFTimeInterval?
    var currentEvent = PointerEvent(changes: [], type: .unknown)
    var boundsSize: CGSize = .zero
    private var lastPointers: [PointerId: PointerInputChange] = [:]
    var viewConfiguration: ViewConfiguration { currentValueOf(LocalViewConfiguration) }
    var fontScale: CGFloat { isAttached ? currentValueOf(LocalDensity).fontScale : 1 }

    init(keys: [AnyHashable], shareWithSiblings: Bool = false, handler: @escaping Handler) {
        self.keys = keys
        self.sharePointerInputWithSiblings = shareWithSiblings
        self.handler = handler
    }

    private let claimLock = NSLock()
    private var _claims: GestureClaim = []
    /// Read on the main thread by the host's pan arbitration; written by the handler (pointer actor).
    /// Ensures the handler's `Task` has run its first (synchronous) slice first: a lazily started
    /// handler must never report empty claims just because no event reached it yet.
    nonisolated var claims: GestureClaim {
        ensureStarted()
        claimLock.lock(); defer { claimLock.unlock() }
        return _claims
    }
    nonisolated func addClaim(_ c: GestureClaim) { claimLock.lock(); _claims.formUnion(c); claimLock.unlock() }
    package nonisolated func clearClaims() { claimLock.lock(); _claims = []; claimLock.unlock(); claimsWhile = nil }
    /// `claimsOnly(while:)`, asked when a pan is arbitrated.
    nonisolated(unsafe) var claimsWhile: (() -> Bool)?

    /// Starts the handler task (and runs it up to its first await) if no event has yet, so pan
    /// arbitration on a real device always sees the handler's declared claims.
    nonisolated func ensureStarted() { startIfNeeded() }

    /// Events that arrived for a pass while the handler was between awaits (running user code, or
    /// resuming on the executor). Compose resumes coroutines synchronously so it never misses one; here
    /// they are queued and handed to the next await, in order. Only kept while pointers are down.
    /// Each entry is stamped with its place in the stream (event number, pass): an await never gets an
    /// event at or before the last one the handler received. (A handler that took a move's main pass must
    /// not then get the *down's* final pass, where the down was consumed: that cancelled real-touch drags.)
    private var buffered: [(pass: PointerEventPass, event: PointerEvent, order: Int)] = []
    private var eventNumber = 0
    private var lastReceivedOrder = -1
    private static func passIndex(_ p: PointerEventPass) -> Int { p == .initial ? 0 : p == .main ? 1 : 2 }

    var openScopes = 0, scopeHasRun = false
    func dropBuffered() { buffered.removeAll() }
    func newAwaiterID() -> Int { nextAwaiter += 1; return nextAwaiter }

    func addAwaiter(_ id: Int, _ pass: PointerEventPass, _ deadline: CFTimeInterval?, _ cont: CheckedContinuation<PointerEvent, Error>) {
        buffered.removeAll { $0.order <= lastReceivedOrder }
        if let i = buffered.firstIndex(where: { $0.pass == pass }) {
            let b = buffered.remove(at: i)
            lastReceivedOrder = b.order
            currentEvent = b.event
            cont.resume(returning: b.event)
            return
        }
        awaiters.append((id, pass, deadline, cont))
    }

    func cancelAwaiter(_ id: Int) {
        guard let i = awaiters.firstIndex(where: { $0.id == id }) else { return }
        awaiters.remove(at: i).cont.resume(throwing: CancellationError())
        PointerInputExecutor.shared.drain()
    }

    /// Times out whoever waits with a deadline no later than `due`.
    func timeOutWaiting(_ due: CFTimeInterval) {
        if timerDue == due { timerDue = nil }
        while let i = awaiters.firstIndex(where: { $0.deadline.map { $0 <= due } == true }) {
            awaiters.remove(at: i).cont.resume(throwing: PointerEventTimeoutCancellationException())
            PointerInputExecutor.shared.drain()
        }
    }

    private func startIfNeeded() {
        guard job == nil else { return }
        let handler = self.handler
        // The node lives as long as its handler runs: one busy with work that cannot be cancelled may ask its scope for the size
        // after the element is gone. Detaching cancels the handler, and with its end the node goes.
        let run: @PointerInputActor () async -> Void = { [self] in
            let scope = PointerInputScope(node: self)
            do { try await handler(scope) } catch {}
            withExtendedLifetime(self) {}
        }
        if #available(iOS 18.0, macOS 15.0, tvOS 18.0, *) {
            job = Task(executorPreference: PointerInputTaskExecutor.shared) { await run() }
        } else {
            job = Task { await run() }      // iOS 17: each resume still takes one thread hop
        }
        PointerInputExecutor.shared.drain()       // run up to the first awaitPointerEvent
    }

    public func onPointerEvent(_ event: PointerEvent, pass: PointerEventPass, bounds: CGSize) {
        boundsSize = bounds
        if pass == .initial {
            eventNumber += 1
            currentEvent = event
            for c in event.changes { if c.pressed { lastPointers[c.id] = c } else { lastPointers[c.id] = nil } }
            startIfNeeded()
        }
        deliver(event, pass)
    }

    private func deliver(_ event: PointerEvent, _ pass: PointerEventPass) {
        let order = eventNumber * 3 + Self.passIndex(pass)
        let ready = awaiters.filter { $0.pass == pass }
        guard !ready.isEmpty else {
            // Out of every scope nothing waits for events, and none are kept for the next one.
            if scopeHasRun && openScopes == 0 { return }
            // The handler is mid-gesture but not awaiting this pass right now: keep the event for its
            // next await (only during a gesture, and bounded, so idle handlers don't see stale input).
            if job != nil, !lastPointers.isEmpty || event.changes.contains(where: { $0.changedToUpIgnoreConsumed }) {
                if buffered.count >= 32 { buffered.removeFirst() }
                buffered.append((pass, event, order))
            }
            return
        }
        lastReceivedOrder = order
        awaiters.removeAll { $0.pass == pass }
        PointerInputExecutor.shared.drainComes()
        // Main goes to the one that waited last first (Compose's forEachCurrentPointerHandler).
        if pass == .main { for a in ready.reversed() { a.cont.resume(returning: event) } } else { for a in ready { a.cont.resume(returning: event) } }
        PointerInputExecutor.shared.drain()
    }

    /// Compose sends a synthetic event where every pointer is up and consumed, so detectors end.
    public func onCancelPointerInput() {
        guard !lastPointers.isEmpty else { return }
        let changes = lastPointers.values.map { c -> PointerInputChange in
            let flag = ConsumedFlag(); flag.value = true
            return PointerInputChange(id: c.id, uptimeMillis: c.uptimeMillis, position: c.position, pressed: false,
                                      pressure: 0, previousUptimeMillis: c.uptimeMillis, previousPosition: c.position,
                                      previousPressed: true, type: c.type, consumed: flag)
        }
        lastPointers.removeAll()
        let e = PointerEvent(changes: changes, type: .release)
        currentEvent = e
        eventNumber += 1
        for pass in [PointerEventPass.initial, .main, .final] { deliver(e, pass) }
    }

    /// Restarts the handler (keys changed), as Compose's `resetPointerInputHandler()`.
    public func resetPointerInputHandler() {
        job?.cancel()
        job = nil
        clearClaims()      // the next handler declares its own
        scopeHasRun = false
        buffered.removeAll()
        let pending = awaiters
        awaiters.removeAll()
        for a in pending { a.cont.resume(throwing: CancellationError()) }
        PointerInputExecutor.shared.drain()
    }

    public override func onDetach() { resetPointerInputHandler() }
    public override func onReset() { resetPointerInputHandler() }
}

/// A node to delegate to from a node of your own, as `Modifier.pointerInput` has.
public func SuspendingPointerInputModifierNode(_ block: @escaping @PointerInputActor (PointerInputScope) async throws -> Void) -> SuspendingPointerInputNode {
    SuspendingPointerInputNode(keys: [], handler: block)
}

package struct SuspendingPointerInputElement: ModifierNodeElement {
    /// Where the block is written: another block at the same place in the chain starts over, as a lambda of another class does.
    var site = 0
    package let keys: [AnyHashable]
    let shareWithSiblings: Bool
    let handler: SuspendingPointerInputNode.Handler
    var expansion = TouchBoundsExpansion.None
    package static func == (a: Self, b: Self) -> Bool { a.site == b.site && a.keys == b.keys && a.shareWithSiblings == b.shareWithSiblings && a.expansion == b.expansion }
    package func create() -> SuspendingPointerInputNode {
        let node = SuspendingPointerInputNode(keys: keys, shareWithSiblings: shareWithSiblings, handler: handler)
        node.touchBoundsExpansion = expansion
        node.site = site
        return node
    }
    package func update(_ node: SuspendingPointerInputNode) {
        node.handler = handler          // latest lambda; the running coroutine keeps going (Compose 1.6+)
        node.sharePointerInputWithSiblings = shareWithSiblings
        node.touchBoundsExpansion = expansion
        if node.keys != keys || node.site != site {
            node.keys = keys; node.site = site
            node.resetPointerInputHandler()
        }
    }
    package func inspectableProperties(_ info: inout InspectorInfo) {
        info.name = "pointerInput"
        info.properties = [("keys", keys)]
    }
}

public extension Modifier {
    /// Compose's `Modifier.pointerInput(keys) { … }`. The block restarts when `keys` change and is
    /// cancelled when the element leaves. Use `awaitPointerEventScope`, or the gesture detectors
    /// (`detectTapGestures`, `detectDragGestures`, `detectTransformGestures`).
    __consuming func pointerInput(_ keys: AnyHashable..., file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                      block: @escaping @PointerInputActor (PointerInputScope) async throws -> Void) -> Modifier {
        then(SuspendingPointerInputElement(site: siteKey(file, line, column), keys: keys.isEmpty ? [AnyHashable(0)] : keys, shareWithSiblings: false, handler: block))
    }

    /// `pointerInput` that a pen also reaches this far outside the bounds (the handwriting modifier node's expansion).
    internal __consuming func pointerInput(stylusExpansion: TouchBoundsExpansion, _ key: AnyHashable,
                             block: @escaping @PointerInputActor (PointerInputScope) async throws -> Void) -> Modifier {
        then(SuspendingPointerInputElement(keys: [key], shareWithSiblings: false, handler: block, expansion: stylusExpansion))
    }

    internal __consuming func pointerInputSharingWithSiblings(_ keys: AnyHashable...,
                                                  block: @escaping @PointerInputActor (PointerInputScope) async throws -> Void) -> Modifier {
        then(SuspendingPointerInputElement(keys: keys.isEmpty ? [AnyHashable(0)] : keys, shareWithSiblings: true, handler: block))
    }
}
#endif
