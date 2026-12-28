#if canImport(UIKit)
import UIKit

// Compose's AndroidView / UIKitView: a native view embedded in the composition. The view is a subview of
// the ComposeView, framed to the element after each layout and clipped to its clipping ancestors.
// Compat note: native views draw above the Metal layer (Compose Multiplatform's default
// "interop on top" mode), so composables can't overlap them.

/// Compose Multiplatform's `UIKitInteropProperties`. `placedAsOverlay` (default here, by decision: native views
/// stay above Compose content) puts the view above everything Compose draws except Popups / Dialogs. `false`
/// places it behind Compose: Compose draws over it and cuts a transparent hole where the view should show
/// (CMP's default), so composables can overlap native views (controls over video, map pins, badges).
public struct UIKitInteropProperties: Equatable {
    public var placedAsOverlay: Bool
    public init(placedAsOverlay: Bool = true) { self.placedAsOverlay = placedAsOverlay }
    /// How far a native view may draw outside its element before the container clips it (points).
    public static var overflowMargin: CGFloat = 24
}

/// The clipping container of an embedded native view (ComposeView finds interop views by this type).
final class InteropContainerView: UIView {
    var placedAsOverlay = true
    /// Set while `LocalInteropVisible` is false (an unselected tab).
    var hiddenByComposition = false
    /// The element's layout node (draw order, touch routing, overlay membership).
    @WeakNode var anchor: LayoutNode?
    /// Layout-space frame of the container and of the native view inside it (from the last placement);
    /// `followLayers` applies the ancestors' graphicsLayer translation / alpha on top of it every frame.
    var layoutFrame: CGRect = .zero
    var viewFrame: CGRect = .zero
    /// `LocalInteropCover`: the root-space area drawn above this content (an incoming navigation page).
    var cover: (() -> CGRect?)?
    var onWindow: (() -> Void)?
    override func didMoveToWindow() { super.didMoveToWindow(); if window != nil { onWindow?() } }
    /// The container only clips: touches on it (not on the native view) fall through to Compose.
    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        let v = super.hitTest(point, with: event)
        return v === self ? nil : v
    }
}

/// Ties the element's layout node to its container.
final class InteropAnchorNode: ModifierNode {
    weak var container: InteropContainerView?
    init(_ c: InteropContainerView) { container = c }
    override func onAttach() { container?.anchor = owner; (owner?.rootOwner as? ComposeView)?.interopChanged() }
    override func onDetach() { (owner?.rootOwner as? ComposeView)?.interopChanged() }
}

struct InteropAnchorElement: ModifierNodeElement {
    let container: InteropContainerView
    func create() -> InteropAnchorNode { InteropAnchorNode(container) }
    func update(_ node: InteropAnchorNode) { node.container = container; container.anchor = node.owner }
    static func == (a: Self, b: Self) -> Bool { a.container === b.container }
    func hash(into h: inout Hasher) { h.combine(ObjectIdentifier(container)) }
}

/// Views with an `onReset` that wait for the next use (ViewFactoryHolder's on Android).
enum KeptNativeViews {
    nonisolated(unsafe) private static var kept: [KeptKey: [(view: UIView, release: () -> Void)]] = [:]
    /// How many holders wait for a view from content that is being reused.
    nonisolated(unsafe) private static var awaited: [KeptKey: Int] = [:]
    private static let mostKept = 7

    static func take<V: UIView>(_ key: KeptKey) -> V? {
        guard let last = kept[key]?.popLast() else { return nil }
        if let view = last.view as? V { return view }
        last.release()
        return nil
    }
    static func await(_ key: KeptKey) { awaited[key, default: 0] += 1 }
    static func arrived(_ key: KeptKey) { awaited[key] = nil }
    /// One that waited, or was handed a view, no longer does; whether there was one.
    static func handOn(_ key: KeptKey) -> Bool {
        guard let n = awaited[key], n > 0 else { return false }
        awaited[key] = n > 1 ? n - 1 : nil
        return true
    }
    static func hasRoom(_ key: KeptKey) -> Bool { (kept[key]?.count ?? 0) < mostKept }
    static func keep(_ key: KeptKey, _ view: UIView, _ release: @escaping () -> Void) { kept[key, default: []].append((view, release)) }
    /// The lazy layout left, or with nil the content outside of any: nothing of its is used again.
    static func release(of owner: ObjectIdentifier?) {
        guard !kept.isEmpty else { return }
        for key in Array(kept.keys) where key.owner == owner { kept.removeValue(forKey: key)?.forEach { $0.release() } }
    }
}

final class UIKitViewHolder<V: UIView>: RememberObserver {
    /// Made with the holder; while content is reused, once the holders before it have handed theirs back.
    private(set) var view: V?
    private let key: KeptKey
    private var make: (() -> V)?, gone = false
    /// Only lazy layouts reuse (they are what gives a PinnableContainer).
    var reusable = false
    var onReset: ((V) -> Void)?
    let container = InteropContainerView()          // clips the native view to the visible part of the element
    var onRelease: ((V) -> Void)?
    var update: (V) -> Void = { _ in }
    /// The native view's own fitting size after `update` (AndroidView measures its view): used for any
    /// dimension the modifier leaves unconstrained (wrap content).
    let fit = mutableStateOf(CGSize.zero)
    init(_ key: KeptKey, _ factory: @escaping () -> V, reusing: Bool) {
        self.key = key
        container.clipsToBounds = true
        if reusing { KeptNativeViews.await(key); make = factory } else { take(factory) }
        // Some controls want another size once they are in a window: the compact date picker 2 points more, or it shortens its date.
        container.onWindow = { [weak self] in
            guard let self, let view = self.view else { return }
            view.layoutIfNeeded()
            self.measureFit(view)
        }
    }
    private func take(_ factory: () -> V) {
        // What `factory` reads does not recompose the caller.
        let v: V = KeptNativeViews.take(key) ?? Snapshot.withoutReadObservation { factory() }
        view = v
        container.addSubview(v)
    }
    /// `update` runs again when state it read changes, also when nothing recomposes (as AndroidView's).
    func runUpdate() {
        guard let view else { return }
        ModifierNodeObserver.shared.observer.observeReads(self, onValueChangedForScope: { $0.runUpdate() }) { update(view) }
        measureFit(view)
    }
    private func measureFit(_ view: V) {
        let f = MainActor.assumeIsolated { nativeFittingSize(view) }
        if f != fit.value { fit.value = f }
    }
    func onRemembered() {
        guard let make else { return }
        self.make = nil
        // Everything that leaves in this pass has been forgotten by now.
        KeptNativeViews.arrived(key)
        take(make)
    }
    func onForgotten() {
        guard !gone else { return }
        gone = true
        ModifierNodeObserver.shared.observer.clear(self)
        container.removeFromSuperview()
        let handedOn = KeptNativeViews.handOn(key)
        guard let v = view else { return }      // never made: abandoned before it was remembered
        if let onReset, handedOn || reusable && KeptNativeViews.hasRoom(key) {
            v.removeFromSuperview()
            onReset(v)
            KeptNativeViews.keep(key, v) { [onRelease] in onRelease?(v) }
        } else { onRelease?(v) }
    }
    func onAbandoned() { onForgotten() }
}

/// False inside content that stays composed but is not shown (an unselected tab, a page kept under a
/// navigation stack): native views there hide, since they are not drawn by Compose and would otherwise stay
/// at their last position on screen.
public let LocalInteropVisible = compositionLocalOf { true }

/// The root-space area that Compose content draws over this content, if any (the page sliding in over the
/// one below in a NavigationStack). Native views are placed above Compose, so they are cut where they
/// would otherwise float over it. Evaluated every frame (read state inside, not in composition).
public let LocalInteropCover = staticCompositionLocalOf { Optional<() -> CGRect?>.none }

/// The native view's own size within `available` (AndroidView's measure): its intrinsic size where it has one
/// (controls, labels, the compact date picker), else `sizeThatFits` — which wraps text to the width.
/// (`systemLayoutSizeFitting` is no use here: hosted views use autoresizing masks, so it returns the frame.)
@MainActor func nativeFittingSize(_ v: UIView, _ available: CGSize = CGSize(width: 100_000, height: 100_000)) -> CGSize {
    let i = v.intrinsicContentSize
    if i.width > 0, i.height > 0, i.width <= available.width { return i }      // wider than offered: a label wraps
    // No intrinsic width: controls (the compact UIDatePicker) report their own size when asked to compress;
    // text and scroll views wrap to the width they're offered.
    var w = min(i.width, available.width)
    if w <= 0 {
        let compressed = v is UIScrollView ? 0 : v.sizeThatFits(.zero).width
        w = compressed > 0 && compressed < available.width ? compressed : v.sizeThatFits(available).width
    }
    let h = i.height > 0 && i.width <= available.width ? i.height : v.sizeThatFits(CGSize(width: max(1, w), height: available.height)).height
    return CGSize(width: max(0, w), height: max(0, h))
}

/// Compose's `UIKitView(factory, modifier, update, onReset, onRelease, properties)`.
///
/// With `onReset`, a view that leaves with its row of a lazy list or its page of a pager, or whose `ReusableContent` changes its
/// key, is kept for the next one from the same place in the code; anywhere else it is released. `onReset` has to put it back to
/// how `factory` made it. `onRelease` runs when it isn't needed any more.
public func UIKitView<V: UIView>(factory: @escaping () -> V, modifier: Modifier = .empty,
                                 update: @escaping (V) -> Void = { _ in },
                                 onReset: ((V) -> Void)? = nil,
                                 onRelease: @escaping (V) -> Void = { _ in },
                                 properties: UIKitInteropProperties = UIKitInteropProperties(),
                                 file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    guard let c = Composer.current else { return }
    let key = siteKey(file, line, column)
    // ReusableContent with a new key, or a reused row: a view from before may be handed on.
    let reusing = c.reusing && onReset != nil, pinnable = LocalPinnableContainer.current
    let owner = reuseOwner(pinnable).map { ObjectIdentifier($0) }
    let holder = c.rememberImpl(key &+ 1, keys: []) { UIKitViewHolder<V>(KeptKey(site: key, owner: owner), factory, reusing: reusing) }
    holder.onRelease = onRelease; holder.onReset = onReset
    let host = LocalView.current as? ComposeView
    let container = holder.container
    let overlay = properties.placedAsOverlay
    let shown = LocalInteropVisible.current
    let cover = LocalInteropCover.current
    // Weakly: an item composed ahead of time keeps its effects until it is shown, and the view owns it.
    SideEffect { [weak host] in
        container.cover = cover
        if container.hiddenByComposition != !shown {
            container.hiddenByComposition = !shown
            container.isHidden = !shown || container.frame.isEmpty
            host?.interopChanged()
        }
        if container.placedAsOverlay != overlay { container.placedAsOverlay = overlay; host?.interopChanged() }
        holder.reusable = pinnable != nil
        holder.update = update
        holder.runUpdate()
    }
    let fit = holder.fit
    // Behind Compose: clear this element's area in Compose's layer so the native view shows through;
    // whatever Compose draws later (above) covers it.
    let hole: Modifier = overlay ? .empty : Modifier.drawBehind(file: file, line: line, column: column &+ 5) { s in
        s.drawRect(Color(0, 0, 0, 1), blendMode: .clear)
    }
    // Wrap content: a dimension the modifier doesn't fix takes the native view's fitting size (within the
    // constraints), as AndroidView measures its View.
    let wrap = Modifier.layout(file: file, line: line, column: column &+ 9) { m, c in
        _ = fit.value                                   // re-measure when update() changes the view
        let avail = CGSize(width: c.hasBoundedWidth ? c.maxW : 100_000, height: c.hasBoundedHeight ? c.maxH : 100_000)
        let f = holder.view.map { view in MainActor.assumeIsolated { nativeFittingSize(view, avail) } } ?? .zero
        let w = c.hasFixedWidth ? c.minW : c.constrainWidth(ceil(f.width))
        let h = c.hasFixedHeight ? c.minH : c.constrainHeight(ceil(f.height))
        // The anchor/positioning modifiers after this one must see the wrapped size, not an empty Box's.
        let p = m.measure(.fixed(width: w, height: h))
        return layout(w, h) { _ in p.place(x: 0, y: 0) }
    }
    Box(modifier.then(wrap).then(InteropAnchorElement(container: container)).then(hole)
        .onGloballyPositioned(file: file, line: line, column: column &+ 7) { [weak host] coords in
        guard let host else { return }
        if container.superview !== host { host.addSubview(container); host.interopChanged() }
        // Native controls draw past their frame (iOS 26 switch/slider thumbs swell into glass lenses, shadows):
        // the container extends a margin around the element and clips only where an ancestor clips.
        let visible = host.visibleRect(of: coords.layoutRect.insetBy(dx: -UIKitInteropProperties.overflowMargin,
                                                                        dy: -UIKitInteropProperties.overflowMargin),
                                       tag: ObjectIdentifier(holder))
        container.layoutFrame = visible
        container.viewFrame = CGRect(x: coords.layoutRect.minX - visible.minX, y: coords.layoutRect.minY - visible.minY,
                                     width: coords.size.width, height: coords.size.height)
        host.followLayers(container)
    }, file: file, line: line, column: column)
}

/// Popups and Dialogs above UIKit interop views (the agreed default: native views stay above Compose content,
/// overlays go above both). A transparent Metal layer that draws only the overlay layers; it takes no touches
/// (ComposeView.hitTest routes overlay touches to Compose).
final class OverlayHostView: UIView {
    override class var layerClass: AnyClass { CAMetalLayer.self }
    var metalLayer: CAMetalLayer { layer as! CAMetalLayer }

    init(renderer: MetalRenderer) {
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        isOpaque = false
        backgroundColor = .clear
        metalLayer.device = renderer.device
        metalLayer.pixelFormat = renderer.transparentPixelFormat
        if metalLayer.pixelFormat == .rgba16Float {
            metalLayer.colorspace = CGColorSpace(name: CGColorSpace.extendedSRGB)
        }
        metalLayer.isOpaque = false
        metalLayer.framebufferOnly = true
        metalLayer.contentsGravity = .topLeft
    }
    required init?(coder: NSCoder) { fatalError() }

    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? { nil }
}

extension ComposeView {
    var interopContainers: [InteropContainerView] { subviews.compactMap { $0 as? InteropContainerView } }

    /// Overlays render in the overlay host when native views could cover them.
    var usesOverlayHost: Bool {
        !overlayNodes.isEmpty && interopContainers.contains { !$0.isHidden }
    }

    /// Compose content renders in the (transparent) content host, above behind-placed native views.
    var usesContentHost: Bool { interopContainers.contains { !$0.placedAsOverlay } }

    /// A native view was added, removed or changed placement: restack before the next draw.
    func interopChanged() { interopOrderDirty = true; onDrawRequested() }

    /// Is `node` inside a Popup / Dialog?
    func overlayRoot(of node: LayoutNode?) -> Bool {
        var n = node
        while let x = n { if x.overlay != nil { return true }; n = x.parent }
        return false
    }

    /// Interop containers in Compose draw order (zIndex, then placement order), root first, then overlays.
    func interopDrawOrder() -> [InteropContainerView] {
        let byNode = Dictionary(interopContainers.compactMap { c in c.anchor.map { (ObjectIdentifier($0), c) } },
                                uniquingKeysWith: { a, _ in a })
        guard byNode.count > 1 else { return Array(byNode.values) }      // one view: no order to find
        var out: [InteropContainerView] = []
        func visit(_ n: LayoutNode) {
            if let c = byNode[ObjectIdentifier(n)] { out.append(c) }
            for ch in n.drawOrder { visit(ch) }
        }
        visit(rootNode)
        for o in overlayNodes { visit(o) }
        return out
    }

    /// Stacks the subviews: behind-placed native views, the content host, on-top native views, the overlay
    /// host, then native views inside Popups / Dialogs — each group in Compose draw order.
    func restackInterop() {
        guard interopOrderDirty else { return }
        interopOrderDirty = false
        let ordered = interopDrawOrder()
        let inOverlay = ordered.filter { overlayRoot(of: $0.anchor) }
        let main = ordered.filter { !overlayRoot(of: $0.anchor) }
        var stack: [UIView] = main.filter { !$0.placedAsOverlay }
        if let h = contentHost { stack.append(h) }
        stack += main.filter { $0.placedAsOverlay }
        if let h = overlayHost { stack.append(h) }
        stack += inOverlay
        let current = subviews.filter { v in stack.contains { $0 === v } }
        guard !current.elementsEqual(stack, by: ===) else { return }
        for v in stack { bringSubviewToFront(v) }
    }

    /// The transparent layer Compose draws into while behind-placed native views exist.
    func updateContentHost(_ on: Bool) -> OverlayHostView? {
        guard on else {
            if contentHost != nil { contentHost?.removeFromSuperview(); contentHost = nil; interopOrderDirty = true }
            return nil
        }
        if contentHost == nil { contentHost = OverlayHostView(renderer: renderer); addSubview(contentHost!); interopOrderDirty = true }
        let host = contentHost!
        host.frame = bounds
        host.contentScaleFactor = contentScaleFactor
        let size = metalLayerDrawableSize
        if host.metalLayer.drawableSize != size { host.metalLayer.drawableSize = size }
        return host
    }

    /// Touch on a behind-placed native view, but a Compose handler drawn above it (not one of its ancestors)
    /// is under the finger: Compose takes it.
    func composeAbove(_ native: InteropContainerView, at p: CGPoint) -> Bool {
        guard let anchor = native.anchor else { return false }
        for t in pointerDispatcher.targets(at: p) {
            guard let n = t.layoutNode else { continue }
            if n === anchor || anchor.isDescendant(of: n) { continue }   // the element itself or an ancestor
            return true
        }
        return false
    }

    /// Keeps the overlay host above the interop views, sized to the drawable; removes it when unused.
    func updateOverlayHost(_ on: Bool) -> OverlayHostView? {
        guard on else {
            if overlayHost != nil { overlayHost?.removeFromSuperview(); overlayHost = nil; interopOrderDirty = true }
            return nil
        }
        if overlayHost == nil { overlayHost = OverlayHostView(renderer: renderer); addSubview(overlayHost!); interopOrderDirty = true }
        let host = overlayHost!
        host.frame = bounds
        host.contentScaleFactor = contentScaleFactor
        let size = metalLayerDrawableSize
        if host.metalLayer.drawableSize != size { host.metalLayer.drawableSize = size }
        return host
    }

    /// Touches on an overlay (or anywhere while a modal one is up) belong to Compose, not to a native view
    /// underneath.
    /// The interop container `v` belongs to, if any.
    func interopContainer(of v: UIView) -> InteropContainerView? {
        var x: UIView? = v
        while let c = x, c !== self { if let ic = c as? InteropContainerView { return ic }; x = c.superview }
        return nil
    }

    private static func isDrag(_ g: UIGestureRecognizer) -> Bool {
        #if os(tvOS)
        return g is UIPanGestureRecognizer
        #else
        return g is UIPanGestureRecognizer || g is UIPinchGestureRecognizer
        #endif
    }

    /// The page's scroll and a native view under the finger share a touch as in UIScrollView: a swipe scrolls the page (and
    /// cancels the button it started on), unless the view scrolls or drags that way itself.
    /// `held`: seconds between touch-down and this moment.
    func nativeKeepsDrag(_ v: UIView, horizontal: Bool, held: TimeInterval) -> Bool {
        guard let container = interopContainer(of: v) else { return false }
        var x: UIView? = v, control = false
        while let c = x, c !== container {
            // Followed the finger from the start, or after the 150 ms UIScrollView waits before a control gets its touch.
            #if os(tvOS)
            if c is UISegmentedControl { return horizontal || held > 0.15 }
            #else
            if c is UISlider || c is UISwitch || c is UISegmentedControl { return horizontal || held > 0.15 }
            if c is UIPickerView { return true }
            #endif
            // A button's own recognizers (a date picker's button has a pan) don't take the page's swipe.
            if c is UIControl { control = true }
            if let s = c as? UIScrollView {
                let i = s.adjustedContentInset
                let room = horizontal ? s.contentSize.width + i.left + i.right > s.bounds.width + 0.5 || s.alwaysBounceHorizontal
                                      : s.contentSize.height + i.top + i.bottom > s.bounds.height + 0.5 || s.alwaysBounceVertical
                if s.isScrollEnabled, room { return true }
                if c is UITextInput { return false }         // text that doesn't scroll: its selection gestures need a long press first
            } else if !control, !(c is UITextInput || c.superview is UITextInput), c.gestureRecognizers?.contains(where: { $0.isEnabled && Self.isDrag($0) }) == true {
                return true         // maps, drawing canvases
            }
            x = c.superview
        }
        return false
    }

    func overlayOwnsPoint(_ p: CGPoint) -> Bool {
        let overlays = overlayNodes
        guard !overlays.isEmpty else { return false }
        if overlays.last?.overlay?.focusable == true { return true }
        return overlays.contains { $0.frame.contains(p) }
    }

    /// Places a native view where Compose draws its element this frame: the layout position moved by the
    /// ancestors' graphicsLayer translation (a page sliding in or out, an offset animation), faded by their
    /// alpha, and cut by `LocalInteropCover`. Layer-only changes don't re-run onGloballyPositioned, so this
    /// runs before every draw too.
    func followLayers(_ c: InteropContainerView) {
        guard let view = c.subviews.first else { return }
        var dx: CGFloat = 0, dy: CGFloat = 0, alpha: CGFloat = 1
        var n = c.anchor, placed = true
        while let node = n {
            if !node.isPlaced { placed = false }      // composed but no longer placed: not on screen
            // The isolation layer, then the slots' layers, without an array for them at every frame.
            var k = -1
            while k < node.slots.count {
                let found = k < 0 ? node.isolationLayer : node.slots[k]?.layer
                k += 1
                guard let layer = found else { continue }
                let p = layer.resolvedProps()
                dx += p.translationX; dy += p.translationY; alpha *= CGFloat(p.alpha)
            }
            n = node.parent
        }
        var frame = c.layoutFrame.offsetBy(dx: dx, dy: dy).intersection(bounds)
        if let node = c.anchor { frame = frame.intersection(SemanticsGeometry.clipInRoot(of: node)) }
        if let covered = c.cover?(), !frame.isNull, covered.intersects(frame) {
            // Cut along the cover's leading edge (pages slide horizontally); fully covered: nothing left.
            if covered.minX > frame.minX { frame.size.width = covered.minX - frame.minX }
            else if covered.maxX < frame.maxX { frame = CGRect(x: covered.maxX, y: frame.minY, width: frame.maxX - covered.maxX, height: frame.height) }
            else { frame = .null }
        }
        let hidden = !placed || frame.isNull || frame.isEmpty || alpha <= 0.001 || c.hiddenByComposition
        if c.isHidden != hidden { c.isHidden = hidden }
        guard !hidden else { return }
        let origin = c.layoutFrame.origin
        if c.frame != frame { c.frame = frame }
        let vf = c.viewFrame.offsetBy(dx: origin.x + dx - frame.minX, dy: origin.y + dy - frame.minY)
        if view.frame != vf { view.frame = vf }
        if c.alpha != alpha { c.alpha = alpha }
    }

    /// The part of `rect` inside the view's bounds; `followLayers` cuts it by the clips and scroll containers around it.
    func visibleRect(of rect: CGRect, tag: ObjectIdentifier) -> CGRect {
        rect.intersection(bounds)
    }
}
#endif
