/*
 * Copyright 2024 The Android Open Source Project
 *
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *      http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 */
// Modified for SwiftMultiplatform: ported to Swift from compose.ui 1.13.1 (OnLayoutRectChangedModifier, OnVisibilityChangedModifier, LayoutBoundsHolder,
// spatial/RelativeLayoutBounds, spatial/ThrottledCallbacks). Points instead of pixels, and a list of those who ask instead of Android's RectList.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// Where the root is, for `RelativeLayoutBounds` (Compose's RectManager.updateOffsets).
struct RectWindow: Equatable {
    var inWindow = CGPoint.zero, onScreen = CGPoint.zero
    /// nil: the root's size stands for it.
    var size: CGSize?
    /// The linear part of the view-to-window matrix.
    var transform = CGAffineTransform.identity
}

/// Where an element is, in the root, the window and on the screen, and how much of it shows. From `onLayoutRectChanged`.
public struct RelativeLayoutBounds: Equatable {
    public let boundsInRoot: CGRect
    /// Of the root: what counts as the window for the fractions below.
    public let rootSize: CGSize
    var window: RectWindow
    /// For `calculateOcclusions`: the element's node.
    @WeakNode var node: LayoutNode?

    public static func == (a: Self, b: Self) -> Bool {
        a.boundsInRoot == b.boundsInRoot && a.rootSize == b.rootSize && a.window == b.window && a.node === b.node
    }

    public var positionInRoot: CGPoint { boundsInRoot.origin }
    public var width: CGFloat { boundsInRoot.width }
    public var height: CGFloat { boundsInRoot.height }
    public var boundsInWindow: CGRect { boundsInRoot.applying(window.transform).offsetBy(dx: window.inWindow.x, dy: window.inWindow.y) }
    public var positionInWindow: CGPoint { boundsInWindow.origin }
    public var boundsInScreen: CGRect { boundsInRoot.applying(window.transform).offsetBy(dx: window.onScreen.x, dy: window.onScreen.y) }
    public var positionInScreen: CGPoint { boundsInScreen.origin }

    /// The elements drawn over this one, as their bounds in the root: what comes after it, or after one of its parents, and crosses it.
    /// Popups and dialogs are windows of their own and don't count.
    public func calculateOcclusions() -> [CGRect] {
        guard var n = node else { return [] }
        var found: [CGRect] = []
        let mine = boundsInRoot
        func add(_ m: LayoutNode) {
            guard !m.isOverlay else { return }
            let r = m.shownRect(m.frame)
            if r.minX < mine.maxX, r.maxX > mine.minX, r.minY < mine.maxY, r.maxY > mine.minY { found.append(r) }
            for c in m.drawOrder { add(c) }
        }
        while let p = n.parent, !n.isOverlay {
            let order = p.drawOrder
            if let i = order.firstIndex(where: { $0 === n }) { for later in order[(i + 1)...] { add(later) } }
            n = p
        }
        return found
    }

    /// How much of the element is inside `viewport`, 0…1. Of an element larger than the viewport: how much of the viewport it fills.
    public func fractionVisibleIn(_ viewport: RelativeLayoutBounds) -> Float { fractionVisibleInRect(viewport.boundsInRoot) }
    /// The same for a rectangle in the root's coordinates.
    public func fractionVisibleInRect(_ r: CGRect) -> Float {
        let b = boundsInRoot
        let left = min(max(b.minX, r.minX), r.maxX), top = min(max(b.minY, r.minY), r.maxY)
        let right = max(min(b.maxX, r.maxX), r.minX), bottom = max(min(b.maxY, r.maxY), r.minY)
        let clipped = max((right - left) * (bottom - top), 0), most = min(r.width * r.height, b.width * b.height)
        return most > 0 ? Float(clipped / most) : 0
    }
    /// As Compose's: the window's size, laid over the root's coordinates.
    public func fractionVisibleInWindow() -> Float { fractionVisibleInRect(CGRect(origin: .zero, size: window.size ?? rootSize)) }
    /// The window without the insets at its top left and bottom right.
    public func fractionVisibleInWindowWithInsets(topLeftInset: CGPoint, bottomRightInset: CGPoint) -> Float {
        let size = window.size ?? rootSize
        #if os(Android)
        let origin = CGPoint(x: window.onScreen.x - window.inWindow.x, y: window.onScreen.y - window.inWindow.y)
        #else
        // Compose adds the window's place on the screen, which is zero for a phone's one window. A Mac's or an iPad's can be anywhere.
        let origin = CGPoint.zero
        #endif
        return fractionVisibleInRect(CGRect(x: origin.x + topLeftInset.x, y: origin.y + topLeftInset.y,
                                            width: size.width - topLeftInset.x - bottomRightInset.x, height: size.height - topLeftInset.y - bottomRightInset.y))
    }
}

/// Unregisters a callback of `registerOnLayoutRectChanged`.
public protocol RegistrationHandle: AnyObject { func unregister() }

/// Those who asked where their element is. Looked at once after each layout, and when a layer moved, however much is on the page.
final class RectWatch {
    final class Entry: RegistrationHandle {
        weak var node: ModifierNode?
        weak var watch: RectWatch?
        let throttle: Double, debounce: Double
        let callback: (RelativeLayoutBounds) -> Void
        var last: RelativeLayoutBounds?, lastCall: Double?, waiting: Double?
        var isPlaced = false
        /// Called after each layout, moved or not.
        var everyLayout = false
        /// Only waits for the element to leave.
        var placementOnly = false
        init(_ node: ModifierNode, _ watch: RectWatch?, _ throttle: Double, _ debounce: Double, _ callback: @escaping (RelativeLayoutBounds) -> Void) {
            self.node = node; self.watch = watch; self.throttle = throttle; self.debounce = debounce; self.callback = callback
        }
        func unregister() {
            watch?.entries.removeAll { $0 === self }
            RectWatch.waiting.removeAll { $0 === self }
        }
    }
    /// Those whose node has no root yet: it is in movable content between two places. Compose attaches such a node only when it is in the tree again.
    nonisolated(unsafe) private static var waiting: [Entry] = []
    fileprivate(set) var entries: [Entry] = []
    var isEmpty: Bool { entries.isEmpty }
    private var wakeAt: Double?

    /// Registers with the watch of the node's root, at once or when the node has one.
    static func register(_ node: ModifierNode, throttleMillis: Int, debounceMillis: Int, everyLayout: Bool,
                         _ callback: @escaping (RelativeLayoutBounds) -> Void) -> Entry {
        // Without a debounce the throttle takes its place: so the place where the element came to rest is always told.
        let e = Entry(node, nil, Double(throttleMillis), Double(debounceMillis == 0 ? throttleMillis : debounceMillis), callback)
        e.everyLayout = everyLayout
        waiting.append(e)
        admitWaiting()
        return e
    }

    /// Takes in those whose node has a root now. Called when nodes are put into a layout.
    static func admitWaiting() {
        guard !waiting.isEmpty else { return }
        for e in waiting {
            guard let root = e.node?.owner?.rootOwner else { continue }
            let watch = root.positionWatch.rects
            e.watch = watch
            watch.entries.append(e)
            root.onLayoutRequested()
        }
        waiting.removeAll { $0.node == nil || $0.watch != nil }
    }

    func watchPlacement(_ node: ModifierNode) -> Entry {
        let e = Entry(node, self, 0, 0) { _ in }
        e.placementOnly = true
        entries.append(e)
        return e
    }

    /// `shown`: where a rectangle of the layout shows, layers counted in.
    func dispatch(_ root: LayoutNode, window: RectWindow, now: Double = PointerTimeoutClock.now() * 1000, shown: (CGRect, LayoutNode, Int) -> CGRect) {
        for e in entries {
            guard let m = e.node, let n = m.owner, n.isInPlace(below: root) else {
                if e.isPlaced { e.isPlaced = false; e.last = nil; e.waiting = nil; if e.placementOnly { (e.node as? UnplacedAwareModifierNode)?.onUnplaced() } }
                continue
            }
            e.isPlaced = true
            if e.placementOnly { continue }
            let k = n.chainIndex(of: m)
            let bounds = RelativeLayoutBounds(boundsInRoot: shown(n.elementRect(k), n, k), rootSize: root.frame.size, window: window, node: n)
            guard e.everyLayout || bounds != e.last else { continue }
            // Only the window or the screen moved under it (ThrottledCallbacks.fire): at once only without a debounce.
            let windowOnly = !e.everyLayout && e.last.map { $0.boundsInRoot == bounds.boundsInRoot } == true
            e.last = bounds
            let rested = e.lastCall.map { now - $0 >= e.throttle } ?? true
            if rested, e.debounce == 0 || (!e.everyLayout && e.throttle != 0 && !windowOnly) {
                e.waiting = nil; e.lastCall = now
                e.callback(bounds)
            } else if e.debounce > 0 { e.waiting = now }
        }
        wake(now)
    }

    /// The callbacks whose element has been at rest long enough.
    private func fireRested(_ now: Double) {
        for e in entries {
            guard let since = e.waiting, let bounds = e.last, now - since >= e.debounce - 0.5 else { continue }
            e.waiting = nil; e.lastCall = now
            e.callback(bounds)
        }
        wake(now)
    }
    private func wake(_ now: Double) {
        guard let next = entries.compactMap({ e in e.waiting.map { $0 + e.debounce } }).min(), wakeAt.map({ next < $0 }) ?? true else { return }
        wakeAt = next
        // The clock of the waits for touches: a test moves it by hand.
        PointerTimeoutClock.schedule(next / 1000) { [weak self] in
            self?.wakeAt = nil
            self?.fireRested(PointerTimeoutClock.now() * 1000)
        }
    }
}

public extension ModifierNode {
    /// The coordinates of this node, asked for when they are needed. Only while it is attached and laid out: an event handler, `onPlaced` or a draw.
    func requireLayoutCoordinates() -> LayoutCoordinates {
        guard isAttached else { preconditionFailure("Cannot get LayoutCoordinates, ModifierNode is not attached.") }
        guard let c = coordinates, c.isAttached else { preconditionFailure("LayoutCoordinates is not attached.") }
        return c
    }

    /// Tells `callback` where this node's element is, after a layout that moved it. See `Modifier.onLayoutRectChanged`.
    /// In movable content that is on its way to another place the registration waits until the node has a root again.
    func registerOnLayoutRectChanged(throttleMillis: Int = 0, debounceMillis: Int = 64, _ callback: @escaping (RelativeLayoutBounds) -> Void) -> RegistrationHandle {
        guard isAttached else { preconditionFailure("registerOnLayoutRectChanged needs an attached node.") }
        return RectWatch.register(self, throttleMillis: throttleMillis, debounceMillis: debounceMillis, everyLayout: false, callback)
    }
}

public extension Modifier {
    /// Calls `callback` with where the element is after a layout or a layer moved it. For what isn't needed at every frame: at most once in
    /// `throttleMillis`, and `debounceMillis` after it came to rest. Both 0: at every change. Cheaper than `onGloballyPositioned`.
    __consuming func onLayoutRectChanged(throttleMillis: Int = 0, debounceMillis: Int = 64, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                             _ callback: @escaping (RelativeLayoutBounds) -> Void) -> Modifier {
        then(OnLayoutRectChangedElement(throttle: throttleMillis, debounce: debounceMillis, callback: memoLambda(file, line, column, callback)))
    }

    /// Calls `callback` when the element comes into view and when it leaves: to play a video, or to count what was seen. An item that a lazy list only
    /// prepares doesn't count.
    /// - Parameters:
    ///   - minDurationMs: how long it has to be in view before that is told.
    ///   - minFractionVisible: how much of it has to be. 1: all of it (or it fills the viewport); 0: anything.
    ///   - viewportBounds: what counts as the view instead of the window. Give the same holder to `layoutBounds` there.
    __consuming func onVisibilityChanged(minDurationMs: Int = 0, minFractionVisible: Float = 1, viewportBounds: LayoutBoundsHolder? = nil,
                             file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, _ callback: @escaping (Bool) -> Void) -> Modifier {
        then(OnVisibilityChangedElement(duration: minDurationMs, fraction: minFractionVisible, viewport: viewportBounds, callback: memoLambda(file, line, column, callback)))
    }

    /// Keeps where this element is in `holder`, as the viewport of `onVisibilityChanged`.
    __consuming func layoutBounds(_ holder: LayoutBoundsHolder) -> Modifier { then(LayoutBoundsElement(holder: holder)) }
}

/// Where the element with `Modifier.layoutBounds` is. A state that changes often: don't read it while composing.
public final class LayoutBoundsHolder {
    private let state = mutableStateOf(Optional<RelativeLayoutBounds>.none)
    public init() {}
    public internal(set) var bounds: RelativeLayoutBounds? { get { state.value } set { state.value = newValue } }
}

private struct OnLayoutRectChangedElement: ModifierNodeElement {
    let throttle: Int, debounce: Int, callback: Lambda<(RelativeLayoutBounds) -> Void>
    func create() -> OnLayoutRectChangedNode { OnLayoutRectChangedNode(self) }
    func update(_ node: OnLayoutRectChangedNode) { node.element = self; node.register() }
}
private final class OnLayoutRectChangedNode: ModifierNode {
    var element: OnLayoutRectChangedElement
    private var handle: RegistrationHandle?
    init(_ e: OnLayoutRectChangedElement) { element = e }
    func register() {
        handle?.unregister()
        guard isAttached else { return }
        handle = registerOnLayoutRectChanged(throttleMillis: element.throttle, debounceMillis: element.debounce) { [unowned self] in element.callback.fn($0) }
    }
    override func onAttach() { register() }
    override func onDetach() { handle?.unregister(); handle = nil }
}

private struct LayoutBoundsElement: ModifierNodeElement {
    let holder: LayoutBoundsHolder
    static func == (a: Self, b: Self) -> Bool { a.holder === b.holder }
    func create() -> LayoutBoundsNode { LayoutBoundsNode(holder) }
    func update(_ node: LayoutBoundsNode) {
        guard node.holder !== holder else { return }
        holder.bounds = node.holder.bounds; node.holder.bounds = nil; node.holder = holder
    }
}
private final class LayoutBoundsNode: ModifierNode {
    var holder: LayoutBoundsHolder
    private var handle: RegistrationHandle?
    init(_ h: LayoutBoundsHolder) { holder = h }
    override func onAttach() { handle = registerOnLayoutRectChanged(throttleMillis: 0, debounceMillis: 0) { [unowned self] in holder.bounds = $0 } }
    override func onDetach() { handle?.unregister(); handle = nil; holder.bounds = nil }
}

/// The node of `onVisibilityChanged`, to `delegate` to in one of your own.
public func onVisibilityChangedNode(minDurationMs: Int = 0, minFractionVisible: Float = 1, viewportBounds: LayoutBoundsHolder? = nil,
                                    _ callback: @escaping (Bool) -> Void) -> ModifierNode {
    OnVisibilityChangedNode(OnVisibilityChangedElement(duration: minDurationMs, fraction: minFractionVisible, viewport: viewportBounds, callback: Lambda(callback)))
}

private struct OnVisibilityChangedElement: ModifierNodeElement {
    let duration: Int, fraction: Float, viewport: LayoutBoundsHolder?, callback: Lambda<(Bool) -> Void>
    static func == (a: Self, b: Self) -> Bool { a.duration == b.duration && a.fraction == b.fraction && a.viewport === b.viewport && a.callback == b.callback }
    func create() -> OnVisibilityChangedNode { OnVisibilityChangedNode(self) }
    func update(_ node: OnVisibilityChangedNode) { node.element = self; node.updateViewport(); node.forceUpdate() }
}
private final class OnVisibilityChangedNode: ModifierNode, ObserverModifierNode, UnplacedAwareModifierNode {
    var element: OnVisibilityChangedElement
    private var handle: RegistrationHandle?, job: Task<Void, Never>?
    private var lastResult = false, lastReported = false
    private var lastBounds: RelativeLayoutBounds?, lastViewport: RelativeLayoutBounds?
    init(_ e: OnVisibilityChangedElement) { element = e }

    private func check(_ bounds: RelativeLayoutBounds) {
        lastBounds = bounds
        if lastViewport == nil, element.viewport != nil { return }      // it isn't laid out yet
        let visible = lastViewport.map(bounds.fractionVisibleIn) ?? bounds.fractionVisibleInWindow()
        let result = visible > element.fraction || visible == 1
        guard result != lastResult else { return }
        lastResult = result
        job?.cancel(); job = nil
        guard result != lastReported else { return }
        // Only coming into view waits; leaving is told at once.
        if result, element.duration > 0 {
            job = coroutineScope.launch { [weak self] in
                guard let self, (try? await delay(self.element.duration)) != nil, !Task.isCancelled else { return }
                self.report()
            }
        } else { report() }
    }
    private func report() {
        job?.cancel(); job = nil
        lastReported = lastResult
        element.callback.fn(lastResult)
    }
    func forceUpdate() { if let b = lastBounds { check(b) } }
    private func leave() {
        job?.cancel(); job = nil
        lastResult = false
        if lastReported { report() }
    }
    func updateViewport() {
        guard element.viewport != nil else { if lastViewport != nil { lastViewport = nil; forceUpdate() }; return }
        observeReads { [self] in
            let new = element.viewport?.bounds
            if new != lastViewport { lastViewport = new; forceUpdate() }
        }
    }
    override func onReset() { leave(); lastBounds = nil; lastViewport = nil; updateViewport() }
    override func onAttach() {
        handle?.unregister()
        handle = registerOnLayoutRectChanged(throttleMillis: 0, debounceMillis: 0) { [unowned self] in
            // The viewport may have moved in the same layout.
            Snapshot.withoutReadObservation { lastViewport = element.viewport?.bounds }
            check($0)
        }
        updateViewport()
    }
    override func onDetach() { handle?.unregister(); handle = nil; leave() }
    func onObservedReadsChanged() { updateViewport() }
    func onUnplaced() { leave(); lastBounds = nil }
}
#endif
