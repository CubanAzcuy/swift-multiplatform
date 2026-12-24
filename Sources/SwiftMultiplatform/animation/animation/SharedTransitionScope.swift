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

enum SharedRender: Equatable {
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

    /// Compose's `isTransitionActive`: some shared element's bounds are animating.
    public var isTransitionActive: Bool { active.value }

    override init() { super.init() }

    func entry(_ key: AnyHashable) -> SharedElementEntry {
        if let e = entries[key] { return e }
        let e = SharedElementEntry(key: key)
        entries[key] = e
        return e
    }

    func updateActive() {
        let a = entries.values.contains { $0.animating }
        guard a != active.value else { return }
        active.value = a
        overlayRequests.removeAll { $0.value == nil }
        for r in overlayRequests { r.value?.requestLayout(approachOnly: true) }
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

    func trackOverlay(_ node: LayoutNode, _ spec: SharedOverlaySpec) {
        if !overlayRequests.contains(where: { $0.value === node }) { overlayRequests.append(Weak(node)) }
        setRender(node, spec.renderInOverlay() ? .overlay(spec.zIndexInOverlay) : .normal)
    }

    /// Records the overlay (zIndexInOverlay, then the order nodes entered it) into the root's layer.
    func recordOverlay(into r: Recorder) {
        overlay.removeAll { $0.node.value == nil || $0.node.value?.rootOwner == nil }
        for e in overlay.sorted(by: { ($0.z, $0.order) < ($1.z, $1.order) }) {
            if let n = e.node.value, n.sharedRender != .normal, let iso = n.isolationLayer { r.addLayer(iso) }
        }
    }

    /// Compose's `rememberSharedContentState(key)`.
    public func rememberSharedContentState(key: AnyHashable, file: StaticString = #fileID, line: UInt = #line,
                                           column: UInt = #column) -> SharedContentState {
        guard let c = Composer.current else { return SharedContentState(key: key, scope: self) }
        return c.rememberImpl(siteKey(file, line, column), keys: [key]) { SharedContentState(key: key, scope: self) }
    }
}

/// Compose's SharedContentState.
public final class SharedContentState {
    public let key: AnyHashable
    unowned let scope: SharedTransitionScope
    init(key: AnyHashable, scope: SharedTransitionScope) { self.key = key; self.scope = scope }
    var entry: SharedElementEntry { scope.entry(key) }
    /// Another element with the same key is in the layout.
    public var isMatchFound: Bool { entry.liveElements.count > 1 }
}

/// All elements with one key, and the bounds animation between them.
final class SharedElementEntry {
    let key: AnyHashable
    private var elements: [Weak<LayoutNode>] = []
    weak var target: LayoutNode?
    /// Bounds the entry was last drawn at (scope coordinates).
    var lastBounds: CGRect?
    let anim = BoundsAnimation()
    var animating = false
    var targetBounds: CGRect?
    /// Spring of the visible element's boundsTransform.
    var stiffness: CGFloat = 400
    /// Frame time of the last step: every element of the entry reads one state per frame.
    var lastStep: CFTimeInterval = -1

    init(key: AnyHashable) { self.key = key }

    var liveElements: [LayoutNode] {
        elements.removeAll { $0.value == nil || $0.value?.rootOwner == nil }
        return elements.compactMap(\.value)
    }
    func register(_ n: LayoutNode) {
        if !elements.contains(where: { $0.value === n }) { elements.append(Weak(n)) }
    }
    var currentBounds: CGRect? {
        guard let p = anim.position, let s = anim.size else { return nil }
        return CGRect(origin: p, size: s)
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

    init(state: SharedContentState, visible: @escaping () -> Bool, boundsTransform: BoundsTransform,
         placeHolderSize: PlaceHolderSize, renderInOverlay: Bool, zIndexInOverlay: CGFloat, renderOnlyWhenVisible: Bool,
         resizeMode: ResizeMode) {
        self.state = state; self.visible = visible; self.boundsTransform = boundsTransform
        self.placeHolderSize = placeHolderSize; self.renderInOverlay = renderInOverlay; self.zIndexInOverlay = zIndexInOverlay
        self.renderOnlyWhenVisible = renderOnlyWhenVisible; self.resizeMode = resizeMode
    }
    public static func == (a: SharedElementSpec, b: SharedElementSpec) -> Bool { a === b }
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

// MARK: - Composables

/// Compose's `SharedTransitionLayout(modifier) { }`: a LookaheadScope whose shared elements animate between
/// contents and draw in its overlay while they do.
public func SharedTransitionLayout(_ modifier: Modifier = .empty,
                                   file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                                   content: (SharedTransitionScope) -> Void) {
    guard let c = Composer.current else { preconditionFailure("SharedTransitionLayout outside composition") }
    let key = siteKey(file, line, column)
    let scope = c.rememberImpl(key, keys: []) { SharedTransitionScope() }
    emitLookaheadRoot(key &+ 1, scope, modifier, isolate: true) { content(scope) }
}

// MARK: - Modifiers

public extension Modifier {
    /// Compose's `Modifier.sharedElement(sharedContentState, animatedVisibilityScope, boundsTransform,
    /// placeHolderSize, renderInOverlayDuringTransition, zIndexInOverlay)`: the visible element animates from
    /// the other element's bounds; the other is hidden meanwhile.
    func sharedElement(_ sharedContentState: SharedContentState, animatedVisibilityScope: AnimatedVisibilityScope,
                       boundsTransform: BoundsTransform = BoundsTransform(), placeHolderSize: PlaceHolderSize = .contentSize,
                       renderInOverlayDuringTransition: Bool = true, zIndexInOverlay: CGFloat = 0,
                       file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> Modifier {
        let t = animatedVisibilityScope.transition
        return sharedImpl(sharedContentState, visible: { t.targetState == .visible }, boundsTransform, placeHolderSize,
                          renderInOverlayDuringTransition, zIndexInOverlay, onlyVisible: true, .remeasureToBounds,
                          site: siteKey(file, line, column))
    }

    /// Compose's `Modifier.sharedElementWithCallerManagedVisibility(sharedContentState, visible, ...)`.
    func sharedElementWithCallerManagedVisibility(_ sharedContentState: SharedContentState, visible: Bool,
                                                  boundsTransform: BoundsTransform = BoundsTransform(),
                                                  placeHolderSize: PlaceHolderSize = .contentSize,
                                                  renderInOverlayDuringTransition: Bool = true, zIndexInOverlay: CGFloat = 0,
                                                  file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> Modifier {
        sharedImpl(sharedContentState, visible: { visible }, boundsTransform, placeHolderSize, renderInOverlayDuringTransition,
                   zIndexInOverlay, onlyVisible: true, .remeasureToBounds, site: siteKey(file, line, column))
    }

    /// Compose's `Modifier.sharedBounds(sharedContentState, animatedVisibilityScope, enter, exit,
    /// boundsTransform, resizeMode, placeHolderSize, renderInOverlayDuringTransition, zIndexInOverlay)`:
    /// both contents draw in the animating bounds, crossfading with `enter` / `exit`.
    func sharedBounds(_ sharedContentState: SharedContentState, animatedVisibilityScope: AnimatedVisibilityScope,
                      enter: EnterTransition = fadeIn(), exit: ExitTransition = fadeOut(),
                      boundsTransform: BoundsTransform = BoundsTransform(),
                      resizeMode: ResizeMode = .ScaleToBounds(.fillWidth, .center),
                      placeHolderSize: PlaceHolderSize = .contentSize,
                      renderInOverlayDuringTransition: Bool = true, zIndexInOverlay: CGFloat = 0,
                      file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> Modifier {
        let t = animatedVisibilityScope.transition
        let site = siteKey(file, line, column)
        return sharedImpl(sharedContentState, visible: { t.targetState == .visible }, boundsTransform, placeHolderSize,
                          renderInOverlayDuringTransition, zIndexInOverlay, onlyVisible: false, resizeMode, site: site)
            .then(animatedVisibilityScope.animateEnterExit(enter: enter, exit: exit, label: "sharedBounds",
                                                           file: file, line: line, column: column + 100_000))
    }

    /// Compose's `Modifier.renderInSharedTransitionScopeOverlay(renderInOverlay, zIndexInOverlay)`: draws this
    /// content above the shared elements while `renderInOverlay()` (default: while a transition is active).
    func renderInSharedTransitionScopeOverlay(_ scope: SharedTransitionScope, zIndexInOverlay: CGFloat = 0,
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

    /// Compose's `Modifier.skipToLookaheadSize()`: while a transition is active, measure at the lookahead size.
    func skipToLookaheadSize(_ scope: SharedTransitionScope) -> Modifier { adding(.skipToLookaheadSize(scope)) }

    private func sharedImpl(_ state: SharedContentState, visible: @escaping () -> Bool, _ boundsTransform: BoundsTransform,
                            _ placeHolderSize: PlaceHolderSize, _ overlay: Bool, _ z: CGFloat, onlyVisible: Bool,
                            _ resize: ResizeMode, site: Int) -> Modifier {
        let spec: SharedElementSpec
        if let c = Composer.current {
            spec = c.rememberImpl(site, keys: [state.key]) {
                SharedElementSpec(state: state, visible: visible, boundsTransform: boundsTransform, placeHolderSize: placeHolderSize,
                                  renderInOverlay: overlay, zIndexInOverlay: z, renderOnlyWhenVisible: onlyVisible, resizeMode: resize)
            }
            spec.visible = visible; spec.boundsTransform = boundsTransform; spec.placeHolderSize = placeHolderSize
            spec.renderInOverlay = overlay; spec.zIndexInOverlay = z; spec.resizeMode = resize
        } else {
            spec = SharedElementSpec(state: state, visible: visible, boundsTransform: boundsTransform, placeHolderSize: placeHolderSize,
                                     renderInOverlay: overlay, zIndexInOverlay: z, renderOnlyWhenVisible: onlyVisible, resizeMode: resize)
        }
        return adding(.sharedBounds(spec))
    }
}

// MARK: - Layout

extension LayoutNode {
    /// Approach measure of a shared element at chain index `k`.
    func measureShared(_ k: Int, _ spec: SharedElementSpec, _ c: Constraints, _ ctx: MeasureContext) -> CGSize {
        let scope = spec.state.scope
        let entry = spec.state.entry
        entry.register(self)
        guard lookaheadScopeNode != nil, let la = lookaheadElements[k] else {
            scope.setRender(self, .normal)
            return measureChain(k + 1, c, ctx)
        }
        if spec.visible() {
            if entry.target !== self {
                // A new visible element: animate from where the previous one was drawn (Compose: the match must
                // be in the layout at the same time).
                let previous = entry.target
                entry.target = self
                if let p = previous, p.rootOwner != nil, let from = entry.lastBounds, from != la {
                    if !entry.animating { entry.anim.position = from.origin; entry.anim.size = from.size
                                          entry.anim.velocity = .zero; entry.anim.sizeVelocity = .zero; entry.anim.lastTime = 0 }
                    entry.animating = true
                    scope.updateActive()
                    for n in entry.liveElements where n !== self { n.requestLayout(approachOnly: true) }
                }
            }
            if entry.target === self {
                entry.targetBounds = la; entry.anim.targetPosition = la.origin; entry.anim.targetSize = la.size
                entry.stiffness = spec.boundsTransform.stiffness
            }
        }
        guard entry.animating, let bounds = entry.currentBounds else {
            scope.setRender(self, .normal)
            setSharedScale(nil)
            return measureChain(k + 1, c, ctx)
        }
        let isTarget = entry.target === self
        if !isTarget && spec.renderOnlyWhenVisible {
            scope.setRender(self, .hidden)
            setSharedScale(nil)
            return measureChain(k + 1, c, ctx)
        }
        scope.setRender(self, spec.renderInOverlay ? .overlay(spec.zIndexInOverlay) : .normal)
        switch spec.resizeMode {
        case .remeasureToBounds:
            _ = measureChain(k + 1, Constraints.fixed(width: bounds.width, height: bounds.height), ctx)
        case .scaleToBounds:
            _ = measureChain(k + 1, Constraints.fixed(width: la.width, height: la.height), ctx)
        }
        switch spec.placeHolderSize {
        case .contentSize: return c.constrain(la.size)
        case .animatedSize: return c.constrain(bounds.size)
        }
    }

    /// Approach placement: steps the bounds animation (target element) and returns the content offset that puts
    /// it at the animated position (`current`: the element's position in scope coordinates).
    func placeShared(_ k: Int, _ spec: SharedElementSpec, current: CGPoint) -> CGPoint {
        let entry = spec.state.entry
        let isTarget = entry.target === self
        guard entry.animating, sharedRender != .hidden, lookaheadScopeNode != nil else {
            if isTarget { entry.lastBounds = CGRect(origin: current, size: k < chainSizes.count ? chainSizes[k] : measured) }
            return .zero
        }
        // One step per frame, by whichever element of the entry is placed first.
        let now = animationTime
        if entry.lastStep != now {
            entry.lastStep = now
            if !entry.anim.step(stiffness: entry.stiffness, now: now) {
                entry.animating = false
                entry.lastStep = -1
                spec.state.scope.updateActive()
                for n in entry.liveElements { n.requestLayout(approachOnly: true) }
            }
        }
        if entry.animating {
            for n in entry.liveElements where n.sharedRender != .hidden { n.requestApproachFrame() }
        }
        guard let b = entry.currentBounds else { return .zero }
        if isTarget { entry.lastBounds = b }
        switch spec.resizeMode {
        case .remeasureToBounds:
            setSharedScale(nil)
            return CGPoint(x: b.minX - current.x, y: b.minY - current.y)
        case let .scaleToBounds(contentScale, alignment):
            // Content keeps its lookahead size and is scaled into the animated bounds about its top-left.
            let src = lookaheadElements[k]?.size ?? b.size
            let f = src.width > 0 && src.height > 0 ? contentScale.computeScaleFactor(src, b.size) : ScaleFactor(1, 1)
            let scaled = CGSize(width: src.width * f.scaleX, height: src.height * f.scaleY)
            let at = alignment.align(scaled, b.size)
            setSharedScale((f, CGPoint(x: b.minX + at.x - current.x, y: b.minY + at.y - current.y)))
            return .zero
        }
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
