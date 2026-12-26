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

// androidx.compose.animation: EnterTransition / ExitTransition and their builders (fade, slide, expand/shrink,
// scale), EnterExitState, and the modifier that applies them to a Transition<EnterExitState>.

/// Compose's EnterExitState.
public enum EnterExitState: Equatable { case preEnter, visible, postExit }

public struct Fade: Equatable {
    public let alpha: Float
    public let animationSpec: AnimationSpec
}
/// `slideOffset(fullSize)`: the offset at the hidden end.
public struct Slide {
    public let slideOffset: (CGSize) -> CGPoint
    public let animationSpec: AnimationSpec
}
/// `size(fullSize)`: the size at the hidden end; `alignment` is the edge the content grows from / shrinks to.
public struct ChangeSize {
    public let alignment: Alignment
    public let size: (CGSize) -> CGSize
    public let animationSpec: AnimationSpec
    public let clip: Bool
}
public struct Scale: Equatable {
    public let scale: Float
    public let transformOrigin: TransformOrigin
    public let animationSpec: AnimationSpec
}

/// Compose's VeilConfig: a colour over the content.
public struct Veil: Equatable {
    public let initialColor: Color
    public let targetColor: Color
    public let animationSpec: AnimationSpec
    public let matchParentSize: Bool
}

/// Compose's TransitionData.
public struct TransitionData {
    public var fade: Fade?
    public var slide: Slide?
    public var changeSize: ChangeSize?
    public var scale: Scale?
    public var veil: Veil?
    public var hold = false
    /// Combination: the right side wins where both set an effect (Compose's `+`).
    func plus(_ o: TransitionData) -> TransitionData {
        TransitionData(fade: o.fade ?? fade, slide: o.slide ?? slide, changeSize: o.changeSize ?? changeSize,
                       scale: o.scale ?? scale, veil: o.veil ?? veil, hold: hold || o.hold)
    }
    var isEmpty: Bool { fade == nil && slide == nil && changeSize == nil && scale == nil && veil == nil && !hold }
}

/// Compose's EnterTransition: combine with `+` (`fadeIn() + expandVertically()`).
public struct EnterTransition: Equatable {
    public let data: TransitionData
    private let id: [TransitionID]
    init(_ data: TransitionData, id: TransitionID) { self.data = data; self.id = [id] }
    private init(_ data: TransitionData, ids: [TransitionID]) { self.data = data; id = ids }
    public static let None = EnterTransition(TransitionData(), ids: [])
    public static func + (a: EnterTransition, b: EnterTransition) -> EnterTransition { EnterTransition(a.data.plus(b.data), ids: TransitionID.merged(a.id, b.id)) }
    public static func == (a: EnterTransition, b: EnterTransition) -> Bool { a.id == b.id }
    /// Compose's `enter togetherWith exit`.
    public func togetherWith(_ exit: ExitTransition) -> ContentTransform { ContentTransform(targetContentEnter: self, initialContentExit: exit) }
}

/// Compose's ExitTransition.
public struct ExitTransition: Equatable {
    public let data: TransitionData
    private let id: [TransitionID]
    init(_ data: TransitionData, id: TransitionID) { self.data = data; self.id = [id] }
    private init(_ data: TransitionData, ids: [TransitionID]) { self.data = data; id = ids }
    public static let None = ExitTransition(TransitionData(), ids: [])
    /// Keeps the content as is until all other enter/exit transitions finish.
    public static let KeepUntilTransitionsFinished = ExitTransition(TransitionData(hold: true), id: TransitionID(.hold, "Keep"))
    public static func + (a: ExitTransition, b: ExitTransition) -> ExitTransition { ExitTransition(a.data.plus(b.data), ids: TransitionID.merged(a.id, b.id)) }
    public static func == (a: ExitTransition, b: ExitTransition) -> Bool { a.id == b.id }
}

/// Tells a closure builder's result from another's where the closures can't be compared (Compose compares by data).
private var transitionSerial = 0
private func serial() -> Int { transitionSerial += 1; return transitionSerial }

private func sameText(_ a: StaticString, _ b: StaticString) -> Bool {
    a.utf8Start == b.utf8Start || UnsafeBufferPointer(start: a.utf8Start, count: a.utf8CodeUnitCount).elementsEqual(UnsafeBufferPointer(start: b.utf8Start, count: b.utf8CodeUnitCount))
}
/// What two transitions are compared by. (Values, not text made of them: `fadeIn()` is called while composing.)
struct TransitionID: Equatable {
    /// Which effect it sets: of two that set the same one, the later counts (`+`).
    enum Effect: Int { case fade, slide, changeSize, scale, veil, hold }
    let effect: Effect, name: StaticString, value: Float, origin: TransformOrigin?, spec: AnimationSpec?, serial: Int
    /// What a closure builder was given: the same code over equal captures is the same transition (the default, say).
    let size: ((CGSize) -> CGSize)?, offset: ((CGSize) -> CGPoint)?
    let alignment: Alignment?, color: Color?, flag: Bool
    init(_ effect: Effect, _ name: StaticString, _ value: Float = 0, origin: TransformOrigin? = nil, spec: AnimationSpec? = nil, serial: Int = 0,
         size: ((CGSize) -> CGSize)? = nil, offset: ((CGSize) -> CGPoint)? = nil, alignment: Alignment? = nil, color: Color? = nil, flag: Bool = false) {
        self.effect = effect; self.name = name; self.value = value; self.origin = origin; self.spec = spec; self.serial = serial
        self.size = size; self.offset = offset; self.alignment = alignment; self.color = color; self.flag = flag
    }
    static func == (a: Self, b: Self) -> Bool {
        a.value == b.value && a.name.utf8CodeUnitCount == b.name.utf8CodeUnitCount && sameText(a.name, b.name) && a.origin == b.origin && a.spec == b.spec
            && a.alignment == b.alignment && a.color == b.color && a.flag == b.flag && (a.serial == b.serial || sameClosures(a, b))
    }
    private struct HeldSize { let f: (CGSize) -> CGSize }
    private struct HeldOffset { let f: (CGSize) -> CGPoint }
    private static func sameClosures(_ a: Self, _ b: Self) -> Bool {
        if let x = a.size, let y = b.size { return closuresEqual(in: HeldSize(f: x), HeldSize(f: y)) }
        if let x = a.offset, let y = b.offset { return closuresEqual(in: HeldOffset(f: x), HeldOffset(f: y)) }
        return false
    }
    /// Those of `a` that `b` doesn't set again, with `b`'s, in the order of the effects: the order they were added in doesn't count.
    static func merged(_ a: [Self], _ b: [Self]) -> [Self] {
        if a.isEmpty { return b }
        if b.isEmpty { return a }
        return (a.filter { x in !b.contains { $0.effect == x.effect } } + b).sorted { $0.effect.rawValue < $1.effect.rawValue }
    }
}

/// Compose's enter/exit default: spring(stiffness = StiffnessMediumLow).
public let defaultEnterExitSpring = AnimationSpec.spring(stiffness: Spring.StiffnessMediumLow)

/// Compose's DefaultScaleSpring: a finer threshold, so that the end of a scale doesn't jump.
public let defaultScaleSpring = AnimationSpec.spring(stiffness: Spring.StiffnessMediumLow, visibilityThreshold: 0.002)

// MARK: Fade

public func fadeIn(animationSpec: AnimationSpec = defaultEnterExitSpring, initialAlpha: Float = 0) -> EnterTransition {
    EnterTransition(TransitionData(fade: Fade(alpha: initialAlpha, animationSpec: animationSpec)), id: TransitionID(.fade, "fadeIn", initialAlpha, spec: animationSpec))
}
public func fadeOut(animationSpec: AnimationSpec = defaultEnterExitSpring, targetAlpha: Float = 0) -> ExitTransition {
    ExitTransition(TransitionData(fade: Fade(alpha: targetAlpha, animationSpec: animationSpec)), id: TransitionID(.fade, "fadeOut", targetAlpha, spec: animationSpec))
}

// MARK: Slide

public func slideIn(animationSpec: AnimationSpec = defaultEnterExitSpring, initialOffset: @escaping (CGSize) -> CGPoint) -> EnterTransition {
    EnterTransition(TransitionData(slide: Slide(slideOffset: initialOffset, animationSpec: animationSpec)), id: TransitionID(.slide, "slideIn", spec: animationSpec, serial: serial(), offset: initialOffset))
}
public func slideOut(animationSpec: AnimationSpec = defaultEnterExitSpring, targetOffset: @escaping (CGSize) -> CGPoint) -> ExitTransition {
    ExitTransition(TransitionData(slide: Slide(slideOffset: targetOffset, animationSpec: animationSpec)), id: TransitionID(.slide, "slideOut", spec: animationSpec, serial: serial(), offset: targetOffset))
}
public func slideInHorizontally(animationSpec: AnimationSpec = defaultEnterExitSpring,
                                initialOffsetX: @escaping (CGFloat) -> CGFloat = { -$0 / 2 }) -> EnterTransition {
    slideIn(animationSpec: animationSpec) { CGPoint(x: initialOffsetX($0.width), y: 0) }
}
public func slideInVertically(animationSpec: AnimationSpec = defaultEnterExitSpring,
                              initialOffsetY: @escaping (CGFloat) -> CGFloat = { -$0 / 2 }) -> EnterTransition {
    slideIn(animationSpec: animationSpec) { CGPoint(x: 0, y: initialOffsetY($0.height)) }
}
public func slideOutHorizontally(animationSpec: AnimationSpec = defaultEnterExitSpring,
                                 targetOffsetX: @escaping (CGFloat) -> CGFloat = { -$0 / 2 }) -> ExitTransition {
    slideOut(animationSpec: animationSpec) { CGPoint(x: targetOffsetX($0.width), y: 0) }
}
public func slideOutVertically(animationSpec: AnimationSpec = defaultEnterExitSpring,
                               targetOffsetY: @escaping (CGFloat) -> CGFloat = { -$0 / 2 }) -> ExitTransition {
    slideOut(animationSpec: animationSpec) { CGPoint(x: 0, y: targetOffsetY($0.height)) }
}

// MARK: Expand / shrink

public func expandIn(animationSpec: AnimationSpec = defaultEnterExitSpring, expandFrom: Alignment = .bottomEnd, clip: Bool = true,
                     initialSize: @escaping (CGSize) -> CGSize = { _ in .zero }) -> EnterTransition {
    EnterTransition(TransitionData(changeSize: ChangeSize(alignment: expandFrom, size: initialSize, animationSpec: animationSpec, clip: clip)),
                    id: TransitionID(.changeSize, "expandIn", spec: animationSpec, serial: serial(), size: initialSize, alignment: expandFrom, flag: clip))
}
public func shrinkOut(animationSpec: AnimationSpec = defaultEnterExitSpring, shrinkTowards: Alignment = .bottomEnd, clip: Bool = true,
                      targetSize: @escaping (CGSize) -> CGSize = { _ in .zero }) -> ExitTransition {
    ExitTransition(TransitionData(changeSize: ChangeSize(alignment: shrinkTowards, size: targetSize, animationSpec: animationSpec, clip: clip)),
                   id: TransitionID(.changeSize, "shrinkOut", spec: animationSpec, serial: serial(), size: targetSize, alignment: shrinkTowards, flag: clip))
}
public func expandHorizontally(animationSpec: AnimationSpec = defaultEnterExitSpring, expandFrom: HAlign = .end, clip: Bool = true,
                               initialWidth: @escaping (CGFloat) -> CGFloat = { _ in 0 }) -> EnterTransition {
    expandIn(animationSpec: animationSpec, expandFrom: Alignment(expandFrom, .center), clip: clip) { CGSize(width: initialWidth($0.width), height: $0.height) }
}
public func expandVertically(animationSpec: AnimationSpec = defaultEnterExitSpring, expandFrom: VAlign = .bottom, clip: Bool = true,
                             initialHeight: @escaping (CGFloat) -> CGFloat = { _ in 0 }) -> EnterTransition {
    expandIn(animationSpec: animationSpec, expandFrom: Alignment(.center, expandFrom), clip: clip) { CGSize(width: $0.width, height: initialHeight($0.height)) }
}
public func shrinkHorizontally(animationSpec: AnimationSpec = defaultEnterExitSpring, shrinkTowards: HAlign = .end, clip: Bool = true,
                               targetWidth: @escaping (CGFloat) -> CGFloat = { _ in 0 }) -> ExitTransition {
    shrinkOut(animationSpec: animationSpec, shrinkTowards: Alignment(shrinkTowards, .center), clip: clip) { CGSize(width: targetWidth($0.width), height: $0.height) }
}
public func shrinkVertically(animationSpec: AnimationSpec = defaultEnterExitSpring, shrinkTowards: VAlign = .bottom, clip: Bool = true,
                             targetHeight: @escaping (CGFloat) -> CGFloat = { _ in 0 }) -> ExitTransition {
    shrinkOut(animationSpec: animationSpec, shrinkTowards: Alignment(.center, shrinkTowards), clip: clip) { CGSize(width: $0.width, height: targetHeight($0.height)) }
}

// MARK: Scale

public func scaleIn(animationSpec: AnimationSpec = defaultScaleSpring, initialScale: Float = 0,
                    transformOrigin: TransformOrigin = .center) -> EnterTransition {
    EnterTransition(TransitionData(scale: Scale(scale: initialScale, transformOrigin: transformOrigin, animationSpec: animationSpec)),
                    id: TransitionID(.scale, "scaleIn", initialScale, origin: transformOrigin, spec: animationSpec))
}
public func scaleOut(animationSpec: AnimationSpec = defaultScaleSpring, targetScale: Float = 0,
                     transformOrigin: TransformOrigin = .center) -> ExitTransition {
    ExitTransition(TransitionData(scale: Scale(scale: targetScale, transformOrigin: transformOrigin, animationSpec: animationSpec)),
                   id: TransitionID(.scale, "scaleOut", targetScale, origin: transformOrigin, spec: animationSpec))
}

// MARK: Veil

/// Compose's `unveilIn(animationSpec, initialColor, matchParentSize)`: the content starts out under a colour that fades away.
public func unveilIn(animationSpec: AnimationSpec = defaultEnterExitSpring, initialColor: Color = Color(0, 0, 0, 0.5),
                     matchParentSize: Bool = false) -> EnterTransition {
    EnterTransition(TransitionData(veil: Veil(initialColor: initialColor, targetColor: initialColor.copy(alpha: 0),
                                              animationSpec: animationSpec, matchParentSize: matchParentSize)), id: TransitionID(.veil, "unveilIn", spec: animationSpec, color: initialColor, flag: matchParentSize))
}
/// Compose's `veilOut(animationSpec, targetColor, matchParentSize)`: a colour comes over the leaving content.
public func veilOut(animationSpec: AnimationSpec = defaultEnterExitSpring, targetColor: Color = Color(0, 0, 0, 0.5),
                    matchParentSize: Bool = false) -> ExitTransition {
    ExitTransition(TransitionData(veil: Veil(initialColor: targetColor.copy(alpha: 0), targetColor: targetColor,
                                             animationSpec: animationSpec, matchParentSize: matchParentSize)), id: TransitionID(.veil, "veilOut", spec: animationSpec, color: targetColor, flag: matchParentSize))
}

private final class VeilParent { var frame = CGRect.zero }

// MARK: - Compose's createModifier (pixels, and what a gesture hands over)

private final class VeilParentBox { var frame = CGRect.zero }

/// Compose's EnterExitTransitionTracker: the enter and exit of the runs that are still going, combined.
final class EnterExitTransitionTracker {
    let transformState = SharedMutableTransformState()
    private var wasMutating = false
    private var lastTarget: EnterExitState?
    private(set) var startsCatchUp = false
    private var activeEnter: TransitionData?
    private var activeExit: TransitionData?

    func update(_ mutableTransform: MutableTransform?, _ enter: TransitionData, _ exit: TransitionData, pending: EnterExitState?,
                current: EnterExitState, target: EnterExitState, isSeeking: Bool) -> (enter: TransitionData, exit: TransitionData) {
        transformState.mutableData = mutableTransform
        let isMutating = pending != nil && mutableTransform != nil
        let isSettled = current == target
        transformState.updateMutationState(isMutating: isMutating, isSettled: isSettled)
        if let last = lastTarget, (isSettled && !isMutating) || (last != target && !isMutating && !wasMutating) { transformState.clear() }
        lastTarget = target
        wasMutating = isMutating
        startsCatchUp = isMutating && !isSettled

        var activeEnter = self.activeEnter ?? enter, activeExit = self.activeExit ?? exit
        if current == target && current == .visible {
            activeEnter = isSeeking ? enter : TransitionData()
            activeExit = isSeeking ? exit : TransitionData()
        } else {
            if target != .postExit { activeEnter = activeEnter.plus(transformState.handoffEnter().data).plus(enter) }
            if target != .visible {
                let neutral = transformState.isMutating ? activeExit : activeExit.neutralized()
                activeExit = neutral.plus(transformState.handoffExit().data).plus(exit)
            }
        }
        self.activeEnter = activeEnter
        self.activeExit = activeExit
        return (activeEnter, activeExit)
    }
}

extension TransitionData {
    /// An exit that an enter overtook: it goes back to the content as it is.
    func neutralized() -> TransitionData {
        var d = self
        d.fade = fade.map { Fade(alpha: 1, animationSpec: $0.animationSpec) }
        d.scale = scale.map { Scale(scale: 1, transformOrigin: $0.transformOrigin, animationSpec: $0.animationSpec) }
        d.slide = slide.map { Slide(slideOffset: { _ in .zero }, animationSpec: $0.animationSpec) }
        d.changeSize = changeSize.map { ChangeSize(alignment: $0.alignment, size: { $0 }, animationSpec: $0.animationSpec, clip: $0.clip) }
        d.veil = veil.map { Veil(initialColor: $0.initialColor, targetColor: $0.initialColor, animationSpec: $0.animationSpec,
                                 matchParentSize: $0.matchParentSize) }
        return d
    }
}

/// A spring of pixels without a threshold of its own ends within one pixel (Compose's IntOffset and IntSize).
private func pixelSpec(_ s: AnimationSpec) -> AnimationSpec {
    switch s {
    case let .spring(d, k, nil): return .spring(dampingRatio: d, stiffness: k, visibilityThreshold: Float(1 / PixelGrid.scale))
    case let .delayedSpring(d, k, r, nil): return .delayedSpring(dampingRatio: d, stiffness: k, delayedRatio: r, visibilityThreshold: Float(1 / PixelGrid.scale))
    default: return s
    }
}

private func isEntering(_ s: TransitionSegment<EnterExitState>) -> Bool { s.isTransitioningTo(.preEnter, .visible) }
private func isExiting(_ s: TransitionSegment<EnterExitState>) -> Bool { s.isTransitioningTo(.visible, .postExit) }
/// The enter's spec while entering, the exit's while leaving, else `other`.
private func spec(_ s: TransitionSegment<EnterExitState>, _ enter: AnimationSpec?, _ exit: AnimationSpec?,
                  _ other: AnimationSpec = defaultEnterExitSpring) -> AnimationSpec {
    (isEntering(s) ? enter : isExiting(s) ? exit : nil) ?? other
}

private struct VeilContext {
    let e: TransitionData, x: TransitionData
    let animation: TransitionDeferredAnimation<EnterExitState, Color>?
    let state: SharedMutableTransformState
    let parent: VeilParentBox
    let matchParent: Bool
    let isEnabled: (() -> Bool)?
}

private func veilModifier(_ m: Modifier, _ v: VeilContext) -> Modifier {
    guard let animation = v.animation else { return m }
    let e = v.e, x = v.x, state = v.state, parent = v.parent, isEnabled = v.isEnabled
    var m = m
    if v.matchParent {
        m = m.onGloballyPositioned { at in
            let p = at.positionInParent
            parent.frame = CGRect(origin: CGPoint(x: -p.x, y: -p.y), size: at.parentLayoutCoordinates?.size ?? .zero)
        }
    }
    return m.drawWithContent { scope in
        scope.drawContent()
        if let isEnabled, !isEnabled() { return }
        let value = animation.animate(transitionSpec: { spec($0, e.veil?.animationSpec, x.veil?.animationSpec) },
                                      forcedInitialValue: state.veilHandoffValue) {
            switch $0 {
            case .visible: return e.veil?.targetColor ?? x.veil?.initialColor ?? Color(0, 0, 0, 0)
            case .preEnter: return e.veil?.initialColor ?? Color(0, 0, 0, 0)
            case .postExit: return x.veil?.targetColor ?? Color(0, 0, 0, 0)
            }
        }
        let color = state.combinedVeil(value)
        guard color.alpha > 0 else { return }
        if (e.veil ?? x.veil)?.matchParentSize == true { scope.drawRect(color, topLeft: parent.frame.origin, size: parent.frame.size) }
        else { scope.drawRect(color) }
    }
}

/// What one modifier keeps between frames.
final class EnterExitNodeBox {
    var lookaheadSize: CGSize?
    var currentAlignment: Alignment?
}

/// Compose's `Transition<EnterExitState>.createModifier`: size and slide are animated as sizes and offsets, and a
/// deferred transition's content can be moved by a `mutableTransform`. Android and Linux always; elsewhere only deferred
/// transitions (the others keep what was tuned).
func composeEnterExitModifier(_ t: Transition<EnterExitState>, enter: EnterTransition, exit: ExitTransition, label: String,
                              mutableTransform: MutableTransform?, tracker: EnterExitTransitionTracker,
                              isEnabled: (() -> Bool)?) -> Modifier {
    guard let c = Composer.current else { return .empty }
    let state = tracker.transformState
    state.clock = c.composition.recomposer?.frameClock
    let (e, x) = tracker.update(mutableTransform, enter.data, exit.data, pending: t.pendingTargetState, current: t.currentState,
                                target: t.targetState, isSeeking: t.isSeekable && !t.isSettled)
    if tracker.startsCatchUp { LaunchedEffect(ObjectIdentifier(tracker)) { _ in await state.startCatchUp() } }
    let slideAnimation = e.slide != nil || x.slide != nil || state.slideRequiresAnimation
        ? t.createDeferredAnimation(.point, label: "\(label) slide") : nil
    let changesSize = e.changeSize != nil || x.changeSize != nil
    let sizeAnimation = changesSize ? t.createDeferredAnimation(.size, label: "\(label) shrink/expand") : nil
    let offsetAnimation = changesSize ? t.createDeferredAnimation(.point, label: "\(label) InterruptionHandlingOffset") : nil
    let clips = changesSize && e.changeSize?.clip != false && x.changeSize?.clip != false
    let veilAnimation = e.veil != nil || x.veil != nil || state.veilRequiresAnimation
        ? t.createDeferredAnimation(.color, label: "\(label) veil") : nil
    let alphaAnimation = e.fade != nil || x.fade != nil || state.alphaRequiresAnimation
        ? t.createDeferredAnimation(.float, label: "\(label) alpha") : nil
    let scales = e.scale != nil || x.scale != nil || state.scaleRequiresAnimation
    let scaleAnimation = scales ? t.createDeferredAnimation(.float, label: "\(label) scale") : nil
    let originAnimation = scales ? t.createDeferredAnimation(.transformOrigin, label: "TransformOriginInterruptionHandling") : nil
    let box = c.rememberImpl(siteKey(#fileID, #line, #column), keys: []) { EnterExitNodeBox() }

    let originWhenVisible = t.currentState == .preEnter ? (e.scale?.transformOrigin ?? x.scale?.transformOrigin)
                                                        : (x.scale?.transformOrigin ?? e.scale?.transformOrigin)
    let layerBlock: (inout GraphicsLayerScope) -> Void = { layer in
        if let isEnabled, !isEnabled() { return }
        let alpha = alphaAnimation?.animate(transitionSpec: { spec($0, e.fade?.animationSpec, x.fade?.animationSpec) },
                                            forcedInitialValue: state.alphaHandoffValue) {
            switch $0 { case .visible: return 1; case .preEnter: return e.fade?.alpha ?? 1; case .postExit: return x.fade?.alpha ?? 1 }
        }
        let scale = scaleAnimation?.animate(transitionSpec: { spec($0, e.scale?.animationSpec, x.scale?.animationSpec, defaultScaleSpring) },
                                            forcedInitialValue: state.scaleHandoffValue, forcedInitialVelocity: state.scaleHandoffVelocity) {
            switch $0 { case .visible: return 1; case .preEnter: return e.scale?.scale ?? 1; case .postExit: return x.scale?.scale ?? 1 }
        }
        let origin = originAnimation?.animate(transitionSpec: { _ in .spring() }, forcedInitialValue: state.transformOriginHandoffValue) {
            switch $0 {
            case .visible: return originWhenVisible ?? .center
            case .preEnter: return e.scale?.transformOrigin ?? x.scale?.transformOrigin ?? .center
            case .postExit: return x.scale?.transformOrigin ?? .center
            }
        }
        layer.alpha = CGFloat(min(max(state.combinedAlpha(alpha ?? 1), 0), 1))
        let s = CGFloat(state.combinedScale(scale ?? 1))
        layer.scaleX = s
        layer.scaleY = s
        layer.transformOrigin = state.combinedTransformOrigin(origin ?? .center)
    }

    let matchParent = e.veil?.matchParentSize ?? x.veil?.matchParentSize ?? state.mutableData?.veilMatchParentSize ?? false
    let parent = c.rememberImpl(siteKey(#fileID, #line, #column), keys: []) { VeilParentBox() }
    let veil = VeilContext(e: e, x: x, animation: veilAnimation, state: state, parent: parent, matchParent: matchParent, isEnabled: isEnabled)
    var result = Modifier.empty
    if matchParent { result = veilModifier(result, veil) }
    if clips {
        result = result.graphicsLayer { s in s.clip = isEnabled?() ?? true }
    }
    if t.isDeferred {
        result = result.modifierLocalProvider(ModifierLocalSharedMutableTransformState) { state }
            .onPlaced { state.parentLayoutCoordinates = $0 }
    }
    result = result.lookaheadAware().layout { measurable, constraints in
        if t.currentState == t.targetState { box.currentAlignment = nil }
        let segment = t.segment
        let alignment = isEntering(segment) ? (e.changeSize?.alignment ?? x.changeSize?.alignment)
                                            : (x.changeSize?.alignment ?? e.changeSize?.alignment)
        if t.currentState != t.targetState && box.currentAlignment == nil { box.currentAlignment = alignment ?? .topStart }
        let lookahead = (measurable as? LayoutNode.ChainMeasurable)?.ctx.lookahead == true
        let p = measurable.measure(constraints)
        let measured = CGSize(width: p.width, height: p.height)
        if lookahead {
            box.lookaheadSize = measured
            return SwiftMultiplatform.layout(measured.width, measured.height) { _ in p.place(.zero) }
        }
        if let isEnabled, !isEnabled() { return SwiftMultiplatform.layout(p.width, p.height) { _ in p.place(.zero) } }
        let target = box.lookaheadSize ?? measured
        let animated = sizeAnimation?.animate(transitionSpec: { s in
            pixelSpec(spec(s, e.changeSize?.animationSpec, x.changeSize?.animationSpec))
        }) { state in
            let size: CGSize
            switch state {
            case .visible: return target
            case .preEnter: size = e.changeSize?.size(target) ?? target
            case .postExit: size = x.changeSize?.size(target) ?? target
            }
            return CGSize(width: max(0, size.width), height: max(0, size.height))
        }
        let current = constraints.constrain(animated ?? measured)
        let delta = offsetAnimation?.animate(transitionSpec: { _ in pixelSpec(defaultEnterExitSpring) }) { state -> CGPoint in
            guard state == .postExit, let from = box.currentAlignment, let alignment, from != alignment, let change = x.changeSize else { return .zero }
            let end = change.size(target)
            let a = alignment.align(target, end, .ltr), b = from.align(target, end, .ltr)
            return CGPoint(x: a.x - b.x, y: a.y - b.y)
        } ?? .zero
        let slide = slideAnimation?.animate(transitionSpec: { s in
            pixelSpec(spec(s, e.slide?.animationSpec, x.slide?.animationSpec))
        }, forcedInitialValue: state.slideHandoffValue, forcedInitialVelocity: state.slideHandoffVelocity) { to in
            switch to {
            case .visible: return .zero
            case .preEnter: return e.slide?.slideOffset(target) ?? .zero
            case .postExit: return x.slide?.slideOffset(target) ?? .zero
            }
        }
        return SwiftMultiplatform.layout(current.width, current.height) { _ in
            let moved = state.combinedSlide(slide ?? .zero, measured)
            var at = box.currentAlignment?.align(target, current, .ltr) ?? .zero
            at.x += moved.x + delta.x
            at.y += moved.y + delta.y
            // Compose runs a layer's block as it places it, ours when it is drawn. The fade and scale have to be there for a seek to know
            // how long the transition is, also where nothing is drawn.
            if t.currentState != t.targetState { Snapshot.withoutReadObservation { var unused = GraphicsLayerScope(); layerBlock(&unused) } }
            p.placeWithLayer(x: PixelGrid.round(at.x), y: PixelGrid.round(at.y), layerBlock: layerBlock)
        }
    }
    if !matchParent { result = veilModifier(result, veil) }
    return result
}

// MARK: - Applying enter/exit to a Transition<EnterExitState>

/// Springs animate the effects as a 0…1 fraction; give them a fraction-sized visibility threshold.
private func fractionSpec(_ s: AnimationSpec?) -> AnimationSpec {
    guard let s else { return defaultEnterExitSpring }
    if case let .spring(d, k, _) = s { return .spring(dampingRatio: d, stiffness: k, visibilityThreshold: 0.001) }
    if case let .delayedSpring(d, k, r, _) = s { return .delayedSpring(dampingRatio: d, stiffness: k, delayedRatio: r, visibilityThreshold: 0.001) }
    return s
}

final class EnterExitLayoutBox { var fullSize: CGSize = .zero }

/// Compose's `Transition<EnterExitState>.createModifier(enter, exit, label)`. Size and slide go through
/// placement (hit testing follows), alpha and scale through a graphics layer (redraw only).
func enterExitModifier(_ t: Transition<EnterExitState>, enter: EnterTransition, exit: ExitTransition, label: String,
                       site: Int, mutableTransform: MutableTransform? = nil, tracker: EnterExitTransitionTracker? = nil,
                       isEnabled: (() -> Bool)? = nil) -> Modifier {
    var result = Modifier.empty
    key(AnyHashable(site)) {
        #if os(Android) || os(Linux)
        let asCompose = true
        #else
        let asCompose = t.isDeferred
        #endif
        if asCompose {
            guard let c = Composer.current else { return }
            let tracker = tracker ?? c.rememberImpl(siteKey(#fileID, #line, #column), keys: [ObjectIdentifier(t)]) { EnterExitTransitionTracker() }
            result = composeEnterExitModifier(t, enter: enter, exit: exit, label: label, mutableTransform: mutableTransform,
                                              tracker: tracker, isEnabled: isEnabled)
            return
        }
        let e = enter.data, x = exit.data
        let direction = LocalLayoutDirection.current
        func spec(_ seg: TransitionSegment<EnterExitState>, _ enterSpec: AnimationSpec?, _ exitSpec: AnimationSpec?) -> AnimationSpec {
            if seg.isTransitioningTo(.preEnter, .visible) || seg.targetState == .visible { return fractionSpec(enterSpec) }
            return fractionSpec(exitSpec)
        }
        // Alpha.
        let alpha: TransitionAnimationState<Float>? = (e.fade != nil || x.fade != nil) ?
            t.animateFloat(transitionSpec: { spec($0, e.fade?.animationSpec, x.fade?.animationSpec) }, label: "\(label) alpha") {
                switch $0 { case .preEnter: return e.fade?.alpha ?? 1; case .visible: return 1; case .postExit: return x.fade?.alpha ?? 1 }
            } : nil
        // Scale.
        let scale: TransitionAnimationState<Float>? = (e.scale != nil || x.scale != nil) ?
            t.animateFloat(transitionSpec: { spec($0, e.scale?.animationSpec, x.scale?.animationSpec) }, label: "\(label) scale") {
                switch $0 { case .preEnter: return e.scale?.scale ?? 1; case .visible: return 1; case .postExit: return x.scale?.scale ?? 1 }
            } : nil
        // Slide: −1 = enter offset, 0 = in place, +1 = exit offset.
        let slide: TransitionAnimationState<Float>? = (e.slide != nil || x.slide != nil) ?
            t.animateFloat(transitionSpec: { spec($0, e.slide?.animationSpec, x.slide?.animationSpec) }, label: "\(label) slide") {
                switch $0 { case .preEnter: return e.slide != nil ? -1 : 0; case .visible: return 0; case .postExit: return x.slide != nil ? 1 : 0 }
            } : nil
        // Size: −1 = enter's initial size, 0 = full, +1 = exit's target size.
        let size: TransitionAnimationState<Float>? = (e.changeSize != nil || x.changeSize != nil) ?
            t.animateFloat(transitionSpec: { spec($0, e.changeSize?.animationSpec, x.changeSize?.animationSpec) }, label: "\(label) size") {
                switch $0 { case .preEnter: return e.changeSize != nil ? -1 : 0; case .visible: return 0; case .postExit: return x.changeSize != nil ? 1 : 0 }
            } : nil

        if size != nil || slide != nil {
            let clip = e.changeSize?.clip != false && x.changeSize?.clip != false      // one side's false is enough, as in Compose
            if clip && size != nil {
                if let isEnabled { result = result.graphicsLayer { s in s.clip = isEnabled() } } else { result = result.clipToBounds() }
            }
            result = result.lookaheadAware().layout { measurable, constraints in
                let p = measurable.measure(constraints)
                let full = CGSize(width: p.width, height: p.height)
                if let isEnabled, !isEnabled() { return SwiftMultiplatform.layout(p.width, p.height) { _ in p.place(.zero) } }
                // The lookahead sees where it ends: shared elements aim at that.
                if (measurable as? LayoutNode.ChainMeasurable)?.ctx.lookahead == true { return SwiftMultiplatform.layout(p.width, p.height) { _ in p.place(.zero) } }
                var box = full
                var align = Alignment.bottomEnd
                if let q = size?.value {
                    if q < 0, let cs = e.changeSize {
                        let s0 = cs.size(full), f = CGFloat(-q)
                        box = CGSize(width: full.width + (s0.width - full.width) * f, height: full.height + (s0.height - full.height) * f)
                        align = cs.alignment
                    } else if q > 0, let cs = x.changeSize {
                        let s1 = cs.size(full), f = CGFloat(q)
                        box = CGSize(width: full.width + (s1.width - full.width) * f, height: full.height + (s1.height - full.height) * f)
                        align = cs.alignment
                    }
                    box = CGSize(width: max(0, box.width), height: max(0, box.height))
                }
                var off = align.align(full, box, direction)
                if let p = slide?.value {
                    if p < 0, let sl = e.slide { let o = sl.slideOffset(full); off.x += o.x * CGFloat(-p); off.y += o.y * CGFloat(-p) }
                    if p > 0, let sl = x.slide { let o = sl.slideOffset(full); off.x += o.x * CGFloat(p); off.y += o.y * CGFloat(p) }
                }
                let size = constraints.constrain(box)
                return SwiftMultiplatform.layout(size.width, size.height) { _ in p.place(off) }
            }
        }
        // Veil: over the content; with matchParentSize over all of the parent.
        if e.veil != nil || x.veil != nil {
            let color = t.animateColor(transitionSpec: { seg in
                (seg.targetState == .visible ? e.veil?.animationSpec : x.veil?.animationSpec) ?? defaultEnterExitSpring
            }, label: "\(label) veil") {
                switch $0 {
                case .visible: return e.veil?.targetColor ?? x.veil?.initialColor ?? Color(0, 0, 0, 0)
                case .preEnter: return e.veil?.initialColor ?? Color(0, 0, 0, 0)
                case .postExit: return x.veil?.targetColor ?? Color(0, 0, 0, 0)
                }
            }
            let parent: VeilParent? = (e.veil ?? x.veil)?.matchParentSize == true ? remember { VeilParent() } : nil
            if let parent {
                result = result.onGloballyPositioned { c in
                    let at = c.positionInParent
                    parent.frame = CGRect(origin: CGPoint(x: -at.x, y: -at.y), size: c.parentLayoutCoordinates?.size ?? .zero)
                }
            }
            result = result.drawWithContent { scope in
                scope.drawContent()
                if let a = isEnabled, !a() { return }
                let c = color.value
                guard c.alpha > 0 else { return }
                if let parent { scope.drawRect(c, topLeft: parent.frame.origin, size: parent.frame.size) } else { scope.drawRect(c) }
            }
        }
        if alpha != nil || scale != nil {
            // By where it comes from: an exit turned round keeps its origin.
            let origin = (t.currentState == .preEnter ? e.scale?.transformOrigin ?? x.scale?.transformOrigin
                                                      : x.scale?.transformOrigin ?? e.scale?.transformOrigin) ?? .center
            result = result.graphicsLayer { s in
                if let isEnabled, !isEnabled() { return }
                if let a = alpha { s.alpha = CGFloat(min(max(a.value, 0), 1)) }
                if let sc = scale { s.scaleX = CGFloat(sc.value); s.scaleY = CGFloat(sc.value); s.transformOrigin = origin }
            }
        }
    }
    return result
}
#endif
