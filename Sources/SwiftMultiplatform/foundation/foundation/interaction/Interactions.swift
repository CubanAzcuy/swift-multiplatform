/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
#if canImport(UIKit)
import UIKit
import simd
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

// androidx.compose.foundation.interaction + Indication + the clickable family.
// Compose's Interaction flow becomes a synchronous observer list plus an AsyncStream view; the
// `collectIs*AsState` helpers read snapshot state the source keeps, so they cost nothing per frame.
// The default iOS indication is a highlight overlay (UITableViewCell/UIButton style), not a ripple.

// MARK: - Interactions

public protocol Interaction: AnyObject {}

public enum PressInteraction {
    public final class Press: Interaction { public let pressPosition: CGPoint; public init(pressPosition: CGPoint) { self.pressPosition = pressPosition } }
    public final class Release: Interaction { public let press: Press; public init(press: Press) { self.press = press } }
    public final class Cancel: Interaction { public let press: Press; public init(press: Press) { self.press = press } }
}
public enum DragInteraction {
    public final class Start: Interaction { public init() {} }
    public final class Stop: Interaction { public let start: Start; public init(start: Start) { self.start = start } }
    public final class Cancel: Interaction { public let start: Start; public init(start: Start) { self.start = start } }
}
public enum HoverInteraction {
    public final class Enter: Interaction { public init() {} }
    public final class Exit: Interaction { public let enter: Enter; public init(enter: Enter) { self.enter = enter } }
}
public enum FocusInteraction {
    public final class Focus: Interaction { public init() {} }
    public final class Unfocus: Interaction { public let focus: Focus; public init(focus: Focus) { self.focus = focus } }
}

/// Compose's InteractionSource.
public protocol InteractionSource: AnyObject {
    /// Compose's `interactions: Flow<Interaction>`: a new stream per access.
    var interactions: AsyncStream<Interaction> { get }
    /// Synchronous observation (used by indication nodes). Returns a token for `removeObserver`.
    func addObserver(_ fn: @escaping (Interaction) -> Void) -> Int
    func removeObserver(_ token: Int)
    var pressedState: MutableState<Bool> { get }
    var hoveredState: MutableState<Bool> { get }
    var focusedState: MutableState<Bool> { get }
    var draggedState: MutableState<Bool> { get }
}

/// Compose's MutableInteractionSource.
public final class MutableInteractionSource: InteractionSource {
    private var observers: [Int: (Interaction) -> Void] = [:]
    private var nextToken = 0
    private var presses: [ObjectIdentifier] = [], hovers: [ObjectIdentifier] = []
    private var focuses: [ObjectIdentifier] = [], drags: [ObjectIdentifier] = []
    /// The focus that a glass text field told it of (`focusSource`).
    package var fieldFocus: FocusInteraction.Focus?
    public let pressedState = mutableStateOf(false)
    public let hoveredState = mutableStateOf(false)
    public let focusedState = mutableStateOf(false)
    public let draggedState = mutableStateOf(false)
    /// The LayoutNode of the indication node attached to this source (set at attach): lets the press
    /// gate find scroll-container ancestors when no node owns the gate directly.
    @WeakNode private var target: LayoutNode?
    public internal(set) var node: LayoutNode? { get { target } set { target = newValue } }
    public init() {}

    public var interactions: AsyncStream<Interaction> {
        // Compose's SharedFlow: 16 wait for a slow collector, then the oldest goes.
        AsyncStream(bufferingPolicy: .bufferingNewest(16)) { cont in
            // Asked for off the main thread it starts to listen there, in the next turn: the observers are the main thread's.
            let source = WeakMainRef(self), token = ObserverToken()
            let listen: @Sendable () -> Void = { token.value = source.value?.addObserver { cont.yield($0) } }
            if Thread.isMainThread { listen() } else { DispatchQueue.main.async(execute: listen) }
            cont.onTermination = { _ in DispatchQueue.main.async { if let t = token.value { source.value?.removeObserver(t) } } }
        }
    }
    public func addObserver(_ fn: @escaping (Interaction) -> Void) -> Int {
        nextToken += 1; observers[nextToken] = fn; return nextToken
    }
    public func removeObserver(_ token: Int) { observers[token] = nil }

    private final class ObserverToken: @unchecked Sendable { var value: Int? }

    /// Compose's `emit` and `tryEmit`. Its `emit` never waits: the flow drops the oldest when a collector is slow.
    public func emit(_ interaction: Interaction) { tryEmit(interaction) }
    @discardableResult
    public func tryEmit(_ i: Interaction) -> Bool {
        func set(_ list: inout [ObjectIdentifier], add: AnyObject?, remove: AnyObject?, _ state: MutableState<Bool>) {
            if let add { list.append(ObjectIdentifier(add)) }
            if let remove { list.removeAll { $0 == ObjectIdentifier(remove) } }
            if state.untrackedValue != !list.isEmpty { state.value = !list.isEmpty }
        }
        switch i {
        case let p as PressInteraction.Press: set(&presses, add: p, remove: nil, pressedState)
        case let r as PressInteraction.Release: set(&presses, add: nil, remove: r.press, pressedState)
        case let c as PressInteraction.Cancel: set(&presses, add: nil, remove: c.press, pressedState)
        case let e as HoverInteraction.Enter: set(&hovers, add: e, remove: nil, hoveredState)
        case let x as HoverInteraction.Exit: set(&hovers, add: nil, remove: x.enter, hoveredState)
        case let f as FocusInteraction.Focus: set(&focuses, add: f, remove: nil, focusedState)
        case let u as FocusInteraction.Unfocus: set(&focuses, add: nil, remove: u.focus, focusedState)
        case let s as DragInteraction.Start: set(&drags, add: s, remove: nil, draggedState)
        case let s as DragInteraction.Stop: set(&drags, add: nil, remove: s.start, draggedState)
        case let c as DragInteraction.Cancel: set(&drags, add: nil, remove: c.start, draggedState)
        default: break
        }
        for o in observers.values { o(i) }
        return true
    }
}


public extension InteractionSource {
    /// Compose's `collectIsPressedAsState()` (reads snapshot state: no collection coroutine needed).
    func collectIsPressedAsState() -> MutableState<Bool> { pressedState }
    func collectIsHoveredAsState() -> MutableState<Bool> { hoveredState }
    func collectIsFocusedAsState() -> MutableState<Bool> { focusedState }
    func collectIsDraggedAsState() -> MutableState<Bool> { draggedState }
}

// MARK: - Indication

/// Compose's Indication / IndicationNodeFactory: creates the node drawing the visual effect of
/// interactions for one element.
public protocol Indication {
    func create(_ source: InteractionSource) -> IndicationNode
    /// Two indications with the same identity reuse the node.
    var indicationKey: AnyHashable { get }
}

/// Base node: subscribes to the source while attached and redraws on changes.
open class IndicationNode: ModifierNode, DrawModifierNode {
    public let source: InteractionSource
    private var token: Int?
    public init(source: InteractionSource) { self.source = source }
    open override func onAttach() {
        token = source.addObserver { [weak self] in self?.onInteraction($0) }
        // Lets a press gate reach the scroll-container ancestors (T12).
        if let s = source as? MutableInteractionSource, s.node == nil { s.node = owner }
    }
    open override func onDetach() {
        if let token { source.removeObserver(token) }
        token = nil
        if let s = source as? MutableInteractionSource, s.node === owner { s.node = nil }
    }
    open func onInteraction(_ interaction: Interaction) { invalidateDraw() }
    open func draw(_ scope: ContentDrawScope) { scope.drawContent() }
}

/// The iOS default: a translucent highlight while pressed, faded out on release (UIKit cell/button
/// highlight). Hover (pointer on iPad/Mac) shows a lighter tint; keyboard focus a focus tint.
public struct HighlightIndication: Indication, Hashable {
    public var color: Color
    public var pressedAlpha: CGFloat
    public var hoveredAlpha: CGFloat
    public var fadeOutDuration: TimeInterval
    /// Tint of the keyboard focus ring (2.5 pt stroke, 3 pt outset, rounded to the element's shape).
    /// Captured from the composition (never read in the draw phase); nil draws no ring.
    public var focusRingColor: Color?
    public init(color: Color = Color(0.5, 0.5, 0.52), pressedAlpha: CGFloat = 0.25, hoveredAlpha: CGFloat = 0.08,
                fadeOutDuration: TimeInterval = 0.25, focusRingColor: Color? = nil) {
        self.color = color; self.pressedAlpha = pressedAlpha; self.hoveredAlpha = hoveredAlpha; self.fadeOutDuration = fadeOutDuration
        self.focusRingColor = focusRingColor
    }
    public func create(_ source: InteractionSource) -> IndicationNode { HighlightNode(source: source, spec: self) }
    public var indicationKey: AnyHashable { AnyHashable(self) }
}

final class HighlightNode: IndicationNode {
    let spec: HighlightIndication
    private var fadeStart: CFTimeInterval?
#if canImport(UIKit)
    private var link: CADisplayLink?
#endif
    init(source: InteractionSource, spec: HighlightIndication) { self.spec = spec; super.init(source: source) }

    override func onInteraction(_ i: Interaction) {
        if i is PressInteraction.Release || i is PressInteraction.Cancel {
            if !source.pressedState.untrackedValue { startFade() }
        } else if i is PressInteraction.Press {
            stopFade()
        }
        invalidateDraw()
    }
    override func onDetach() { stopFade(); super.onDetach() }
    private func startFade() {
        fadeStart = CACurrentMediaTime()
#if os(Android) || os(Linux)
        tick()
#else
        if link == nil {
            let l = CADisplayLink(target: WeakTarget(self), selector: #selector(WeakTarget.tick))
            l.add(to: .main, forMode: .common); link = l
        }
#endif
    }
#if os(Android) || os(Linux)
    private func stopFade() { fadeStart = nil }
#else
    private func stopFade() { link?.invalidate(); link = nil; fadeStart = nil }
#endif
    fileprivate func tick() {
        invalidateDraw()
        #if os(Android) || os(Linux)
        guard let s = fadeStart else { return }
        if CACurrentMediaTime() - s >= spec.fadeOutDuration { stopFade(); return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.008) { [weak self] in self?.tick() }
        #else
        if let s = fadeStart, CACurrentMediaTime() - s >= spec.fadeOutDuration { stopFade() }
        #endif
    }
    #if canImport(UIKit)
    private final class WeakTarget: NSObject {
        weak var node: HighlightNode?
        init(_ n: HighlightNode) { node = n }
        @objc func tick() { node?.tick() }
    }
    #endif

    override func draw(_ scope: ContentDrawScope) {
        var a: CGFloat = 0
        if source.pressedState.untrackedValue {
            a = spec.pressedAlpha
        } else if let s = fadeStart {
            let t = min(1, (CACurrentMediaTime() - s) / max(0.001, spec.fadeOutDuration))
            a = spec.pressedAlpha * CGFloat(1 - t)      // linear, as UIKit's unhighlight fade
        }
        // The keyboard focus ring replaces the tint: a focused element shows the halo, not a fill.
        let focused = source.focusedState.untrackedValue
        if source.hoveredState.untrackedValue || (focused && spec.focusRingColor == nil) { a = max(a, spec.hoveredAlpha) }
        // Behind the content, like UITableViewCell's selectedBackgroundView.
        if a > 0.001 { scope.drawRect(spec.color.copy(alpha: Float(a))) }
        // T12: keyboard focus ring (iPad / Mac Catalyst hardware keyboard). Only when the focus came
        // from the keyboard or the system focus engine — a touch tap doesn't draw a ring.
        if focused, let ring = spec.focusRingColor, isKeyboardDrivenFocus {
            #if os(Android) || os(Linux)
            drawFocusRing(scope, ring)
            #else
            // Asked only when a ring would show: the list of nodes is made each time.
            if !(owner?.allModifierNodes.contains { $0 is KeyTargetNode } ?? false) { drawFocusRing(scope, ring) }       // that one draws the ring
            #endif
        }
        scope.drawContent()
    }

    /// Whether the focus owner's current focus arrived from the keyboard / focus engine.
    private var isKeyboardDrivenFocus: Bool {
        var n = owner
        while let node = n {
            if let provider = node.rootOwner as? FocusOwnerProvider { return provider.focusOwner.focusIsKeyboardDriven }
            n = node.parent
        }
        return false
    }

    /// iOS system focus halo: a crisp stroke 3 pt outside the element, rounded to its shape.
    private func drawFocusRing(_ scope: ContentDrawScope, _ color: Color) {
        let stroke: CGFloat = 2.5
        #if os(Android) || os(Linux)
        let outset: CGFloat = 3 + stroke / 2
        #else
        let outset: CGFloat = 3
        #endif
        let size = CGSize(width: scope.size.width + outset * 2, height: scope.size.height + outset * 2)
        guard size.width > outset, size.height > outset, let owner else { return }
        let r = owner.feedbackShape.radii(for: scope.size, owner.layoutDirection)
        let cr = CGFloat(max(0, max(r.x, max(r.y, max(r.z, r.w))))) + outset
        scope.drawInnerStroke(color, topLeft: CGPoint(x: -outset, y: -outset), size: size, cornerRadius: cr, width: stroke)
    }
}

/// No visual effect.
public struct NoIndication: Indication {
    public init() {}
    public func create(_ source: InteractionSource) -> IndicationNode { IndicationNode(source: source) }
    public var indicationKey: AnyHashable { AnyHashable(0) }
}

/// What `toggleable` shows when pressed: Compose's `LocalIndication` on Android; Apple's switches draw their own.
#if os(Android) || os(Linux)
public var defaultToggleIndication: (any Indication)? { HighlightIndication() }
#else
public var defaultToggleIndication: (any Indication)? { nil }
#endif

/// Compose's LocalIndication (default: iOS highlight).
public let LocalIndication = staticCompositionLocalOf { HighlightIndication() as any Indication }

struct IndicationElement: ModifierNodeElement {
    let source: InteractionSource
    let indication: any Indication
    static func == (a: Self, b: Self) -> Bool { a.source === b.source && a.indication.indicationKey == b.indication.indicationKey }
    func create() -> IndicationModifierNode { IndicationModifierNode() }         // `update` follows
    func update(_ node: IndicationModifierNode) { node.show(indication.create(source)) }
}
/// Compose's IndicationModifierNode: another source or indication gets a node of its own.
final class IndicationModifierNode: DelegatingNode {
    private var shown: IndicationNode?
    func show(_ node: IndicationNode) {
        if let shown { undelegate(shown) }
        shown = delegate(node)
        node.invalidateDraw()
    }
}

public extension Modifier {
    /// Compose's `Modifier.indication(interactionSource, indication)`.
    __consuming func indication(_ interactionSource: InteractionSource, _ indication: (any Indication)?) -> Modifier {
        guard let indication else { return self }
        return then(IndicationElement(source: interactionSource, indication: indication))
    }
}

// MARK: - scroll-container feedback (T12)

extension LayoutNode {
    /// Whether this node or any ancestor is a scroll container: press highlights delay like UIKit's
    /// `UIScrollView.delaysContentTouches` (evaluated at touch-down, one ancestor walk per press).
    /// Whether a press shows only after a moment: inside a scroll container, and on Android as Compose's delayPressInteraction.
    var delaysPressInteraction: Bool {
        #if os(Android) || os(Linux)
        return isInsideScrollContainer || hasWaitingParent || isComposeRootInScrollableContainer
        #else
        return isInsideScrollContainer
        #endif
    }
    #if os(Android) || os(Linux)
    /// A view around the ComposeView scrolls, or says it might (ViewGroup.shouldDelayChildPressedState).
    private var isComposeRootInScrollableContainer: Bool {
        #if os(Android)
        return JavaObject.call("dev.swiftmultiplatform.Bridge", "delaysPressedState").bool == true
        #else
        return false
        #endif
    }
    #endif

    var isInsideScrollContainer: Bool {
        var n: LayoutNode? = self
        while let node = n {
            if node.isScrollContainer { return true }
            n = node.parent
        }
        return false
    }

    var isScrollContainer: Bool {
        if case .lazyColumn = kind { return true }
        for (k, e) in modifier.elements.enumerated() {
            switch e {
            case let .scroll(state, _): if state.scrollEnabled { return true }
            case .node:
                if let n = slots[k]?.custom?.firstNode(ScrollableModifierNode.self), n.enabled { return true }
            default: break
            }
        }
        return false
    }

    /// The shape feedback visuals (the keyboard focus ring) follow: the innermost background, shadow
    /// or clip shape of the element.
    var feedbackShape: Shape {
        let elems = modifier.elements
        for k in stride(from: elems.count - 1, through: 0, by: -1) {
            switch elems[k] {
            case .background(_, let shape), .shadow(_, let shape, _): return resolved(shape, element: k)
            case .node:
                if let slot = slots[k], let layer = slot.layer {
                    let s = layer.resolvedProps().shape
                    if s != .rectangle { return s }
                }
            default: break
            }
        }
        return .rectangle
    }
}

// MARK: - hoverable / focusable(interactionSource)

struct HoverableElement: ModifierNodeElement {
    let source: MutableInteractionSource
    let enabled: Bool
    static func == (a: Self, b: Self) -> Bool { a.source === b.source && a.enabled == b.enabled }
    func create() -> HoverableNode { let n = HoverableNode(); update(n); return n }
    func update(_ node: HoverableNode) {
        if node.source !== source || !enabled { node.exit() }
        node.source = source; node.enabled = enabled
    }
}
final class HoverableNode: ModifierNode, PointerInputModifierNode, UnplacedAwareModifierNode {
    var source: MutableInteractionSource?
    var enabled = true
    private var enter: HoverInteraction.Enter?
    func onPointerEvent(_ event: PointerEvent, pass: PointerEventPass, bounds: CGSize) {
        guard pass == .main, enabled else { return }
        #if os(Android) || os(Linux)
        guard event.changes.first?.type != .touch else { return }        // a finger doesn't hover
        #endif
        switch event.type {
        case .enter, .move: if enter == nil { let e = HoverInteraction.Enter(); enter = e; source?.emit(e) }
        case .exit: exit()
        default: break
        }
    }
    func exit() { if let e = enter { source?.emit(HoverInteraction.Exit(enter: e)); enter = nil } }
    func onCancelPointerInput() { exit() }
    func onUnplaced() { exit() }
    override func onDetach() { exit() }
}

public extension Modifier {
    /// Compose's `hoverable(interactionSource, enabled)` (iPad pointer, Mac cursor).
    __consuming func hoverable(_ interactionSource: MutableInteractionSource, enabled: Bool = true) -> Modifier {
        then(HoverableElement(source: interactionSource, enabled: enabled))
    }

    /// Compose's `focusable(enabled, interactionSource)`: emits FocusInteraction.Focus/Unfocus.
    __consuming func focusable(_ enabled: Bool = true, interactionSource: MutableInteractionSource?,
                   file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> Modifier {
        guard let interactionSource else { return focusable(enabled) }
        let holder = Composer.current.map { _ in remember(file: file, line: line, column: column) { FocusEmitter() } } ?? FocusEmitter()
        if holder.source !== interactionSource { holder.move(to: interactionSource) }
        return onFocusChanged(file: file, line: line, column: column) { st in holder.update(st.isFocused) }.focusable(enabled)
    }
}

final class FocusEmitter: RememberObserver {
    weak var source: MutableInteractionSource?
    /// The old source hears that the focus is gone, the new one that it is there.
    func move(to new: MutableInteractionSource) {
        let focused = focus != nil
        update(false); source = new; update(focused)
    }
    func onRemembered() {}
    func onForgotten() { update(false) }
    func onAbandoned() {}
    private var focus: FocusInteraction.Focus?
    func update(_ focused: Bool) {
        if focused, focus == nil { let f = FocusInteraction.Focus(); focus = f; source?.emit(f) }
        if !focused, let f = focus { source?.emit(FocusInteraction.Unfocus(focus: f)); focus = nil }
    }
}

#if os(Android)
/// Tells a running autofill session that a toggle changed (AndroidAutofillManager.onSemanticsChanged's toggle values).
struct ToggleAutofillElement: ModifierNodeElement {
    let value: Bool?
    func create() -> ToggleAutofillNode { let n = ToggleAutofillNode(); n.value = value; return n }
    func update(_ node: ToggleAutofillNode) {
        guard node.value != value else { return }
        let before = node.value
        node.value = value
        if before != nil, let value, let owner = node.owner { (owner.rootOwner as? ComposeView)?.ime(.autofillToggled, Int(owner.semanticsId), value ? 1 : 0) }
    }
}
final class ToggleAutofillNode: ModifierNode {
    var value: Bool?
    override var shouldAutoInvalidate: Bool { false }
    /// The services are told it is there, as Compose does when a toggle's state first appears.
    override func onAttach() {
        if value != nil, let owner { (owner.rootOwner as? ComposeView)?.ime(.autofillGone, Int(owner.semanticsId), 1) }
    }
    override func onReset() { value = nil }
}
#endif

// MARK: - clickable family

/// Default `clickable { }` indication, created lazily as in Compose 1.7: composition only remembers
/// the callback; the interaction source and the indication node appear on the first press.
struct LazyIndicationElement: ModifierNodeElement {
    let callback: Callback
    let indication: any Indication
    /// The caller's interaction source (combinedClickable with an explicit source), else nil.
    let source: MutableInteractionSource?
    /// A `PressBridge` tells the caller's source of the presses: this node must not take them over.
    let pressIsBridged: Bool
    /// The caller's source where a `PressBridge` tells it of the presses: it hears of the focus from here.
    let focusSource: MutableInteractionSource?
    init(callback: Callback, indication: any Indication, source: MutableInteractionSource? = nil, pressIsBridged: Bool = false,
         focusSource: MutableInteractionSource? = nil) {
        self.callback = callback; self.indication = indication; self.source = source; self.pressIsBridged = pressIsBridged; self.focusSource = focusSource
    }
    static func == (a: Self, b: Self) -> Bool {
        a.callback === b.callback && a.source === b.source && a.pressIsBridged == b.pressIsBridged && a.focusSource === b.focusSource
            && a.indication.indicationKey == b.indication.indicationKey
    }
    func create() -> LazyIndicationNode { LazyIndicationNode(callback, indication, source, pressIsBridged, focusSource) }
    func update(_ node: LazyIndicationNode) {
        if node.externalSource !== source { node.externalSource = source; node.reset(node.indication) }
        if node.indication.indicationKey != indication.indicationKey { node.reset(indication) }
        if node.callback !== callback {
            node.unhook()
            node.callback = callback
        }
        node.pressIsBridged = pressIsBridged
        node.focusSource = focusSource
        node.hook()
    }
}

final class LazyIndicationNode: ModifierNode, DrawModifierNode, PointerInputModifierNode {
    var callback: Callback
    var indication: any Indication
    var externalSource: MutableInteractionSource?
    private var source: MutableInteractionSource?
    private var inner: IndicationNode?
    private let bridge = PressBridge()
    private var gate = ScrollPressGate()
    private var hoverEnter: HoverInteraction.Enter?
    private let focusEmitter = FocusEmitter()
    /// Tells the caller's source; the other one is this node's own.
    private let callerFocus = FocusEmitter()
    var focusSource: MutableInteractionSource? {
        didSet { if focusSource !== callerFocus.source { if let focusSource { callerFocus.move(to: focusSource) } else { callerFocus.update(false); callerFocus.source = nil } } }
    }
    var pressIsBridged: Bool
    init(_ cb: Callback, _ ind: any Indication, _ src: MutableInteractionSource? = nil, _ bridged: Bool = false, _ focus: MutableInteractionSource? = nil) {
        callback = cb; indication = ind; externalSource = src; pressIsBridged = bridged; focusSource = focus
        callerFocus.source = focus
    }

    override func onAttach() { hook() }
    override func onDetach() {
        gate.cancelPending()
        unhook()
        endInteractions()
        inner?.onDetach(); inner = nil; source = nil
        super.onDetach()
    }

    /// The source hears that what is open is over, before this node lets go of it.
    private func endInteractions() {
        if let source { bridge.forward(source, pressed: false, cancelled: true, at: .zero) }
        focusEmitter.update(false)
        callerFocus.update(false)
        if let e = hoverEnter { hoverEnter = nil; source?.emit(HoverInteraction.Exit(enter: e)) }
    }
    func unhook() {
        if !pressIsBridged {
            callback.onPressChange = nil
            callback.pressGate = nil
        }
        callback.onFocusChange = nil
    }
    func hook() {
        callback.onFocusChange = { [weak self] focused in
            guard let self else { return }
            self.callerFocus.update(focused)
            guard let src = self.ensureSource() else { return }
            self.focusEmitter.source = src
            self.focusEmitter.update(focused)
        }
        if pressIsBridged { return }
        // Bridges the Callback's press changes to the interaction source, created on the first
        // interaction (Compose 1.7's lazy indication: composition remembers only the callback).
        callback.onPressChange = { [weak self] pressed, cancelled, pos in
            guard let self, self.isAttached, let src = self.ensureSource() else { return }
            self.bridge.forward(src, pressed: pressed, cancelled: cancelled, at: pos)
        }
        // T12: UIScrollView.delaysContentTouches parity. The gate is evaluated at touch-down, when the
        // tree is settled; the walk is one ancestor scan per press. Outside a scroll container the
        // press forwards immediately (0 ms).
        gate.inScrollContainer = { [weak self] in self?.owner?.delaysPressInteraction ?? false }
        callback.pressGate = { [weak self] pressed, cancelled, pos, fwd in
            guard let self, self.isAttached else { fwd(pressed, cancelled, pos); return }
            self.gate.forward(pressed, cancelled, pos, fwd)
        }
    }
    func ensureSource() -> MutableInteractionSource? {
        if let source { return source }
        guard isAttached else { return nil }
        let src = externalSource ?? MutableInteractionSource()
        let node = indication.create(src)
        node.owner = owner
        node.onAttach()
        source = src; inner = node
        return src
    }
    func reset(_ ind: any Indication) { let focused = callback.focusedState.untrackedValue; defer { callerFocus.update(focused) }; endInteractions(); inner?.onDetach(); inner = nil; source = nil; indication = ind; invalidateDraw() }

    // T12: hover (iPad pointer / Mac cursor) — enter/exit hover interactions drive the platter tint
    // in the draw phase, without recomposing.
    func onPointerEvent(_ event: PointerEvent, pass: PointerEventPass, bounds: CGSize) {
        guard pass == .main, event.changes.first?.type == .mouse else { return }
        switch event.type {
        case .enter, .move:
            if hoverEnter == nil, let src = ensureSource() {
                let e = HoverInteraction.Enter(); hoverEnter = e; src.emit(e)
            }
        case .exit:
            if let e = hoverEnter { hoverEnter = nil; source?.emit(HoverInteraction.Exit(enter: e)) }
        default: break
        }
    }
    func onCancelPointerInput() {}

    func draw(_ scope: ContentDrawScope) {
        if let inner { inner.draw(scope) } else { scope.drawContent() }
    }
}

/// UIScrollView.delaysContentTouches parity for press highlights (T12): inside a scroll container the
/// highlight waits ~120 ms and never appears when the gesture becomes a scroll (cancelled/consumed);
/// a tap that lifts before the delay still pulses the highlight briefly on release. Outside a scroll
/// container presses forward immediately (0 ms). Drives `Callback.pressGate`, so every consumer of the
/// pressed state (`isPressed`, the indication source) sees the same timing.
final class ScrollPressGate {
    #if os(Android) || os(Linux)
    static let delay: Double = 0.1            // Compose's TapIndicationDelay, ViewConfiguration.getTapTimeout()
    static let pulseDuration: Double = 0      // the ripple shows itself long enough
    #else
    static let delay: Double = 0.12           // ~UIScrollView.delaysContentTouches (100–125 ms)
    static let pulseDuration: Double = 0.08   // fast-tap flash before the fade
    #endif
    typealias Forward = (Bool, Bool, CGPoint) -> Void

    /// Whether the press is inside a scroll container; evaluated at touch-down (the tree is settled).
    var inScrollContainer: (() -> Bool)?

    private enum Phase { case idle, pending(CGPoint), shown }
    private var phase: Phase = .idle
    private var token = 0
    private var pulse: (token: Int, fwd: Forward, pos: CGPoint)?

    func forward(_ pressed: Bool, _ cancelled: Bool, _ pos: CGPoint, _ fwd: @escaping Forward) {
        if pressed {
            guard case .idle = phase else { return }
            if let p = pulse {                       // a new press cut the fast-tap pulse short: finish it
                pulse = nil
                p.fwd(false, false, p.pos)
            }
            if inScrollContainer?() == true {
                token += 1
                let t = token
                phase = .pending(pos)
                let due = PointerTimeoutClock.now() + Self.delay
                PointerTimeoutClock.schedule(due) { [weak self] in
                    guard let self, self.token == t, case .pending(let p) = self.phase else { return }
                    self.phase = .shown
                    fwd(true, false, p)
                }
            } else {
                phase = .shown
                fwd(true, false, pos)
            }
            return
        }
        switch phase {
        case .pending:
            token += 1                               // the delayed show never fires
            if cancelled { phase = .idle; return }   // a scroll took over: no highlight at all
            // Fast tap: UIKit still flashes the highlight briefly (delaysContentTouches).
            phase = .idle
            fwd(true, false, pos)
            let t = token
            pulse = (t, fwd, pos)
            let due = PointerTimeoutClock.now() + Self.pulseDuration
            PointerTimeoutClock.schedule(due) { [weak self] in
                guard let self, self.pulse?.token == t else { return }
                let p = self.pulse!
                self.pulse = nil
                p.fwd(false, false, p.pos)
            }
        case .shown:
            phase = .idle
            fwd(false, cancelled, pos)
        case .idle:
            break
        }
    }

    /// Drops pending state (node detached or the system cancelled the touches).
    func cancelPending() {
        token += 1
        phase = .idle
        pulse = nil
    }
}

/// Bridges a clickable Callback's press changes to an interaction source.
final class PressBridge {
    var press: PressInteraction.Press?
    /// T12: when set, presses are gated for scroll containers; the gate's `inScrollContainer` is
    /// evaluated per press from the source's indication node (so no LayoutNode is needed here).
    var gate: ScrollPressGate?
    func attach(_ cb: Callback, _ source: MutableInteractionSource) {
        cb.pressGate = { [weak self, weak source] pressed, cancelled, pos, fwd in
            guard let self, let source else { fwd(pressed, cancelled, pos); return }
            if let gate = self.gate {
                gate.inScrollContainer = { [weak source] in source?.node?.delaysPressInteraction ?? false }
                gate.forward(pressed, cancelled, pos, fwd)
            } else {
                fwd(pressed, cancelled, pos)
            }
        }
        cb.onPressChange = { [weak self, weak source] pressed, cancelled, pos in
            guard let self, let source else { return }
            self.forward(source, pressed: pressed, cancelled: cancelled, at: pos)
        }
    }
    func forward(_ source: MutableInteractionSource, pressed: Bool, cancelled: Bool, at pos: CGPoint) {
        if pressed {
            let p = PressInteraction.Press(pressPosition: pos); press = p; source.emit(p)
        } else if let p = press {
            source.emit(cancelled ? PressInteraction.Cancel(press: p) : PressInteraction.Release(press: p)); press = nil
        }
    }
}

public extension Modifier {
    /// Compose's `clickable(interactionSource, indication, enabled, onClickLabel, role, onClick)`.
    /// `indication` defaults to `LocalIndication.current` (iOS highlight); pass nil for none.
    __consuming func clickable(interactionSource: MutableInteractionSource?, indication: (any Indication)?,
                   enabled: Bool = true, onClickLabel: String? = nil, role: Role? = nil,
                   file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                   onClick: @escaping () -> Void) -> Modifier {
        let key = siteKey(file, line, column)
        #if os(Android) || os(Linux)
        let sound = Composer.current != nil ? LocalSoundEffect.current : nil
        let click: () -> Void = { sound?.playClickSound(); onClick() }
        #else
        let click = onClick
        #endif
        let cb = Composer.current?.rememberCallback(key, click) ?? Callback(click)
        let source = interactionSource ?? (Composer.current != nil
            ? remember(file: file, line: line, column: column) { MutableInteractionSource() } : MutableInteractionSource())
        let bridge = Composer.current != nil ? remember(file: file, line: line, column: column) { PressBridge() } : PressBridge()
        bridge.attach(cb, source)
        // T12: gate press highlights inside scroll containers (delaysContentTouches); the source's
        // indication node provides the LayoutNode at attach.
        // Kept: a component that recomposes while pressed (its shadow changes) would lose the release with a new gate.
        if bridge.gate == nil { bridge.gate = ScrollPressGate() }
        let inComposition = Composer.current != nil
        let shown = self.indication(source, enabled ? indication.map { inComposition ? captureInteractionVisuals($0) : $0 } : nil)
        #if os(Android) || os(Linux)
        // `clickable(cb)` would add a highlight of its own, whose press handler replaces the one attached above.
        let touched = (enabled ? shown.hoverable(source) : shown).adding(.clickable(cb, enabled: enabled, label: onClickLabel, role: role))
        return enabled ? touched.then(ClickableFocusElement(callback: cb, source: source)) : touched
        #else
        return shown.clickable(cb, enabled: enabled, onClickLabel: onClickLabel, role: role, pressIsBridged: true, focusSource: source)
        #endif
    }

    /// Compose's `combinedClickable(onLongClick, onDoubleClick, …)`: tap, double-tap and long-press
    /// (iOS long-press 0.5 s, double-tap 300 ms windows from ViewConfiguration) with press interactions.
    __consuming func combinedClickable(interactionSource: MutableInteractionSource? = nil, indication: (any Indication)? = HighlightIndication(),
                           enabled: Bool = true, onClickLabel: String? = nil, role: Role? = nil,
                           onLongClickLabel: String? = nil, onLongClick: (() -> Void)? = nil,
                           onDoubleClick: (() -> Void)? = nil, hapticFeedbackEnabled: Bool = true,
                           file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                           onClick: @escaping () -> Void) -> Modifier {
        let inComposition = Composer.current != nil
        #if os(Android) || os(Linux)
        let haptics = inComposition && hapticFeedbackEnabled ? LocalHapticFeedback.current : nil
        let sound = inComposition ? LocalSoundEffect.current : nil
        #endif
        let source = interactionSource ?? (inComposition
            ? remember(file: file, line: line, column: column) { MutableInteractionSource() } : MutableInteractionSource())
        let click = memoLambda(file, line, column, onClick)
        let long = memoLambda(file, line, column, onLongClick)
        let double = memoLambda(file, line, column, onDoubleClick)
        let hasLong = onLongClick != nil, hasDouble = onDoubleClick != nil
        var m = self
            .semantics(mergeDescendants: true, file: file, line: line, column: column) { s in
                if let role { s.role = role }
                if !enabled { s.disabled() }
                s.onClick(label: onClickLabel) { click.fn(); return true }
                if hasLong { s.onLongClick(label: onLongClickLabel) { long.fn?(); return true } }
            }
        guard enabled else { return m }
        // T12: the press runs through a Callback so the scroll-aware press gate (delaysContentTouches,
        // hover and the indication source) works exactly as for `clickable`.
        let gateCb = inComposition ? remember(file: file, line: line, column: column) { Callback {} } : Callback {}
        if let indication {
            let visual = inComposition ? captureInteractionVisuals(indication) : indication
            m = m.then(LazyIndicationElement(callback: gateCb, indication: visual, source: source))
        } else {
            let bridge = inComposition ? remember(file: file, line: line, column: column) { PressBridge() } : PressBridge()
            bridge.attach(gateCb, source)
        }
        #if canImport(UIKit)
        if inComposition { m = m.keyTarget(remember(file: file, line: line, column: column) { Callback { click.fn() } }, enabled: true) }
        #endif
        #if os(Android) || os(Linux)
        let inside: ((Bool, CGPoint) -> Void)? = nil
        #else
        let inside: ((Bool, CGPoint) -> Void)? = { on, pos in assumeMainActor { gateCb.setPressed(on, cancelled: !on, at: pos) } }
        #endif
        m = m.pointerInput(ObjectIdentifier(gateCb), hasLong, hasDouble) { scope in
            try await scope.detectTapGestures(
                onDoubleTap: hasDouble ? { _ in double.fn?() } : nil,
                onLongPress: hasLong ? { _ in
                    long.fn?()
                    #if os(Android) || os(Linux)
                    assumeMainActor { haptics?.performHapticFeedback(.longPress) }
                    #endif
                } : nil,
                onPress: { press, pos in
                    // PointerInputActor drains on the main thread: emit synchronously (no hop), so the
                    // highlight appears in the same frame as the touch.
                    assumeMainActor { gateCb.setPressed(true, at: pos) }
                    let released = await press.tryAwaitRelease()
                    assumeMainActor { gateCb.setPressed(false, cancelled: !released, at: pos) }
                },
                onTap: { _ in
                    #if os(Android) || os(Linux)
                    sound?.playClickSound()
                    #endif
                    click.fn()
                }, onInside: inside)
        }
        #if os(Android) || os(Linux)
        let key = inComposition ? remember(file: file, line: line, column: column) { Callback {} } : gateCb
        key.fn = { sound?.playClickSound(); click.fn() }
        m = m.then(ClickableFocusElement(callback: key, source: source, long: hasLong ? { long.fn?() } : nil, double: hasDouble ? { double.fn?() } : nil,
                                         haptics: { assumeMainActor { haptics?.performHapticFeedback(.longPress) } }))
        #endif
        return m
    }

    /// Compose's `toggleable(value, interactionSource, indication, enabled, role, onValueChange)`.
    __consuming func toggleable(value: Bool, interactionSource: MutableInteractionSource? = nil,
                    indication: (any Indication)? = defaultToggleIndication, enabled: Bool = true, role: Role? = nil,
                    file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                    onValueChange: @escaping (Bool) -> Void) -> Modifier {
        semantics(file: file, line: line, column: column) { s in
            s.toggleableState = value ? .on : .off
            #if os(Android) || os(Linux)
            // Autofill: a service reads the state and sets it (Compose's ToggleableNode).
            s.contentDataType = .Toggle
            #if os(Android)
            s.fillableData = .createFromBoolean(value)
            #endif
            s.onFillData { data in
                guard enabled, let target = data.booleanValue else { return false }
                onValueChange(target)
                return true
            }
            #endif
        }
            .clickable(interactionSource: interactionSource, indication: indication, enabled: enabled, role: role,
                       file: file, line: line, column: column) { onValueChange(!value) }
            #if os(Android)
            .then(ToggleAutofillElement(value: value))
            #endif
    }

    /// Compose's `triStateToggleable(state, …, onClick)`.
    __consuming func triStateToggleable(state: ToggleableState, interactionSource: MutableInteractionSource? = nil,
                            indication: (any Indication)? = defaultToggleIndication, enabled: Bool = true, role: Role? = nil,
                            file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                            onClick: @escaping () -> Void) -> Modifier {
        semantics(file: file, line: line, column: column) { s in
            s.toggleableState = state
            #if os(Android) || os(Linux)
            s.contentDataType = .Toggle
            #if os(Android)
            if state != .indeterminate { s.fillableData = .createFromBoolean(state == .on) }
            #endif
            s.onFillData { data in
                guard enabled, state != .indeterminate, let target = data.booleanValue else { return false }
                if (state == .on) != target { onClick() }
                return true
            }
            #endif
        }
            .clickable(interactionSource: interactionSource, indication: indication, enabled: enabled, role: role,
                       file: file, line: line, column: column, onClick: onClick)
            #if os(Android)
            .then(ToggleAutofillElement(value: state == .indeterminate ? nil : state == .on))
            #endif
    }

    /// Compose's `selectable(selected, …, onClick)`.
    __consuming func selectable(selected: Bool, interactionSource: MutableInteractionSource? = nil,
                    indication: (any Indication)? = HighlightIndication(), enabled: Bool = true, role: Role? = nil,
                    file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                    onClick: @escaping () -> Void) -> Modifier {
        semantics(file: file, line: line, column: column) { s in s.selected = selected }
            .clickable(interactionSource: interactionSource, indication: indication, enabled: enabled, role: role,
                       file: file, line: line, column: column, onClick: onClick)
    }

    /// Compose's `selectableGroup()`: radio-group semantics (a traversal group for VoiceOver).
    __consuming func selectableGroup(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> Modifier {
        semantics(file: file, line: line, column: column) { s in s.isTraversalGroup = true; s.isSelectableGroup = true }
    }

    /// Compose's `progressSemantics(value, valueRange, steps)`.
    __consuming func progressSemantics(_ value: Float, valueRange: ClosedRange<Float> = 0...1, steps: Int = 0,
                           file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> Modifier {
        semantics(mergeDescendants: true, file: file, line: line, column: column) { s in
            s.progressBarRangeInfo = ProgressBarRangeInfo(min(max(value, valueRange.lowerBound), valueRange.upperBound), valueRange, steps: steps)
        }
    }
    /// Indeterminate progress.
    __consuming func progressSemantics(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> Modifier {
        semantics(mergeDescendants: true, file: file, line: line, column: column) { s in s.progressBarRangeInfo = .Indeterminate }
    }
}
#endif
