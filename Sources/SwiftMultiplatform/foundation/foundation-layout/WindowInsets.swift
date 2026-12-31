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

// androidx.compose.foundation.layout.WindowInsets, from UIKit's safe area and keyboard frame.
// ComposeView keeps the values in snapshot state, so readers recompose (or, inside layout modifiers,
// only re-measure) when they change. The IME inset animates on the keyboard's own curve.

/// Compose's WindowInsets: insets in points (left/right are absolute; start/end map in `asPaddingValues`).
public struct WindowInsets: Equatable {
    private var l, t, r, b: CGFloat
    /// Set for insets that change by themselves (the window's, and what is made of them): read when a side is asked for, as
    /// Compose's `getLeft(density)` is, so that a padding modifier reads them while measuring and nothing composes again.
    private var ask: Ask?
    private final class Ask {
        let key: [AnyHashable], read: () -> WindowInsets
        init(_ key: [AnyHashable], _ read: @escaping () -> WindowInsets) { self.key = key; self.read = read }
    }
    public init(left: CGFloat = 0, top: CGFloat = 0, right: CGFloat = 0, bottom: CGFloat = 0) {
        l = left; t = top; r = right; b = bottom
    }
    /// `key` says what is read: two with the same key are the same insets.
    static func asking(_ key: [AnyHashable], _ read: @escaping () -> WindowInsets) -> WindowInsets {
        var insets = WindowInsets()
        insets.ask = Ask(key, read)
        return insets
    }
    /// The four numbers now.
    var settled: WindowInsets { ask.map { $0.read().settled } ?? self }
    private var key: [AnyHashable] { ask?.key ?? [l, t, r, b] }
    /// Without reading anything: whether the two stand for the same insets. What a modifier compares.
    func sameSource(_ o: WindowInsets) -> Bool {
        if ask == nil, o.ask == nil { return l == o.l && t == o.t && r == o.r && b == o.b }
        return ask?.key == o.ask?.key
    }
    public static func == (x: WindowInsets, y: WindowInsets) -> Bool {
        let x = x.settled, y = y.settled
        return x.l == y.l && x.t == y.t && x.r == y.r && x.b == y.b
    }

    public var left: CGFloat { get { ask == nil ? l : settled.l } set { self = settled; l = newValue } }
    public var top: CGFloat { get { ask == nil ? t : settled.t } set { self = settled; t = newValue } }
    public var right: CGFloat { get { ask == nil ? r : settled.r } set { self = settled; r = newValue } }
    public var bottom: CGFloat { get { ask == nil ? b : settled.b } set { self = settled; b = newValue } }
#if canImport(UIKit)
    init(_ e: UIEdgeInsets) { self.init(left: e.left, top: e.top, right: e.right, bottom: e.bottom) }
#endif

    public static let zero = WindowInsets()

    /// Compose's `union`: the larger of each side.
    public func union(_ o: WindowInsets) -> WindowInsets {
        if ask != nil || o.ask != nil { return .asking(["union", key, o.key]) { settled.union(o.settled) } }
        return WindowInsets(left: max(left, o.left), top: max(top, o.top), right: max(right, o.right), bottom: max(bottom, o.bottom))
    }
    public func add(_ o: WindowInsets) -> WindowInsets {
        if ask != nil || o.ask != nil { return .asking(["add", key, o.key]) { settled.add(o.settled) } }
        return WindowInsets(left: left + o.left, top: top + o.top, right: right + o.right, bottom: bottom + o.bottom)
    }
    /// Compose's `exclude`: what's left after `o` is consumed.
    public func exclude(_ o: WindowInsets) -> WindowInsets {
        if ask != nil || o.ask != nil { return .asking(["exclude", key, o.key]) { settled.exclude(o.settled) } }
        return WindowInsets(left: max(0, left - o.left), top: max(0, top - o.top), right: max(0, right - o.right),
                     bottom: max(0, bottom - o.bottom))
    }

    public struct Sides: OptionSet {
        public let rawValue: Int
        public init(rawValue: Int) { self.rawValue = rawValue }
        public static let left = Sides(rawValue: 1), top = Sides(rawValue: 2), right = Sides(rawValue: 4)
        public static let bottom = Sides(rawValue: 8)
        public static let horizontal: Sides = [.left, .right], vertical: Sides = [.top, .bottom]
        public static let Left = left, Top = top, Right = right, Bottom = bottom
        public static let Horizontal = horizontal, Vertical = vertical
        /// The sides where text starts and ends: left and right by the layout direction.
        public static let start = Sides(rawValue: 16), end = Sides(rawValue: 32)
        public static let Start = start, End = end
        public static func + (a: Sides, b: Sides) -> Sides { a.union(b) }
    }

    /// Compose's `only(sides)`. `start` and `end` follow the layout direction of the composition this is called in.
    public func only(_ given: Sides) -> WindowInsets {
        var sides = given
        if sides.contains(.start) || sides.contains(.end) {
            let rtl = Composer.current != nil && LocalLayoutDirection.current == .rtl
            if sides.contains(.start) { sides.insert(rtl ? .right : .left) }
            if sides.contains(.end) { sides.insert(rtl ? .left : .right) }
            sides.subtract([.start, .end])
        }
        if ask != nil { let physical = sides; return .asking(["only", key, physical.rawValue]) { settled.only(physical) } }
        return WindowInsets(left: sides.contains(.left) ? left : 0, top: sides.contains(.top) ? top : 0,
                     right: sides.contains(.right) ? right : 0, bottom: sides.contains(.bottom) ? bottom : 0)
    }

    public var asEdgeInsets: EdgeInsets { EdgeInsets(left: left, top: top, right: right, bottom: bottom) }
    public func asPaddingValues() -> EdgeInsets { asEdgeInsets }
}

#if !(os(Android) || os(Linux))
/// Current window insets (ComposeView updates them).
package final class WindowInsetsHolder {
    package let safeArea = mutableStateOf(WindowInsets.zero)
    package let statusBar = mutableStateOf(WindowInsets.zero)
    /// Keyboard overlap in points, animated on the keyboard curve (snapshot state: readers follow it).
    let imeAnimation: Animatable<Float>
    package var ime: WindowInsets { WindowInsets(bottom: CGFloat(imeAnimation.value)) }
    /// Where the running keyboard animation ends, known before it starts.
    let imeTarget: MutableState<CGFloat>
    var keyboardTarget: CGFloat { imeTarget.untrackedValue }
    /// Keyboard is fully shown (Compose's `WindowInsets.isImeVisible`).
    let imeVisible: MutableState<Bool>
    /// `parent`: a holder for part of the window, with safe areas of its own and the window's keyboard.
    package init(sharing parent: WindowInsetsHolder? = nil, imeHeight: CGFloat = 0) {
        imeAnimation = parent?.imeAnimation ?? Animatable(Float(imeHeight), converter: .float)
        imeTarget = parent?.imeTarget ?? mutableStateOf(CGFloat(0))
        imeVisible = parent?.imeVisible ?? mutableStateOf(false)
    }
}

#endif

package let LocalWindowInsetsHolder = staticCompositionLocalOf { WindowInsetsHolder() }

#if !(os(Android) || os(Linux))
public extension WindowInsets {
    private static var holder: WindowInsetsHolder { LocalWindowInsetsHolder.current }
    private static func of(_ name: String, _ read: @escaping (WindowInsetsHolder) -> WindowInsets) -> WindowInsets {
        let h = holder
        return .asking([ObjectIdentifier(h), name]) { read(h) }
    }

    /// Status bar, home indicator, notch / Dynamic Island, rounded corners (iOS safe area).
    static var safeDrawing: WindowInsets { of("safeDrawing") { $0.safeArea.value.union($0.ime) } }
    static var safeContent: WindowInsets { safeDrawing }
    static var safeGestures: WindowInsets { of("safeArea") { $0.safeArea.value } }
    static var systemBars: WindowInsets { safeGestures }
    static var statusBars: WindowInsets { of("statusBars") { $0.statusBar.value } }
    /// The home indicator area.
    static var navigationBars: WindowInsets { safeGestures.only(.bottom) }
    static var displayCutout: WindowInsets { safeGestures.only(.horizontal).union(statusBars) }
    static var tappableElement: WindowInsets { statusBars }
    static var systemGestures: WindowInsets { safeGestures }
    static var mandatorySystemGestures: WindowInsets { safeGestures.only(.bottom) }
    static var waterfall: WindowInsets { .zero }
    static var captionBar: WindowInsets { .zero }
    /// The software keyboard, animated with the keyboard.
    static var ime: WindowInsets { of("ime") { $0.ime } }
    static var isImeVisible: Bool { holder.imeVisible.value }
}
#endif

/// Insets already applied by an ancestor's `windowInsetsPadding` / `consumeWindowInsets` (Compose's
/// ModifierLocalConsumedWindowInsets): descendants only pad by what is left.
let ModifierLocalConsumedWindowInsets = modifierLocalOf { WindowInsets.zero }

struct InsetsPaddingElement: ModifierNodeElement {
    let insets: WindowInsets
    let pad: Bool
    /// Padding that comes on top of what is consumed already, instead of being part of the same insets.
    var adds = false
    /// Insets that change by themselves, read while measuring.
    var source: MutableWindowInsets? = nil
    /// `insets` are start and end: swapped right to left.
    var mirrors = false
    static func == (a: Self, b: Self) -> Bool { a.insets.sameSource(b.insets) && a.pad == b.pad && a.adds == b.adds && a.source === b.source && a.mirrors == b.mirrors }
    func create() -> InsetsPaddingNode { let n = InsetsPaddingNode(); update(n); return n }
    func update(_ node: InsetsPaddingNode) {
        if !node.insets.sameSource(insets) || node.pad != pad || node.adds != adds || node.source !== source || node.mirrors != mirrors {
            node.insets = insets; node.pad = pad; node.adds = adds; node.source = source; node.mirrors = mirrors; node.owner?.requestLayout()
        }
    }
}

/// Compose's MutableWindowInsets: insets that code sets, for a padding that follows them without composing again.
public final class MutableWindowInsets {
    private let state: MutableState<WindowInsets>
    public init(_ initialInsets: WindowInsets = .zero) { state = mutableStateOf(initialInsets) }
    public var insets: WindowInsets {
        get { state.value }
        // A state compares values, and two that read the same now need not be the same insets.
        set { if !state.untrackedValue.sameSource(newValue) { state.value = newValue } }
    }
}

final class InsetsPaddingNode: ModifierNode, LayoutModifierNode, ModifierLocalModifierNode {
    var insets = WindowInsets.zero
    var pad = true, adds = false, mirrors = false
    var source: MutableWindowInsets?
    var providedLocals: [ObjectIdentifier: Any] = [:]

    private func resolve() -> WindowInsets {
        var insets = (source?.insets ?? insets).settled
        if mirrors, owner?.layoutDirection == .rtl { (insets.left, insets.right) = (insets.right, insets.left) }
        let consumed = current(ModifierLocalConsumedWindowInsets)
        let given = adds ? consumed.add(insets) : consumed.union(insets)
        let before = providedLocals[ObjectIdentifier(ModifierLocalConsumedWindowInsets)] as? WindowInsets
        provide(ModifierLocalConsumedWindowInsets, given)
        if let before, before != given { owner?.children.forEach(insetReadersMeasureAgain) }
        return pad ? insets.exclude(consumed) : .zero
    }
    func measure(_ measurable: Measurable, _ c: Constraints) -> MeasureResult {
        let e = resolve()
        let h = e.left + e.right, v = e.top + e.bottom
        let inner = Constraints(minW: max(0, c.minW - h), maxW: max(0, c.maxW - h), minH: max(0, c.minH - v), maxH: max(0, c.maxH - v))
        let p = measurable.measure(inner)
        let w = min(max(p.width + h, c.minW), c.maxW), ht = min(max(p.height + v, c.minH), c.maxH)
        return layout(w, ht) { _ in p.place(x: e.left, y: e.top) }
    }
    // The other side is what `measure` would leave the child.
    func minIntrinsicWidth(_ m: Measurable, _ height: CGFloat) -> CGFloat { let e = resolve(); return m.minIntrinsicWidth(max(0, height - e.top - e.bottom)) + e.left + e.right }
    func maxIntrinsicWidth(_ m: Measurable, _ height: CGFloat) -> CGFloat { let e = resolve(); return m.maxIntrinsicWidth(max(0, height - e.top - e.bottom)) + e.left + e.right }
    func minIntrinsicHeight(_ m: Measurable, _ width: CGFloat) -> CGFloat { let e = resolve(); return m.minIntrinsicHeight(max(0, width - e.left - e.right)) + e.top + e.bottom }
    func maxIntrinsicHeight(_ m: Measurable, _ width: CGFloat) -> CGFloat { let e = resolve(); return m.maxIntrinsicHeight(max(0, width - e.left - e.right)) + e.top + e.bottom }
}

public extension Modifier {
    /// Compose's `onConsumedWindowInsetsChanged`: which insets something further out has already taken, told while measuring,
    /// before the content is.
    __consuming func onConsumedWindowInsetsChanged(_ block: @escaping (WindowInsets) -> Void) -> Modifier { then(ConsumedInsetsElement(block: block)) }
}
struct ConsumedInsetsElement: ModifierNodeElement {
    let block: (WindowInsets) -> Void
    static func == (a: Self, b: Self) -> Bool { false }
    func create() -> ConsumedInsetsNode { let n = ConsumedInsetsNode(); n.block = block; return n }
    func update(_ node: ConsumedInsetsNode) { node.block = block }
}
final class ConsumedInsetsNode: ModifierNode, LayoutModifierNode, ModifierLocalModifierNode {
    var block: (WindowInsets) -> Void = { _ in }
    var providedLocals: [ObjectIdentifier: Any] = [:]
    func measure(_ measurable: Measurable, _ c: Constraints) -> MeasureResult {
        block(current(ModifierLocalConsumedWindowInsets))
        let p = measurable.measure(c)
        return layout(p.width, p.height) { _ in p.place(x: 0, y: 0) }
    }
}

/// WindowInsetsSize.kt's DerivedHeightModifierNode and DerivedWidthModifierNode.
struct InsetsSizeElement: ModifierNodeElement {
    enum Side { case top, bottom, start, end }
    let insets: WindowInsets
    let side: Side
    static func == (a: Self, b: Self) -> Bool { a.insets.sameSource(b.insets) && a.side == b.side }
    func create() -> InsetsSizeNode { let n = InsetsSizeNode(); update(n); return n }
    func update(_ node: InsetsSizeNode) {
        if !node.insets.sameSource(insets) || node.side != side { node.insets = insets; node.side = side; node.owner?.requestLayout() }
    }
}

final class InsetsSizeNode: ModifierNode, LayoutModifierNode, ModifierLocalModifierNode {
    var insets = WindowInsets.zero, side = InsetsSizeElement.Side.top
    var providedLocals: [ObjectIdentifier: Any] = [:]
    func measure(_ measurable: Measurable, _ c: Constraints) -> MeasureResult {
        let left = insets.settled.exclude(current(ModifierLocalConsumedWindowInsets)), rtl = owner?.layoutDirection == .rtl
        switch side {
        case .top, .bottom:
            let h = side == .top ? left.top : left.bottom
            guard h > 0 else { return layout(0, 0) { _ in } }
            let p = measurable.measure(Constraints(minW: c.minW, maxW: c.maxW, minH: h, maxH: h))
            return layout(p.width, h) { _ in p.place(x: 0, y: 0) }
        case .start, .end:
            let w = (side == .start) != rtl ? left.left : left.right
            guard w > 0 else { return layout(0, 0) { _ in } }
            let p = measurable.measure(Constraints(minW: w, maxW: w, minH: c.minH, maxH: c.maxH))
            return layout(w, p.height) { _ in p.place(x: 0, y: 0) }
        }
    }
}

/// Compose's RecalculateWindowInsetsModifierNode: what is consumed for those inside is how far this node is from each edge of the
/// window, so that only the insets that reach it are still applied.
final class RecalculateWindowInsetsNode: ModifierNode, LayoutModifierNode, ModifierLocalModifierNode {
    var providedLocals: [ObjectIdentifier: Any] = [:]
    /// From where it was last placed; nil while its size isn't fixed, when what is consumed further out stands.
    private var recalculated: WindowInsets?

    // As Compose: a question about size is passed on, and changes nothing here.
    func minIntrinsicWidth(_ m: Measurable, _ height: CGFloat) -> CGFloat { m.minIntrinsicWidth(height) }
    func maxIntrinsicWidth(_ m: Measurable, _ height: CGFloat) -> CGFloat { m.maxIntrinsicWidth(height) }
    func minIntrinsicHeight(_ m: Measurable, _ width: CGFloat) -> CGFloat { m.minIntrinsicHeight(width) }
    func maxIntrinsicHeight(_ m: Measurable, _ width: CGFloat) -> CGFloat { m.maxIntrinsicHeight(width) }

    func measure(_ measurable: Measurable, _ c: Constraints) -> MeasureResult {
        let fixed = c.minW == c.maxW && c.minH == c.maxH && c.maxW.isFinite && c.maxH.isFinite
        if !fixed, recalculated != nil { recalculated = nil; remeasureReaders() }
        provide(ModifierLocalConsumedWindowInsets, recalculated ?? current(ModifierLocalConsumedWindowInsets))
        let p = measurable.measure(c)
        if !fixed { return layout(p.width, p.height) { _ in p.place(x: 0, y: 0) } }
        return layout(c.maxW, c.maxH) { [weak self] scope in
            if let self, let at = scope.coordinates {
                let size = at.size, root = at.findRootCoordinates().size
                let topLeft = at.positionInRoot, bottomRight = at.localToRoot(CGPoint(x: size.width, y: size.height))
                let v = WindowInsets(left: PixelGrid.round(topLeft.x), top: PixelGrid.round(topLeft.y),
                                     right: PixelGrid.round(root.width - bottomRight.x), bottom: PixelGrid.round(root.height - bottomRight.y))
                if v != self.recalculated { self.recalculated = v; self.remeasureReaders() }
            }
            p.place(x: 0, y: 0)
        }
    }

    /// What pads by the insets below here measures again: they read what is consumed while measuring.
    private func remeasureReaders() { if let owner { insetReadersMeasureAgain(owner) } }
}
/// What pads by the insets in `n` and below reads what is consumed while measuring (Compose's invalidateChildConsumedInsets).
private func insetReadersMeasureAgain(_ n: LayoutNode) {
    if n.slots.contains(where: { s in s?.custom is InsetsPaddingNode || s?.custom is InsetsSizeNode || s?.custom is ConsumedInsetsNode }) { n.requestLayout() }
    n.children.forEach(insetReadersMeasureAgain)
}
struct RecalculateWindowInsetsElement: ModifierNodeElement {
    func create() -> RecalculateWindowInsetsNode { RecalculateWindowInsetsNode() }
    func update(_ node: RecalculateWindowInsetsNode) {}
}

public extension Modifier {
    /// Compose's `recalculateWindowInsets()`: for a part of the window that isn't padded where its parents say it is, such as content
    /// moved by an offset or a pane: insets inside only count as far as they reach it. Takes effect where its size is fixed.
    __consuming func recalculateWindowInsets() -> Modifier { then(RecalculateWindowInsetsElement()) }
    /// Compose's `windowInsetsPadding(insets)`: pads by the insets not already consumed by an ancestor,
    /// and consumes them for descendants.
    __consuming func windowInsetsPadding(_ insets: WindowInsets) -> Modifier { then(InsetsPaddingElement(insets: insets, pad: true)) }
    __consuming func windowInsetsPadding(_ insets: MutableWindowInsets) -> Modifier { then(InsetsPaddingElement(insets: .zero, pad: true, source: insets)) }
    /// Compose's `consumeWindowInsets(insets)`: descendants treat these insets as already applied.
    __consuming func consumeWindowInsets(_ insets: WindowInsets) -> Modifier { then(InsetsPaddingElement(insets: insets, pad: false)) }
    /// Compose's `consumeWindowInsets(paddingValues)` (e.g. a Scaffold's content padding).
    __consuming func consumeWindowInsets(_ paddingValues: EdgeInsets) -> Modifier {
        then(InsetsPaddingElement(insets: WindowInsets(left: paddingValues.left, top: paddingValues.top,
                                                       right: paddingValues.right, bottom: paddingValues.bottom), pad: false, adds: true, mirrors: paddingValues.isRelative))
    }
    __consuming func safeDrawingPadding() -> Modifier { windowInsetsPadding(.safeDrawing) }
    __consuming func safeContentPadding() -> Modifier { windowInsetsPadding(.safeContent) }
    __consuming func systemBarsPadding() -> Modifier { windowInsetsPadding(.systemBars) }
    __consuming func statusBarsPadding() -> Modifier { windowInsetsPadding(.statusBars) }
    __consuming func navigationBarsPadding() -> Modifier { windowInsetsPadding(.navigationBars) }
    __consuming func displayCutoutPadding() -> Modifier { windowInsetsPadding(.displayCutout) }
    __consuming func safeGesturesPadding() -> Modifier { windowInsetsPadding(.safeGestures) }
    __consuming func captionBarPadding() -> Modifier { windowInsetsPadding(.captionBar) }
    __consuming func waterfallPadding() -> Modifier { windowInsetsPadding(.waterfall) }
    __consuming func systemGesturesPadding() -> Modifier { windowInsetsPadding(.systemGestures) }
    __consuming func mandatorySystemGesturesPadding() -> Modifier { windowInsetsPadding(.mandatorySystemGestures) }
    /// Keyboard padding: content moves up with the keyboard, on its animation curve.
    __consuming func imePadding() -> Modifier { windowInsetsPadding(.ime) }
    /// As high or wide as the insets are, less what is consumed around it.
    __consuming func windowInsetsTopHeight(_ insets: WindowInsets) -> Modifier { then(InsetsSizeElement(insets: insets, side: .top)) }
    __consuming func windowInsetsBottomHeight(_ insets: WindowInsets) -> Modifier { then(InsetsSizeElement(insets: insets, side: .bottom)) }
    __consuming func windowInsetsStartWidth(_ insets: WindowInsets) -> Modifier { then(InsetsSizeElement(insets: insets, side: .start)) }
    __consuming func windowInsetsEndWidth(_ insets: WindowInsets) -> Modifier { then(InsetsSizeElement(insets: insets, side: .end)) }
}

#if canImport(UIKit)
extension ComposeView {
    /// Safe area → insets state.
    package func updateSafeArea() {
        let h = windowInsets
        var s = WindowInsets(safeAreaInsets)
        #if targetEnvironment(macCatalyst)
        let ownsTitlebar = windowChrome?.placeTitlebar() ?? false
        if ownsTitlebar { s = s.only([.left, .right, .bottom]) }
        #endif
        if h.safeArea.value != s { h.safeArea.value = s }
        #if os(tvOS)
        let status = WindowInsets(top: safeAreaInsets.top)          // no status bar
        #else
        var status = WindowInsets(top: window?.windowScene?.statusBarManager?.statusBarFrame.height ?? safeAreaInsets.top)
        #endif
        #if targetEnvironment(macCatalyst)
        if ownsTitlebar { status = .zero }
        #endif
        if h.statusBar.value != status { h.statusBar.value = status }
    }

    /// Keyboard frame changes: animate the IME inset with UIKit's duration and curve.
    func keyboardWillChange(_ n: Notification) {
        #if !os(tvOS)               // a TV's keyboard is a screen of its own
        guard let info = n.userInfo, let end = (info[UIResponder.keyboardFrameEndUserInfoKey] as? NSValue)?.cgRectValue
        else { return }
        let duration = (info[UIResponder.keyboardAnimationDurationUserInfoKey] as? Double) ?? 0.25
        let local = convert(end, from: nil)
        let overlap = max(0, bounds.maxY - local.minY)
        let target = Float(max(0, overlap - safeAreaInsets.bottom) + safeAreaInsets.bottom) * (overlap > 0 ? 1 : 0)
        let h = windowInsets
        if overlap > 0, keyboardDrag == nil { keyboardDrag = KeyboardDragProxy(host: self) }
        h.imeVisible.value = target > 0   // known as it starts, as Compose on Android
        h.imeTarget.value = CGFloat(target)
        imeTask?.cancel()
        let spec: AnimationSpec = duration <= 0 ? .snap() : .tween(durationMillis: Int(duration * 1000), easing: .keyboard)
        imeTask = Task { @MainActor in
            await h.imeAnimation.animateTo(target, animationSpec: spec)
        }
        #endif
    }
}

#endif
public extension Easing {
    /// The iOS keyboard's animation curve (UIView.AnimationCurve 7), approximated.
    static let keyboard = Easing(0.17, 0.59, 0.4, 0.77)
}
#endif
