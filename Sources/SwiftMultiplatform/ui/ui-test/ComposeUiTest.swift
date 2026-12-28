/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
#if canImport(UIKit) || os(Android) || os(Linux)
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#else
import UIKit
#endif

// androidx.compose.ui.test: runComposeUiTest / ComposeContentTestRule, the virtual main clock, semantics
// finders, matchers, actions and assertions.
//
// Differences from Compose:
// - Failures are thrown (`ComposeTestAssertionError`), so test methods are `throws` and calls use `try`.
//   XCTest fails a test that throws, with the message.
// - Hosted in a UIWindow that is never shown; no display link. Frames run only when the clock advances.
// - Use from an XCTest bundle hosted by an app (UIKit and Metal need an app process).
//
//     func testCounter() throws {
//         try runComposeUiTest { t in
//             try t.setContent { Counter() }
//             try t.onNodeWithText("Count: 0").assertIsDisplayed()
//             try t.onNodeWithText("Increment").performClick()
//             try t.onNodeWithText("Count: 1").assertExists()
//         }
//     }

public struct ComposeTestAssertionError: Error, CustomStringConvertible {
    public let description: String
    public init(_ message: String) { description = message }
}

/// What a `waitUntil` that runs out of time throws.
public struct ComposeTimeoutException: Error, CustomStringConvertible {
    public let description: String
    public init(_ message: String) { description = message }
}
/// What `waitForIdle` throws when the content never settles.
public struct ComposeNotIdleException: Error, CustomStringConvertible {
    public let description: String
    public init(_ message: String) { description = message }
}
#if canImport(UIKit)
extension ComposeTestAssertionError: LocalizedError { public var errorDescription: String? { description } }
extension ComposeTimeoutException: LocalizedError { public var errorDescription: String? { description } }
extension ComposeNotIdleException: LocalizedError { public var errorDescription: String? { description } }
#endif

// MARK: - Main thread

/// One turn of the main thread's loop, `seconds` long at most: main-actor tasks that are waiting run.
func testTurn(_ seconds: Double = 0) {
    #if os(Android) || os(Linux)
    drainTestMainQueue(seconds)
    #else
    RunLoop.main.run(mode: .default, before: Date(timeIntervalSinceNow: seconds))
    #endif
}

// MARK: - Clock

/// Compose's MainTestClock: virtual time that drives frames. With `autoAdvance` (default) every
/// synchronisation (`waitForIdle`, finders) advances frames until animations and effects settle.
public final class MainTestClock {
    /// Compose's frame duration in tests.
    public static let frameDelayMillis: Int64 = 16
    public var autoAdvance = true
    /// Virtual time in milliseconds since the test began.
    public var currentTime: Int64 { (nanos - Self.startNanos) / 1_000_000 }
    /// Frame and event times start a second in: nothing is at time 0, which reads as "never".
    private static let startNanos: Int64 = 1_000_000_000
    var nanos: Int64 = MainTestClock.startNanos
    weak var test: ComposeUiTest?

    public func advanceTimeByFrame() { advanceTimeBy(Self.frameDelayMillis) }

    /// Advances by `milliseconds`, rounded up to whole frames unless `ignoreFrameDuration`.
    public func advanceTimeBy(_ milliseconds: Int64, ignoreFrameDuration: Bool = false) {
        guard let t = test else { return }
        var left = ignoreFrameDuration ? milliseconds
            : ((milliseconds + Self.frameDelayMillis - 1) / Self.frameDelayMillis) * Self.frameDelayMillis
        t.pump()
        testTurn(0.002)      // tasks just launched reach their first frame
        while left > 0 {
            let step = min(left, Self.frameDelayMillis)
            nanos += step * 1_000_000
            left -= step
            PointerTimeoutClock.advance(to: Double(nanos) / 1e9)
            t.frame(sendClock: true)
        }
    }

    /// Advances frame by frame until `condition` holds; throws after `timeoutMillis` of virtual time.
    public func advanceTimeUntil(timeoutMillis: Int64 = 1_000, _ condition: () -> Bool) throws {
        let start = currentTime
        test?.pump()
        while !condition() {
            if currentTime - start > timeoutMillis { throw ComposeTimeoutException("Condition still not satisfied after \(timeoutMillis) ms") }
            advanceTimeByFrame()
        }
    }
}

// MARK: - Test host

/// Compose's ComposeUiTest / ComposeContentTestRule.
public final class ComposeUiTest {
    public let mainClock = MainTestClock()
    /// Pressed pointers, the cursor, keys and drag state persist across `performTouchInput` blocks, per root, as in Compose's
    /// TestContext; released by `releaseAllTouches()` at teardown.
    private var inputs: [ObjectIdentifier: (view: ComposeView, input: InputDispatcher)] = [:]
    func input(for v: ComposeView) -> InputDispatcher {
        if let known = inputs[ObjectIdentifier(v)] { return known.input }
        let made = InputDispatcher()
        inputs[ObjectIdentifier(v)] = (v, made)
        return made
    }
    private let registry = ComposeRootRegistry()
    /// The test's view and every other ComposeView on screen that was made during the test.
    var roots: [ComposeView] { view.map { [$0] + registry.others(than: $0) } ?? [] }
    private var idlingResources: [any IdlingResource] = []
    public func registerIdlingResource(_ resource: any IdlingResource) {
        if !idlingResources.contains(where: { $0 === resource }) { idlingResources.append(resource) }
    }
    public func unregisterIdlingResource(_ resource: any IdlingResource) { idlingResources.removeAll { $0 === resource } }
    private var lastTree: [TestSemanticsNode] = []
    public private(set) var view: ComposeView?
    public let size: CGSize
    #if os(Android) || os(Linux)
    /// Density of the host (dp to pixels); Compose's `density`.
    public var density: Density { Density(density: view?.scale ?? Self.hostDensity) }
    /// Where the content is put: given the size in dp and the content, a ComposeView with it. nil: a view of its own that no
    /// activity shows, which is enough for finders, assertions and input. A test app that shows the view gives its own here.
    nonisolated(unsafe) public static var makeHost: ((CGSize, @escaping () -> Void) -> ComposeView)?
    /// Takes the view of `makeHost` out of its window when the test ends.
    nonisolated(unsafe) public static var removeHost: (() -> Void)?
    /// The density of the view made when there is no `makeHost`.
    nonisolated(unsafe) public static var hostDensity: CGFloat = 1
    #if os(Linux)
    /// By the view's number: what draws it for `captureToImage`.
    var pictures: [Int32: TestPicture] = [:]
    #endif
    #else
    private var window: UIWindow?
    /// Density of the host (points to pixels); Compose's `density`.
    public var density: Density { Density(density: view?.contentScaleFactor ?? UIScreen.main.scale) }
    #endif

    public let config: ComposeUiTestConfig
    public init(size: CGSize = CGSize(width: 390, height: 844), config: ComposeUiTestConfig = ComposeUiTestConfig()) {
        self.size = size
        self.config = config
        mainClock.test = self
    }

    #if canImport(UIKit)
    deinit {
        let w = window
        DispatchQueue.main.async { w?.isHidden = true }
    }
    #endif

    #if canImport(UIKit)
    /// Sets the content under test (once per test, as Compose) and waits for it to settle.
    /// The look of the controls in tests; nil: the platform's. The variable `MC_TEST_LOOK=iOS` gives an iPhone app's tests their look on the Mac too.
    public static var controlLook: ControlLook? = ProcessInfo.processInfo.environment["MC_TEST_LOOK"] == "iOS" ? .iOS : nil

    #endif

    /// Sets the content under test (once per test, as Compose) and waits for it to settle.
    public func setContent(_ page: @escaping () -> Void) throws {
        guard view == nil else { throw ComposeTestAssertionError("setContent can only be called once per test") }
        #if os(Android) || os(Linux)
        setUpHost()
        let v = Self.makeHost?(size, page) ?? headlessHost(page)
        drive(v)
        v.moveLifecycle(3)       // resumed
        view = v
        #else
        let look = Self.controlLook
        let content = look == nil || look == ControlLook.platform ? page : { CompositionLocalProvider(LocalControlLook.provides(look!), content: page) }
        guard let v = ComposeView(frame: CGRect(origin: .zero, size: size), content: content) else {
            throw ComposeTestAssertionError("Metal is unavailable")
        }
        // Compose's test activity wraps its content, so what is under test has no least size (an app's full-screen view gives one).
        v.rootNode.setKind(.box(.topStart))
        drive(v)
        setUpHost()
        let vc = UIViewController()
        let w = UIWindow(frame: CGRect(origin: .zero, size: size))
        // Like Compose's test rule (default light theme): results don't depend on the machine's appearance.
        w.overrideUserInterfaceStyle = .light
        if let scene = UIApplication.shared.connectedScenes.first(where: { $0 is UIWindowScene }) as? UIWindowScene {
            w.windowScene = scene
        }
        vc.view = v
        w.rootViewController = vc
        w.isHidden = true
        w.frame = CGRect(origin: CGPoint(x: -10_000, y: 0), size: size)   // never on screen
        v.frame = CGRect(origin: .zero, size: size)
        // The window class follows the size under test, not the simulator it runs on (Android's limits: 600 wide, 480 high).
        if #available(iOS 17, tvOS 17, *) {
            v.traitOverrides.horizontalSizeClass = size.width < 600 ? .compact : .regular
            v.traitOverrides.verticalSizeClass = size.height < 480 ? .compact : .regular
            v.updateTraitsIfNeeded()
        }
        // Attach (lifecycle, focus) without showing: a hidden window still has the view in it.
        w.addSubview(v)
        v.lifecycle.moveTo(.resumed)
        v.layoutIfNeeded()
        window = w; view = v
        #endif
        frame(sendClock: false)
        try waitForIdle()
    }

    private func setUpHost() {
        InputModeManager.shared.set(config.inputMode)
        registry.setUp { [weak self] in self?.drive($0) }
        PointerTimeoutClock.setVirtual(Double(mainClock.nanos) / 1e9)
    }

    /// The view draws when the test says, on the test's clock.
    private func drive(_ v: ComposeView) {
        // A view in an activity has the window's recomposer, which the tests before this one had too: nothing of theirs stays on it.
        v.recomposer.frameClock.motionDurationScale = nil
        v.manualFrames = true
        v.recomposer.frameClock.isVirtual = true
        v.recomposer.frameClock.stopsInfiniteAnimations = { [weak mainClock] in mainClock?.autoAdvance ?? false }
        v.recomposer.frameClock.virtualNanos = { [weak mainClock] in mainClock?.nanos ?? 0 }
    }
    private var awaiterCount: Int { roots.reduce(0) { $0 + $1.recomposer.frameClock.awaiterCount } }
    /// Compose's hasPendingWork: a recomposition or layout that has not run.
    public func hasPendingWork() -> Bool { roots.contains { $0.testHasPendingWork } }
    /// Compose's runWithoutImplicitWait: finders in `block` look at the tree as it is, without waiting for idle first.
    public func runWithoutImplicitWait<T>(_ block: () throws -> T) rethrows -> T {
        let before = implicitWaitSuppressed
        implicitWaitSuppressed = true
        defer { implicitWaitSuppressed = before }
        return try block()
    }
    private var implicitWaitSuppressed = false
    func waitForIdleImplicitly() throws { if !implicitWaitSuppressed { try waitForIdle() } }
    private var hasFrameAwaiters: Bool { roots.contains { $0.testHasFrameAwaiters } }

    /// Lets main-actor tasks (effects, animations) run up to their next suspension.
    func pump() {
        for _ in 0..<4 { testTurn() }
    }

    func frame(sendClock: Bool) {
        guard view != nil else { return }
        let resumed = sendClock ? awaiterCount : 0
        #if os(Android) || os(Linux)
        // As Compose's test clock: what the frame's callbacks resumed runs before the frame composes.
        for v in roots { v.runTestFrame(nanos: mainClock.nanos, sendClock: sendClock) { pump() } }
        #else
        for v in roots { v.runTestFrame(nanos: mainClock.nanos, sendClock: sendClock) }
        #endif
        pump()
        // Tasks resumed by this frame (animations) usually await the next one: give them run-loop turns
        // until they have (bounded), so a busy main queue can't make an animation skip a virtual frame.
        var turns = 0
        while awaiterCount < resumed, turns < 64 {
            testTurn()
            turns += 1
        }
        // On a busy machine they come late: wait for them in real time, too (an animation that has ended costs this once).
        let deadline = CACurrentMediaTime() + 0.03
        while awaiterCount < resumed, CACurrentMediaTime() < deadline {
            testTurn(0.002)
        }
    }

    /// Compose's waitForIdle: recompose and lay out; with `autoAdvance`, also advance frames until no
    /// animation or effect awaits a frame. Throws after 60 s of virtual time (an infinite animation:
    /// set `mainClock.autoAdvance = false` and advance by hand).
    public func waitForIdle() throws {
        guard view != nil else { return }
        pump()
        var frames = 0, passes = 0, draws = 0
        var busySince: Double?
        while true {
            if hasPendingWork() {
                passes += 1
                if passes > 1_000 {
                    throw ComposeNotIdleException("Not idle after 1000 recomposition passes without a frame: a scope "
                        + "invalidates itself on every pass (e.g. a SideEffect writing state the same scope reads).")
                }
                // Compose recomposes in a frame, after what waits for that frame has run: with both waiting, the clock goes first.
                if hasFrameAwaiters && mainClock.autoAdvance {
                    mainClock.nanos += MainTestClock.frameDelayMillis * 1_000_000
                    PointerTimeoutClock.advance(to: Double(mainClock.nanos) / 1e9)
                    frames += 1
                    if frames > 3_750 { throw ComposeNotIdleException("Not idle after 60 s of virtual time.") }
                    frame(sendClock: true); continue
                }
                frame(sendClock: false); continue
            }
            passes = 0
            if hasFrameAwaiters && mainClock.autoAdvance {
                mainClock.nanos += MainTestClock.frameDelayMillis * 1_000_000
                PointerTimeoutClock.advance(to: Double(mainClock.nanos) / 1e9)
                frame(sendClock: true)
                frames += 1
                if frames > 3_750 {
                    throw ComposeNotIdleException("Not idle after 60 s of virtual time: an infinite animation or a "
                        + "loop awaiting frames. Use mainClock.autoAdvance = false and advanceTimeBy.")
                }
                continue
            }
            #if canImport(UIKit)
            // UIKit tells of a changed trait (dark mode, bold text) with the screen's next update, which a test doesn't wait for.
            for v in roots { v.updateTraitsIfNeeded() }
            if hasPendingWork() { continue }
            #endif
            // Looks idle: give tasks that hopped off the main actor (nonisolated suspend functions) a few
            // milliseconds to come back and register for a frame or write state.
            if !settle() { continue }
            // What was written outside a frame and is only read by drawing: Compose's test waits for the snapshot's notifications and
            // the screen draws. Here a frame has to do it (a few at most: a draw that writes state would ask for ever).
            Snapshot.sendApplyNotifications()
            if draws < 3 && roots.contains(where: \.testNeedsDraw) { draws += 1; frame(sendClock: false); continue }
            guard let busy = idlingResources.first(where: { !$0.isIdleNow }) else { return }
            if busySince == nil { busySince = CACurrentMediaTime() }
            if CACurrentMediaTime() - busySince! > config.testTimeout {
                throw ComposeNotIdleException("Not idle after \(Int(config.testTimeout)) s: " + busyMessage(busy))
            }
            testTurn(0.02)       // polled every 20 ms, as Compose
        }
    }

    /// IdlingResourceRegistry's diagnostic.
    private func busyMessage(_ first: any IdlingResource) -> String {
        var out = first.getDiagnosticMessageIfBusy() ?? "\(type(of: first)) is busy"
        out += "\nIdling resources registered:"
        for r in idlingResources {
            out += r.isIdleNow ? "\n- [idle] \(type(of: r))" : "\n- [busy] " + (r.getDiagnosticMessageIfBusy() ?? "\(type(of: r))")
        }
        return out
    }

    /// Compose's awaitIdle, for a suspending test body (`runSuspendingComposeUiTest`). Effects are main-actor tasks: they run while this
    /// waits, not while a synchronous call of an `async` test does, so call it after an action before looking at what it did.
    @MainActor
    public func awaitIdle() async throws {
        guard view != nil else { return }
        var frames = 0
        let started = CACurrentMediaTime()
        func late(_ what: @autoclosure () -> String) throws {
            if CACurrentMediaTime() - started > config.testTimeout { throw ComposeNotIdleException("Not idle after \(Int(config.testTimeout)) s: " + what()) }
        }
        while true {
            for _ in 0..<4 { await Task.yield() }
            try late("work is still pending")
            if hasPendingWork() {
                for v in roots { v.runTestFrame(nanos: mainClock.nanos, sendClock: false) }
                continue
            }
            if hasFrameAwaiters && mainClock.autoAdvance {
                mainClock.nanos += MainTestClock.frameDelayMillis * 1_000_000
                PointerTimeoutClock.advance(to: Double(mainClock.nanos) / 1e9)
                for v in roots { v.runTestFrame(nanos: mainClock.nanos, sendClock: true) }
                frames += 1
                if frames > 3_750 { throw ComposeNotIdleException("Not idle after 60 s of virtual time: an infinite animation or a loop awaiting frames.") }
                continue
            }
            var quiet = true
            for _ in 0..<6 {
                try await Task.sleep(nanoseconds: 2_000_000)
                if hasPendingWork() || (hasFrameAwaiters && mainClock.autoAdvance) { quiet = false; break }
            }
            if !quiet { continue }
            guard let busy = idlingResources.first(where: { !$0.isIdleNow }) else { return }
            try late(busyMessage(busy))
            try await Task.sleep(nanoseconds: 20_000_000)
        }
    }

    /// True when nothing became pending within a short real-time window.
    private func settle() -> Bool {
        for _ in 0..<6 {
            testTurn(0.002)
            if hasPendingWork() || (hasFrameAwaiters && mainClock.autoAdvance) { return false }
        }
        return true
    }

    /// Lifts (cancels) any pointers still held across `performTouchInput` blocks, as Compose's test rule
    /// does between tests. Call before `disposeComposition()`.
    public func releaseAllTouches() {
        for (v, input) in inputs.values {
            let context = InjectionContext(test: self, view: v, bounds: CGRect(origin: .zero, size: size), viewConfiguration: ViewConfiguration())
            context.cancelTouch()
            context.cancelIndirectPointer()
            context.endCursorForTouch()
            input.cursor = CursorInputState()
            if !input.keys.downKeys.isEmpty || input.keys.modifiers.packedValue != 0 { PointerKeyboardModifiers.hold(PointerKeyboardModifiers()) }
            input.keys = KeyInputState()
            input.touch.reset()
            try? input.throwFailure()
        }
        inputs = [:]
        if view != nil { pump() }
    }

    func tearDown() {
        releaseAllTouches()
        forgetTree()
        for v in roots {
            let clock = v.recomposer.frameClock
            clock.motionDurationScale = nil; clock.stopsInfiniteAnimations = nil; clock.virtualNanos = nil; clock.isVirtual = false
        }
        #if os(Android) || os(Linux)
        view?.dispose()
        Self.removeHost?()
        #else
        view?.disposeComposition()
        #endif
        registry.tearDown()
        InputModeManager.shared.set(ComposeUiTestConfig().inputMode)
        // Reset the pointer executor so a stale draining flag or queued unwind jobs from this test
        // can't leave the next test's pointerInput handlers with empty claims (order-dependent flake).
        PointerInputExecutor.shared.resetForTests()
        PointerInputExecutor.shared.drain()
        PointerTimeoutClock.setVirtual(nil)
    }

    /// Runs `block` once idle (Compose's runOnIdle).
    public func runOnIdle<T>(_ block: () throws -> T) throws -> T { try waitForIdle(); return try block() }
    /// Compose's runOnUiThread: runs `block` on the main thread and waits for it.
    public func runOnUiThread<T>(_ block: () throws -> T) rethrows -> T {
        #if os(Android) || os(Linux)
        return try block()       // tests run on the main thread: Views take calls from no other
        #else
        if Thread.isMainThread { return try block() }
        return try DispatchQueue.main.sync(execute: block)
        #endif
    }

    /// Waits until `condition` holds, a frame and 10 ms at a time, for `timeoutMillis` of real time, as Compose: what it waits for
    /// may run on another thread. No frames while `autoAdvance` is off.
    public func waitUntil(_ conditionDescription: String? = nil, timeoutMillis: Int64 = 1_000, _ condition: () throws -> Bool) throws {
        try waitForIdle()
        let start = CACurrentMediaTime()
        while !(try condition()) {
            if mainClock.autoAdvance { mainClock.advanceTimeByFrame() }
            testTurn(0.01)
            if CACurrentMediaTime() - start > Double(timeoutMillis) / 1000 {
                throw ComposeTimeoutException("Condition \(conditionDescription.map { "(\($0)) " } ?? "")still not satisfied after \(timeoutMillis) ms")
            }
        }
    }
    private func count(_ matcher: SemanticsMatcher, _ unmerged: Bool) throws -> Int {
        try onAllNodes(matcher, useUnmergedTree: unmerged).fetchSemanticsNodes().count
    }
    public func waitUntilNodeCount(_ matcher: SemanticsMatcher, _ n: Int, timeoutMillis: Int64 = 1_000, useUnmergedTree: Bool = false) throws {
        try waitUntil("exactly \(n) nodes match (\(matcher.description))", timeoutMillis: timeoutMillis) { try count(matcher, useUnmergedTree) == n }
    }
    public func waitUntilExactlyOneExists(_ matcher: SemanticsMatcher, timeoutMillis: Int64 = 1_000, useUnmergedTree: Bool = false) throws {
        try waitUntilNodeCount(matcher, 1, timeoutMillis: timeoutMillis, useUnmergedTree: useUnmergedTree)
    }
    public func waitUntilAtLeastOneExists(_ matcher: SemanticsMatcher, timeoutMillis: Int64 = 1_000, useUnmergedTree: Bool = false) throws {
        try waitUntil("at least one node matches (\(matcher.description))", timeoutMillis: timeoutMillis) { try count(matcher, useUnmergedTree) >= 1 }
    }
    public func waitUntilDoesNotExist(_ matcher: SemanticsMatcher, timeoutMillis: Int64 = 1_000, useUnmergedTree: Bool = false) throws {
        try waitUntil("no node matches (\(matcher.description))", timeoutMillis: timeoutMillis) { try count(matcher, useUnmergedTree) == 0 }
    }

    // MARK: Finders

    public func onNode(_ matcher: SemanticsMatcher, useUnmergedTree: Bool = false) -> SemanticsNodeInteraction {
        SemanticsNodeInteraction(test: self, selector: .init(description: matcher.description, unmerged: useUnmergedTree) { nodes in
            nodes.filter(matcher.matches)
        })
    }
    public func onAllNodes(_ matcher: SemanticsMatcher, useUnmergedTree: Bool = false) -> SemanticsNodeInteractionCollection {
        SemanticsNodeInteractionCollection(test: self, selector: .init(description: matcher.description, unmerged: useUnmergedTree) { nodes in
            nodes.filter(matcher.matches)
        })
    }
    /// Compose's sendIndirectPointerInput: to the root that has the focus.
    public func sendIndirectPointerInput(_ primaryDirectionalMotionAxis: IndirectPointerEventPrimaryDirectionalMotionAxis, inputDeviceSize: CGSize,
                                         _ block: (IndirectPointerInjectionScope) throws -> Void) throws {
        try waitForIdle()
        try requireContent()
        guard let v = roots.first(where: { $0.focusOwner.focused != nil }) else {
            throw ComposeTestAssertionError("No focused nodes within a focused window!")
        }
        let context = InjectionContext(test: self, view: v, bounds: v.bounds, viewConfiguration: ViewConfiguration())
        try block(IndirectPointerInjectionScope(context, inputDeviceSize, primaryDirectionalMotionAxis))
        try input(for: v).throwFailure()
    }
    public func onRoot(useUnmergedTree: Bool = false) -> SemanticsNodeInteraction { onNode(.isRoot(), useUnmergedTree: useUnmergedTree) }
    public func onNodeWithText(_ text: String, substring: Bool = false, ignoreCase: Bool = false, useUnmergedTree: Bool = false) -> SemanticsNodeInteraction {
        onNode(.hasText(text, substring: substring, ignoreCase: ignoreCase), useUnmergedTree: useUnmergedTree)
    }
    public func onAllNodesWithText(_ text: String, substring: Bool = false, ignoreCase: Bool = false, useUnmergedTree: Bool = false) -> SemanticsNodeInteractionCollection {
        onAllNodes(.hasText(text, substring: substring, ignoreCase: ignoreCase), useUnmergedTree: useUnmergedTree)
    }
    public func onNodeWithTag(_ tag: String, useUnmergedTree: Bool = false) -> SemanticsNodeInteraction {
        onNode(.hasTestTag(tag), useUnmergedTree: useUnmergedTree)
    }
    public func onAllNodesWithTag(_ tag: String, useUnmergedTree: Bool = false) -> SemanticsNodeInteractionCollection {
        onAllNodes(.hasTestTag(tag), useUnmergedTree: useUnmergedTree)
    }
    public func onNodeWithContentDescription(_ label: String, substring: Bool = false, ignoreCase: Bool = false, useUnmergedTree: Bool = false) -> SemanticsNodeInteraction {
        onNode(.hasContentDescription(label, substring: substring, ignoreCase: ignoreCase), useUnmergedTree: useUnmergedTree)
    }
    public func onAllNodesWithContentDescription(_ label: String, substring: Bool = false, ignoreCase: Bool = false, useUnmergedTree: Bool = false) -> SemanticsNodeInteractionCollection {
        onAllNodes(.hasContentDescription(label, substring: substring, ignoreCase: ignoreCase), useUnmergedTree: useUnmergedTree)
    }

    // MARK: Tree

    /// Every node of the (merged or unmerged) semantics tree, root first, with parent links.
    /// The tree asked for last: its nodes know their parents weakly, so it has to live as long as a test looks at one of them.
    func forgetTree() { lastTree = [] }
    /// `deactivated`: also what is kept for reuse (by a lazy layout or a SubcomposeLayout), which finders leave out.
    func allNodes(unmerged: Bool, deactivated: Bool = false) -> [TestSemanticsNode] {
        var out: [TestSemanticsNode] = []
        for v in roots {
            let root = TestSemanticsNode(node: SemanticsNode(config: SemanticsPropertyReceiver(), bounds: v.bounds, layoutNode: v.rootNode),
                                         parent: nil, isRoot: true)
            var top = unmerged ? Self.unmergedNodes(v.rootNode) : v.rootNode.semanticsNodes()
            // Popups and Dialogs are separate roots (their own windows in Compose); finders search them too.
            for o in v.overlayNodes { top += unmerged ? Self.unmergedNodes(o) : o.semanticsNodes() }
            out.append(root)
            func add(_ n: SemanticsNode, _ parent: TestSemanticsNode) {
                let t = TestSemanticsNode(node: n, parent: parent, isRoot: false)
                n.parent = parent.node      // the unmerged tree's nodes are made without one
                parent.children.append(t)
                out.append(t)
                n.children.forEach { add($0, t) }
            }
            root.node.children = top       // a matcher over a SemanticsNode walks them
            top.forEach { add($0, root) }
            if deactivated {
                for r in Self.deactivatedRoots(v.rootNode) + v.overlayNodes.flatMap(Self.deactivatedRoots) {
                    let from = out.count
                    (unmerged ? Self.unmergedNodes(r) : r.semanticsNodes()).forEach { add($0, root) }
                    for n in out[from...] { n.isDeactivated = true }
                }
            }
        }
        lastTree = out
        return out
    }
    private static func deactivatedRoots(_ n: LayoutNode) -> [LayoutNode] {
        var kept: [LayoutNode] = []
        if case let .subcompose(host) = n.kind { kept = host.pooledRoots }
        if let host = n.lazyHost { kept += host.pooledRoots }
        return kept + (n.children + kept).flatMap(deactivatedRoots)
    }
    /// The ComposeView a node is in.
    func host(of n: TestSemanticsNode) -> ComposeView? { n.node.layoutNode?.rootOwner as? ComposeView ?? view }

    /// Compose's unmerged tree: every node that declares semantics, nothing merged into its parent.
    static func unmergedNodes(_ n: LayoutNode) -> [SemanticsNode] {
        if n.frame.isEmpty, n.children.isEmpty { return [] }
        guard let own = n.ownSemantics() else { return n.drawOrder.flatMap(unmergedNodes) }
        let node = SemanticsNode(config: own, bounds: n.semanticsRect(own), layoutNode: n)
        if !own.isClearingSemantics { node.children = n.drawOrder.flatMap(unmergedNodes) }
        return [node]
    }

}

/// Compose's runComposeUiTest.
public func runComposeUiTest(size: CGSize = CGSize(width: 390, height: 844), _ block: (ComposeUiTest) throws -> Void) throws {
    try runComposeUiTest(ComposeUiTestConfig(), size: size, block)
}

/// Compose's runComposeUiTest with a configuration.
public func runComposeUiTest(_ config: ComposeUiTestConfig, size: CGSize = CGSize(width: 390, height: 844),
                             _ block: (ComposeUiTest) throws -> Void) throws {
    let t = ComposeUiTest(size: size, config: config)
    // Like Compose's test rule: the content is disposed when the test ends (effects' onDispose run), so
    // nothing a test composed outlives it.
    defer { t.tearDown() }
    do { try block(t) }
    catch {
        FailurePipelineRunner(config).runPipeline(error, t)
        throw error
    }
}

/// runComposeUiTest with a suspending body, as Compose's. A name of its own: under the same name an `async` test could no longer call the
/// synchronous one. In the body, `await t.awaitIdle()` after actions.
@MainActor
public func runSuspendingComposeUiTest(_ config: ComposeUiTestConfig = ComposeUiTestConfig(), size: CGSize = CGSize(width: 390, height: 844),
                                       _ block: @MainActor (ComposeUiTest) async throws -> Void) async throws {
    let t = ComposeUiTest(size: size, config: config)
    defer { t.tearDown() }
    do { try await block(t) }
    catch {
        FailurePipelineRunner(config).runPipeline(error, t)
        throw error
    }
}

/// Compose's ComposeUiTestEnvironment, without an activity (there is none here): a test's host that can be set up (idling
/// resources, the clock) before the test runs.
public final class ComposeUiTestEnvironment {
    public let test: ComposeUiTest
    private let config: ComposeUiTestConfig
    private var ran = false
    public init(_ config: ComposeUiTestConfig = ComposeUiTestConfig(), size: CGSize = CGSize(width: 390, height: 844)) {
        self.config = config
        test = ComposeUiTest(size: size, config: config)
    }
    /// Runs the test once; its content is disposed afterwards.
    public func runTest<R>(_ block: (ComposeUiTest) throws -> R) throws -> R {
        guard !ran else { throw ComposeTestAssertionError("runTest can only be called once per environment") }
        ran = true
        defer { test.tearDown() }
        do { return try block(test) }
        catch {
            FailurePipelineRunner(config).runPipeline(error, test)
            throw error
        }
    }
}

/// Compose's createComposeRule(): keep one per XCTestCase (create it in `setUp`).
public typealias ComposeContentTestRule = ComposeUiTest
public func createComposeRule(size: CGSize = CGSize(width: 390, height: 844)) -> ComposeContentTestRule { ComposeUiTest(size: size) }

/// A semantics node seen by a test: the node plus its parent in the tree being queried.
public final class TestSemanticsNode {
    public let node: SemanticsNode
    public weak var parent: TestSemanticsNode?
    public fileprivate(set) var children: [TestSemanticsNode] = []
    public let isRoot: Bool
    /// Its content is kept for reuse and not part of the UI.
    public fileprivate(set) var isDeactivated = false
    init(node: SemanticsNode, parent: TestSemanticsNode?, isRoot: Bool) { self.node = node; self.parent = parent; self.isRoot = isRoot }

    /// `node` and what is under it, as a test sees it.
    static func tree(_ node: SemanticsNode, parent: TestSemanticsNode?) -> TestSemanticsNode {
        let t = TestSemanticsNode(node: node, parent: parent, isRoot: parent == nil)
        t.children = node.children.map { tree($0, parent: t) }
        return t
    }
    /// The one in this tree for `wanted`.
    func find(_ wanted: SemanticsNode) -> TestSemanticsNode? {
        if node === wanted { return self }
        for child in children { if let found = child.find(wanted) { return found } }
        return nil
    }

    public var config: SemanticsPropertyReceiver { node.config }
    /// Live bounds in the ComposeView (follows placement-only moves such as scrolling).
    /// What can be seen of it: moved by the layers above it and cut to the containers around it. Zero when it is all cut away.
    public var boundsInRoot: CGRect { bounds(clipped: true) }
    /// The same without the cut: also where something is that has been scrolled away.
    public var unclippedBoundsInRoot: CGRect { bounds(clipped: false) }
    /// What a `DensityForcedSize` around the node shrinks it by.
    var forcedSizeScale: CGFloat { node.layoutNode.map { LocalForcedSizeScale.value(in: $0.compositionLocals).value } ?? 1 }
    private func bounds(clipped: Bool) -> CGRect {
        guard !isRoot, let n = node.layoutNode else { return node.boundsInRoot }
        return n.shownRect(n.semanticsRect(node.config), upTo: node.config.boundsElementIndex, clipBounds: clipped)
    }
    public var ancestors: [TestSemanticsNode] { var a: [TestSemanticsNode] = []; var p = parent; while let x = p { a.append(x); p = x.parent }; return a }
    public var siblings: [TestSemanticsNode] { parent?.children.filter { $0 !== self } ?? [] }
    public var descendants: [TestSemanticsNode] { children.flatMap { [$0] + $0.descendants } }
}

// MARK: - Matchers

/// Compose's SemanticsMatcher.
public struct SemanticsMatcher: CustomStringConvertible {
    public let description: String
    let predicate: (TestSemanticsNode) -> Bool
    public init(_ description: String, _ predicate: @escaping (TestSemanticsNode) -> Bool) {
        self.description = description; self.predicate = predicate
    }
    public func matches(_ n: TestSemanticsNode) -> Bool { predicate(n) }
    /// Compose's `matches`, of a SemanticsNode: its parents and children are what the node itself has.
    public func matches(_ node: SemanticsNode) -> Bool {
        var top = node
        while let p = top.parent { top = p }
        let tree = TestSemanticsNode.tree(top, parent: nil)
        return withExtendedLifetime(tree) { tree.find(node).map(predicate) ?? false }
    }
    /// Compose's form, a matcher over the SemanticsNode.
    public static func semanticsNode(_ description: String, _ predicate: @escaping (SemanticsNode) -> Bool) -> SemanticsMatcher {
        .init(description) { predicate($0.node) }
    }

    public static func && (a: SemanticsMatcher, b: SemanticsMatcher) -> SemanticsMatcher { .init("(\(a)) && (\(b))") { a.matches($0) && b.matches($0) } }
    public static func || (a: SemanticsMatcher, b: SemanticsMatcher) -> SemanticsMatcher { .init("(\(a)) || (\(b))") { a.matches($0) || b.matches($0) } }
    public static prefix func ! (a: SemanticsMatcher) -> SemanticsMatcher { .init("NOT (\(a))") { !a.matches($0) } }
    public func and(_ o: SemanticsMatcher) -> SemanticsMatcher { self && o }
    public func or(_ o: SemanticsMatcher) -> SemanticsMatcher { self || o }

    static func strMatch(_ s: String, _ q: String, _ substring: Bool, _ ignoreCase: Bool) -> Bool {
        #if os(Android) || os(Linux)
        let (a, b) = ignoreCase ? (s.lowercased(), q.lowercased()) : (s, q)
        return substring ? b.isEmpty || a.contains(b) : a == b
        #else
        if substring { return q.isEmpty || s.range(of: q, options: ignoreCase ? .caseInsensitive : .literal) != nil }
        return ignoreCase ? s.compare(q, options: .caseInsensitive) == .orderedSame : s == q
        #endif
    }

    public static func isRoot() -> SemanticsMatcher { .init("isRoot") { $0.isRoot } }
    public static func hasText(_ text: String, substring: Bool = false, ignoreCase: Bool = false) -> SemanticsMatcher {
        .init("Text + EditableText \(substring ? "contains" : "=") '\(text)'") { n in
            (n.config.text + [n.config.inputText?.text, n.config.editableText].compactMap { $0 }).contains { strMatch($0, text, substring, ignoreCase) }
        }
    }
    public static func hasTextExactly(_ texts: String..., includeEditableText: Bool = true) -> SemanticsMatcher {
        .init("Text = \(texts)") { n in
            Set((includeEditableText ? [n.config.editableText].compactMap { $0 } : []) + n.config.text) == Set(texts)
        }
    }
    public static func hasTestTag(_ tag: String) -> SemanticsMatcher { .init("TestTag = '\(tag)'") { $0.config.testTag == tag } }
    public static func hasContentDescription(_ label: String, substring: Bool = false, ignoreCase: Bool = false) -> SemanticsMatcher {
        .init("ContentDescription \(substring ? "contains" : "=") '\(label)' (ignoreCase: \(ignoreCase))") { n in
            n.config.getOrNull(SemanticsProperties.ContentDescription)?.contains { strMatch($0, label, substring, ignoreCase) } ?? false
        }
    }
    public static func hasStateDescription(_ s: String) -> SemanticsMatcher { .init("StateDescription = '\(s)'") { $0.config.stateDescription == s } }
    public static func hasClickAction() -> SemanticsMatcher { .init("OnClick is defined") { $0.config.onClick != nil } }
    public static func hasProgressBarRangeInfo(_ info: ProgressBarRangeInfo) -> SemanticsMatcher {
        .init("ProgressBarRangeInfo = \(info)") { $0.config.progressBarRangeInfo == info }
    }
    public static func hasContentDescriptionExactly(_ values: String...) -> SemanticsMatcher { contentDescriptions(values) }
    static func contentDescriptions(_ values: [String]) -> SemanticsMatcher {
        .init("ContentDescription = [\(values.joined(separator: ","))]") { n in
            guard let given = n.config.getOrNull(SemanticsProperties.ContentDescription) else { return values.isEmpty }
            return given.count == values.count && Set(given) == Set(values)
        }
    }
    public static func hasNoScrollAction() -> SemanticsMatcher { .init("ScrollBy is not defined") { $0.config.scrollBy == nil } }
    public static func hasPerformImeAction() -> SemanticsMatcher { .init("OnImeAction is defined") { $0.config.onImeAction != nil } }
    public static func hasInsertTextAtCursorAction() -> SemanticsMatcher { .init("InsertTextAtCursor is defined") { $0.config.insertTextAtCursor != nil } }
    public static func hasRequestFocusAction() -> SemanticsMatcher { .init("RequestFocus is defined") { $0.config.requestFocus != nil } }
    /// Compose's: a list by index, or anything that scrolls.
    public static func hasScrollToNodeAction() -> SemanticsMatcher {
        .init("ScrollToIndex, ScrollBy and a scroll axis range are defined") {
            $0.config.scrollToIndex != nil && $0.config.scrollBy != nil
                && ($0.config.horizontalScrollAxisRange != nil || $0.config.verticalScrollAxisRange != nil)
        }
    }
    public static func isNotFocusable() -> SemanticsMatcher { .init("is not focusable") { $0.config.focused == nil } }
    public static func isHiddenFromAccessibility() -> SemanticsMatcher { .init("is hidden from accessibility") { $0.config.isHiddenFromAccessibility } }
    public static func hasNoClickAction() -> SemanticsMatcher { .init("OnClick is not defined") { $0.config.onClick == nil } }
    public static func hasLongClickAction() -> SemanticsMatcher { .init("OnLongClick is defined") { $0.config.onLongClick != nil } }
    public static func hasScrollAction() -> SemanticsMatcher { .init("ScrollBy is defined") { $0.config.scrollBy != nil } }
    public static func hasScrollToIndexAction() -> SemanticsMatcher { .init("ScrollToIndex is defined") { $0.config.scrollToIndex != nil } }
    public static func hasSetTextAction() -> SemanticsMatcher { .init("SetText is defined") { $0.config.setText != nil } }
    public static func hasProgressBarRangeInfo(_ current: Float) -> SemanticsMatcher {
        .init("ProgressBarRangeInfo.current = \(current)") { $0.config.progressBarRangeInfo?.current == current }
    }
    public static func isEnabled() -> SemanticsMatcher { .init("is enabled") { !$0.config.isDisabled } }
    public static func isNotEnabled() -> SemanticsMatcher { .init("is disabled") { $0.config.isDisabled } }
    public static func isSelected() -> SemanticsMatcher { .init("is selected") { $0.config.selected == true } }
    public static func isNotSelected() -> SemanticsMatcher { .init("is not selected") { $0.config.selected == false } }
    public static func isSelectable() -> SemanticsMatcher { .init("is selectable") { $0.config.selected != nil } }
    public static func isToggleable() -> SemanticsMatcher { .init("is toggleable") { $0.config.toggleableState != nil } }
    public static func isOn() -> SemanticsMatcher { .init("is toggled on") { $0.config.toggleableState == .on } }
    public static func isOff() -> SemanticsMatcher { .init("is toggled off") { $0.config.toggleableState == .off } }
    public static func isFocused() -> SemanticsMatcher { .init("is focused") { $0.config.focused == true } }
    public static func isNotFocused() -> SemanticsMatcher { .init("is not focused") { $0.config.focused == false } }
    public static func isFocusable() -> SemanticsMatcher { .init("is focusable") { $0.config.focused != nil } }
    public static func isHeading() -> SemanticsMatcher { .init("is heading") { $0.config.isHeading } }
    public static func isPassword() -> SemanticsMatcher { .init("is password") { $0.config.isPassword } }
    public static func hasRole(_ r: Role) -> SemanticsMatcher { .init("Role = \(r)") { $0.config.role == r } }
    public static func hasError() -> SemanticsMatcher { .init("has error") { $0.config.error != nil } }
    public static func hasParent(_ m: SemanticsMatcher) -> SemanticsMatcher { .init("hasParent(\(m))") { $0.parent.map(m.matches) ?? false } }
    public static func hasAnyChild(_ m: SemanticsMatcher) -> SemanticsMatcher { .init("hasAnyChild(\(m))") { $0.children.contains(where: m.matches) } }
    public static func hasAnySibling(_ m: SemanticsMatcher) -> SemanticsMatcher { .init("hasAnySibling(\(m))") { $0.siblings.contains(where: m.matches) } }
    public static func hasAnyAncestor(_ m: SemanticsMatcher) -> SemanticsMatcher { .init("hasAnyAncestor(\(m))") { $0.ancestors.contains(where: m.matches) } }
    public static func hasAnyDescendant(_ m: SemanticsMatcher) -> SemanticsMatcher { .init("hasAnyDescendant(\(m))") { $0.descendants.contains(where: m.matches) } }
    public static func keyIsDefined(_ name: String, _ get: @escaping (SemanticsPropertyReceiver) -> Any?) -> SemanticsMatcher {
        .init("\(name) is defined") { get($0.config) != nil }
    }
    public static func keyNotDefined(_ name: String, _ get: @escaping (SemanticsPropertyReceiver) -> Any?) -> SemanticsMatcher {
        .init("\(name) is NOT defined") { get($0.config) == nil }
    }
    public static func expectValue<T: Equatable>(_ name: String, _ get: @escaping (SemanticsPropertyReceiver) -> T?, _ expected: T) -> SemanticsMatcher {
        .init("\(name) = '\(expected)'") { get($0.config) == expected }
    }
    public static func keyIsDefined<T>(_ key: SemanticsPropertyKey<T>) -> SemanticsMatcher { .init("\(key.name) is defined") { $0.config.contains(key) } }
    public static func keyNotDefined<T>(_ key: SemanticsPropertyKey<T>) -> SemanticsMatcher { .init("\(key.name) is NOT defined") { !$0.config.contains(key) } }
    public static func expectValue<T: Equatable>(_ key: SemanticsPropertyKey<T>, _ expectedValue: T) -> SemanticsMatcher {
        .init("\(key.name) = '\(expectedValue)'") { $0.config.getOrNull(key) == expectedValue }
    }
    /// The nodes of `nodes` that match.
    public func matchesAny(_ nodes: [TestSemanticsNode]) -> Bool { nodes.contains(where: matches) }
    public func matchesAny(_ nodes: [SemanticsNode]) -> Bool { nodes.contains(where: matches) }
}

// Compose's top-level matcher functions.
public func keyIsDefined<T>(_ key: SemanticsPropertyKey<T>) -> SemanticsMatcher { .keyIsDefined(key) }
public func keyNotDefined<T>(_ key: SemanticsPropertyKey<T>) -> SemanticsMatcher { .keyNotDefined(key) }
public func expectValue<T: Equatable>(_ key: SemanticsPropertyKey<T>, _ expectedValue: T) -> SemanticsMatcher { .expectValue(key, expectedValue) }
public func hasContentDescriptionExactly(_ values: String...) -> SemanticsMatcher { .contentDescriptions(values) }
public func isRoot() -> SemanticsMatcher { .isRoot() }
public func hasText(_ t: String, substring: Bool = false, ignoreCase: Bool = false) -> SemanticsMatcher { .hasText(t, substring: substring, ignoreCase: ignoreCase) }
public func hasTestTag(_ t: String) -> SemanticsMatcher { .hasTestTag(t) }
public func hasContentDescription(_ t: String, substring: Bool = false, ignoreCase: Bool = false) -> SemanticsMatcher { .hasContentDescription(t, substring: substring, ignoreCase: ignoreCase) }
public func hasClickAction() -> SemanticsMatcher { .hasClickAction() }
public func hasScrollAction() -> SemanticsMatcher { .hasScrollAction() }
public func hasSetTextAction() -> SemanticsMatcher { .hasSetTextAction() }
public func isEnabled() -> SemanticsMatcher { .isEnabled() }
public func isNotEnabled() -> SemanticsMatcher { .isNotEnabled() }
public func isSelected() -> SemanticsMatcher { .isSelected() }
public func isToggleable() -> SemanticsMatcher { .isToggleable() }
public func isOn() -> SemanticsMatcher { .isOn() }
public func isOff() -> SemanticsMatcher { .isOff() }
public func isFocused() -> SemanticsMatcher { .isFocused() }
public func isHeading() -> SemanticsMatcher { .isHeading() }
public func hasTextExactly(_ texts: String..., includeEditableText: Bool = true) -> SemanticsMatcher {
    .init("Text = \(texts)") { n in Set((includeEditableText ? [n.config.editableText].compactMap { $0 } : []) + n.config.text) == Set(texts) }
}
public func hasNoClickAction() -> SemanticsMatcher { .hasNoClickAction() }
public func hasNoScrollAction() -> SemanticsMatcher { .hasNoScrollAction() }
public func hasStateDescription(_ s: String) -> SemanticsMatcher { .hasStateDescription(s) }
public func hasProgressBarRangeInfo(_ info: ProgressBarRangeInfo) -> SemanticsMatcher { .hasProgressBarRangeInfo(info) }
public func hasPerformImeAction() -> SemanticsMatcher { .hasPerformImeAction() }
public func hasInsertTextAtCursorAction() -> SemanticsMatcher { .hasInsertTextAtCursorAction() }
public func hasRequestFocusAction() -> SemanticsMatcher { .hasRequestFocusAction() }
public func hasScrollToIndexAction() -> SemanticsMatcher { .hasScrollToIndexAction() }
public func hasScrollToNodeAction() -> SemanticsMatcher { .hasScrollToNodeAction() }
public func isNotSelected() -> SemanticsMatcher { .isNotSelected() }
public func isSelectable() -> SemanticsMatcher { .isSelectable() }
public func isFocusable() -> SemanticsMatcher { .isFocusable() }
public func isNotFocusable() -> SemanticsMatcher { .isNotFocusable() }
public func isNotFocused() -> SemanticsMatcher { .isNotFocused() }
public func isHiddenFromAccessibility() -> SemanticsMatcher { .isHiddenFromAccessibility() }
public func hasParent(_ m: SemanticsMatcher) -> SemanticsMatcher { .hasParent(m) }
public func hasAnyChild(_ m: SemanticsMatcher) -> SemanticsMatcher { .hasAnyChild(m) }
public func hasAnyAncestor(_ m: SemanticsMatcher) -> SemanticsMatcher { .hasAnyAncestor(m) }
public func hasAnyDescendant(_ m: SemanticsMatcher) -> SemanticsMatcher { .hasAnyDescendant(m) }
public func hasAnySibling(_ m: SemanticsMatcher) -> SemanticsMatcher { .hasAnySibling(m) }

// MARK: - Interactions

struct NodeSelector {
    let description: String
    let unmerged: Bool
    let select: ([TestSemanticsNode]) throws -> [TestSemanticsNode]
    init(description: String, unmerged: Bool, _ select: @escaping ([TestSemanticsNode]) throws -> [TestSemanticsNode]) {
        self.description = description; self.unmerged = unmerged; self.select = select
    }
    func then(_ d: String, _ f: @escaping ([TestSemanticsNode]) -> [TestSemanticsNode]) -> NodeSelector {
        NodeSelector(description: "\(description).\(d)", unmerged: unmerged) { f(try self.select($0)) }
    }
    /// Compose's addIndexSelector: an index that isn't there is an error of its own.
    func at(_ i: Int) -> NodeSelector {
        NodeSelector(description: "(\(description))[\(i)]", unmerged: unmerged) {
            let from = try self.select($0)
            guard from.indices.contains(i) else { throw ComposeIndexError(description: indexErrorMessage(i, self.description, from)) }
            return [from[i]]
        }
    }
    /// A step from exactly one node (Compose's addSelectionFromSingleNode): from none or several it fails, or checks like `assertDoesNotExist` would pass by mistake.
    func one(_ d: String, _ f: @escaping (TestSemanticsNode) -> [TestSemanticsNode]) -> NodeSelector {
        NodeSelector(description: "\(description).\(d)", unmerged: unmerged) {
            let from = try self.select($0)
            guard from.count == 1 else {
                throw ComposeTestAssertionError("Failed: \(d) needs exactly one node, but found \(from.count) for (\(self.description))"
                    + (from.isEmpty ? "" : ":\n" + from.map { describe($0) }.joined(separator: "\n")))
            }
            return f(from[0])
        }
    }
}

/// Compose's SemanticsNodeInteraction. Finding is lazy: every assertion/action re-queries the current
/// tree after waiting for idle.
public final class SemanticsNodeInteraction {
    let test: ComposeUiTest
    let selector: NodeSelector
    init(test: ComposeUiTest, selector: NodeSelector) { self.test = test; self.selector = selector }
    /// The node as it was last found, for the message when it has gone.
    private var lastSeen: String?

    func candidates() throws -> [TestSemanticsNode] {
        try test.waitForIdleImplicitly()
        try test.requireContent()
        do { return try selector.select(test.allNodes(unmerged: selector.unmerged)) }
        catch is ComposeIndexError { return [] }
    }

    /// The single matching node; throws when there are none or several.
    @discardableResult
    public func fetchSemanticsNode(_ errorMessage: String? = nil) throws -> TestSemanticsNode {
        try test.waitForIdleImplicitly()
        try test.requireContent()
        let found: [TestSemanticsNode]
        do { found = try selector.select(test.allNodes(unmerged: selector.unmerged)) }
        catch let e as ComposeIndexError { throw ComposeTestAssertionError((errorMessage.map { "\($0)\n" } ?? "") + e.description) }
        if found.count == 1 { lastSeen = describe(found[0]); return found[0] }
        let failed = errorMessage ?? "Failed: fetchSemanticsNode"
        if found.isEmpty, let lastSeen {
            throw ComposeTestAssertionError("\(failed)\nThe node is no longer in the tree, last known semantics:\n\(lastSeen)\n"
                + "Original selector: \(selector.description)\n")
        }
        throw ComposeTestAssertionError(countMismatch(failed, found, expected: 1))
    }

    private func countMismatch(_ failed: String, _ found: [TestSemanticsNode], expected: Int) -> String {
        var unmerged = 0
        if found.isEmpty, !selector.unmerged { unmerged = (try? selector.select(test.allNodes(unmerged: true)).count) ?? 0 }
        let out = countMismatchMessage(failed, selector.description, found, expected: expected, unmerged: unmerged)
        // Not in Compose: what there is instead. Usually the answer.
        guard found.isEmpty, let all = try? test.allNodes(unmerged: selector.unmerged), !all.isEmpty else { return out }
        return out + "Nodes there are:\n" + all.prefix(100).map { describe($0) }.joined(separator: "\n") + "\n"
    }

    /// The node is one a lazy layout or a SubcomposeLayout keeps for reuse.
    @discardableResult public func assertIsDeactivated(_ errorMessage: String? = nil) throws -> Self {
        try test.waitForIdleImplicitly()
        try test.requireContent()
        let failed = errorMessage ?? "Failed: assertDeactivated"
        let found: [TestSemanticsNode]
        do { found = try selector.select(test.allNodes(unmerged: selector.unmerged, deactivated: true)) }
        catch is ComposeIndexError { throw ComposeTestAssertionError(countMismatch(failed, [], expected: 1)) }
        guard found.count == 1 else { throw ComposeTestAssertionError(countMismatch(failed, found, expected: 1)) }
        if !found[0].isDeactivated { throw ComposeTestAssertionError("\(failed): the node is not deactivated\n" + describe(found[0])) }
        return self
    }

    // Existence
    @discardableResult public func assertExists(_ message: String? = nil) throws -> Self { try fetchSemanticsNode(message); return self }
    public func assertDoesNotExist() throws {
        let found = try candidates()
        if !found.isEmpty { throw ComposeTestAssertionError(countMismatch("Failed: assertDoesNotExist.", found, expected: 0)) }
    }
    /// Compose's isDisplayed: in the tree, with a visible area inside the view and every clipping ancestor.
    public func isDisplayed() throws -> Bool {
        let found = try candidates()
        guard found.count == 1 else { return false }
        return visibleRect(found[0]).map { !$0.isEmpty } ?? false
    }
    @discardableResult public func assertIsDisplayed() throws -> Self {
        let n = try fetchSemanticsNode("Failed: assertIsDisplayed")
        guard let r = visibleRect(n), !r.isEmpty else {
            throw ComposeTestAssertionError("Failed: (\(selector.description)) is not displayed: bounds \(n.unclippedBoundsInRoot)")
        }
        return self
    }
    @discardableResult public func assertIsNotDisplayed() throws -> Self {
        let found = try candidates()
        if found.count > 1 { try fetchSemanticsNode("Failed: assertIsNotDisplayed") }
        // Partly off screen counts as not displayed too, as Google's (assertIsFullyVisible).
        if found.count == 1, let r = visibleRect(found[0]), !r.isEmpty, let host = test.host(of: found[0]),
           host.bounds.contains(found[0].boundsInRoot) {
            throw ComposeTestAssertionError("Failed: (\(selector.description)) is displayed at \(r)")
        }
        return self
    }

    func visibleRect(_ n: TestSemanticsNode) -> CGRect? {
        guard n.node.layoutNode != nil else { return nil }
        if n.config.isHiddenFromAccessibility { return nil }
        let r = n.boundsInRoot.intersection(test.host(of: n)?.bounds ?? .zero)
        return r.isNull ? nil : r
    }

    // State
    @discardableResult public func assert(_ m: SemanticsMatcher, _ message: String? = nil) throws -> Self {
        let n = try fetchSemanticsNode(message)
        if !m.matches(n) {
            throw ComposeTestAssertionError((message.map { "\($0)\n" } ?? "") + "Failed to assert the following: (\(m.description))\n" + describe(n))
        }
        return self
    }
    @discardableResult public func assertIsEnabled() throws -> Self { try assert(.isEnabled()) }
    @discardableResult public func assertIsNotEnabled() throws -> Self { try assert(.isNotEnabled()) }
    @discardableResult public func assertIsSelected() throws -> Self { try assert(.isSelected()) }
    @discardableResult public func assertIsNotSelected() throws -> Self { try assert(.isNotSelected()) }
    @discardableResult public func assertIsSelectable() throws -> Self { try assert(.isSelectable()) }
    @discardableResult public func assertIsToggleable() throws -> Self { try assert(.isToggleable()) }
    @discardableResult public func assertIsOn() throws -> Self { try assert(.isOn()) }
    @discardableResult public func assertIsOff() throws -> Self { try assert(.isOff()) }
    @discardableResult public func assertIsFocused() throws -> Self { try assert(.isFocused()) }
    @discardableResult public func assertIsNotFocused() throws -> Self { try assert(.isNotFocused()) }
    @discardableResult public func assertHasClickAction() throws -> Self { try assert(.hasClickAction()) }
    @discardableResult public func assertHasNoClickAction() throws -> Self { try assert(.hasNoClickAction()) }
    @discardableResult public func assertIsHeading() throws -> Self { try assert(.isHeading()) }
    @discardableResult public func assertTextEquals(_ values: String..., includeEditableText: Bool = true) throws -> Self {
        let n = try fetchSemanticsNode()
        let actual = (includeEditableText ? [n.config.editableText].compactMap { $0 } : []) + n.config.text
        if Set(actual) != Set(values) { throw ComposeTestAssertionError("Failed to assert text: expected \(values), actual \(actual)\n" + describe(n)) }
        return self
    }
    @discardableResult public func assertTextContains(_ value: String, substring: Bool = false, ignoreCase: Bool = false) throws -> Self {
        try assert(.hasText(value, substring: substring, ignoreCase: ignoreCase))
    }
    @discardableResult public func assertContentDescriptionEquals(_ values: String...) throws -> Self {
        try assert(.contentDescriptions(values))
    }
    @discardableResult public func assertContentDescriptionContains(_ value: String, substring: Bool = false, ignoreCase: Bool = false) throws -> Self {
        try assert(.hasContentDescription(value, substring: substring, ignoreCase: ignoreCase))
    }
    @discardableResult public func assertValueEquals(_ value: String) throws -> Self { try assert(.hasStateDescription(value)) }
    @discardableResult public func assertRangeInfoEquals(_ current: Float, range: ClosedRange<Float>, steps: Int = 0) throws -> Self {
        try assert(.init("RangeInfo = \(current) in \(range) steps \(steps)") {
            $0.config.progressBarRangeInfo.map { $0.current == current && $0.range == range && $0.steps == steps } ?? false
        })
    }

    // Geometry (points, Compose's Dp)
    public func getBoundsInRoot() throws -> CGRect { let n = try fetchSemanticsNode(); return inDp(n.boundsInRoot, n) }
    public func getUnclippedBoundsInRoot() throws -> CGRect { let n = try fetchSemanticsNode(); return inDp(n.unclippedBoundsInRoot, n) }
    private func inDp(_ r: CGRect, _ n: TestSemanticsNode) -> CGRect {
        let s = n.forcedSizeScale
        return s == 1 || s <= 0 ? r : CGRect(x: r.minX / s, y: r.minY / s, width: r.width / s, height: r.height / s)
    }
    private func check(_ name: String, _ actual: CGFloat, _ expected: CGFloat, tolerance: CGFloat? = nil, atLeast: Bool = false) throws {
        let tolerance = tolerance ?? test.config.boundsAssertionTolerance ?? 0.5
        // An infinite size is equal to infinite, and an unspecified (NaN) one to unspecified.
        let ok = atLeast ? actual + tolerance >= expected : expected.isNaN ? actual.isNaN : expected.isInfinite ? actual == expected : abs(actual - expected) <= tolerance
        if !ok { throw ComposeTestAssertionError("Actual \(name) is \(actual), expected \(atLeast ? "at least " : "")\(expected) (tolerance \(tolerance))") }
    }
    // Of the whole node, also where it is cut off (Compose's withUnclippedBoundsInRoot).
    @discardableResult public func assertWidthIsEqualTo(_ w: CGFloat, tolerance: CGFloat? = nil) throws -> Self { try check("width", getUnclippedBoundsInRoot().width, w, tolerance: tolerance); return self }
    @discardableResult public func assertHeightIsEqualTo(_ h: CGFloat, tolerance: CGFloat? = nil) throws -> Self { try check("height", getUnclippedBoundsInRoot().height, h, tolerance: tolerance); return self }
    @discardableResult public func assertWidthIsAtLeast(_ w: CGFloat) throws -> Self { try check("width", getUnclippedBoundsInRoot().width, w, atLeast: true); return self }
    @discardableResult public func assertHeightIsAtLeast(_ h: CGFloat) throws -> Self { try check("height", getUnclippedBoundsInRoot().height, h, atLeast: true); return self }
    /// Where a finger may be: at least the smallest touch target for something that takes touches.
    private func touchSize() throws -> CGSize {
        let n = try fetchSemanticsNode(), b = inDp(n.boundsInRoot, n), least = ViewConfiguration().minimumTouchTargetSize
        guard n.config.onClick != nil || n.config.onLongClick != nil || n.config.toggleableState != nil || n.config.selected != nil else { return b.size }
        return CGSize(width: max(b.width, least.width), height: max(b.height, least.height))
    }
    @discardableResult public func assertTouchWidthIsEqualTo(_ w: CGFloat, tolerance: CGFloat? = nil) throws -> Self { try check("touch width", touchSize().width, w, tolerance: tolerance); return self }
    @discardableResult public func assertTouchHeightIsEqualTo(_ h: CGFloat, tolerance: CGFloat? = nil) throws -> Self { try check("touch height", touchSize().height, h, tolerance: tolerance); return self }
    @discardableResult public func assertPositionInRootIsEqualTo(_ x: CGFloat, _ y: CGFloat) throws -> Self {
        let b = try getUnclippedBoundsInRoot(); try check("left", b.minX, x); try check("top", b.minY, y); return self
    }
    @discardableResult public func assertLeftPositionInRootIsEqualTo(_ x: CGFloat) throws -> Self { try check("left", getUnclippedBoundsInRoot().minX, x); return self }
    @discardableResult public func assertTopPositionInRootIsEqualTo(_ y: CGFloat) throws -> Self { try check("top", getUnclippedBoundsInRoot().minY, y); return self }

    // Navigation
    public func onChildren() -> SemanticsNodeInteractionCollection {
        SemanticsNodeInteractionCollection(test: test, selector: selector.one("children") { $0.children })
    }
    public func onChild() -> SemanticsNodeInteraction { SemanticsNodeInteraction(test: test, selector: selector.one("child") { $0.children }) }
    public func onChildAt(_ i: Int) -> SemanticsNodeInteraction {
        SemanticsNodeInteraction(test: test, selector: selector.one("child[\(i)]") { i < $0.children.count ? [$0.children[i]] : [] })
    }
    public func onParent() -> SemanticsNodeInteraction {
        SemanticsNodeInteraction(test: test, selector: selector.one("parent") { [$0.parent].compactMap { $0 } })
    }
    public func onSiblings() -> SemanticsNodeInteractionCollection {
        SemanticsNodeInteractionCollection(test: test, selector: selector.one("siblings") { $0.siblings })
    }
    public func onSibling() -> SemanticsNodeInteraction { SemanticsNodeInteraction(test: test, selector: selector.one("sibling") { $0.siblings }) }
    public func onDescendants() -> SemanticsNodeInteractionCollection {
        SemanticsNodeInteractionCollection(test: test, selector: selector.one("descendants") { $0.descendants })
    }
    public func onAncestors() -> SemanticsNodeInteractionCollection {
        SemanticsNodeInteractionCollection(test: test, selector: selector.one("ancestors") { $0.ancestors })
    }

    // Actions
    /// Compose's performClick: a touch click at the node's centre.
    @discardableResult public func performClick() throws -> Self { try performTouchInput { $0.click() } }
    @discardableResult public func performSemanticsAction(_ name: String = "OnClick", _ get: (SemanticsPropertyReceiver) -> AccessibilityAction<() -> Bool>? = { $0.onClick }) throws -> Self {
        let n = try fetchSemanticsNode()
        guard let a = get(n.config) else { throw ComposeTestAssertionError("Failed to perform \(name): not defined on\n" + describe(n)) }
        _ = a.action?()
        return self
    }
    /// Compose's performSemanticsAction.
    @discardableResult public func performSemanticsAction(_ key: SemanticsPropertyKey<AccessibilityAction<() -> Bool>>) throws -> Self {
        try performSemanticsAction(key) { _ = $0() }
    }
    @discardableResult public func performSemanticsAction<F>(_ key: SemanticsPropertyKey<AccessibilityAction<F>>, _ invocation: (F) -> Void) throws -> Self {
        let n = try fetchSemanticsNode()
        guard let a = n.config.getOrNull(key)?.action else {
            throw ComposeTestAssertionError("Failed to perform action \(key.name), the node is missing [\(key.name)]\n" + describe(n))
        }
        invocation(a)
        return self
    }
    /// Scrolls the nearest scrollable around the node until it is inside the viewport (Compose's performScrollTo).
    @discardableResult public func performScrollTo() throws -> Self {
        var last: CGRect?
        while true {
            let n = try fetchSemanticsNode("Action performScrollTo() failed."), at = n.unclippedBoundsInRoot
            if at == last { break }         // as far as it goes
            last = at
            guard try scrollIntoView(n) else { break }
            if !test.mainClock.autoAdvance {
                throw ComposeTestAssertionError("Action performScrollTo() cannot scroll the node into view because mainClock.autoAdvance is false")
            }
        }
        return self
    }
    /// One step (Compose's SemanticsNode.scrollToNode). False: it is in sight.
    private func scrollIntoView(_ n: TestSemanticsNode) throws -> Bool {
        guard let anc = n.ancestors.first(where: { $0.config.scrollBy != nil && !$0.isRoot }) else {
            throw ComposeTestAssertionError("Semantic Node has no parent layout with a Scroll SemanticsAction\n" + describe(n))
        }
        let b = n.unclippedBoundsInRoot, vp = anc.unclippedBoundsInRoot
        func delta(_ a: CGFloat, _ b: CGFloat) -> CGFloat { a.sign == b.sign && a != 0 && b != 0 ? (abs(a) < abs(b) ? a : b) : 0 }
        let dx = delta(b.minX - vp.minX, b.maxX - vp.maxX), dy = delta(b.minY - vp.minY, b.maxY - vp.maxY)
        return (abs(dx) > 0.01 || abs(dy) > 0.01) && anc.config.scrollOnScreen(dx, dy)
    }
    @discardableResult public func performScrollToIndex(_ index: Int) throws -> Self {
        let n = try fetchSemanticsNode()
        guard let a = n.config.scrollToIndex else { throw ComposeTestAssertionError("Failed: ScrollToIndex not defined on\n" + describe(n)) }
        _ = a.action?(index)
        return self
    }
    @discardableResult public func performScrollToKey(_ key: AnyHashable) throws -> Self {
        let n = try fetchSemanticsNode()
        guard let find = n.config.indexForKey else { throw ComposeTestAssertionError("Failed: IndexForKey not defined on\n" + describe(n)) }
        let index = find(key)
        guard index >= 0 else { throw ComposeTestAssertionError("Failed: found no index for key \(key) on\n" + describe(n)) }
        return try performScrollToIndex(index)
    }
    /// Scrolls this container, a list from its start, until a descendant matching `matcher` is visible.
    @discardableResult public func performScrollToNode(_ matcher: SemanticsMatcher) throws -> Self {
        func find() throws -> TestSemanticsNode? {
            var last: CGRect?
            while true {
                guard let hit = try fetchSemanticsNode("Failed: performScrollToNode(\(matcher.description))").descendants.first(where: matcher.matches) else { return nil }
                let at = hit.unclippedBoundsInRoot
                if at == last { return hit }
                last = at
                if !(try scrollIntoView(hit)) { return hit }
            }
        }
        func missing(_ n: TestSemanticsNode) -> ComposeTestAssertionError {
            ComposeTestAssertionError("No node found that matches (\(matcher.description)) in scrollable container\n" + describe(n))
        }
        if try find() != nil { return self }
        let n = try fetchSemanticsNode()
        guard n.config.scrollBy != nil else { throw ComposeTestAssertionError("Failed: ScrollBy not defined on\n" + describe(n)) }
        guard let toIndex = n.config.scrollToIndex else { throw missing(n) }
        _ = toIndex.action?(0)
        /// What is in the list and where: the same after a step, the list is at its end.
        func places(_ n: TestSemanticsNode) -> [String] { n.descendants.map { "\($0.unclippedBoundsInRoot) \($0.config.text) \($0.config.testTag ?? "")" } }
        var before: [String]?
        while true {
            if try find() != nil { return self }
            let n = try fetchSemanticsNode(), size = n.unclippedBoundsInRoot.size, now = places(n)
            guard now != before, let s = n.config.scrollBy else { throw missing(n) }
            before = now
            _ = s.action?(size.width, size.height)       // it takes the one along its axis
        }
    }

    /// Compose's getNodeAndFocus.
    private func focused(_ failure: String, editable: Bool = true) throws -> TestSemanticsNode {
        let n = try fetchSemanticsNode(failure)
        func need(_ m: SemanticsMatcher) throws { if !m.matches(n) { throw ComposeTestAssertionError("\(failure)\nFailed to assert the following: (\(m.description))\n" + describe(n)) } }
        try need(.isEnabled()); try need(.hasRequestFocusAction())
        if editable { try need(.hasSetTextAction()); try need(.hasInsertTextAtCursorAction()) }
        if n.config.focused != true { _ = n.config.requestFocus?.action?(); return try fetchSemanticsNode(failure) }
        return n
    }
    /// Types `text` where the caret is, or over what is selected.
    @discardableResult public func performTextInput(_ text: String) throws -> Self {
        _ = try focused("Failed to perform text input.").config.insertTextAtCursor?.action?(text)
        return self
    }
    @discardableResult public func performTextReplacement(_ text: String) throws -> Self {
        _ = try focused("Failed to perform text input.").config.setText?.action?(text)
        return self
    }
    @discardableResult public func performTextClearance() throws -> Self { try performTextReplacement("") }
    @discardableResult public func performTextInputSelection(_ selection: TextRange, relativeToOriginalText: Bool = true) throws -> Self {
        try performTextInputSelection(selection.min, selection.max, relativeToOriginalText: relativeToOriginalText)
    }
    @discardableResult public func performTextInputSelection(_ start: Int, _ end: Int, relativeToOriginalText: Bool = true) throws -> Self {
        let n = try focused("Failed to perform text input selection.", editable: false)
        guard let a = n.config.setSelection else { throw ComposeTestAssertionError("Failed: SetSelection not defined on\n" + describe(n)) }
        _ = a.action?(min(start, end), max(start, end), relativeToOriginalText)
        return self
    }
    /// The keyboard's action button.
    @discardableResult public func performImeAction() throws -> Self {
        let n = try focused("Failed to perform IME action.", editable: false)
        guard let a = n.config.onImeAction else { throw ComposeTestAssertionError("Failed to perform IME action: OnImeAction not defined on\n" + describe(n)) }
        if n.config.imeAction == .default { throw ComposeTestAssertionError("Failed to perform IME action: the ImeAction is Default on\n" + describe(n)) }
        if !(a.action?() ?? false) { throw ComposeTestAssertionError("Failed to perform IME action, handler returned false.\n" + describe(n)) }
        return self
    }
    @discardableResult public func requestFocus() throws -> Self {
        let n = try fetchSemanticsNode()
        guard let a = n.config.requestFocus else { throw ComposeTestAssertionError("Failed: RequestFocus not defined on\n" + describe(n)) }
        _ = a.action?()
        return self
    }
    @discardableResult public func performCustomAccessibilityActionWithLabel(_ label: String) throws -> Self {
        try performCustomAccessibilityActionWithLabelMatching("label is \"\(label)\"") { $0 == label }
    }
    /// Runs the one custom action whose label matches; none or several fail.
    @discardableResult public func performCustomAccessibilityActionWithLabelMatching(_ predicateDescription: String? = nil,
                                                                                  _ labelPredicate: (String) -> Bool) throws -> Self {
        let n = try fetchSemanticsNode()
        let found = n.config.customActions.filter { labelPredicate($0.label) }
        guard let action = found.first, found.count == 1 else {
            let what = predicateDescription ?? "nil"
            throw ComposeTestAssertionError((found.isEmpty ? "No custom accessibility actions matched [\(what)]."
                : "Expected exactly one custom accessibility action to match [\(what)], but found \(found.count).") + "\n" + describe(n))
        }
        _ = action.action()
        return self
    }

    // Text layout and links
    /// Where the alignment line is inside the node; nil when nothing there provides it (Compose's Dp.Unspecified).
    public func getAlignmentLinePosition(_ line: AlignmentLine) throws -> CGFloat? {
        let n = try fetchSemanticsNode("Failed to retrieve density for the node.")
        guard let p = n.node.getAlignmentLinePosition(line) else { return nil }
        let s = n.forcedSizeScale
        return s == 1 || s <= 0 ? p : p / s
    }
    /// The first line of the first link `predicate` takes, in the text's coordinates.
    public func getFirstLinkBounds(_ predicate: (AnnotatedString.Range<LinkAnnotation>) -> Bool = { _ in true }) throws -> CGRect? {
        let failed = "Failed to retrieve bounds of the link."
        let n = try fetchSemanticsNode(failed), texts = n.config.text
        guard !texts.isEmpty else { throw ComposeTestAssertionError("\(failed)\n Reason: No text found on node.") }
        guard let get = n.config.getOrNull(SemanticsActions.GetTextLayoutResult)?.action else {
            throw ComposeTestAssertionError("\(failed)\n Reason: Node doesn't have GetTextLayoutResult action.")
        }
        var results: [TextLayoutResult] = []
        _ = get(&results)
        let matched = results.filter { texts.contains($0.layoutInput.text.text) }
        if matched.isEmpty { throw ComposeTestAssertionError("\(failed)\n Reason: No matching TextLayoutResult found for the node's text.") }
        for result in matched {
            let text = result.layoutInput.text
            guard let link = text.getLinkAnnotations(start: 0, end: text.length).first(where: predicate) else { continue }
            let last = min(result.getLineEnd(result.getLineForOffset(link.start)), link.end) - 1
            let a = result.getBoundingBox(link.start), b = result.getBoundingBox(last)
            return CGRect(x: min(a.minX, b.minX), y: a.minY, width: max(a.maxX, b.maxX) - min(a.minX, b.minX), height: a.height)
        }
        return nil
    }
    /// Runs the first link `predicate` takes: its listener, or the URL through `LocalUriHandler`.
    @discardableResult public func performFirstLinkClick(_ predicate: (AnnotatedString.Range<LinkAnnotation>) -> Bool = { _ in true }) throws -> Self {
        let failed = "Failed to click the link."
        let n = try fetchSemanticsNode(failed)
        guard !n.config.text.isEmpty else { throw ComposeTestAssertionError("\(failed)\n Reason: No text found on node.") }
        // Compose invokes the link's own semantics node; here the annotations of the text the node lays out are asked.
        var results: [TextLayoutResult] = []
        _ = n.config.getOrNull(SemanticsActions.GetTextLayoutResult)?.action?(&results)
        let links = results.flatMap { $0.layoutInput.text.getLinkAnnotations(start: 0, end: $0.layoutInput.text.length) }
        guard let link = links.first(where: predicate)?.item else {
            throw ComposeTestAssertionError("\(failed)\n Reason: No link found that matches the predicate.")
        }
        switch link {
        case .url(let url, _):
            guard let locals = n.node.layoutNode?.compositionLocals else { return self }
            try LocalUriHandler.value(in: locals).openUri(url)
        case .clickable(_, _, let handler): handler?.action(link)
        }
        return self
    }

    #if canImport(UIKit)
    // Capture and debug
    /// Compose's captureToImage: the node's pixels as the next frame on screen has them (display scale). Nothing is drawn again for it, so
    /// a part that wasn't told of a change shows its old picture, as it would in the app.
    public func captureToImage() throws -> UIImage {
        let n = try fetchSemanticsNode("Failed: captureToImage")
        guard let v = test.host(of: n), let img = v.captureImage(rect: n.boundsInRoot, redrawAll: false) else { throw ComposeTestAssertionError("Failed to capture") }
        return UIImage(cgImage: img, scale: v.contentScaleFactor, orientation: .up)
    }
    #elseif os(Android)
    /// Compose's captureToImage: the node's pixels on the screen, with what popups and dialogs have over them; a dialog's node
    /// alone as its own window has it. The test's view has to be in an activity (`ComposeUiTest.makeHost`).
    public func captureToImage() throws -> ImageBitmap {
        let n = try fetchSemanticsNode("Failed to capture a node to bitmap.")
        guard let v = test.host(of: n), v.number > 0 else { throw ComposeTestAssertionError("Failed to capture a node to bitmap: no activity shows the content") }
        var node = n.node.layoutNode
        while let at = node, !at.isOverlay { node = at.parent }
        var only: Int32 = 0
        if let at = node, let kind = at.overlay?.kind { if case .popup = kind {} else { only = at.isolationLayer?.id ?? 0 } }
        let r = n.boundsInRoot
        func px(_ x: CGFloat) -> Int32 { Int32((x * v.scale).rounded()) }
        let bitmap = JavaObject.call("dev.swiftmultiplatform.Bridge", "captureRegion", .int(v.number), .int(px(r.minX)), .int(px(r.minY)),
                                     .int(px(r.maxX) - px(r.minX)), .int(px(r.maxY) - px(r.minY)), .int(only)).object
        guard let image = bitmap?.asImageBitmap(density: v.scale) else { throw ComposeTestAssertionError("Failed to capture a node to bitmap.") }
        return image
    }
    #elseif os(Linux)
    /// Compose's captureToImage: the node's pixels as Skia draws them, with what lies over them. No window is needed.
    public func captureToImage() throws -> ImageBitmap {
        let n = try fetchSemanticsNode("Failed to capture a node to bitmap.")
        guard let v = test.host(of: n), let image = test.captureOnLinux(v, n.boundsInRoot) else { throw ComposeTestAssertionError("Failed to capture a node to bitmap.") }
        return image
    }
    #endif
}

/// Compose's SemanticsNodeInteractionCollection.
public final class SemanticsNodeInteractionCollection {
    let test: ComposeUiTest
    let selector: NodeSelector
    init(test: ComposeUiTest, selector: NodeSelector) { self.test = test; self.selector = selector }

    public func fetchSemanticsNodes() throws -> [TestSemanticsNode] {
        try test.waitForIdleImplicitly()
        try test.requireContent()
        return try selector.select(test.allNodes(unmerged: selector.unmerged))
    }
    @discardableResult public func assertCountEquals(_ n: Int) throws -> Self {
        let found = try fetchSemanticsNodes()
        if found.count != n {
            throw ComposeTestAssertionError(countMismatchMessage("Failed to assert count of nodes.", selector.description, found, expected: n))
        }
        return self
    }
    @discardableResult public func assertAll(_ m: SemanticsMatcher) throws -> Self {
        let bad = try fetchSemanticsNodes().filter { !m.matches($0) }
        if !bad.isEmpty {
            throw ComposeTestAssertionError("Failed to assertAll(\(m.description))\nFound '\(bad.count)' \(bad.count == 1 ? "node" : "nodes") not matching:\n"
                + bad.map { describe($0) }.joined(separator: "\n") + "\nSelector used: '\(selector.description)'\n")
        }
        return self
    }
    @discardableResult public func assertAny(_ m: SemanticsMatcher) throws -> Self {
        let nodes = try fetchSemanticsNodes()
        if nodes.isEmpty {
            throw ComposeTestAssertionError("Failed to assertAny(\(m.description))\nAssert needs to receive at least 1 node but 0 nodes were found for selector: '\(selector.description)'\n")
        }
        if !nodes.contains(where: m.matches) {
            throw ComposeTestAssertionError("Failed to assertAny(\(m.description))\nNone of the following nodes match:\n"
                + nodes.map { describe($0) }.joined(separator: "\n") + "\nSelector used: '\(selector.description)'\n")
        }
        return self
    }
    public subscript(_ i: Int) -> SemanticsNodeInteraction {
        SemanticsNodeInteraction(test: test, selector: selector.at(i))
    }
    public func onFirst() -> SemanticsNodeInteraction { self[0] }
    public func onLast() -> SemanticsNodeInteraction {
        SemanticsNodeInteraction(test: test, selector: selector.then("last") { $0.last.map { [$0] } ?? [] })
    }
    public func filter(_ m: SemanticsMatcher) -> SemanticsNodeInteractionCollection {
        SemanticsNodeInteractionCollection(test: test, selector: selector.then("filter(\(m.description))") { $0.filter(m.matches) })
    }
    public func filterToOne(_ m: SemanticsMatcher) -> SemanticsNodeInteraction {
        SemanticsNodeInteraction(test: test, selector: selector.then("filterToOne(\(m.description))") { $0.filter(m.matches) })
    }
}

private struct ComposeIndexError: Error, CustomStringConvertible { let description: String }

// Compose's ErrorMessages.
private func countMismatchMessage(_ failed: String, _ selector: String, _ found: [TestSemanticsNode], expected: Int, unmerged: Int = 0) -> String {
    var out = "\(failed)\nReason: " + (expected == 0 ? "Did not expect any node" : expected == 1 ? "Expected exactly '1' node" : "Expected '\(expected)' nodes")
    out += found.isEmpty ? " but could not find any" : " but found '\(found.count)'"
    out += found.count <= 1 ? " node that satisfies: (\(selector))" : " nodes that satisfy: (\(selector))"
    if found.isEmpty, unmerged > 0 {
        out += "\nHowever, the unmerged tree contains \(unmerged == 1 ? "'1' node that matches" : "'\(unmerged)' nodes that match"). "
            + "Are you missing `useUnmergedTree: true` in your finder?"
    }
    out += "\n"
    if !found.isEmpty { out += (found.count == 1 ? "Node found:\n" : "Nodes found:\n") + found.map { describe($0) }.joined(separator: "\n") + "\n" }
    return out
}

private func indexErrorMessage(_ index: Int, _ selector: String, _ nodes: [TestSemanticsNode]) -> String {
    var out = "Can't retrieve node at index '\(index)' of '\(selector)'\n"
    if nodes.isEmpty { return out + "There are no existing nodes for that selector.\n" }
    out += nodes.count == 1 ? "There is 1 node only:\n" : "There are '\(nodes.count)' nodes only:\n"
    return out + nodes.map { describe($0) }.joined(separator: "\n") + "\n"
}

extension ComposeUiTest {
    func requireContent() throws {
        if view == nil {
            throw ComposeTestAssertionError("No compose hierarchies found in the app. Call setContent before looking for nodes.")
        }
    }
}
#endif
