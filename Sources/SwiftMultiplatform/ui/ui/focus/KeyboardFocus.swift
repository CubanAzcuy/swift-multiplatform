#if canImport(UIKit)
import UIKit

// The keyboard: where controls can have the focus, everything clickable is a stop for Tab and the arrows, and Return and Space press what has it.
// As in Compose, a control takes the focus only while the keyboard is in use: the first Tab or arrow begins that, a touch ends it.
// Which controls can have it is the system's (`KeyboardNavigation`): on iPad and iPhone Tab stops only at text fields and at what the app made
// `focusable`, as SwiftUI's does; Full Keyboard Access goes by the accessibility elements.

#if os(tvOS)
extension Modifier {
    __consuming func keyTarget(_ callback: Callback, enabled: Bool) -> Modifier { self }
    __consuming package func keyControl(_ shape: Shape, enabled: Bool, press: (() -> Void)? = nil, adjust: ((KeyAdjustment) -> Void)? = nil,
                    file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> Modifier { self }
}
#else
extension Modifier {
    __consuming func keyTarget(_ callback: Callback, enabled: Bool) -> Modifier {
        guard enabled, Composer.current != nil else { return self }
        return then(KeyTargetElement(callback: callback, shape: nil, adjust: nil, ring: LocalColorScheme.current.tint, mac: Mac.isOn))
    }

    /// For controls with a gesture of their own (switch, slider, stepper, segments): what Return and Space do, and what the arrows do.
    __consuming package func keyControl(_ shape: Shape, enabled: Bool, press: (() -> Void)? = nil, adjust: ((KeyAdjustment) -> Void)? = nil,
                    file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> Modifier {
        guard enabled, let c = Composer.current else { return self }
        return then(KeyTargetElement(callback: press.map { c.rememberCallback(siteKey(file, line, column), $0) }, shape: shape,
                                     adjust: adjust.map { memoLambda(file, line, column, $0) }, ring: LocalColorScheme.current.tint, mac: Mac.isOn))
    }
}
#endif

/// What an arrow or paging key asks of a control: Compose's Slider keys. `steps` counts hundredths of the range, or its own steps.
package enum KeyAdjustment: Equatable {
    case by(Int), page(Int), start, end

    /// Right and Up are more, Left and Down less; right to left, Left is more.
    init?(_ key: Key, rtl: Bool) {
        switch key {
        case .DirectionUp: self = .by(1)
        case .DirectionDown: self = .by(-1)
        case .DirectionRight: self = .by(rtl ? -1 : 1)
        case .DirectionLeft: self = .by(rtl ? 1 : -1)
        case .PageUp: self = .page(-1)
        case .PageDown: self = .page(1)
        case .MoveHome: self = .start
        case .MoveEnd: self = .end
        default: return nil
        }
    }

    /// Compose's `slideOnKeyEvents`: without steps a hundredth of the range, a page is a tenth of the steps, 1 to 10 of them.
    package func value(from v: Double, in range: ClosedRange<Double>, step: Double?) -> Double {
        let span = range.upperBound - range.lowerBound, count = step.map { $0 > 0 ? max(1, (span / $0).rounded()) : 100 } ?? 100
        let delta = span / count
        let raw: Double
        switch self {
        case .by(let n): raw = v + Double(n) * delta
        case .page(let n): raw = v + Double(n) * delta * min(10, max(1, (count / 10).rounded(.down)))
        case .start: raw = range.lowerBound
        case .end: raw = range.upperBound
        }
        return min(range.upperBound, max(range.lowerBound, raw))
    }
}

struct KeyTargetElement: ModifierNodeElement {
    let callback: Callback?, shape: Shape?, adjust: Lambda<(KeyAdjustment) -> Void>?, ring: Color, mac: Bool
    static func == (a: Self, b: Self) -> Bool {
        a.callback === b.callback && a.shape == b.shape && a.adjust === b.adjust && a.ring == b.ring && a.mac == b.mac
    }
    func create() -> KeyTargetNode { KeyTargetNode(self) }
    func update(_ node: KeyTargetNode) { node.update(self) }
}

package final class KeyTargetNode: FocusTargetNode, KeyInputModifierNode, DrawModifierNode {
    private var spec: KeyTargetElement
    private var pressedBy: Key?

    init(_ e: KeyTargetElement) {
        spec = e
        super.init()
        onFocusChange = { [weak self] _, now in
            guard let self else { return }
            if !now.isFocused { self.cancel() }
            self.spec.callback?.setFocused(now.isFocused)
            self.redrawRing()
            guard now.isFocused else { return }
            // Made only for the one that has the focus: lists have many of these.
            let b = BringIntoViewRequesterNode(BringIntoViewRequester())
            b.around = self
            Task { @MainActor in await b.show(nil) }
        }
    }
    func update(_ e: KeyTargetElement) {
        if spec.callback !== e.callback { cancel(); spec.callback?.setFocused(false); e.callback?.setFocused(focusState.isFocused) }
        let ring = spec.ring != e.ring || spec.shape != e.shape || spec.mac != e.mac
        spec = e
        if ring { redrawRing() }
    }
    package override func onDetach() {
        cancel()
        spec.callback?.setFocused(false)
        focusOwner?.lost(self)
        super.onDetach()
    }

    package override var isReachableForSystem: Bool { KeyboardNavigation.reachesControls(mac: spec.mac) }
    package override var isReachable: Bool { isReachableForSystem && (focusOwner?.usesKeys == true || InputModeManager.shared.current == .keyboard) }

    /// The ring may be drawn by another modifier, in a layer of its own.
    private func redrawRing() {
        invalidateDraw()
        for case let n as FocusShapeNode in owner?.allModifierNodes ?? [] { n.invalidateDraw() }
    }

    private func cancel() {
        guard pressedBy != nil else { return }
        pressedBy = nil
        spec.callback?.setPressed(false, cancelled: true, gated: false)
    }

    package func onKeyEvent(_ e: KeyEvent) -> Bool {
        if e.isMetaPressed || e.isCtrlPressed || e.isAltPressed { return false }
        if let adjust = spec.adjust, let a = KeyAdjustment(e.key, rtl: owner?.layoutDirection == .rtl) {
            if e.type == .keyDown { adjust.fn(a) }
            return true
        }
        guard let c = spec.callback, e.key == .Enter || e.key == .NumPadEnter || e.key == .Spacebar else { return false }
        switch e.type {
        case .keyDown:
            if pressedBy == nil { pressedBy = e.key; c.setPressed(true, gated: false) }        // held keys repeat
        case .keyUp:
            guard pressedBy == e.key else { return true }
            pressedBy = nil
            c.setPressed(false, gated: false)
            c()
        case .unknown: return false
        }
        return true
    }

    var showsRing: Bool { focusOwner.map { $0.focused === self && $0.focusIsKeyboardDriven } ?? false }
    var ring: (color: Color, mac: Bool) { (spec.ring, spec.mac) }

    package func draw(_ scope: ContentDrawScope) {
        scope.drawContent()
        guard showsRing, let owner, !owner.allModifierNodes.contains(where: { $0 is FocusShapeNode }) else { return }
        let radii = (spec.shape ?? owner.feedbackShape).radii(for: scope.size, owner.layoutDirection)
        FocusRing.draw(scope, spec.ring, radius: max(6, FocusRing.radius(radii)), mac: spec.mac)
    }
}

/// Where the ring of a clickable belongs when that isn't its own outline: around its glass, or `inset` inside a row whose card would cut it.
struct FocusShapeElement: ModifierNodeElement {
    let shape: Shape, inset: CGFloat
    func create() -> FocusShapeNode { FocusShapeNode(self) }
    func update(_ node: FocusShapeNode) { node.spec = self }
}
final class FocusShapeNode: ModifierNode, DrawModifierNode {
    var spec: FocusShapeElement
    init(_ e: FocusShapeElement) { spec = e }
    func draw(_ scope: ContentDrawScope) {
        scope.drawContent()
        guard let owner else { return }
        for case let t as KeyTargetNode in owner.allModifierNodes where t.showsRing {
            FocusRing.draw(scope, t.ring.color, radius: FocusRing.radius(spec.shape.radii(for: scope.size, owner.layoutDirection)), mac: t.ring.mac, inset: spec.inset)
        }
    }
}
extension Modifier {
    __consuming package func focusShape(_ shape: Shape, inset: CGFloat = 0) -> Modifier { TV.isOn ? self : then(FocusShapeElement(shape: shape, inset: inset)) }
}

enum FocusRing {
    static func radius(_ r: SIMD4<Float>) -> CGFloat { CGFloat(max(0, r.max())) }
    /// iPad: a line 2.5 pt wide, 3 pt outside. Mac: AppKit's, 3.5 pt from half a point inside to 3 outside, half see-through.
    static func draw(_ s: ContentDrawScope, _ color: Color, radius: CGFloat, mac: Bool, inset: CGFloat = 0) {
        let width: CGFloat = mac ? 3.5 : 2.5, out: CGFloat = (mac ? 1.25 : 3) - inset
        guard s.size.width > 0, s.size.height > 0 else { return }
        s.drawRoundRect(mac ? color.copy(alpha: color.alpha * 0.5) : color, topLeft: CGPoint(x: -out, y: -out),
                        size: CGSize(width: s.size.width + 2 * out, height: s.size.height + 2 * out), cornerRadius: min(radius + max(0, out), min(s.size.width, s.size.height) / 2 + out),
                        style: .stroke(width: width))
    }
}

enum KeyboardNavigation {
    /// For tests; nil follows the system.
    static var override: Bool?
    /// A Mac's Tab goes to controls only if "Keyboard navigation" is on in its settings, an iPad's or iPhone's never does (measured on iPadOS 27:
    /// buttons, switches, sliders, rows and an alert's buttons). An app that asks for it (`requestInputMode(.keyboard)`) has them all.
    static func reachesControls(mac: Bool) -> Bool {
        if let override { return override }
        if InputModeManager.shared.askedByApp { return true }
        return mac && UserDefaults.standard.integer(forKey: "AppleKeyboardUIMode") & 2 != 0
    }
}
#endif
