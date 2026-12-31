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

// androidx.compose.foundation.relocation: BringIntoViewRequester, over verticalScroll/horizontalScroll
// and the lazy lists and grids. The visible area of a scroll container ends at the keyboard.

/// Compose's `BringIntoViewRequester`: `Modifier.bringIntoViewRequester(r)`, then `await r.bringIntoView()`.
public final class BringIntoViewRequester {
    private var nodes: [Weak<BringIntoViewRequesterNode>] = []
    public init() {}

    func attach(_ n: BringIntoViewRequesterNode) { nodes.removeAll { $0.value == nil || $0.value === n }; nodes.append(Weak(n)) }
    func detach(_ n: BringIntoViewRequesterNode) { nodes.removeAll { $0.value == nil || $0.value === n } }

    /// Scrolls every scrollable ancestor so that `rect` (the element's own coordinates; nil = its whole bounds) is visible.
    @MainActor
    public func bringIntoView(_ rect: CGRect? = nil) async {
        for n in nodes.compactMap(\.value) { await n.show(rect) }
    }

    /// The first attached element's bounds in root coordinates, from the last layout.
    package var frame: CGRect? { nodes.lazy.compactMap(\.value).compactMap { $0.element?.frame }.first }

    /// Whether `rect` (element coordinates) is outside the visible area of some scroll container.
    @MainActor
    func needsScroll(_ rect: CGRect) -> Bool {
        nodes.compactMap(\.value).contains { n in n.steps(rect).contains { abs($0.delta) > 0.5 } }
    }

    /// Suspends until the pending composition and layout have run.
    @MainActor
    func awaitLayout() async { _ = await nodes.lazy.compactMap(\.value).first?.clock?.awaitFrame() }
}

struct BringIntoViewRequesterElement: ModifierNodeElement {
    let requester: BringIntoViewRequester
    static func == (a: Self, b: Self) -> Bool { a.requester === b.requester }
    func create() -> BringIntoViewRequesterNode { BringIntoViewRequesterNode(requester) }
    func update(_ node: BringIntoViewRequesterNode) {
        if node.requester !== requester { node.requester.detach(node); node.requester = requester; requester.attach(node) }
    }
}

final class BringIntoViewRequesterNode: ModifierNode {
    var requester: BringIntoViewRequester
    /// The modifier it scrolls to, when that isn't itself.
    weak var around: ModifierNode?
    /// The part of a vertical container's height that stays free above and below.
    let margin: CGFloat
    init(_ r: BringIntoViewRequester, margin: CGFloat = 0) { requester = r; self.margin = margin }
    private var target: ModifierNode { around ?? self }
    override func onAttach() { requester.attach(self) }
    override func onDetach() { requester.detach(self) }

    /// This modifier's position in its node's chain and its bounds there, in root coordinates.
    var element: (index: Int, frame: CGRect)? {
        let me = target
        guard let node = me.owner,
              let k = node.slots.firstIndex(where: { $0?.custom?.flattened.contains { $0 === me } == true }) else { return nil }
        return (k, node.elementRect(k))
    }

    var clock: FrameClock? { (target.owner?.rootOwner as? ComposeView)?.recomposer.frameClock }
    private var insets: WindowInsetsHolder? { (target.owner?.rootOwner as? ComposeView)?.keyboardInsets }

    private var keyboardMoving: Bool {
        guard let h = insets else { return false }
        #if os(Android) || os(Linux)
        return h.keyboardMoves
        #else
        return abs(CGFloat(h.imeAnimation.value) - h.imeTarget.untrackedValue) > 0.5
        #endif
    }

    /// The scrolls that would make `rect` visible, innermost first. A node that does it itself ends the way up: `other` gets it.
    @MainActor
    func steps(_ rect: CGRect?, other: ((BringIntoViewModifierNode) -> Void)? = nil) -> [BringIntoViewStep] {
        guard let node = self.target.owner, let view = node.rootOwner as? ComposeView, let element else { return [] }
        var target = rect.map { $0.offsetBy(dx: element.frame.minX, dy: element.frame.minY) } ?? element.frame
        let keyboardTop = view.bounds.height - view.keyboardInsets.keyboardTarget
        let moving = keyboardMoving
        var out: [BringIntoViewStep] = []

        var x: LayoutNode? = node
        func add(_ state: Scrollable, _ live: @escaping (CGRect) -> CGRect, vertical: Bool, spec: BringIntoViewSpec? = nil, keyboard: Bool = true) {
            let asked = target
            let viewport = live(asked)
            var length = vertical ? viewport.height : viewport.width
            // Only what the keyboard still covers: a container shrunk by imePadding() has no overlap left.
            if keyboard, vertical, keyboardTop - viewport.minY > 0 { length = min(length, keyboardTop - viewport.minY) }
            let offset = vertical ? target.minY - viewport.minY : target.minX - viewport.minX, size = vertical ? target.height : target.width
            let free = vertical ? max(0, min(margin * length, (length - size) / 2)) : 0
            let spec = spec ?? LocalBringIntoViewSpec.value(in: (x ?? node).compositionLocals)
            let distance = spec.calculateScrollDistance(offset: offset - free, size: size + 2 * free, containerSize: length)
            var step = BringIntoViewStep(state: state, delta: distance, vertical: vertical, spec: spec) { [weak view] in
                var v = live(asked)
                let top = view.map { $0.bounds.height - $0.keyboardInsets.keyboardTarget } ?? .infinity
                if keyboard, vertical, top - v.minY > 0 { v.size.height = min(v.height, top - v.minY) }
                return v
            }
            #if os(tvOS)
            // With a remote only the focus scrolls: what listens around the container (the tab bar) hears of it here.
            if vertical, let at = x {
                step.scrolled = { [weak at, weak state] d in
                    guard let at, let state else { return }
                    let back = state.canScrollBackward ? 0 : CGFloat(1e6)         // at its start: whatever went away is back
                    for case .connection(let c) in ScrollChainEntry.ancestors(of: at, below: nil) { _ = c.onPostScroll(consumed: CGPoint(x: 0, y: back - d), available: .zero, source: .userInput) }
                }
            }
            #endif
            out.append(step)
            // Ancestors aim at where the rect will be. While the keyboard moves, the container may still shrink.
            let moved = moving ? distance : step.reachable
            target = target.offsetBy(dx: vertical ? 0 : -moved, dy: vertical ? -moved : 0)
        }

        while let n = x {
            // The element's own node: only containers outside it in the chain, and not its own lazy content.
            let own = n === node
            if !own, case .lazyColumn = n.kind, let host = n.lazyHost, let state = host.state, host.isPager {
                // A pager moves by whole pages, measured against its own size (Compose's PagerBringIntoViewSpec).
                if let pager = state.pager {
                    add(state.onScreen, { [weak n] _ in n?.contentRect ?? .zero }, vertical: host.vertical,
                        spec: pager.bringIntoViewSpec(at: n), keyboard: false)
                }
            } else if !own, case .lazyColumn = n.kind, let host = n.lazyHost, let state = host.state {
                add(state.onScreen, { [weak n, weak host] target in
                    guard let n, let host else { return .zero }
                    var viewport = n.contentRect
                    // What a pinned header covers doesn't count (LazyLayoutBringIntoViewSpec).
                    if host.vertical, host.stickingSize > 0, target.minY - viewport.minY < viewport.height {
                        viewport.size.height = max(0, viewport.height - host.stickingSize)
                        if host.state?.reverseLayout == false { viewport.origin.y += host.stickingSize }
                    }
                    return viewport
                }, vertical: host.vertical)
            }
            let elements = n.modifier.elements
            for k in (0..<(own ? element.index : elements.count)).reversed() {
                let rect: (CGRect) -> CGRect = { [weak n] _ in n?.elementRect(k) ?? .zero }
                if case let .scroll(state, vertical) = elements[k] { add(state.onScreen, rect, vertical: vertical); continue }
                guard case .node = elements[k] else { continue }
                for m in (n.slots[k]?.custom?.flattened ?? []).reversed() {
                    if let s = m as? ScrollableModifierNode, s.enabled { add(s.target, rect, vertical: s.vertical, spec: s.bringIntoViewSpec) }
                    else if let b = m as? BringIntoViewModifierNode { other?(b); return out }
                }
            }
            #if os(Android) || os(Linux)
            x = n.isOverlay ? nil : n.parent        // a popup or dialog is a window of its own
            #else
            x = n.parent
            #endif
        }
        return out
    }

    /// Android and Linux: every container keeps what it is asked for in view with its own ContentInViewNode, aimed again each frame.
    @MainActor
    private func aim(_ steps: [BringIntoViewStep], _ rect: CGRect?) -> [Task<Void, Never>] {
        var bounds: () -> CGRect? = { [weak self] in
            guard let frame = self?.element?.frame else { return nil }
            return rect.map { $0.offsetBy(dx: frame.minX, dy: frame.minY) } ?? frame
        }
        let clock = self.clock, margin = self.margin
        return steps.map { step in
            let inner = bounds
            let node = ContentInViewScrolls.node(for: step)
            let local: () -> CGRect? = {
                guard let r = inner() else { return nil }
                let v = step.viewport()
                let out = r.offsetBy(dx: -v.minX, dy: -v.minY)
                guard step.vertical else { return out }
                let free = max(0, min(margin * v.height, (v.height - out.height) / 2))
                return out.insetBy(dx: 0, dy: -free)
            }
            // What the container around this one is asked for: where this will be.
            bounds = {
                guard let r = inner(), let asked = local() else { return nil }
                let offset = node.relocationOffset(asked)
                return r.offsetBy(dx: -offset.x, dy: -offset.y)
            }
            return Task { @MainActor in await ContentInViewScrolls.bringChildIntoView(local, in: node, step, clock) }
        }
    }

    #if os(Android)
    /// What scrolls around the ComposeView hears of it too (AndroidComposeView's bringIntoView: requestRectangleOnScreen).
    private func askParentViews(_ rect: CGRect?) {
        guard let view = target.owner?.rootOwner as? ComposeView, let frame = element?.frame else { return }
        let r = rect.map { $0.offsetBy(dx: frame.minX, dy: frame.minY) } ?? frame
        view.ime(.requestRectangle, Int(r.minX * view.scale), Int(r.minY * view.scale), Int(r.maxX * view.scale), Int(r.maxY * view.scale))
    }
    #endif

    /// Runs the scrolls together. While the keyboard moves they follow it, then one more pass corrects.
    @MainActor
    func show(_ rect: CGRect?) async {
        for _ in 0..<2 {
            _ = await clock?.awaitFrame()                    // pending composition and layout first
            if Task.isCancelled { return }
            #if os(Android) || os(Linux)
            // While the keyboard moves, a container that shrinks for it keeps the focused element in view by itself
            // (ContentInViewNode.onRemeasured). What is still covered when it has stopped is brought up then.
            var frames = 0
            while keyboardMoving, frames < 120, let clock {
                _ = await clock.awaitFrame()
                if Task.isCancelled { return }
                frames += 1
            }
            #endif
            let moving = keyboardMoving
            let clock = self.clock
            var other: Task<Void, Never>?
            let steps = steps(rect) { [target] b in
                guard let at = self.element, let node = target.owner else { return }
                let child = node.chainCoordinates(at.index)
                other = Task { @MainActor in await b.bringIntoView(child) { rect ?? CGRect(origin: .zero, size: child.size) } }
            }
            #if os(Android) || os(Linux)
            var tasks = aim(steps, rect)
            #else
            let follow: (BringIntoViewStep) -> Task<Void, Never> = { step in
                BringIntoViewScrolls.start(step.state) {
                    step.state.stopFling()
                    let follow = FollowingScroll(step.state, scrolled: step.scrolled) { [weak self] in self?.keyboardMoving == true }
                    await animateScroll(follow, by: step.delta, clock: clock)
                    // Room that imePadding() opens after the spring has settled. Bounded, in case the keyboard stalls.
                    var frames = 0
                    while !Task.isCancelled, follow.moving(), frames < 120, let clock {
                        _ = await clock.awaitFrame()
                        if !Task.isCancelled { follow.scrollBy(0) }
                        frames += 1
                    }
                }
            }
            var tasks = steps.map(follow)
            #endif
            if let other { tasks.append(other) }
            await withTaskCancellationHandler { [tasks] in
                for t in tasks { await t.value }
            } onCancel: { [tasks] in
                tasks.forEach { $0.cancel() }
            }
            #if os(Android)
            if !tasks.contains(where: \.isCancelled) { askParentViews(rect) }
            #endif
            // A cancelled scroll means a newer request or a finger took over: leave it alone.
            guard moving, !tasks.contains(where: \.isCancelled) else { return }
        }
    }
}

struct BringIntoViewStep {
    let state: Scrollable
    let delta: CGFloat
    let vertical: Bool
    let spec: BringIntoViewSpec
    /// What is visible of the container now, in root coordinates.
    let viewport: () -> CGRect
    var scrolled: ((CGFloat) -> Void)?
    /// How much of `delta` the container can scroll now.
    var reachable: CGFloat {
        if let s = ((state as? MirroredScrollable)?.base ?? state) as? ScrollState {
            let value = s.valueState.untrackedValue, sign: CGFloat = state is MirroredScrollable ? -1 : 1
            return (min(max(0, value + sign * delta), s.maxValue) - value) * sign
        }
        return (delta > 0 ? state.canScrollForward : state.canScrollBackward) ? delta : 0
    }
}

/// The running bring-into-view scroll of each container: a newer request or a finger cancels it.
@MainActor
enum BringIntoViewScrolls {
    private static var running: [ObjectIdentifier: Task<Void, Never>] = [:]

    static func start(_ state: Scrollable, _ block: @escaping @MainActor () async -> Void) -> Task<Void, Never> {
        let key = state.scrollKey
        running[key]?.cancel()
        let task = Task { @MainActor in
            await block()
            if !Task.isCancelled { running[key] = nil }
        }
        running[key] = task
        return task
    }

    static func cancel(_ state: Scrollable) { running.removeValue(forKey: state.scrollKey)?.cancel() }
}

/// The ContentInViewNode of each container that is bringing something into view.
@MainActor
enum ContentInViewScrolls {
    private static var nodes: [ObjectIdentifier: (node: ContentInViewNode, task: Task<Void, Never>?)] = [:]

    #if os(Android) || os(Linux)
    /// A scroll container got smaller: the focused element inside it stays in view if it was.
    static func viewportShrank(_ state: Scrollable, at node: LayoutNode, vertical: Bool, reverse: Bool, from previous: CGSize, to size: CGSize,
                               viewport: @escaping () -> CGRect) {
        guard let view = node.rootOwner as? ComposeView, let focused = view.focusOwner.focused, var n = focused.owner else { return }
        while n !== node { guard let p = n.parent, !n.isOverlay else { return }; n = p }
        let step = BringIntoViewStep(state: state, delta: 0, vertical: vertical,
                                     spec: LocalBringIntoViewSpec.value(in: node.compositionLocals), viewport: viewport)
        let content = self.node(for: step), clock = view.recomposer.frameClock
        content.onRemeasured(previous, size, reverse: reverse, focused: { [weak focused] in
            guard let focused, focused.isAttached else { return nil }
            let v = viewport()
            return focused.focusRect.offsetBy(dx: -v.minX, dy: -v.minY)
        }, launch: { scroll(content, state, clock) })
        if !content.isAnimationRunning, nodes[state.scrollKey]?.node === content { nodes[state.scrollKey] = nil }
    }
    #endif

    static func node(for step: BringIntoViewStep) -> ContentInViewNode {
        let key = step.state.scrollKey
        if let entry = nodes[key], entry.task?.isCancelled != true { return entry.node }
        let viewport = step.viewport
        let node = ContentInViewNode(vertical: step.vertical, spec: step.spec) { viewport().size }
        nodes[key] = (node, nil)
        return node
    }

    private static func scroll(_ node: ContentInViewNode, _ state: Scrollable, _ clock: FrameClock?) {
        let key = state.scrollKey
        let task = BringIntoViewScrolls.start(state) {
            defer { if nodes[key]?.node === node { nodes[key] = nil } }
            state.stopFling()
            let mutex = (state as? TakesTurns)?.scrollMutex ?? MutatorMutex()
            guard let clock, let turn = mutex.take(.default) else { return node.giveUp() }
            codeScrolls.insert(ObjectIdentifier(state))
            state.setScrollInProgress(true)
            defer { codeScrolls.remove(ObjectIdentifier(state)); state.setScrollInProgress(false); mutex.end(turn) }
            await node.animate({ await clock.awaitFrame() }, scroll: { state.dispatchRawDelta($0) }, isOver: { turn.isOver })
        }
        if nodes[key]?.node === node { nodes[key] = (node, task) }
    }

    static func bringChildIntoView(_ localRect: @escaping () -> CGRect?, in node: ContentInViewNode, _ step: BringIntoViewStep, _ clock: FrameClock?) async {
        let state = step.state, key = state.scrollKey
        await node.bringChildIntoView(localRect) { scroll(node, state, clock) }
        if !node.isAnimationRunning, nodes[key]?.node === node { nodes[key] = nil }
    }
}

/// Drives a scrollable in screen direction. While the keyboard moves, distance the container has no room
/// for yet is kept and applied as `imePadding()` shrinks it.
private final class FollowingScroll: TakesTurns {
    private let base: Scrollable
    private let own = MutatorMutex()
    var scrollMutex: MutatorMutex { (base as? TakesTurns)?.scrollMutex ?? own }
    let moving: () -> Bool
    private var pending: CGFloat = 0

    private let scrolled: ((CGFloat) -> Void)?

    init(_ base: Scrollable, scrolled: ((CGFloat) -> Void)? = nil, moving: @escaping () -> Bool) { self.base = base; self.scrolled = scrolled; self.moving = moving }

    func scrollBy(_ delta: CGFloat) {
        pending += delta
        let moved = base.dispatchRawDelta(pending)
        pending -= moved
        if moved != 0 { scrolled?(moved) }
    }
    var canScrollForward: Bool { moving() || base.canScrollForward }
    var canScrollBackward: Bool { moving() || base.canScrollBackward }
    func fling(velocity: CGFloat) {}
    func stopFling() {}
    func setScrollInProgress(_ active: Bool) { base.setScrollInProgress(active) }
}

public extension Modifier {
    /// Compose's `Modifier.bringIntoViewRequester(requester)`.
    __consuming func bringIntoViewRequester(_ requester: BringIntoViewRequester) -> Modifier {
        then(BringIntoViewRequesterElement(requester: requester))
    }
}
#endif
