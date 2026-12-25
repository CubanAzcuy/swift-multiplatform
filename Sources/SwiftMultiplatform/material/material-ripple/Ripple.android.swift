/*
 * Copyright 2021 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift, together with Ripple.kt's RippleNode and StateLayer. The pressed ripple is Android's
// own RippleDrawable, in a small host view on the Kotlin side (RippleContainer), as in Compose; on Linux CommonRipple's circles. The inset focus
// ring is drawn here from what material3 gives for it (Google's drawing is in a material-ripple whose source we don't have).
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation

/// A ripple for a design system of your own.
public func createRippleModifierNode(interactionSource: InteractionSource, bounded: Bool, radius: CGFloat?, color: @escaping ColorProducer,
                                                rippleAlpha: @escaping () -> RippleAlpha, focusRing: RippleFocusRing? = nil) -> IndicationNode {
    RippleNode(source: interactionSource, bounded: bounded, radius: radius, color: color, alpha: rippleAlpha, ring: focusRing)
}

/// Two strokes inside `shape` while the element has the focus: the inner one first, the outer one over it. Insets and widths are in dp.
public struct RippleFocusRing {
    public var shape: Shape
    public var outerStrokeInset, outerStrokeWidth, innerStrokeInset, innerStrokeWidth: CGFloat
    public var outerStrokeColor, innerStrokeColor: ColorProducer
    public var focusingAnimationSpec, unfocusingAnimationSpec: AnimationSpec
    public init(shape: Shape, outerStrokeInset: CGFloat, outerStrokeWidth: CGFloat, outerStrokeColor: @escaping ColorProducer, innerStrokeInset: CGFloat, innerStrokeWidth: CGFloat,
                innerStrokeColor: @escaping ColorProducer, focusingAnimationSpec: AnimationSpec, unfocusingAnimationSpec: AnimationSpec) {
        self.shape = shape; self.outerStrokeInset = outerStrokeInset; self.outerStrokeWidth = outerStrokeWidth; self.outerStrokeColor = outerStrokeColor
        self.innerStrokeInset = innerStrokeInset; self.innerStrokeWidth = innerStrokeWidth; self.innerStrokeColor = innerStrokeColor
        self.focusingAnimationSpec = focusingAnimationSpec; self.unfocusingAnimationSpec = unfocusingAnimationSpec
    }
}

/// Tells Kotlin about a ripple: pressed at a place (pixels), released or gone. Set by ComposeView.jni.
nonisolated(unsafe) var changeRipple: (_ what: Int32, _ id: Int32, _ at: CGPoint, _ size: SIMD2<Int32>, _ radius: Int32, _ color: Int32, _ bounded: Bool) -> Void = { _, _, _, _, _, _, _ in }

final class RippleNode: IndicationNode {
    private static var nextID: Int32 = 1
    private struct Weak { weak var node: RippleNode? }
    private static var all: [Int32: Weak] = [:]
    /// Android wants this ripple drawn again.
    static func changed(_ id: Int32) { all[id]?.node?.invalidateDraw() }

    private let id: Int32
    let bounded: Bool, radius: CGFloat?
    private let alphaOf: () -> RippleAlpha, colorOf: ColorProducer
    private var alpha: RippleAlpha { alphaOf() }
    private var color: Color { colorOf() }
#if os(Linux)
    private let ripples = CommonRipples()
#endif
    private var size: CGSize = .zero, used = false
    /// Hover, focus and drag, the latest last.
    private var states: [(id: ObjectIdentifier, alpha: Float, incoming: Int, outgoing: Int)] = []
    private let animated = Animatable(Float(0), converter: .float)
    private let ring: RippleFocusRing?
    /// How much of the focus ring is there.
    private let ringShown = Animatable(Float(0), converter: .float)

    init(source: InteractionSource, bounded: Bool, radius: CGFloat?, color: @escaping ColorProducer, alpha: @escaping () -> RippleAlpha, ring: RippleFocusRing? = nil) {
        self.bounded = bounded; self.radius = radius; colorOf = color; alphaOf = alpha; self.ring = ring
        id = RippleNode.nextID; RippleNode.nextID += 1
        super.init(source: source)
    }
    override func onAttach() { super.onAttach(); RippleNode.all[id] = Weak(node: self) }
    override func onDetach() {
        super.onDetach(); RippleNode.all[id] = nil
        if used { used = false; changeRipple(2, id, .zero, .zero, 0, 0, bounded) }
        states.removeAll(); pending.removeAll(); focuses.removeAll()
#if os(Linux)
        ripples.clear()
#endif
    }
    private var pixels: SIMD2<Int32> { SIMD2(Int32((size.width * PixelGrid.scale).rounded()), Int32((size.height * PixelGrid.scale).rounded())) }
    private var endRadius: CGFloat { radius ?? getRippleEndRadius(bounded: bounded, size) }
    private var pressedColor: Int32 { Int32(bitPattern: color.copy(alpha: alpha.pressedAlpha).toArgb()) }

    override func onInteraction(_ i: Interaction) {
        switch i {
        case is PressInteraction.Press, is PressInteraction.Release, is PressInteraction.Cancel:
            // Without a size yet, the next drawing starts it (Compose's pendingInteractions).
            if size == .zero { pending.append(i); invalidateDraw() } else { press(i) }
        case let e as HoverInteraction.Enter: add(e, alpha.hoveredAlpha, incoming: 15, outgoing: 15)
        case let e as HoverInteraction.Exit: remove(e.enter)
        case let e as FocusInteraction.Focus:
            if let ring { focuses.insert(ObjectIdentifier(e)); showRing(1, ring.focusingAnimationSpec) } else { add(e, alpha.focusedAlpha, incoming: 45, outgoing: 15) }
        case let e as FocusInteraction.Unfocus:
            if let ring { focuses.remove(ObjectIdentifier(e.focus)); if focuses.isEmpty { showRing(0, ring.unfocusingAnimationSpec) } } else { remove(e.focus) }
        case let e as DragInteraction.Start: add(e, alpha.draggedAlpha, incoming: 45, outgoing: 150)
        case let e as DragInteraction.Stop: remove(e.start)
        case let e as DragInteraction.Cancel: remove(e.start)
        default: break
        }
    }
    private var pending: [Interaction] = []
    private var focuses: Set<ObjectIdentifier> = []
    private func showRing(_ target: Float, _ spec: AnimationSpec) {
        invalidateDraw()
        Task { @MainActor [ringShown] in _ = await ringShown.animateTo(target, animationSpec: spec) }
    }
    private func drawRing(_ scope: ContentDrawScope, _ ring: RippleFocusRing, _ shown: CGFloat) {
        func stroke(_ inset: CGFloat, _ width: CGFloat, _ color: Color) {
            // The middle of the line is half its width further in.
            let width = width * shown, by = inset + width / 2
            let room = CGSize(width: scope.size.width - 2 * by, height: scope.size.height - 2 * by)
            guard width > 0, room.width > 0, room.height > 0 else { return }
            let path = Path()
            // Rounded corners stay concentric with the element's; other outlines are made for the smaller size.
            if case let .rounded(_, a, b, c, d) = ring.shape.createOutline(size: scope.size, layoutDirection: scope.layoutDirection) {
                path.addRoundRect(CGRect(origin: CGPoint(x: by, y: by), size: room), topLeft: max(a - by, 0), topRight: max(b - by, 0), bottomRight: max(c - by, 0), bottomLeft: max(d - by, 0))
            } else {
                switch ring.shape.createOutline(size: room, layoutDirection: scope.layoutDirection) {
                case .generic(let p): path.addPath(p, offset: CGPoint(x: by, y: by))
                default: path.addRect(CGRect(origin: CGPoint(x: by, y: by), size: room))
                }
            }
            scope.drawPath(path, color: color, style: .stroke(width: width))
        }
        stroke(ring.innerStrokeInset, ring.innerStrokeWidth, ring.innerStrokeColor())
        stroke(ring.outerStrokeInset, ring.outerStrokeWidth, ring.outerStrokeColor())
    }
    private func press(_ i: Interaction) {
#if os(Linux)
        // play.cpp has no RippleDrawable: the circle is drawn here, as CommonRipple does.
        if let p = i as? PressInteraction.Press {
            ripples.add(p, at: p.pressPosition, radius: endRadius, bounded: bounded) { [weak self] in self?.invalidateDraw() }
        } else if let r = i as? PressInteraction.Release { ripples.remove(r.press) }
        else if let c = i as? PressInteraction.Cancel { ripples.remove(c.press) }
#else
        if let p = i as? PressInteraction.Press {
            used = true
            changeRipple(0, id, CGPoint(x: p.pressPosition.x * PixelGrid.scale, y: p.pressPosition.y * PixelGrid.scale), pixels, Int32((endRadius * PixelGrid.scale).rounded()), pressedColor, bounded)
        } else { changeRipple(1, id, .zero, .zero, 0, 0, bounded) }
#endif
        invalidateDraw()
    }
    private func add(_ o: AnyObject, _ alpha: Float, incoming: Int, outgoing: Int) {
        states.append((ObjectIdentifier(o), alpha, incoming, outgoing)); go(to: alpha, incoming)
    }
    /// The state left over comes in with its own spec; the last one goes out with the spec of the one that left.
    private func remove(_ o: AnyObject) {
        guard let was = states.last else { return }
        states.removeAll { $0.id == ObjectIdentifier(o) }
        if was.id != states.last?.id { if let now = states.last { go(to: now.alpha, now.incoming) } else { go(to: 0, was.outgoing) } }
    }
    private func go(to target: Float, _ milliseconds: Int) {
        invalidateDraw()
        Task { @MainActor [animated] in _ = await animated.animateTo(target, animationSpec: .tween(durationMillis: milliseconds, easing: LinearEasing)) }
    }
    override func draw(_ scope: ContentDrawScope) {
        scope.drawContent()
        size = scope.size
        if !pending.isEmpty { let all = pending; pending.removeAll(); all.forEach(press) }
        let a = animated.value
        if a > 0 {
            let c = color.copy(alpha: a), r = endRadius
            if bounded { scope.clipRect { scope.drawCircle(c, radius: r) } } else { scope.drawCircle(c, radius: r) }
        }
#if os(Linux)
        if alpha.pressedAlpha != 0 { ripples.draw(scope, color: color.copy(alpha: alpha.pressedAlpha)) }
#endif
        if used { scope.recorder.addRipple(id, at: scope.origin, pixels, radius: Int32((endRadius * PixelGrid.scale).rounded()), color: pressedColor) }
        if let ring { let shown = CGFloat(ringShown.value); if shown > 0 { drawRing(scope, ring, shown) } }
    }
}
#endif
