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

// androidx.compose.animation.SharedTransitionLayout / SharedTransitionScope: elements with the same key in
// the exiting and entering content of AnimatedVisibility / AnimatedContent animate their bounds from where
// the old one was to the new one's lookahead bounds, drawn in an overlay above the layout's other content.

/// How a shared element reports its size to its parent during the transition (Compose's PlaceHolderSize).
public enum PlaceHolderSize: Equatable {
    /// The content's lookahead (target) size: the layout around it doesn't move.
    case contentSize
    /// The animated size.
    case animatedSize
    /// Compose's own `PlaceholderSize { contentSize, animatedSize in }`.
    case calculated(Calculator)

    public struct Calculator: Equatable {
        let size: (CGSize, CGSize) -> CGSize
        public static func == (a: Calculator, b: Calculator) -> Bool { areEqual(a.size as Any, b.size as Any) }
    }
    public static func calculated(_ size: @escaping (_ contentSize: CGSize, _ animatedSize: CGSize) -> CGSize) -> PlaceHolderSize {
        .calculated(Calculator(size: size))
    }
    func calculateSize(_ content: CGSize, _ animated: CGSize) -> CGSize {
        switch self {
        case .contentSize: return content
        case .animatedSize: return animated
        case .calculated(let c): return c.size(content, animated)
        }
    }
}

/// Compose's SharedTransitionScope.SharedContentConfig: how one `SharedContentState` behaves.
public protocol SharedContentConfig {
    /// Read while measuring: false takes the element out of its match.
    func isEnabled(_ sharedContentState: SharedContentState) -> Bool
    /// An animation that runs goes on when `isEnabled` turns false.
    var shouldKeepEnabledForOngoingAnimation: Bool { get }
    /// While its transition is deferred, a gesture on the content around it moves the element too, and its bounds go on from there.
    var permitTransformDuringDeferredTransition: Bool { get }
    /// Where the bounds go on to when the element they were animating to is removed; nil ends the transition.
    func alternativeTargetBoundsInTransitionScopeAfterRemoval(_ sharedContentState: SharedContentState,
                                                              targetBoundsBeforeRemoval: CGRect,
                                                              sharedTransitionLayoutSize: CGSize) -> CGRect?
}
public extension SharedContentConfig {
    func isEnabled(_ sharedContentState: SharedContentState) -> Bool { true }
    var shouldKeepEnabledForOngoingAnimation: Bool { true }
    var permitTransformDuringDeferredTransition: Bool { true }
    func alternativeTargetBoundsInTransitionScopeAfterRemoval(_ sharedContentState: SharedContentState,
                                                              targetBoundsBeforeRemoval: CGRect,
                                                              sharedTransitionLayoutSize: CGSize) -> CGRect? { nil }
}
/// Compose's SharedTransitionDefaults (the parts apps pass on).
public enum SharedTransitionDefaults {
    public struct DefaultSharedContentConfig: SharedContentConfig {
        public let permitTransformDuringDeferredTransition: Bool
        public init(permitTransformDuringDeferredTransition: Bool = true) {
            self.permitTransformDuringDeferredTransition = permitTransformDuringDeferredTransition
        }
    }
    public static let SharedContentConfig = DefaultSharedContentConfig()
}

/// What of a shared element is kept in plain properties: a change is seen only as another key. A `.calculated` size counts as one kind.
private struct SharedPlain: Hashable {
    let size: PlaceHolderSize, resize: ResizeMode, z: CGFloat, overlay: Bool
    static func == (a: Self, b: Self) -> Bool { a.kind == b.kind && a.resize == b.resize && a.z == b.z && a.overlay == b.overlay }
    func hash(into hasher: inout Hasher) { hasher.combine(kind); hasher.combine(z); hasher.combine(overlay) }
    private var kind: Int {
        switch size {
        case .contentSize: return 0
        case .animatedSize: return 1
        case .calculated: return 2
        }
    }
}

/// How `sharedBounds` content fits the animating bounds (Compose's `SharedTransitionScope.ResizeMode`).
public enum ResizeMode: Equatable {
    /// Content is measured at its own lookahead size and scaled into the bounds.
    case scaleToBounds(ContentScale, Alignment)
    /// Content is re-measured to the animated size every frame.
    case remeasureToBounds

    public static func ScaleToBounds(_ contentScale: ContentScale = .fillWidth, _ alignment: Alignment = .center) -> ResizeMode {
        .scaleToBounds(contentScale, alignment)
    }
    public static let RemeasureToBounds = ResizeMode.remeasureToBounds
}

package enum SharedRender: Equatable {
    case normal
    case hidden
    case overlay(CGFloat)
}

/// Compose's SharedTransitionScope (also a LookaheadScope).
public final class SharedTransitionScope: LookaheadScopeRef {
    var entries: [AnyHashable: SharedElementEntry] = [:]
    /// Nodes drawn in the overlay this frame.
    private var overlay: [(node: Weak<LayoutNode>, z: CGFloat, order: Int)] = []
    private var overlayOrder = 0
    /// renderInSharedTransitionScopeOverlay users (re-evaluated when the transition starts / ends).
    private var overlayRequests: [Weak<LayoutNode>] = []
    private let active = mutableStateOf(false)
    /// LookaheadAnimationVisualDebugging around the layout; nil when off.
    var debug: LookaheadAnimationVisualDebugHelper?

    /// Compose's `isTransitionActive`: some shared element's bounds are animating.
    public var isTransitionActive: Bool { active.value }

    override init() { super.init() }

    func entry(_ key: AnyHashable) -> SharedElementEntry {
        if let e = entries[key] { return e }
        let e = SharedElementEntry(key: key)
        entries[key] = e
        return e
    }

    /// Compose's LayerRendererComparator: a shared element inside no other one and without a zIndex is below everything else.
    private func layer(_ e: (node: Weak<LayoutNode>, z: CGFloat, order: Int)) -> CGFloat {
        guard e.z == 0, let n = e.node.value, n.sharedElement(in: self) != nil else { return e.z }
        var p = n.parent
        while let x = p { if x.sharedElement(in: self) != nil { return e.z }; p = x.parent }
        return -1
    }

    func updateActive() {
        let a = entries.values.contains { $0.animating || $0.gestured }
        guard a != active.value else { return }
        active.value = a
        overlayRequests.removeAll { $0.value == nil }
        for r in overlayRequests { r.value?.requestLayout(approachOnly: true) }
    }

    /// An element left the tree. Without the one that its bounds go to nothing moves any more (Compose: no visible content).
    func left(_ node: LayoutNode, _ entry: SharedElementEntry) {
        entry.unregister(node)
        // The last element of a key is gone: so is the entry, after this pass (one that comes in the same frame still finds it).
        if entry.liveCount == 0 {
            let key = entry.key
            DispatchQueue.main.async { [weak self] in
                guard let self, let e = self.entries[key], e.liveCount == 0 else { return }
                if e.animating { self.finish(e) }
                self.entries[key] = nil
            }
        }
        overlay.removeAll { $0.node.value === node }
        node.sharedRender = .normal
        var removedTarget = false
        if entry.target === node { entry.target = nil; removedTarget = true }
        guard entry.animating else { return }
        // Compose: the bounds go on to the alternative that the removed element's config names.
        if removedTarget, entry.liveCount > 0, let last = entry.targetBounds, let spec = node.sharedElement(in: self),
           let next = spec.state.config.alternativeTargetBoundsInTransitionScopeAfterRemoval(
                spec.state, targetBoundsBeforeRemoval: last, sharedTransitionLayoutSize: root?.lookaheadSize ?? root?.measured ?? .zero) {
            entry.stopSeeking()
            entry.targetRemoved = true
            entry.targetBounds = next
            entry.anim.targetPosition = next.origin; entry.anim.targetSize = next.size
            entry.transform = BoundsTransform()
            for n in entry.liveElements { n.requestLayout(approachOnly: true) }
            return
        }
        guard (entry.target == nil && !entry.targetRemoved) || entry.liveCount == 0 else { return }
        finish(entry)
    }

    /// The bounds of `entry` have arrived, or have nowhere to go.
    func finish(_ entry: SharedElementEntry) {
        entry.stopSeeking()
        entry.animating = false
        entry.gestured = false
        entry.targetRemoved = false
        entry.momentum = nil
        entry.momentumOffset = .zero; entry.momentumSize = .zero
        entry.lastStep = -1
        updateActive()
        for n in entry.liveElements { n.requestLayout(approachOnly: true) }
    }

    func setRender(_ node: LayoutNode, _ render: SharedRender) {
        guard node.sharedRender != render else { return }
        let was = node.sharedRender
        node.sharedRender = render
        node.containingLayer?.markDirty()
        if case .overlay = render, node.isolationLayer == nil { node.isolate() }
        overlay.removeAll { $0.node.value == nil || $0.node.value === node }
        if case .overlay(let z) = render {
            overlayOrder += 1
            overlay.append((Weak(node), z, overlayOrder))
        }
        if was != render { root?.innermostLayer?.markDirty(); root?.requestDraw() }
    }

    func watchOverlay(_ node: LayoutNode) {
        if !overlayRequests.contains(where: { $0.value === node }) { overlayRequests.append(Weak(node)) }
    }
    func trackOverlay(_ node: LayoutNode, _ spec: SharedOverlaySpec) {
        setRender(node, spec.renderInOverlay() ? .overlay(spec.zIndexInOverlay) : .normal)
    }

    /// Records the overlay (zIndexInOverlay, then the order nodes entered it) into the root's layer.
    func recordOverlay(into r: Recorder) {
        overlay.removeAll { $0.node.value == nil || $0.node.value?.rootOwner == nil }
        let debugScope = debug.flatMap { _ in debugDrawScope(r) }
        if let debug, isTransitionActive { debugScope?.drawRect(debug.config.overlayColor) }
        defer { if let debug, let debugScope { drawDebug(debug, debugScope) } }
        for e in overlay.map({ (e: $0, z: layer($0)) }).sorted(by: { ($0.z, $0.e.order) < ($1.z, $1.e.order) }).map(\.e) {
            guard let n = e.node.value, n.sharedRender != .normal, let iso = n.isolationLayer else { continue }
            let size = root?.frame.size ?? .zero
            var draw = { r.addLayer(iso) }
            // ContentScale.Crop: what is scaled beyond the animating bounds is cut off.
            if let crop = cropPath(n) { let inner = draw; draw = { DrawScope(recorder: r, origin: .zero, size: size).clipPath(crop) { inner() } } }
            if let clip = overlayClipPath(n) { DrawScope(recorder: r, origin: .zero, size: size).clipPath(clip) { draw() } } else { draw() }
        }
    }

    /// Over the whole layout, in the overlay.
    private func debugDrawScope(_ r: Recorder) -> DrawScope? {
        guard let root else { return nil }
        let origin = root.innermostLayer?.bounds.origin ?? .zero
        return DrawScope(recorder: r, origin: CGPoint(x: root.frame.minX - origin.x, y: root.frame.minY - origin.y), size: root.frame.size)
    }

    private func drawDebug(_ debug: LookaheadAnimationVisualDebugHelper, _ whole: DrawScope) {
        guard let root else { return }
        let base = root.insideCoordinates.positionInRoot
        for entry in entries.values {
            let elements = entry.liveElements
            for node in elements {
                // Drawn with the element, as Compose does: not for one that isn't shown.
                guard node.sharedRender != .hidden, let spec = node.sharedElement(in: self),
                      let k = node.modifier.elements.firstIndex(where: { if case .sharedBounds(let s) = $0 { return s === spec }; return false }) else { continue }
                let at = node.chainCoordinates(k)
                let origin = CGPoint(x: at.positionInRoot.x - base.x, y: at.positionInRoot.y - base.y)
                let current = entry.animating && node.sharedRender != .normal ? entry.drawnBounds ?? CGRect(origin: origin, size: at.size)
                    : CGRect(origin: origin, size: at.size)
                let scope = DrawScope(recorder: whole.recorder,
                                      origin: CGPoint(x: whole.origin.x + current.minX, y: whole.origin.y + current.minY), size: current.size)
                if isTransitionActive && entry.animating {
                    if elements.count > 2 {
                        debug.drawMultipleMatchesElement(scope, entry.key, matches: elements.count - 1)
                    } else if let target = entry.targetBounds, current != target {
                        debug.drawLocalVisualizations(scope, color: spec.debugColor, current: current, target: target,
                                                      spec: entry.transform.transform(current, target), key: entry.key)
                    } else {
                        debug.drawInactiveVisualizations(scope, entry.key)
                    }
                } else if isTransitionActive && elements.count < 2 {
                    debug.drawUnmatchedElement(scope, entry.key)
                } else {
                    debug.drawInactiveVisualizations(scope, entry.key)
                }
            }
        }
        if isTransitionActive { debug.drawGlobalVisualizations(whole, time: root.animationTime) }
    }

    /// The clip of the element that `node` is, in the coordinates of the layer around the overlay.
    private func overlayClipPath(_ node: LayoutNode) -> Path? {
        guard let spec = node.sharedElement(in: self), let path = clipPath(spec, node) else { return nil }
        return inOverlay(path)
    }
    private func cropPath(_ node: LayoutNode) -> Path? {
        guard let spec = node.sharedElement(in: self), case .scaleToBounds(let contentScale, _) = spec.resizeMode, contentScale == .crop,
              spec.state.entry.animating, let bounds = spec.state.entry.drawnBounds else { return nil }
        let path = Path()
        path.addRect(bounds)
        return inOverlay(path)
    }
    /// From the scope's coordinates to those of the layer around the overlay.
    private func inOverlay(_ path: Path) -> Path? {
        guard let base = root?.frame.origin else { return nil }
        let origin = root?.innermostLayer?.bounds.origin ?? .zero
        return base == origin ? path : { let p = path.copy(); p.translate(CGPoint(x: base.x - origin.x, y: base.y - origin.y)); return p }()
    }
    fileprivate func clipPath(_ spec: SharedElementSpec, _ node: LayoutNode) -> Path? {
        guard let bounds = spec.state.entry.drawnBounds else { return nil }
        return spec.clipInOverlay.getClipPath(spec.state, node, bounds, node.layoutDirection)
    }

    /// Compose's `rememberSharedContentState(key)`.
    public func rememberSharedContentState(key: AnyHashable, config: SharedContentConfig = SharedTransitionDefaults.SharedContentConfig,
                                           file: StaticString = #fileID, line: UInt = #line,
                                           column: UInt = #column) -> SharedContentState {
        guard let c = Composer.current else { return SharedContentState(key: key, scope: self, config: config) }
        let state = c.rememberImpl(siteKey(file, line, column), keys: [key]) { SharedContentState(key: key, scope: self, config: config) }
        state.config = config
        return state
    }
}

/// Compose's SharedContentState.
public final class SharedContentState {
    public let key: AnyHashable
    unowned let scope: SharedTransitionScope
    var config: SharedContentConfig
    init(key: AnyHashable, scope: SharedTransitionScope, config: SharedContentConfig) { self.key = key; self.scope = scope; self.config = config }
    /// Compose's `prepareTransitionWithInitialVelocity`: the next (or running) bounds animation starts out with this velocity
    /// (points per second), as of a fling that dismisses.
    public func prepareTransitionWithInitialVelocity(_ initialVelocity: CGPoint) {
        guard config.isEnabled(self) else { return }
        entry.momentum = SharedElementEntry.Momentum(velocity: initialVelocity)
    }
    /// Compose's `clipPathInOverlay` and `parentSharedContentState`.
    public var clipPathInOverlay: Path? { entry.clipPath }
    public fileprivate(set) weak var parentSharedContentState: SharedContentState?
    var entry: SharedElementEntry { scope.entry(key) }
    /// Another element with the same key is in the layout.
    public var isMatchFound: Bool { entry.liveCount > 1 }
}

extension SharedMutableTransformState {
    /// Compose's `calculatePivot`: what the gesture's scale turns about, in the scope's coordinates.
    private func pivot(_ root: LayoutNode?) -> CGPoint? {
        guard let parent = parentLayoutCoordinates, parent.isAttached, let root else { return nil }
        let at = parent.positionInRoot, base = root.insideCoordinates.positionInRoot, origin = activeOrigin
        return CGPoint(x: at.x - base.x + parent.size.width * origin.pivotFractionX,
                       y: at.y - base.y + parent.size.height * origin.pivotFractionY)
    }
    /// Compose's `Offset.transform`: `rect` (in the scope's coordinates) as the content around it is moved.
    func transformed(_ rect: CGRect, scale: Float, offset: CGPoint, _ root: LayoutNode?) -> CGRect {
        guard let pivot = pivot(root) else { return rect }
        let s = CGFloat(scale)
        return CGRect(x: (rect.minX - pivot.x) * s + pivot.x + offset.x, y: (rect.minY - pivot.y) * s + pivot.y + offset.y,
                      width: rect.width * s, height: rect.height * s)
    }
    private var activeOrigin: TransformOrigin { isHandoffActive ? lastTransformOrigin : activeTransformOrigin }

    /// Where the gesture left `rect`, and how fast its corner and its size moved (updateDeferredHandoffValues).
    func handedOff(_ rect: CGRect, _ root: LayoutNode?) -> (from: CGRect, velocity: CGPoint, sizeVelocity: CGSize) {
        let slide = slideHandoffVelocity ?? [0, 0]
        let scaling = CGFloat(scaleHandoffVelocity?.first ?? 0)
        var velocity = CGPoint(x: CGFloat(slide[0]), y: CGFloat(slide[1]))
        if let pivot = pivot(root) {
            velocity.x += (rect.minX - pivot.x) * scaling
            velocity.y += (rect.minY - pivot.y) * scaling
        }
        return (transformed(rect, scale: lastManualScale, offset: lastManualSlide, root), velocity,
                CGSize(width: rect.width * scaling, height: rect.height * scaling))
    }
}

/// All elements with one key, and the bounds animation between them.
final class SharedElementEntry {
    let key: AnyHashable
    private var elements: [Weak<LayoutNode>] = []
    @WeakNode var target: LayoutNode?
    /// Bounds the entry was last drawn at (scope coordinates).
    var lastBounds: CGRect?
    let anim = BoundsAnimation()
    var animating = false
    /// A gesture moves the content of the visible element (its transition is deferred).
    var gestured = false
    var gesture: SharedMutableTransformState?
    #if os(Android) || os(Linux)
    var hold: (hold: SharedBoundsHold, transition: Weak<Transition<EnterExitState>>)?
    #endif
    var targetBounds: CGRect?
    /// The visible element's.
    var transform = BoundsTransform()
    /// Frame time of the last step: every element of the entry reads one state per frame.
    var lastStep: CFTimeInterval = -1
    /// The target left and the bounds go on to the alternative its config named.
    var targetRemoved = false
    /// Scrolling that the bounds don't animate (Compose's motion frame of reference): where it stood when the animation began,
    /// and where it stands now.
    var initialMotion = CGPoint.zero, motion = CGPoint.zero
    /// The clip the overlay drew with last.
    var clipPath: Path?
    /// The exit velocity of a gesture, as a spring of its own added to the bounds.
    struct Momentum {
        let velocity: CGPoint
        /// Of the width and the height: a gesture that was scaling.
        var sizeVelocity = CGSize.zero
        var run: TargetBasedAnimation<CGPoint>?
        var sizeRun: TargetBasedAnimation<CGSize>?
        var start: CFTimeInterval = 0
    }
    var momentum: Momentum?
    var momentumOffset = CGPoint.zero
    var momentumSize = CGSize.zero
    /// Set while the transition is sought: the bounds follow it, not the frame clock.
    var seek: SharedSeek?

    /// The animating bounds where they are drawn: with what has been scrolled since, and the momentum.
    var drawnBounds: CGRect? {
        currentBounds.map {
            CGRect(x: $0.minX + motion.x - initialMotion.x + momentumOffset.x, y: $0.minY + motion.y - initialMotion.y + momentumOffset.y,
                   width: max(0, $0.width + momentumSize.width), height: max(0, $0.height + momentumSize.height))
        }
    }
    func stopSeeking() { seek?.detach(); seek = nil }

    func stepMomentum(now: CFTimeInterval) {
        momentumOffset = .zero
        momentumSize = .zero
        guard var m = momentum else { return }
        if m.run == nil {
            var spec = AnimationSpec.spring(stiffness: Spring.StiffnessMediumLow, visibilityThreshold: 1)
            if let to = targetBounds, case let .spring(d, k, _) = transform.transform(anim.position.map { CGRect(origin: $0, size: anim.size ?? .zero) } ?? to, to) {
                spec = .spring(dampingRatio: d, stiffness: k, visibilityThreshold: 1)
            }
            m.run = TargetBasedAnimation(animationSpec: spec, typeConverter: .point, initialValue: .zero, targetValue: .zero,
                                         initialVelocityVector: TwoWayConverter<CGPoint>.point.toVector(m.velocity))
            if m.sizeVelocity != .zero {
                m.sizeRun = TargetBasedAnimation(animationSpec: spec, typeConverter: .size, initialValue: .zero, targetValue: .zero,
                                                 initialVelocityVector: TwoWayConverter<CGSize>.size.toVector(m.sizeVelocity))
            }
            m.start = now
            momentum = m
        }
        let play = Int64(max(0, now - m.start) * 1e9)
        let sizing = m.sizeRun.map { !$0.isFinishedFromNanos(play) } ?? false
        if m.run!.isFinishedFromNanos(play) && !sizing { momentum = nil; return }
        if !m.run!.isFinishedFromNanos(play) { momentumOffset = m.run!.getValueFromNanos(play) }
        if sizing { momentumSize = m.sizeRun!.getValueFromNanos(play) }
    }

    init(key: AnyHashable) { self.key = key }

    /// `liveElements.count`, with no array made.
    var liveCount: Int { elements.reduce(0) { $0 + ($1.value?.rootOwner != nil ? 1 : 0) } }
    var liveElements: [LayoutNode] {
        elements.removeAll { $0.value == nil || $0.value?.rootOwner == nil }
        return elements.compactMap(\.value)
    }
    func register(_ n: LayoutNode) {
        if !elements.contains(where: { $0.value === n }) { elements.append(Weak(n)) }
    }
    func unregister(_ n: LayoutNode) { elements.removeAll { $0.value === n || $0.value == nil } }
    func isRegistered(_ n: LayoutNode) -> Bool { elements.contains { $0.value === n } }
    /// The first element that has been placed, where it is in the scope; nil when there is no match. It may be `node`
    /// itself: then it starts from where it was (Compose takes the first enabled one).
    func boundsOfFirstPlaced(for node: LayoutNode, in scope: SharedTransitionScope) -> CGRect? {
        guard liveCount > 1, scope.root != nil else { return nil }
        for n in liveElements where n.isPlaced && n.sharedRender == .normal {
            // Where the element's place in the chain is: an `offset` before it moves it within the node.
            guard let k = n.modifier.elements.firstIndex(where: { if case .sharedBounds = $0 { return true } else { return false } }) else { continue }
            let rect = n.elementRect(k)
            guard rect.size != .zero else { continue }
            return CGRect(x: rect.minX - scope.root!.frame.minX, y: rect.minY - scope.root!.frame.minY, width: rect.width, height: rect.height)
        }
        return nil
    }
    var currentBounds: CGRect? {
        guard let p = anim.position, let s = anim.size else { return nil }
        return CGRect(origin: p, size: s)
    }
}

#if os(Android) || os(Linux)
/// Keeps a transition running until the shared bounds in it have arrived.
final class SharedBoundsHold: TransitionAnimation {
    private weak var entry: SharedElementEntry?
    private var seen: CFTimeInterval = 0
    private var still = 0
    private init(_ entry: SharedElementEntry) { self.entry = entry }
    /// One for each entry at a time.
    static func hold(_ transition: Transition<EnterExitState>, _ entry: SharedElementEntry) {
        if let old = entry.hold { old.transition.value?.remove(old.hold) }
        let hold = SharedBoundsHold(entry)
        entry.hold = (hold, Weak(transition))
        transition.add(hold)
    }
    func advance(_ playTimeNanos: Int64) -> Bool {
        guard let entry, entry.animating else { return true }
        // Bounds that are no longer laid out don't move and don't hold anything up.
        still = entry.lastStep == seen ? still + 1 : 0
        seen = entry.lastStep
        return still > 10
    }
    func seek(fraction: Float, totalNanos: Int64) {}
    func reset() { still = 0 }
    var seekDurationNanos: Int64 { 0 }
    var isFinished: Bool { !(entry?.animating ?? false) }
}
#endif

/// Compose's SharedTransitionScope.OverlayClip: how a shared element is clipped while it is drawn in the overlay.
public struct OverlayClip {
    private let path: (SharedContentState, LayoutNode?, CGRect, LayoutDirection) -> Path?
    /// The path to clip by, in the coordinates of the SharedTransitionLayout; nil clips nothing.
    public init(_ clipPath: @escaping (_ sharedContentState: SharedContentState, _ bounds: CGRect, _ layoutDirection: LayoutDirection) -> Path?) {
        path = { clipPath($0, $2, $3) }
    }
    /// A shape as large as the element.
    public init(_ clipShape: Shape) {
        self.init { _, bounds, direction in
            let p = Path()
            switch clipShape.createOutline(size: bounds.size, layoutDirection: direction) {
            case .rectangle(let r): p.addRect(r)
            case .rounded(_, _, _, _, _, let oval?): p.addPath(oval.path)
            case let .rounded(r, tl, tr, br, bl, _): p.addRoundRect(r, topLeft: tl, topRight: tr, bottomRight: br, bottomLeft: bl)
            case .generic(let g): p.addPath(g)
            }
            p.translate(bounds.origin)
            return p
        }
    }
    private init(parent: Void) {
        path = { state, node, _, _ in
            var n = node?.parent
            while let x = n {
                if let spec = x.sharedElement(in: state.scope) { return x.sharedRender == .normal ? nil : state.scope.clipPath(spec, x) }
                n = x.parent
            }
            return nil
        }
    }
    /// As the shared element around it, if there is one.
    public static let ParentClip = OverlayClip(parent: ())
    func getClipPath(_ state: SharedContentState, _ node: LayoutNode, _ bounds: CGRect, _ direction: LayoutDirection) -> Path? { path(state, node, bounds, direction) }
}

extension LayoutNode {
    /// What makes this node a shared element of `scope`.
    func sharedElement(in scope: SharedTransitionScope) -> SharedElementSpec? {
        for case .sharedBounds(let spec) in modifier.elements where spec.state.scope === scope { return spec }
        return nil
    }
}

/// Parameters of one sharedElement / sharedBounds call site.
public final class SharedElementSpec: Equatable {
    let state: SharedContentState
    var visible: () -> Bool
    var boundsTransform: BoundsTransform
    var placeHolderSize: PlaceHolderSize
    var renderInOverlay: Bool
    var zIndexInOverlay: CGFloat
    /// sharedElement: only the visible element draws. sharedBounds: both draw (with their enter / exit).
    var renderOnlyWhenVisible: Bool
    var resizeMode: ResizeMode
    var clipInOverlay = OverlayClip.ParentClip
    /// Of its AnimatedVisibility; nil with caller managed visibility.
    weak var transition: Transition<EnterExitState>?
    /// What a gesture does to the content of its AnimatedVisibility, while the transition is deferred.
    weak var mutableTransformState: SharedMutableTransformState?
    var cropsInPlace = false
    /// CustomizedLookaheadAnimationVisualDebugging's colour.
    var debugColor: Color?

    init(state: SharedContentState, visible: @escaping () -> Bool, boundsTransform: BoundsTransform,
         placeHolderSize: PlaceHolderSize, renderInOverlay: Bool, zIndexInOverlay: CGFloat, renderOnlyWhenVisible: Bool,
         resizeMode: ResizeMode) {
        self.state = state; self.visible = visible; self.boundsTransform = boundsTransform
        self.placeHolderSize = placeHolderSize; self.renderInOverlay = renderInOverlay; self.zIndexInOverlay = zIndexInOverlay
        self.renderOnlyWhenVisible = renderOnlyWhenVisible; self.resizeMode = resizeMode
    }
    public static func == (a: SharedElementSpec, b: SharedElementSpec) -> Bool { a === b }
}

public final class SkipToLookaheadSizeSpec: Equatable {
    var enabled: () -> Bool
    init(_ enabled: @escaping () -> Bool) { self.enabled = enabled }
    public static func == (a: SkipToLookaheadSizeSpec, b: SkipToLookaheadSizeSpec) -> Bool { a === b }
}

public final class SharedOverlaySpec: Equatable {
    let scope: SharedTransitionScope
    var renderInOverlay: () -> Bool
    var zIndexInOverlay: CGFloat
    init(scope: SharedTransitionScope, renderInOverlay: @escaping () -> Bool, zIndexInOverlay: CGFloat) {
        self.scope = scope; self.renderInOverlay = renderInOverlay; self.zIndexInOverlay = zIndexInOverlay
    }
    public static func == (a: SharedOverlaySpec, b: SharedOverlaySpec) -> Bool { a === b }
}

/// The bounds of a shared element while its transition is sought (Compose animates them inside that transition).
final class SharedSeek: TransitionAnimation {
    private weak var entry: SharedElementEntry?
    private weak var transition: Transition<EnterExitState>?
    private let from: CGRect
    private var to: CGRect
    private let spec: AnimationSpec
    private var position: TargetBasedAnimation<CGPoint>
    private var size: TargetBasedAnimation<CGSize>
    private var playTime: Int64 = 0

    init(_ entry: SharedElementEntry, _ transition: Transition<EnterExitState>, from: CGRect, to: CGRect, spec: AnimationSpec) {
        self.entry = entry; self.transition = transition; self.from = from; self.to = to; self.spec = spec
        position = TargetBasedAnimation(animationSpec: spec, typeConverter: .point, initialValue: from.origin, targetValue: to.origin)
        size = TargetBasedAnimation(animationSpec: spec, typeConverter: .size, initialValue: from.size, targetValue: to.size)
        transition.add(self)
        playTime = transition.seekPlayTimeNanos
        apply()
    }
    func detach() { transition?.remove(self) }
    var isOver: Bool { transition?.isSettled ?? true }
    func retarget(_ target: CGRect) {
        guard target != to else { return }
        to = target
        position = TargetBasedAnimation(animationSpec: spec, typeConverter: .point, initialValue: from.origin, targetValue: to.origin)
        size = TargetBasedAnimation(animationSpec: spec, typeConverter: .size, initialValue: from.size, targetValue: to.size)
        apply()
    }
    private func apply() {
        guard let entry else { return }
        entry.anim.position = position.getValueFromNanos(playTime)
        entry.anim.size = size.getValueFromNanos(playTime)
    }
    var isFinished: Bool { true }
    func reset() {}
    var seekDurationNanos: Int64 { max(position.durationNanos, size.durationNanos) }
    func advance(_ playTimeNanos: Int64) -> Bool { true }
    func seek(fraction: Float, totalNanos: Int64) {
        playTime = Int64(Double(totalNanos) * Double(fraction))
        apply()
        for n in entry?.liveElements ?? [] { n.requestLayout(approachOnly: true) }
    }
}

// MARK: - Composables

/// Compose's `SharedTransitionLayout(modifier) { }`: a LookaheadScope whose shared elements animate between
/// contents and draw in its overlay while they do.
public func SharedTransitionLayout(_ modifier: Modifier = .empty,
                                   file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                                   content: (SharedTransitionScope) -> Void) {
    guard let c = Composer.current else { preconditionFailure("SharedTransitionLayout outside composition") }
    let key = siteKey(file, line, column)
    let scope = c.rememberImpl(key, keys: []) { SharedTransitionScope() }
    let debugging = LocalLookaheadAnimationVisualDebugConfig.current
    if debugging.isEnabled {
        let measurer = rememberTextMeasurer(file: file, line: line, column: column)
        if scope.debug?.config != debugging { scope.debug = LookaheadAnimationVisualDebugHelper(config: debugging, textMeasurer: measurer) }
    } else if scope.debug != nil {
        scope.debug = nil
    }
    // Compose's `Box(modifier.then(sharedTransitionModifier))`: its content has no least size.
    emitLookaheadRoot(key &+ 1, scope, modifier, isolate: true, propagateMin: false) { content(scope) }
}

// MARK: - Modifiers

public extension Modifier {
    /// Compose's `Modifier.sharedElement(sharedContentState, animatedVisibilityScope, boundsTransform,
    /// placeHolderSize, renderInOverlayDuringTransition, zIndexInOverlay)`: the visible element animates from
    /// the other element's bounds; the other is hidden meanwhile.
    __consuming func sharedElement(_ sharedContentState: SharedContentState, animatedVisibilityScope: AnimatedVisibilityScope,
                       boundsTransform: BoundsTransform = BoundsTransform(), placeHolderSize: PlaceHolderSize = .contentSize,
                       renderInOverlayDuringTransition: Bool = true, zIndexInOverlay: CGFloat = 0,
                       clipInOverlayDuringTransition: OverlayClip = .ParentClip,
                       file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> Modifier {
        let t = animatedVisibilityScope.transition
        return sharedImpl(sharedContentState, visible: { t.targetState == .visible }, boundsTransform, placeHolderSize,
                          renderInOverlayDuringTransition, zIndexInOverlay, onlyVisible: true, .remeasureToBounds, clipInOverlayDuringTransition,
                          transition: t, gesture: animatedVisibilityScope.mutableTransformState, site: siteKey(file, line, column))
    }

    /// Compose's `Modifier.sharedElementWithCallerManagedVisibility(sharedContentState, visible, ...)`.
    __consuming func sharedElementWithCallerManagedVisibility(_ sharedContentState: SharedContentState, visible: Bool,
                                                  boundsTransform: BoundsTransform = BoundsTransform(),
                                                  placeHolderSize: PlaceHolderSize = .contentSize,
                                                  renderInOverlayDuringTransition: Bool = true, zIndexInOverlay: CGFloat = 0,
                       clipInOverlayDuringTransition: OverlayClip = .ParentClip,
                                                  file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> Modifier {
        sharedImpl(sharedContentState, visible: { visible }, boundsTransform, placeHolderSize, renderInOverlayDuringTransition,
                   zIndexInOverlay, onlyVisible: true, .remeasureToBounds, clipInOverlayDuringTransition, transition: nil, site: siteKey(file, line, column),
                   callerVisible: visible)
    }

    /// Compose's `Modifier.sharedBounds(sharedContentState, animatedVisibilityScope, enter, exit,
    /// boundsTransform, resizeMode, placeHolderSize, renderInOverlayDuringTransition, zIndexInOverlay)`:
    /// both contents draw in the animating bounds, crossfading with `enter` / `exit`.
    __consuming func sharedBounds(_ sharedContentState: SharedContentState, animatedVisibilityScope: AnimatedVisibilityScope,
                      enter: EnterTransition = fadeIn(), exit: ExitTransition = fadeOut(),
                      boundsTransform: BoundsTransform = BoundsTransform(),
                      resizeMode: ResizeMode = .ScaleToBounds(.fillWidth, .center),
                      placeHolderSize: PlaceHolderSize = .contentSize,
                      renderInOverlayDuringTransition: Bool = true, zIndexInOverlay: CGFloat = 0,
                       clipInOverlayDuringTransition: OverlayClip = .ParentClip,
                      file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> Modifier {
        let t = animatedVisibilityScope.transition
        let site = siteKey(file, line, column)
        return sharedImpl(sharedContentState, visible: { t.targetState == .visible }, boundsTransform, placeHolderSize,
                          renderInOverlayDuringTransition, zIndexInOverlay, onlyVisible: false, resizeMode, clipInOverlayDuringTransition, transition: t,
                          gesture: animatedVisibilityScope.mutableTransformState, site: site)
            // Compose: nothing enters or exits without a match.
            .then(enterExitModifier(t, enter: enter, exit: exit, label: "sharedBounds", site: siteKey(file, line, column + 100_000),
                                    isEnabled: { sharedContentState.isMatchFound }))
    }

    /// Compose's `Modifier.renderInSharedTransitionScopeOverlay(renderInOverlay, zIndexInOverlay)`: draws this
    /// content above the shared elements while `renderInOverlay()` (default: while a transition is active).
    __consuming func renderInSharedTransitionScopeOverlay(_ scope: SharedTransitionScope, zIndexInOverlay: CGFloat = 0,
                                              renderInOverlay: (() -> Bool)? = nil,
                                              file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> Modifier {
        let block = renderInOverlay ?? { [unowned scope] in scope.isTransitionActive }
        let spec: SharedOverlaySpec
        if let c = Composer.current {
            spec = c.rememberImpl(siteKey(file, line, column), keys: []) { SharedOverlaySpec(scope: scope, renderInOverlay: block, zIndexInOverlay: zIndexInOverlay) }
            spec.renderInOverlay = block; spec.zIndexInOverlay = zIndexInOverlay
        } else {
            spec = SharedOverlaySpec(scope: scope, renderInOverlay: block, zIndexInOverlay: zIndexInOverlay)
        }
        return adding(.sharedOverlay(spec))
    }

    /// Compose's `Modifier.skipToLookaheadSize(enabled)`: while `enabled()` (default: a transition is active), measure at the
    /// lookahead size.
    __consuming func skipToLookaheadSize(_ scope: SharedTransitionScope, enabled: (() -> Bool)? = nil,
                             file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> Modifier {
        let block = enabled ?? { [unowned scope] in scope.isTransitionActive }
        let spec: SkipToLookaheadSizeSpec
        if let c = Composer.current {
            spec = c.rememberImpl(siteKey(file, line, column), keys: []) { SkipToLookaheadSizeSpec(block) }
            spec.enabled = block
        } else {
            spec = SkipToLookaheadSizeSpec(block)
        }
        return adding(.skipToLookaheadSize(spec))
    }

    /// Compose's `Modifier.skipToLookaheadPosition(enabled)`: while `enabled()`, placed where it will be at the end.
    __consuming func skipToLookaheadPosition(_ scope: SharedTransitionScope, enabled: (() -> Bool)? = nil,
                                 file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> Modifier {
        let block = enabled ?? { [unowned scope] in scope.isTransitionActive }
        return approachLayout(file: file, line: line, column: column, isMeasurementApproachInProgress: { _ in false },
                              isPlacementApproachInProgress: { _, _ in block() }) { [unowned scope] approach, measurable, constraints in
            let p = measurable.measure(constraints)
            return approach.layout(p.width, p.height) { placement in
                var at = CGPoint.zero
                if block(), let it = placement.coordinates {
                    let root = scope.lookaheadScopeCoordinates(placement)
                    let target = scope.localLookaheadPositionOf(root, it)
                    let actual = root.localPositionOf(it, .zero)
                    let delta = CGPoint(x: target.x - actual.x, y: target.y - actual.y)
                    let moved = it.localPositionOf(root, delta), still = it.localPositionOf(root, .zero)
                    at = CGPoint(x: PixelGrid.round(moved.x - still.x), y: PixelGrid.round(moved.y - still.y))
                }
                p.place(x: at.x, y: at.y)
            }
        }
    }

    private __consuming func sharedImpl(_ state: SharedContentState, visible: @escaping () -> Bool, _ boundsTransform: BoundsTransform,
                            _ placeHolderSize: PlaceHolderSize, _ overlay: Bool, _ z: CGFloat, onlyVisible: Bool,
                            _ resize: ResizeMode, _ clip: OverlayClip, transition: Transition<EnterExitState>?,
                            gesture: SharedMutableTransformState? = nil, site: Int, callerVisible: Bool? = nil) -> Modifier {
        let spec: SharedElementSpec
        if let c = Composer.current {
            // Another element when the caller managed visibility or a plain value changes, so that the node is measured again.
            let plain = SharedPlain(size: placeHolderSize, resize: resize, z: z, overlay: overlay)
            spec = c.rememberImpl(site, keys: [state.key, AnyHashable(callerVisible), AnyHashable(plain)]) {
                SharedElementSpec(state: state, visible: visible, boundsTransform: boundsTransform, placeHolderSize: placeHolderSize,
                                  renderInOverlay: overlay, zIndexInOverlay: z, renderOnlyWhenVisible: onlyVisible, resizeMode: resize)
            }
            spec.visible = visible; spec.boundsTransform = boundsTransform; spec.placeHolderSize = placeHolderSize
            spec.renderInOverlay = overlay; spec.zIndexInOverlay = z; spec.resizeMode = resize
        } else {
            spec = SharedElementSpec(state: state, visible: visible, boundsTransform: boundsTransform, placeHolderSize: placeHolderSize,
                                     renderInOverlay: overlay, zIndexInOverlay: z, renderOnlyWhenVisible: onlyVisible, resizeMode: resize)
        }
        spec.clipInOverlay = clip
        spec.transition = transition
        spec.mutableTransformState = gesture
        if Composer.current != nil, state.scope.debug != nil { spec.debugColor = LocalLookaheadAnimationVisualDebugColor.current }
        return adding(.sharedBounds(spec))
    }
}

// MARK: - Layout

extension LayoutNode {
    /// Approach measure of a shared element at chain index `k`.
    func measureShared(_ k: Int, _ spec: SharedElementSpec, _ c: Constraints, _ ctx: MeasureContext) -> CGSize {
        let scope = spec.state.scope
        let entry = spec.state.entry
        let config = spec.state.config
        guard config.isEnabled(spec.state) || (entry.animating && config.shouldKeepEnabledForOngoingAnimation) else {
            if entry.isRegistered(self) { scope.left(self, entry) }
            setSharedScale(nil)
            return measureChain(k + 1, c, ctx)
        }
        entry.register(self)
        var up = parent
        while let x = up, x.sharedElement(in: scope) == nil { up = x.parent }
        spec.state.parentSharedContentState = up?.sharedElement(in: scope)?.state
        guard lookaheadScopeNode != nil, let la = lookaheadElement(k, in: scope.root) else {
            scope.setRender(self, .normal)
            return measureChain(k + 1, c, ctx)
        }
        // A deferred transition: what the gesture moves, and what it has left to go on from.
        var handedOff: (from: CGRect, velocity: CGPoint, sizeVelocity: CGSize)?
        if spec.visible(), let gesture = config.permitTransformDuringDeferredTransition ? spec.mutableTransformState : nil {
            if gesture.isMutating { entry.gesture = gesture }
        }
        if let gesture = entry.gesture, spec.visible() {
            let gestured = gesture.isMutating && entry.liveCount > 1
            if entry.gestured != gestured {
                entry.gestured = gestured
                scope.updateActive()
                for n in entry.liveElements where n !== self { n.requestLayout(approachOnly: true) }
            }
            if gesture.isHandoffActive {
                handedOff = entry.lastBounds.map { gesture.handedOff($0, scope.root) }
                entry.gesture = nil
            } else if !gesture.isMutating {
                entry.gesture = nil
            }
        }
        // A target that is still in the tree and shown keeps the role (Compose takes the first): two shown elements of one key would pass it back and forth.
        let owned = spec.visible() && entry.target.map { $0 !== self && $0.rootOwner != nil && $0.sharedElement(in: scope)?.visible() == true } == true
        if spec.visible() && !owned {
            if entry.target !== self || handedOff != nil {
                // A new visible element: animate from where the previous one was drawn (Compose: the match must
                // be in the layout at the same time). Or from where a gesture left this one.
                let previous = entry.target
                let removed = entry.targetRemoved ? entry.drawnBounds : nil
                entry.target = self
                entry.targetRemoved = false
                var from = handedOff?.from ?? (previous?.rootOwner != nil ? entry.lastBounds : removed)
                // A seekable transition that is at rest has been snapped there.
                let snapped = spec.transition.map { $0.isSeekable && $0.isSettled } ?? false
                // Compose's obtainBoundsFromLastTarget: with no element visible before, from where the other one is laid out,
                // drawn or not.
                if from == nil && previous == nil && !entry.animating { from = entry.boundsOfFirstPlaced(for: self, in: scope) }
                if snapped {
                    if entry.animating { scope.finish(entry) }
                } else if let from, from != la || handedOff != nil {
                    let now = scrollMotion(to: scope.root)
                    if !entry.animating {
                        entry.anim.reset(to: from); entry.initialMotion = now
                    } else {                // what has been scrolled so far carries over to the new target
                        entry.initialMotion = CGPoint(x: now.x - (entry.motion.x - entry.initialMotion.x),
                                                      y: now.y - (entry.motion.y - entry.initialMotion.y))
                    }
                    entry.motion = now
                    entry.animating = true
                    #if os(Android) || os(Linux)
                    // As Compose, the bounds are a value of the transition: currentState waits for them.
                    if let t = spec.transition, !t.isSeekable { SharedBoundsHold.hold(t, entry) }
                    #endif
                    if let h = handedOff, h.velocity != .zero || h.sizeVelocity != .zero {
                        entry.momentum = SharedElementEntry.Momentum(velocity: h.velocity, sizeVelocity: h.sizeVelocity)
                    }
                    entry.stopSeeking()
                    if let t = spec.transition, t.isSeekable {
                        entry.seek = SharedSeek(entry, t, from: from, to: la, spec: spec.boundsTransform.transform(from, la))
                    }
                    scope.updateActive()
                    for n in entry.liveElements where n !== self { n.requestLayout(approachOnly: true) }
                }
            }
            if entry.target === self {
                var target = la
                if entry.animating {
                    entry.motion = scrollMotion(to: scope.root)
                    target.origin.x -= entry.motion.x - entry.initialMotion.x
                    target.origin.y -= entry.motion.y - entry.initialMotion.y
                }
                entry.targetBounds = target; entry.anim.targetPosition = target.origin; entry.anim.targetSize = target.size
                entry.transform = spec.boundsTransform
                entry.seek?.retarget(target)
            }
        }
        if let seek = entry.seek, seek.isOver { scope.finish(entry) }
        guard entry.animating, let bounds = entry.currentBounds else {
            // While a gesture moves it: the visible element over everything, the one that is only prepared not at all.
            if entry.gestured && !spec.visible() && spec.renderOnlyWhenVisible {
                scope.setRender(self, .hidden)
            } else if entry.gestured && spec.renderInOverlay {
                scope.setRender(self, .overlay(spec.zIndexInOverlay))
            } else {
                scope.setRender(self, .normal)
            }
            setSharedScale(nil)
            return measureChain(k + 1, c, ctx)
        }
        let isTarget = entry.target === self
        if !isTarget && spec.renderOnlyWhenVisible && !entry.targetRemoved {
            scope.setRender(self, .hidden)
            setSharedScale(nil)
            return measureChain(k + 1, c, ctx)
        }
        scope.setRender(self, spec.renderInOverlay ? .overlay(spec.zIndexInOverlay) : .normal)
        switch spec.resizeMode {
        case .remeasureToBounds:
            _ = measureChain(k + 1, Constraints.fixed(width: max(0, bounds.width + entry.momentumSize.width),
                                                      height: max(0, bounds.height + entry.momentumSize.height)), ctx)
        case .scaleToBounds:
            _ = measureChain(k + 1, Constraints.fixed(width: la.width, height: la.height), ctx)
        }
        return c.constrain(spec.placeHolderSize.calculateSize(la.size, bounds.size))
    }

    /// Approach placement: steps the bounds animation (target element) and returns the content offset that puts
    /// it at the animated position (`current`: the element's position in scope coordinates, `inNode`: in this node, whose layer
    /// scales it: an offset or padding outside the element isn't scaled with it).
    func placeShared(_ k: Int, _ spec: SharedElementSpec, current: CGPoint, inNode o: CGPoint) -> CGPoint {
        let entry = spec.state.entry
        guard entry.isRegistered(self) else { return .zero }
        let isTarget = entry.target === self
        guard entry.animating, sharedRender != .hidden, lookaheadScopeNode != nil else {
            setSharedCrop(spec, nil)
            if isTarget, entry.gestured, let gesture = entry.gesture, gesture.isMutating, let rest = entry.lastBounds {
                // Drawn in the overlay, outside the layer that the gesture moves: it gets the same transform itself.
                let to = gesture.transformed(rest, scale: gesture.activeScale, offset: gesture.activeOffset, spec.state.scope.root)
                if sharedRender != .normal {
                    let scale = CGFloat(gesture.activeScale)
                    setSharedScale((ScaleFactor(scale, scale), CGPoint(x: to.minX - current.x + o.x * (1 - scale), y: to.minY - current.y + o.y * (1 - scale))))
                }
                return .zero
            }
            // Where it rests, without what a gesture does to it: the overlay and the handoff add that themselves
            // (Compose keeps the lookahead bounds, which a gesture never moves).
            let moved = spec.state.config.permitTransformDuringDeferredTransition && spec.mutableTransformState?.isMutating == true
            if isTarget && !moved { entry.lastBounds = CGRect(origin: current, size: k < chainSizes.count ? chainSizes[k] : measured) }
            return .zero
        }
        // One step per frame, by whichever element of the entry is placed first.
        if sharedRender != .normal { setSharedCrop(spec, nil) }
        let now = animationTime
        if entry.seek == nil, entry.lastStep != now {
            entry.lastStep = now
            entry.stepMomentum(now: now)
            if !entry.anim.step(entry.transform, now: now), entry.momentum == nil { spec.state.scope.finish(entry) }
        }
        if entry.animating {
            if entry.seek == nil { for n in entry.liveElements where n.sharedRender != .hidden { n.requestApproachFrame() } }
            let scope = spec.state.scope
            entry.clipPath = spec.clipInOverlay.getClipPath(spec.state, self, entry.drawnBounds ?? .zero, layoutDirection)
            scope.root?.innermostLayer?.markDirty()         // the overlay's clip follows
        }
        guard let b = entry.drawnBounds else { return .zero }
        if isTarget { entry.lastBounds = b }
        switch spec.resizeMode {
        case .remeasureToBounds:
            setSharedScale(nil)
            return CGPoint(x: b.minX - current.x, y: b.minY - current.y)
        case let .scaleToBounds(contentScale, alignment):
            // Content keeps its lookahead size and is scaled into the animated bounds about the element's top-left.
            let src = lookaheadElements[k]?.size ?? b.size
            let f = src.width > 0 && src.height > 0 ? contentScale.computeScaleFactor(src, b.size) : ScaleFactor(1, 1)
            let scaled = CGSize(width: src.width * f.scaleX, height: src.height * f.scaleY)
            let at = alignment.align(scaled, b.size)
            setSharedScale((f, CGPoint(x: b.minX + at.x - current.x + o.x * (1 - f.scaleX), y: b.minY + at.y - current.y + o.y * (1 - f.scaleY))))
            // ContentScale.Crop outside the overlay: the layer itself cuts off what reaches past the bounds (the overlay clips
            // by cropPath).
            if contentScale == .crop && sharedRender == .normal && f.scaleX > 0 && f.scaleY > 0 {
                setSharedCrop(spec, CGRect(x: o.x - at.x / f.scaleX, y: o.y - at.y / f.scaleY, width: b.width / f.scaleX, height: b.height / f.scaleY))
            }
            return .zero
        }
    }

    /// How far the scrolling around this node, up to the scope, has moved it.
    func scrollMotion(to root: LayoutNode?) -> CGPoint {
        var o = CGPoint.zero
        var placed: LayoutNode? = self
        while let x = placed, x !== root {
            if let m = x.motionOffset { o.x += m.x; o.y += m.y }
            placed = x.parent
        }
        var up = parent
        while let x = up, x !== root {
            if case .lazyColumn = x.kind, let host = x.lazyHost, let state = host.state {
                if host.vertical { o.y += state.motionShift } else { o.x += state.motionShift }
            }
            for case let .scroll(state, vertical) in x.modifier.elements {
                let v = PixelGrid.round((state.isMirrored ? (state.limit.isFinite ? state.limit : 0) - state.value : state.value) - state.overscrollDisplacement)
                if vertical { o.y -= v } else { o.x -= v }
            }
            up = x.parent
        }
        return o
    }

    /// Clips the isolation layer to `rect` while a Crop draws in place; nil takes the clip back.
    private func setSharedCrop(_ spec: SharedElementSpec, _ rect: CGRect?) {
        guard rect != nil || spec.cropsInPlace, let iso = isolationLayer ?? { if rect != nil { isolate() }; return isolationLayer }() else { return }
        spec.cropsInPlace = rect != nil
        var p = iso.props
        p.clip = rect != nil
        p.shape = rect.map { r in GenericShape { path, _, _ in path.addRect(r) } } ?? .rectangle
        iso.props = p
        requestDraw()
    }

    /// ScaleToBounds: scale + translation on the node's isolation layer (nil resets it).
    func setSharedScale(_ v: (ScaleFactor, CGPoint)?) {
        guard let iso = isolationLayer else { return }
        var p = iso.props
        let (sx, sy, tx, ty) = v.map { ($0.0.scaleX, $0.0.scaleY, $0.1.x, $0.1.y) } ?? (1, 1, 0, 0)
        guard p.scaleX != sx || p.scaleY != sy || p.translationX != tx || p.translationY != ty else { return }
        p.scaleX = sx; p.scaleY = sy; p.translationX = tx; p.translationY = ty
        p.transformOrigin = TransformOrigin(0, 0)
        iso.props = p
        requestDraw()
    }
}
#endif
