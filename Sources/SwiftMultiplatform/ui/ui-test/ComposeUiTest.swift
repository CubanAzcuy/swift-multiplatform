/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
#if canImport(UIKit)
import UIKit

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

public struct ComposeTestAssertionError: Error, CustomStringConvertible, LocalizedError {
    public let description: String
    public init(_ message: String) { description = message }
    public var errorDescription: String? { description }
}

// MARK: - Clock

/// Compose's MainTestClock: virtual time that drives frames. With `autoAdvance` (default) every
/// synchronisation (`waitForIdle`, finders) advances frames until animations and effects settle.
public final class MainTestClock {
    /// Compose's frame duration in tests.
    public static let frameDelayMillis: Int64 = 16
    public var autoAdvance = true
    /// Virtual time in milliseconds.
    public var currentTime: Int64 { nanos / 1_000_000 }
    var nanos: Int64 = 1_000_000_000
    weak var test: ComposeUiTest?

    public func advanceTimeByFrame() { advanceTimeBy(Self.frameDelayMillis) }

    /// Advances by `milliseconds`, rounded up to whole frames unless `ignoreFrameDuration`.
    public func advanceTimeBy(_ milliseconds: Int64, ignoreFrameDuration: Bool = false) {
        guard let t = test else { return }
        var left = ignoreFrameDuration ? milliseconds
            : ((milliseconds + Self.frameDelayMillis - 1) / Self.frameDelayMillis) * Self.frameDelayMillis
        t.pump()
        RunLoop.main.run(mode: .default, before: Date().addingTimeInterval(0.002))      // tasks just launched reach their first frame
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
            if currentTime - start > timeoutMillis { throw ComposeTestAssertionError("Condition still not satisfied after \(timeoutMillis) ms") }
            advanceTimeByFrame()
        }
    }
}

// MARK: - Test host

/// Compose's ComposeUiTest / ComposeContentTestRule.
public final class ComposeUiTest {
    public let mainClock = MainTestClock()
    /// Pressed pointers and drag state persist across `performTouchInput` blocks, as in Compose's
    /// MultiModalInjectionScope; released by `releaseAllTouches()` at teardown.
    let touchState = PersistentTouchState()
    private var lastTree: [TestSemanticsNode] = []
    public private(set) var view: ComposeView?
    private var window: UIWindow?
    public let size: CGSize
    /// Density of the host (points to pixels); Compose's `density`.
    public var density: Density { Density(density: view?.contentScaleFactor ?? UIScreen.main.scale) }

    public init(size: CGSize = CGSize(width: 390, height: 844)) {
        self.size = size
        mainClock.test = self
    }

    deinit {
        let w = window
        DispatchQueue.main.async { w?.isHidden = true }
    }

    /// Sets the content under test (once per test, as Compose) and waits for it to settle.
    /// The look of the controls in tests; nil: the platform's. The variable `MC_TEST_LOOK=iOS` gives an iPhone app's tests their look on the Mac too.
    public static var controlLook: ControlLook? = ProcessInfo.processInfo.environment["MC_TEST_LOOK"] == "iOS" ? .iOS : nil

    public func setContent(_ page: @escaping () -> Void) throws {
        let look = Self.controlLook
        let content = look == nil || look == ControlLook.platform ? page : { CompositionLocalProvider(LocalControlLook.provides(look!), content: page) }
        guard view == nil else { throw ComposeTestAssertionError("setContent can only be called once per test") }
        guard let v = ComposeView(frame: CGRect(origin: .zero, size: size), content: content) else {
            throw ComposeTestAssertionError("Metal is unavailable")
        }
        v.manualFrames = true
        v.recomposer.frameClock.isVirtual = true
        v.recomposer.frameClock.stopsInfiniteAnimations = { [weak mainClock] in mainClock?.autoAdvance ?? false }
        v.recomposer.frameClock.virtualNanos = { [weak mainClock] in mainClock?.nanos ?? 0 }
        PointerTimeoutClock.setVirtual(Double(mainClock.nanos) / 1e9)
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
        frame(sendClock: false)
        try waitForIdle()
    }

    /// Lets main-actor tasks (effects, animations) run up to their next suspension.
    func pump() {
        for _ in 0..<4 { RunLoop.main.run(mode: .default, before: Date()) }
    }

    func frame(sendClock: Bool) {
        guard let v = view else { return }
        let clock = v.recomposer.frameClock
        let resumed = sendClock ? clock.awaiterCount : 0
        v.runTestFrame(nanos: mainClock.nanos, sendClock: sendClock)
        pump()
        // Tasks resumed by this frame (animations) usually await the next one: give them run-loop turns
        // until they have (bounded), so a busy main queue can't make an animation skip a virtual frame.
        var turns = 0
        while clock.awaiterCount < resumed, turns < 64 {
            RunLoop.main.run(mode: .default, before: Date())
            turns += 1
        }
        // On a busy machine they come late: wait for them in real time, too (an animation that has ended costs this once).
        let deadline = Date().addingTimeInterval(0.03)
        while clock.awaiterCount < resumed, Date() < deadline {
            RunLoop.main.run(mode: .default, before: Date().addingTimeInterval(0.002))
        }
    }

    /// Compose's waitForIdle: recompose and lay out; with `autoAdvance`, also advance frames until no
    /// animation or effect awaits a frame. Throws after 60 s of virtual time (an infinite animation:
    /// set `mainClock.autoAdvance = false` and advance by hand).
    public func waitForIdle() throws {
        guard let v = view else { return }
        pump()
        var frames = 0, passes = 0
        while true {
            if v.testHasPendingWork {
                passes += 1
                if passes > 1_000 {
                    throw ComposeTestAssertionError("Not idle after 1000 recomposition passes without a frame: a scope "
                        + "invalidates itself on every pass (e.g. a SideEffect writing state the same scope reads).")
                }
                frame(sendClock: false); continue
            }
            passes = 0
            if v.testHasFrameAwaiters && mainClock.autoAdvance {
                mainClock.nanos += MainTestClock.frameDelayMillis * 1_000_000
                frame(sendClock: true)
                frames += 1
                if frames > 3_750 {
                    throw ComposeTestAssertionError("Not idle after 60 s of virtual time: an infinite animation or a "
                        + "loop awaiting frames. Use mainClock.autoAdvance = false and advanceTimeBy.")
                }
                continue
            }
            // Looks idle: give tasks that hopped off the main actor (nonisolated suspend functions) a few
            // milliseconds to come back and register for a frame or write state.
            if settle(v) { return }
        }
    }

    /// True when nothing became pending within a short real-time window.
    private func settle(_ v: ComposeView) -> Bool {
        for _ in 0..<6 {
            RunLoop.main.run(mode: .default, before: Date(timeIntervalSinceNow: 0.002))
            if v.testHasPendingWork || (v.testHasFrameAwaiters && mainClock.autoAdvance) { return false }
        }
        return true
    }

    /// Lifts (cancels) any pointers still held across `performTouchInput` blocks, as Compose's test rule
    /// does between tests. Call before `disposeComposition()`.
    public func releaseAllTouches() {
        guard let v = view else { touchState.reset(); return }
        if !touchState.pointers.isEmpty || touchState.chain != nil {
            TouchInjectionScope(test: self, view: v, bounds: CGRect(origin: .zero, size: size)).cancel()
        }
        touchState.reset()
        pump()
    }

    /// Runs `block` once idle (Compose's runOnIdle).
    public func runOnIdle<T>(_ block: () throws -> T) throws -> T { try waitForIdle(); return try block() }
    /// Compose's runOnUiThread: tests already run on the main thread.
    public func runOnUiThread<T>(_ block: () throws -> T) rethrows -> T { try block() }

    /// Waits (advancing virtual time) until `condition` holds.
    public func waitUntil(timeoutMillis: Int64 = 1_000, _ condition: () -> Bool) throws {
        try waitForIdle()
        try mainClock.advanceTimeUntil(timeoutMillis: timeoutMillis, condition)
    }
    public func waitUntilExactlyOneExists(_ matcher: SemanticsMatcher, timeoutMillis: Int64 = 1_000) throws {
        try waitUntil(timeoutMillis: timeoutMillis) { (try? onAllNodes(matcher).fetchSemanticsNodes().count) == 1 }
    }
    public func waitUntilAtLeastOneExists(_ matcher: SemanticsMatcher, timeoutMillis: Int64 = 1_000) throws {
        try waitUntil(timeoutMillis: timeoutMillis) { ((try? onAllNodes(matcher).fetchSemanticsNodes().count) ?? 0) >= 1 }
    }
    public func waitUntilDoesNotExist(_ matcher: SemanticsMatcher, timeoutMillis: Int64 = 1_000) throws {
        try waitUntil(timeoutMillis: timeoutMillis) { ((try? onAllNodes(matcher).fetchSemanticsNodes().count) ?? 0) == 0 }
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
    func allNodes(unmerged: Bool) -> [TestSemanticsNode] {
        guard let v = view else { return [] }
        let root = TestSemanticsNode(node: SemanticsNode(config: SemanticsPropertyReceiver(), bounds: v.bounds, layoutNode: v.rootNode),
                                     parent: nil, isRoot: true)
        var top = unmerged ? Self.unmergedNodes(v.rootNode) : v.rootNode.semanticsNodes()
        // Popups and Dialogs are separate roots (their own windows in Compose); finders search them too.
        for o in v.overlayNodes { top += unmerged ? Self.unmergedNodes(o) : o.semanticsNodes() }
        var out = [root]
        func add(_ n: SemanticsNode, _ parent: TestSemanticsNode) {
            let t = TestSemanticsNode(node: n, parent: parent, isRoot: false)
            parent.children.append(t)
            out.append(t)
            n.children.forEach { add($0, t) }
        }
        top.forEach { add($0, root) }
        lastTree = out
        return out
    }

    /// Compose's unmerged tree: every node that declares semantics, nothing merged into its parent.
    static func unmergedNodes(_ n: LayoutNode) -> [SemanticsNode] {
        if n.frame.isEmpty, n.children.isEmpty { return [] }
        guard let own = n.ownSemantics() else { return n.drawOrder.flatMap(unmergedNodes) }
        let node = SemanticsNode(config: own, bounds: n.semanticsRect(own), layoutNode: n)
        if !own.isClearingSemantics { node.children = n.drawOrder.flatMap(unmergedNodes) }
        return [node]
    }

    func viewBounds() -> CGRect { view?.bounds ?? .zero }
}

/// Compose's runComposeUiTest.
public func runComposeUiTest(size: CGSize = CGSize(width: 390, height: 844), _ block: (ComposeUiTest) throws -> Void) throws {
    let t = ComposeUiTest(size: size)
    // Like Compose's test rule: the content is disposed when the test ends (effects' onDispose run), so
    // nothing a test composed outlives it.
    defer {
        t.releaseAllTouches()
        t.forgetTree()
        t.view?.disposeComposition()
        // Reset the pointer executor so a stale draining flag or queued unwind jobs from this test
        // can't leave the next test's pointerInput handlers with empty claims (order-dependent flake).
        PointerInputExecutor.shared.resetForTests()
        PointerInputExecutor.shared.drain()
        PointerTimeoutClock.setVirtual(nil)
    }
    try block(t)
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
    init(node: SemanticsNode, parent: TestSemanticsNode?, isRoot: Bool) { self.node = node; self.parent = parent; self.isRoot = isRoot }

    public var config: SemanticsPropertyReceiver { node.config }
    /// Live bounds in the ComposeView (follows placement-only moves such as scrolling).
    /// What can be seen of it: moved by the layers above it and cut to the containers around it. Zero when it is all cut away.
    public var boundsInRoot: CGRect { bounds(clipped: true) }
    /// The same without the cut: also where something is that has been scrolled away.
    public var unclippedBoundsInRoot: CGRect { bounds(clipped: false) }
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

    public static func && (a: SemanticsMatcher, b: SemanticsMatcher) -> SemanticsMatcher { .init("(\(a)) && (\(b))") { a.matches($0) && b.matches($0) } }
    public static func || (a: SemanticsMatcher, b: SemanticsMatcher) -> SemanticsMatcher { .init("(\(a)) || (\(b))") { a.matches($0) || b.matches($0) } }
    public static prefix func ! (a: SemanticsMatcher) -> SemanticsMatcher { .init("NOT (\(a))") { !a.matches($0) } }
    public func and(_ o: SemanticsMatcher) -> SemanticsMatcher { self && o }
    public func or(_ o: SemanticsMatcher) -> SemanticsMatcher { self || o }

    static func strMatch(_ s: String, _ q: String, _ substring: Bool, _ ignoreCase: Bool) -> Bool {
        if substring { return q.isEmpty || s.range(of: q, options: ignoreCase ? .caseInsensitive : .literal) != nil }
        return ignoreCase ? s.compare(q, options: .caseInsensitive) == .orderedSame : s == q
    }

    public static func isRoot() -> SemanticsMatcher { .init("isRoot") { $0.isRoot } }
    public static func hasText(_ text: String, substring: Bool = false, ignoreCase: Bool = false) -> SemanticsMatcher {
        .init("Text + EditableText \(substring ? "contains" : "=") '\(text)'") { n in
            (n.config.text + [n.config.editableText].compactMap { $0 }).contains { strMatch($0, text, substring, ignoreCase) }
        }
    }
    public static func hasTextExactly(_ texts: String..., includeEditableText: Bool = true) -> SemanticsMatcher {
        .init("Text = \(texts)") { n in
            Set((includeEditableText ? [n.config.editableText].compactMap { $0 } : []) + n.config.text) == Set(texts)
        }
    }
    public static func hasTestTag(_ tag: String) -> SemanticsMatcher { .init("TestTag = '\(tag)'") { $0.config.testTag == tag } }
    public static func hasContentDescription(_ label: String, substring: Bool = false, ignoreCase: Bool = false) -> SemanticsMatcher {
        .init("ContentDescription \(substring ? "contains" : "=") '\(label)'") { n in
            guard let d = n.config.contentDescription else { return false }
            return d.components(separatedBy: ", ").contains { strMatch($0, label, substring, ignoreCase) } || strMatch(d, label, substring, ignoreCase)
        }
    }
    public static func hasStateDescription(_ s: String) -> SemanticsMatcher { .init("StateDescription = '\(s)'") { $0.config.stateDescription == s } }
    public static func hasClickAction() -> SemanticsMatcher { .init("OnClick is defined") { $0.config.onClick != nil } }
    public static func hasProgressBarRangeInfo(_ info: ProgressBarRangeInfo) -> SemanticsMatcher {
        .init("ProgressBarRangeInfo = \(info)") { $0.config.progressBarRangeInfo == info }
    }
    public static func hasContentDescriptionExactly(_ values: String...) -> SemanticsMatcher {
        .init("ContentDescription = \(values)") { ($0.config.contentDescription ?? "") == values.joined(separator: ", ") }
    }
    public static func hasNoScrollAction() -> SemanticsMatcher { .init("ScrollBy is not defined") { $0.config.scrollBy == nil } }
    public static func hasPerformImeAction() -> SemanticsMatcher { .init("OnImeAction is defined") { $0.config.onImeAction != nil } }
    public static func hasInsertTextAtCursorAction() -> SemanticsMatcher { .init("InsertTextAtCursor is defined") { $0.config.insertTextAtCursor != nil } }
    public static func hasRequestFocusAction() -> SemanticsMatcher { .init("RequestFocus is defined") { $0.config.requestFocus != nil } }
    /// Compose's: a list by index, or anything that scrolls.
    public static func hasScrollToNodeAction() -> SemanticsMatcher {
        .init("ScrollToIndex, or ScrollBy, is defined") { $0.config.scrollToIndex != nil || $0.config.scrollBy != nil }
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
}

// Compose's top-level matcher functions.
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

    func candidates() throws -> [TestSemanticsNode] {
        try test.waitForIdle()
        return try selector.select(test.allNodes(unmerged: selector.unmerged))
    }

    /// The single matching node; throws when there are none or several.
    @discardableResult
    public func fetchSemanticsNode(_ errorMessage: String? = nil) throws -> TestSemanticsNode {
        let found = try candidates()
        if found.count == 1 { return found[0] }
        let prefix = errorMessage.map { "\($0)\n" } ?? ""
        if found.isEmpty {
            throw ComposeTestAssertionError("\(prefix)Failed: no node found for (\(selector.description)).\n" + test.treeDump(unmerged: selector.unmerged))
        }
        throw ComposeTestAssertionError("\(prefix)Expected exactly '1' node but found '\(found.count)' nodes that satisfy (\(selector.description)):\n"
            + found.map { describe($0) }.joined(separator: "\n"))
    }

    // Existence
    @discardableResult public func assertExists(_ message: String? = nil) throws -> Self { try fetchSemanticsNode(message); return self }
    public func assertDoesNotExist() throws {
        let found = try candidates()
        if !found.isEmpty {
            throw ComposeTestAssertionError("Failed: expected no node for (\(selector.description)) but found \(found.count):\n"
                + found.map { describe($0) }.joined(separator: "\n"))
        }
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
        if found.count == 1, let r = visibleRect(found[0]), !r.isEmpty {
            throw ComposeTestAssertionError("Failed: (\(selector.description)) is displayed at \(r)")
        }
        return self
    }

    func visibleRect(_ n: TestSemanticsNode) -> CGRect? {
        guard n.node.layoutNode != nil else { return nil }
        if n.config.isHiddenFromAccessibility { return nil }
        let r = n.boundsInRoot.intersection(test.viewBounds())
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
        let n = try fetchSemanticsNode()
        let actual = n.config.contentDescription ?? ""
        if actual != values.joined(separator: ", ") { throw ComposeTestAssertionError("Failed to assert content description: expected \(values), actual \(actual)") }
        return self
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
    public func getBoundsInRoot() throws -> CGRect { try fetchSemanticsNode().boundsInRoot }
    public func getUnclippedBoundsInRoot() throws -> CGRect { try fetchSemanticsNode().unclippedBoundsInRoot }
    private func check(_ name: String, _ actual: CGFloat, _ expected: CGFloat, tolerance: CGFloat = 0.5, atLeast: Bool = false) throws {
        let ok = atLeast ? actual + tolerance >= expected : abs(actual - expected) <= tolerance
        if !ok { throw ComposeTestAssertionError("Actual \(name) is \(actual), expected \(atLeast ? "at least " : "")\(expected) (tolerance \(tolerance))") }
    }
    // Of the whole node, also where it is cut off (Compose's withUnclippedBoundsInRoot).
    @discardableResult public func assertWidthIsEqualTo(_ w: CGFloat, tolerance: CGFloat = 0.5) throws -> Self { try check("width", getUnclippedBoundsInRoot().width, w, tolerance: tolerance); return self }
    @discardableResult public func assertHeightIsEqualTo(_ h: CGFloat, tolerance: CGFloat = 0.5) throws -> Self { try check("height", getUnclippedBoundsInRoot().height, h, tolerance: tolerance); return self }
    @discardableResult public func assertWidthIsAtLeast(_ w: CGFloat) throws -> Self { try check("width", getUnclippedBoundsInRoot().width, w, atLeast: true); return self }
    @discardableResult public func assertHeightIsAtLeast(_ h: CGFloat) throws -> Self { try check("height", getUnclippedBoundsInRoot().height, h, atLeast: true); return self }
    /// Where a finger may be: at least the smallest touch target for something that takes touches.
    private func touchSize() throws -> CGSize {
        let n = try fetchSemanticsNode(), b = n.boundsInRoot, least = ViewConfiguration().minimumTouchTargetSize
        guard n.config.onClick != nil || n.config.onLongClick != nil || n.config.toggleableState != nil || n.config.selected != nil else { return b.size }
        return CGSize(width: max(b.width, least.width), height: max(b.height, least.height))
    }
    @discardableResult public func assertTouchWidthIsEqualTo(_ w: CGFloat) throws -> Self { try check("touch width", touchSize().width, w); return self }
    @discardableResult public func assertTouchHeightIsEqualTo(_ h: CGFloat) throws -> Self { try check("touch height", touchSize().height, h); return self }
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
    public func onAncestors() -> SemanticsNodeInteractionCollection {
        SemanticsNodeInteractionCollection(test: test, selector: selector.one("ancestors") { $0.ancestors })
    }

    // Actions
    /// Compose's performClick: a touch click at the node's centre.
    @discardableResult public func performClick() throws -> Self { try performTouchInput { $0.click() } }
    @discardableResult public func performSemanticsAction(_ name: String = "OnClick", _ get: (SemanticsPropertyReceiver) -> AccessibilityAction<() -> Bool>? = { $0.onClick }) throws -> Self {
        let n = try fetchSemanticsNode()
        guard let a = get(n.config) else { throw ComposeTestAssertionError("Failed to perform \(name): not defined on\n" + describe(n)) }
        _ = a.action()
        return self
    }
    /// Compose's performTouchInput: gestures in the node's local coordinates (points), on virtual time.
    @discardableResult public func performTouchInput(_ block: (TouchInjectionScope) throws -> Void) throws -> Self {
        let n = try fetchSemanticsNode("Failed to inject touch input")
        guard let v = test.view else { return self }
        let scope = TouchInjectionScope(test: test, view: v, bounds: n.boundsInRoot)
        try block(scope)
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
        _ = a.action(index)
        return self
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
        _ = toIndex.action(0)
        /// What is in the list and where: the same after a step, the list is at its end.
        func places(_ n: TestSemanticsNode) -> [String] { n.descendants.map { "\($0.unclippedBoundsInRoot) \($0.config.text) \($0.config.testTag ?? "")" } }
        var before: [String]?
        while true {
            if try find() != nil { return self }
            let n = try fetchSemanticsNode(), size = n.unclippedBoundsInRoot.size, now = places(n)
            guard now != before, let s = n.config.scrollBy else { throw missing(n) }
            before = now
            _ = s.action(size.width, size.height)       // it takes the one along its axis
        }
    }

    /// Compose's getNodeAndFocus.
    private func focused(_ failure: String, editable: Bool = true) throws -> TestSemanticsNode {
        let n = try fetchSemanticsNode(failure)
        func need(_ m: SemanticsMatcher) throws { if !m.matches(n) { throw ComposeTestAssertionError("\(failure)\nFailed to assert the following: (\(m.description))\n" + describe(n)) } }
        try need(.isEnabled()); try need(.hasRequestFocusAction())
        if editable { try need(.hasSetTextAction()); try need(.hasInsertTextAtCursorAction()) }
        if n.config.focused != true { _ = n.config.requestFocus?.action(); return try fetchSemanticsNode(failure) }
        return n
    }
    /// Types `text` where the caret is, or over what is selected.
    @discardableResult public func performTextInput(_ text: String) throws -> Self {
        _ = try focused("Failed to perform text input.").config.insertTextAtCursor?.action(text)
        return self
    }
    @discardableResult public func performTextReplacement(_ text: String) throws -> Self {
        _ = try focused("Failed to perform text input.").config.setText?.action(text)
        return self
    }
    @discardableResult public func performTextClearance() throws -> Self { try performTextReplacement("") }
    @discardableResult public func performTextInputSelection(_ start: Int, _ end: Int, relativeToOriginalText: Bool = true) throws -> Self {
        let n = try focused("Failed to perform text input selection.", editable: false)
        guard let a = n.config.setSelection else { throw ComposeTestAssertionError("Failed: SetSelection not defined on\n" + describe(n)) }
        _ = a.action(min(start, end), max(start, end), relativeToOriginalText)
        return self
    }
    /// The keyboard's action button.
    @discardableResult public func performImeAction() throws -> Self {
        let n = try focused("Failed to perform IME action.", editable: false)
        guard let a = n.config.onImeAction else { throw ComposeTestAssertionError("Failed to perform IME action: OnImeAction not defined on\n" + describe(n)) }
        if !a.action() { throw ComposeTestAssertionError("Failed to perform IME action, handler returned false.\n" + describe(n)) }
        return self
    }
    @discardableResult public func requestFocus() throws -> Self {
        let n = try fetchSemanticsNode()
        guard let a = n.config.requestFocus else { throw ComposeTestAssertionError("Failed: RequestFocus not defined on\n" + describe(n)) }
        _ = a.action()
        return self
    }
    @discardableResult public func performCustomAccessibilityActionWithLabel(_ label: String) throws -> Self {
        let n = try fetchSemanticsNode()
        guard let a = n.config.customActions.first(where: { $0.label == label }) else {
            throw ComposeTestAssertionError("Failed: no custom action '\(label)' on\n" + describe(n))
        }
        _ = a.action()
        return self
    }

    // Capture and debug
    /// Compose's captureToImage: the node's pixels as rendered by Metal (display scale).
    public func captureToImage() throws -> UIImage {
        let n = try fetchSemanticsNode("Failed: captureToImage")
        guard let v = test.view, let img = v.captureImage(rect: n.boundsInRoot) else { throw ComposeTestAssertionError("Failed to capture") }
        return UIImage(cgImage: img, scale: v.contentScaleFactor, orientation: .up)
    }
    public func printToString(maxDepth: Int = .max) throws -> String {
        let n = try fetchSemanticsNode()
        var out = ""
        func walk(_ x: TestSemanticsNode, _ d: Int) {
            guard d <= maxDepth else { return }
            out += String(repeating: "  ", count: d) + describe(x) + "\n"
            x.children.forEach { walk($0, d + 1) }
        }
        walk(n, 0)
        return out
    }
    @discardableResult public func printToLog(_ tag: String, maxDepth: Int = .max) throws -> Self {
        print("\(tag): \(try printToString(maxDepth: maxDepth))")
        return self
    }
}

/// Compose's SemanticsNodeInteractionCollection.
public final class SemanticsNodeInteractionCollection {
    let test: ComposeUiTest
    let selector: NodeSelector
    init(test: ComposeUiTest, selector: NodeSelector) { self.test = test; self.selector = selector }

    public func fetchSemanticsNodes() throws -> [TestSemanticsNode] {
        try test.waitForIdle()
        return try selector.select(test.allNodes(unmerged: selector.unmerged))
    }
    @discardableResult public func assertCountEquals(_ n: Int) throws -> Self {
        let c = try fetchSemanticsNodes().count
        if c != n { throw ComposeTestAssertionError("Failed to assert count of nodes: expected \(n), found \(c) for (\(selector.description))") }
        return self
    }
    @discardableResult public func assertAll(_ m: SemanticsMatcher) throws -> Self {
        let bad = try fetchSemanticsNodes().filter { !m.matches($0) }
        if !bad.isEmpty { throw ComposeTestAssertionError("Failed to assertAll(\(m.description)): \(bad.count) don't match:\n" + bad.map { describe($0) }.joined(separator: "\n")) }
        return self
    }
    @discardableResult public func assertAny(_ m: SemanticsMatcher) throws -> Self {
        if !(try fetchSemanticsNodes().contains(where: m.matches)) { throw ComposeTestAssertionError("Failed to assertAny(\(m.description))") }
        return self
    }
    public subscript(_ i: Int) -> SemanticsNodeInteraction {
        SemanticsNodeInteraction(test: test, selector: selector.then("[\(i)]") { i < $0.count ? [$0[i]] : [] })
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

func describe(_ n: TestSemanticsNode) -> String {
    let c = n.config
    var parts = ["Node #\(UInt(bitPattern: ObjectIdentifier(n.node).hashValue) % 10_000) at \(n.boundsInRoot.integral)"]
    if n.isRoot { parts.append("Root") }
    if let t = c.testTag { parts.append("TestTag = '\(t)'") }
    if !c.text.isEmpty { parts.append("Text = \(c.text)") }
    if let e = c.editableText { parts.append("EditableText = '\(e)'") }
    if let d = c.contentDescription { parts.append("ContentDescription = '\(d)'") }
    if let s = c.stateDescription { parts.append("StateDescription = '\(s)'") }
    if let r = c.role { parts.append("Role = \(r)") }
    if let s = c.selected { parts.append("Selected = \(s)") }
    if let t = c.toggleableState { parts.append("ToggleableState = \(t)") }
    if let f = c.focused { parts.append("Focused = \(f)") }
    if c.isHeading { parts.append("Heading") }
    if c.isDisabled { parts.append("Disabled") }
    var actions: [String] = []
    if c.onClick != nil { actions.append("OnClick") }
    if c.onLongClick != nil { actions.append("OnLongClick") }
    if c.scrollBy != nil { actions.append("ScrollBy") }
    if c.scrollToIndex != nil { actions.append("ScrollToIndex") }
    if c.setText != nil { actions.append("SetText") }
    if c.requestFocus != nil { actions.append("RequestFocus") }
    if !actions.isEmpty { parts.append("Actions = \(actions)") }
    if c.isMergingSemanticsOfDescendants { parts.append("MergeDescendants = true") }
    return parts.joined(separator: "\n  ")
}

extension ComposeUiTest {
    func treeDump(unmerged: Bool) -> String {
        guard let root = allNodes(unmerged: unmerged).first else { return "(no content)" }
        var out = "Semantics tree:\n"
        func walk(_ x: TestSemanticsNode, _ d: Int) {
            out += describe(x).split(separator: "\n").map { String(repeating: "  ", count: d) + $0 }.joined(separator: "\n") + "\n"
            x.children.forEach { walk($0, d + 1) }
        }
        walk(root, 0)
        return out
    }
}
#endif
