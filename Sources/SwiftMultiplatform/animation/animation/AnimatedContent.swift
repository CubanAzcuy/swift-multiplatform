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

// androidx.compose.animation: AnimatedContent (ContentTransform, SizeTransform, slideIntoContainer /
// slideOutOfContainer) and Crossfade. Outgoing content stays composed (keyed by contentKey) until its exit ends.

/// Compose's SizeTransform: animates the container between the initial and target content sizes.
public struct SizeTransform {
    public let clip: Bool
    public let sizeAnimationSpec: (CGSize, CGSize) -> AnimationSpec
    public init(clip: Bool = true,
                sizeAnimationSpec: @escaping (CGSize, CGSize) -> AnimationSpec = { _, _ in .spring(stiffness: Spring.StiffnessMediumLow, visibilityThreshold: 1) }) {
        self.clip = clip; self.sizeAnimationSpec = sizeAnimationSpec
    }
}

/// Compose's ContentTransform: how the target content enters, how the initial content exits, which is on top,
/// and how the container's size changes.
public struct ContentTransform {
    public let targetContentEnter: EnterTransition
    public let initialContentExit: ExitTransition
    public var targetContentZIndex: CGFloat
    public var sizeTransform: SizeTransform?
    /// Not Compose's: how dark the content underneath gets while this one is over it, and on what spec (Apple's push).
    public var coveredDim: Float = 0
    public var coveredDimSpec: AnimationSpec = .spring()
    public init(targetContentEnter: EnterTransition, initialContentExit: ExitTransition, targetContentZIndex: CGFloat = 0,
                sizeTransform: SizeTransform? = SizeTransform()) {
        self.targetContentEnter = targetContentEnter; self.initialContentExit = initialContentExit
        self.targetContentZIndex = targetContentZIndex; self.sizeTransform = sizeTransform
    }
    /// Compose's `ContentTransform using SizeTransform`.
    public func using(_ sizeTransform: SizeTransform?) -> ContentTransform {
        var c = self; c.sizeTransform = sizeTransform; return c
    }
}

/// Compose's MutableContentTransform: what a gesture does to what leaves and what comes while the transition is deferred.
public final class MutableContentTransform {
    let targetTransform: MutableTransform
    let initialTransform: MutableTransform
    public init(initialVeilMatchParentSize: Bool = false, targetVeilMatchParentSize: Bool = false,
                initialOffsetVelocityProvider: (() -> CGPoint)? = nil, targetOffsetVelocityProvider: (() -> CGPoint)? = nil,
                _ block: (MutableContentTransform) -> Void = { _ in }) {
        targetTransform = MutableTransform(veilMatchParentSize: targetVeilMatchParentSize, offsetVelocityProvider: targetOffsetVelocityProvider)
        initialTransform = MutableTransform(veilMatchParentSize: initialVeilMatchParentSize, offsetVelocityProvider: initialOffsetVelocityProvider)
        block(self)
    }
    public func initialContentTransform(_ block: @escaping (MutableTransformScope, _ fullSize: CGSize) -> Void) { initialTransform.update(block) }
    public func targetContentTransform(_ block: @escaping (MutableTransformScope, _ fullSize: CGSize) -> Void) { targetTransform.update(block) }
}

/// Compose's AnimatedContentTransitionScope.SlideDirection.
public enum SlideDirection { case left, right, up, down, start, end }

/// Compose's AnimatedContentTransitionScope: the segment plus container-relative slides.
public final class AnimatedContentTransitionScope<S: Equatable> {
    public let initialState: S
    public let targetState: S
    public let contentAlignment: Alignment
    public let layoutDirection: LayoutDirection          // a transition of another library mirrors its slides by it
    /// The container's size and the target content's, as last measured.
    let containerSize: () -> CGSize?, targetSize: () -> CGSize?
    init(initialState: S, targetState: S, contentAlignment: Alignment, layoutDirection: LayoutDirection,
         containerSize: @escaping () -> CGSize?, targetSize: @escaping () -> CGSize?) {
        self.initialState = initialState; self.targetState = targetState
        self.contentAlignment = contentAlignment; self.layoutDirection = layoutDirection
        self.containerSize = containerSize; self.targetSize = targetSize
    }
    public func isTransitioningTo(_ initial: S, _ target: S) -> Bool { initial == initialState && target == targetState }

    private func resolve(_ d: SlideDirection) -> SlideDirection {
        switch d {
        case .start: return layoutDirection == .rtl ? .right : .left
        case .end: return layoutDirection == .rtl ? .left : .right
        default: return d
        }
    }

    /// Compose's `slideIntoContainer(towards, animationSpec, initialOffset)`: the incoming content slides in
    /// from the container's edge, moving `towards`.
    public func slideIntoContainer(towards: SlideDirection,
                                   animationSpec: AnimationSpec = .spring(visibilityThreshold: 1),
                                   initialOffset: @escaping (CGFloat) -> CGFloat = { $0 }) -> EnterTransition {
        let size = containerSize, alignment = contentAlignment
        // A child of `length` (square, as Compose asks) in the container: where it stands, and the container.
        let place = { (length: CGFloat) -> (CGPoint, CGSize) in
            let child = CGSize(width: length, height: length), box = size() ?? child
            return (alignment.align(child, box, .ltr), box)
        }
        switch resolve(towards) {
        case .left: return slideInHorizontally(animationSpec: animationSpec) { w in let (at, box) = place(w); return initialOffset(box.width - at.x) }
        case .right: return slideInHorizontally(animationSpec: animationSpec) { w in initialOffset(-place(w).0.x - w) }
        case .up: return slideInVertically(animationSpec: animationSpec) { h in let (at, box) = place(h); return initialOffset(box.height - at.y) }
        default: return slideInVertically(animationSpec: animationSpec) { h in initialOffset(-place(h).0.y - h) }
        }
    }
    /// Compose's `slideOutOfContainer(towards, animationSpec, targetOffset)`: to the edge of the target's size.
    public func slideOutOfContainer(towards: SlideDirection,
                                    animationSpec: AnimationSpec = .spring(visibilityThreshold: 1),
                                    targetOffset: @escaping (CGFloat) -> CGFloat = { $0 }) -> ExitTransition {
        let size = targetSize, alignment = contentAlignment
        let place = { (length: CGFloat) -> (CGPoint, CGSize) in
            let child = CGSize(width: length, height: length), box = size() ?? .zero
            return (alignment.align(child, box, .ltr), box)
        }
        switch resolve(towards) {
        case .left: return slideOutHorizontally(animationSpec: animationSpec) { w in targetOffset(-place(w).0.x - w) }
        case .right: return slideOutHorizontally(animationSpec: animationSpec) { w in let (at, box) = place(w); return targetOffset(-at.x + box.width) }
        case .up: return slideOutVertically(animationSpec: animationSpec) { h in targetOffset(-place(h).0.y - h) }
        default: return slideOutVertically(animationSpec: animationSpec) { h in let (at, box) = place(h); return targetOffset(-at.y + box.height) }
        }
    }
    /// Compose's `ContentTransform using SizeTransform` helper on the scope.
    public func using(_ transform: ContentTransform, _ sizeTransform: SizeTransform?) -> ContentTransform { transform.using(sizeTransform) }
}

/// Compose's AnimatedContentScope (an AnimatedVisibilityScope for each content).
public typealias AnimatedContentScope = AnimatedVisibilityScope

/// Compose's AnimatedContentDefaults / default transitionSpec: fade in + scale in from 92% after 90 ms,
/// fade out in 90 ms.
public func defaultAnimatedContentTransform<S>(_ scope: AnimatedContentTransitionScope<S>) -> ContentTransform {
    (fadeIn(animationSpec: .tween(durationMillis: 220, delayMillis: 90))
        + scaleIn(animationSpec: .tween(durationMillis: 220, delayMillis: 90), initialScale: 0.92))
        .togetherWith(fadeOut(animationSpec: .tween(durationMillis: 90)))
}

private final class AnimatedContentState<S: Equatable> {
    /// Each content keeps the zIndex it came with, also when it leaves.
    var zIndices: [AnyHashable: CGFloat] = [:]
    var visible: [S] = []
    var transformTarget: S?
    var transform: ContentTransform?
    /// Of what a deferred transition has prepared.
    var pendingKey: AnyHashable?
    var pendingTransform: ContentTransform?
    var mutableTransform: MutableContentTransform?
    var sizeAnim: Animatable<CGSize>?
    var sizeTarget: CGSize?
    /// The size at the last layout.
    var lastSize: CGSize?
    /// The target content's own size.
    var targetSize: CGSize?
    var seekedSize: SeekedSize?
    weak var clock: FrameClock?
    #if os(Android) || os(Linux)
    /// As Compose, a content keeps the enter it came with, and the exit it was given when it stopped being the target.
    var enters: [AnyHashable: EnterTransition] = [:]
    var exits: [AnyHashable: ExitTransition] = [:]
    var lastTarget: AnyHashable?
    #endif
}

/// The container's size while the transition is sought: it follows the seek, as Compose's size animation inside the transition.
private final class SeekedSize: TransitionAnimation {
    let from: CGSize, to: CGSize
    private let animation: TargetBasedAnimation<CGSize>
    private let playTime = mutableStateOf(Int64(0))
    init(from: CGSize, to: CGSize, spec: AnimationSpec, playTime: Int64) {
        self.from = from; self.to = to
        animation = TargetBasedAnimation(animationSpec: spec, typeConverter: .size, initialValue: from, targetValue: to)
        self.playTime.value = playTime
    }
    var value: CGSize { animation.getValueFromNanos(playTime.value) }
    var isFinished: Bool { true }
    func reset() {}
    var seekDurationNanos: Int64 { animation.durationNanos }
    func advance(_ playTimeNanos: Int64) -> Bool { true }
    func seek(fraction: Float, totalNanos: Int64) { playTime.value = Int64(Double(totalNanos) * Double(fraction)) }
}

/// Compose's `AnimatedContent(targetState, modifier, transitionSpec, contentAlignment, label, contentKey, content)`.
public func AnimatedContent<S: Equatable>(_ targetState: S, modifier: Modifier = .empty,
                                          transitionSpec: (AnimatedContentTransitionScope<S>) -> ContentTransform = defaultAnimatedContentTransform,
                                          contentAlignment: Alignment = .topStart, label: String = "AnimatedContent",
                                          contentKey: @escaping (S) -> AnyHashable,
                                          file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                                          content: (AnimatedContentScope, S) -> Void) {
    let t = updateTransition(targetState, label: label, file: file, line: line, column: column)
    t.AnimatedContent(modifier: modifier, transitionSpec: transitionSpec, contentAlignment: contentAlignment, contentKey: contentKey,
                      file: file, line: line, column: column, content: content)
}
public func AnimatedContent<S: Hashable>(_ targetState: S, modifier: Modifier = .empty,
                                         transitionSpec: (AnimatedContentTransitionScope<S>) -> ContentTransform = defaultAnimatedContentTransform,
                                         contentAlignment: Alignment = .topStart, label: String = "AnimatedContent",
                                         file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                                         content: (AnimatedContentScope, S) -> Void) {
    AnimatedContent(targetState, modifier: modifier, transitionSpec: transitionSpec, contentAlignment: contentAlignment, label: label,
                    contentKey: { AnyHashable($0) }, file: file, line: line, column: column, content: content)
}

public extension DeferredTransition {
    /// Compose's `DeferredTransition<S>.DeferredAnimatedContent(..., mutableTransformSpec)`.
    func DeferredAnimatedContent(modifier: Modifier = .empty,
                                 transitionSpec: (AnimatedContentTransitionScope<S>) -> ContentTransform = defaultAnimatedContentTransform,
                                 contentAlignment: Alignment = .topStart,
                                 contentKey: @escaping (S) -> AnyHashable,
                                 mutableTransformSpec: (AnimatedContentTransitionScope<S>) -> MutableContentTransform? = { _ in nil },
                                 file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                                 content: (AnimatedContentScope, S) -> Void) {
        animatedContentImpl(modifier: modifier, transitionSpec: transitionSpec, contentAlignment: contentAlignment, contentKey: contentKey,
                            mutableTransformSpec: mutableTransformSpec, file: file, line: line, column: column, content: content)
    }
}

public extension Transition {
    /// The same, told apart by the state itself (Compose's default `contentKey`).
    func AnimatedContent(modifier: Modifier = .empty,
                         transitionSpec: (AnimatedContentTransitionScope<S>) -> ContentTransform = defaultAnimatedContentTransform,
                         contentAlignment: Alignment = .topStart,
                         file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                         content: (AnimatedContentScope, S) -> Void) where S: Hashable {
        animatedContentImpl(modifier: modifier, transitionSpec: transitionSpec, contentAlignment: contentAlignment, contentKey: { AnyHashable($0) },
                            mutableTransformSpec: { _ in nil }, file: file, line: line, column: column, content: content)
    }

    /// Compose's `Transition<S>.AnimatedContent(modifier, transitionSpec, contentAlignment, contentKey, content)`.
    func AnimatedContent(modifier: Modifier = .empty,
                         transitionSpec: (AnimatedContentTransitionScope<S>) -> ContentTransform = defaultAnimatedContentTransform,
                         contentAlignment: Alignment = .topStart,
                         contentKey: @escaping (S) -> AnyHashable,
                         file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                         content: (AnimatedContentScope, S) -> Void) {
        animatedContentImpl(modifier: modifier, transitionSpec: transitionSpec, contentAlignment: contentAlignment, contentKey: contentKey,
                            mutableTransformSpec: { _ in nil }, file: file, line: line, column: column, content: content)
    }

    internal func animatedContentImpl(modifier: Modifier, transitionSpec: (AnimatedContentTransitionScope<S>) -> ContentTransform,
                                      contentAlignment: Alignment, contentKey: @escaping (S) -> AnyHashable,
                                      mutableTransformSpec: (AnimatedContentTransitionScope<S>) -> MutableContentTransform?,
                                      file: StaticString, line: UInt, column: UInt, content: (AnimatedContentScope, S) -> Void) {
        guard let c = Composer.current else { preconditionFailure("AnimatedContent outside composition") }
        let site = siteKey(file, line, column)
        let st = c.rememberImpl(site &+ 3, keys: []) { AnimatedContentState<S>() }
        st.clock = c.composition.recomposer?.frameClock
        let target = targetState, current = currentState
        if st.visible.isEmpty { st.visible = [current] }
        // A new target: compute its ContentTransform once (Compose evaluates transitionSpec per segment).
        if st.transformTarget != target || st.transform == nil {
            st.transformTarget = target
            st.transform = transitionSpec(AnimatedContentTransitionScope(initialState: current, targetState: target,
                                                                        contentAlignment: contentAlignment, layoutDirection: LocalLayoutDirection.current,
                                                                        containerSize: { [weak st] in st?.lastSize }, targetSize: { [weak st] in st?.targetSize }))
        }
        // The newest state of a kind takes the place of the one that is shown.
        // While it changes, the target is drawn last, also one that is on its way out and comes back.
        if let i = st.visible.firstIndex(where: { contentKey($0) == contentKey(target) }) {
            if current != target { st.visible.remove(at: i); st.visible.append(target) } else { st.visible[i] = target }
        } else { st.visible.append(target) }
        let pending = pendingTargetState
        if !isRunning && current == target && pending == nil { st.visible = st.visible.filter { contentKey($0) == contentKey(target) } }
        let transform = st.transform!
        let targetKey = contentKey(target)
        // What a deferred transition has prepared is composed, and measured, before it becomes the target.
        let pendingKey = pending.map(contentKey)
        if let pending, let key = pendingKey {
            if st.pendingKey != key {
                st.pendingKey = key
                let scope = AnimatedContentTransitionScope(initialState: target, targetState: pending, contentAlignment: contentAlignment,
                                                           layoutDirection: LocalLayoutDirection.current,
                                                           containerSize: { [weak st] in st?.lastSize }, targetSize: { [weak st] in st?.targetSize })
                st.pendingTransform = transitionSpec(scope)
                st.mutableTransform = key != targetKey ? mutableTransformSpec(scope) : MutableContentTransform()
            }
            if key != targetKey {
                if let i = st.visible.firstIndex(where: { contentKey($0) == key }) { st.visible[i] = pending } else { st.visible.append(pending) }
                st.zIndices[key] = st.pendingTransform!.targetContentZIndex
            }
        } else {
            st.pendingKey = nil; st.pendingTransform = nil; st.mutableTransform = nil
        }
        // Only what is prepared and not yet the target.
        let prepared = pendingKey == targetKey ? nil : pendingKey
        let pendingEnter = st.pendingTransform?.targetContentEnter
        st.zIndices[targetKey] = transform.targetContentZIndex
        let shownKeys = Set(st.visible.map(contentKey))
        st.zIndices = st.zIndices.filter { shownKeys.contains($0.key) }
        let zIndices = st.zIndices
        let sizeTransform = transform.sizeTransform
        let direction = LocalLayoutDirection.current
        // Only while the size animates: at rest a shadow may reach over the edge.
        #if os(Android) || os(Linux)
        let sizing = false
        #else
        let sizing = st.sizeAnim?.isRunning ?? false      // its own spring may outlast the content's
        #endif
        let mod = (sizeTransform?.clip ?? false) && (isRunning || current != target || sizing) ? modifier.clipToBounds() : modifier
        let visibleStates = st.visible
        #if os(Android) || os(Linux)
        if st.lastTarget != targetKey {
            if let last = st.lastTarget { st.exits[last] = transform.initialContentExit }
            st.lastTarget = targetKey
            st.enters[targetKey] = st.enters[targetKey] ?? transform.targetContentEnter
        }
        if let key = prepared, let pendingEnter { st.enters[key] = pendingEnter; st.exits[key] = nil }
        for s in visibleStates {
            let k = contentKey(s)
            if st.enters[k] == nil { st.enters[k] = transform.targetContentEnter }
            if k != targetKey && k != prepared && st.exits[k] == nil { st.exits[k] = transform.initialContentExit }
        }
        st.enters = st.enters.filter { shownKeys.contains($0.key) }
        st.exits = st.exits.filter { shownKeys.contains($0.key) }
        let enters = st.enters, exits = st.exits
        #endif
        let mutable = st.mutableTransform
        #if os(Android) || os(Linux)
        // As Compose, the size is a value of the transition while it runs: currentState waits for it.
        let sizeAnimation = sizeTransform != nil && current != target ? createDeferredAnimation(.size, label: "size") : nil
        let initialState = current
        #endif
        Layout(mod, file: file, line: line, column: column, content: {
            for s in visibleStates {
                let k = contentKey(s)
                key(k) {
                    #if os(Android) || os(Linux)
                    let enter = enters[k] ?? transform.targetContentEnter
                    let exit = k == prepared ? .None : exits[k] ?? transform.initialContentExit
                    #else
                    let enter = k == prepared ? pendingEnter ?? transform.targetContentEnter : transform.targetContentEnter
                    let exit = k == prepared ? .None : transform.initialContentExit
                    #endif
                    let gesture = k == prepared ? mutable?.targetTransform
                        : (k == targetKey && prepared != nil ? mutable?.initialTransform : nil)
                    self.animatedVisibility(visible: { contentKey($0) == k },
                                            modifier: Modifier.layoutId(k).zIndex(zIndices[k] ?? 0),
                                            enter: enter, exit: exit, keepsAfterExit: exit.data.hold, mutableTransform: gesture) { scope in
                        content(scope, s)
                    }
                }
            }
        }) { measurables, constraints in
            let placed = measurables.map { ($0.layoutId, $0.measure(constraints)) }
            let targetPlaceable = placed.first { $0.0 == targetKey }?.1
            // What is only prepared does not count for the size.
            let counted = prepared == nil ? placed : placed.filter { $0.0 != prepared }
            let natural = targetPlaceable.map { CGSize(width: $0.width, height: $0.height) }
                ?? CGSize(width: counted.map(\.1.width).max() ?? 0, height: counted.map(\.1.height).max() ?? 0)
            var size = natural
            #if os(Android) || os(Linux)
            if let sizeTransform, let sizeAnimation {
                let last = st.lastSize ?? natural
                size = sizeAnimation.animate(transitionSpec: { _ in sizeTransform.sizeAnimationSpec(last, natural) }) {
                    $0 == initialState ? last : natural
                }
            }
            st.lastSize = size
            #else
            if let sizeTransform {
                if st.sizeAnim == nil { st.sizeAnim = Animatable(natural, converter: .size, clock: st.clock); st.sizeTarget = natural }
                if self.isSeekable && !self.isSettled {
                    let from = st.seekedSize?.from ?? st.sizeAnim!.value
                    if st.seekedSize == nil || st.seekedSize?.to != natural {
                        if let old = st.seekedSize { self.remove(old) }
                        let seeked = SeekedSize(from: from, to: natural, spec: sizeTransform.sizeAnimationSpec(from, natural),
                                                playTime: self.seekPlayTimeNanos)
                        self.add(seeked)
                        st.seekedSize = seeked
                    }
                } else if let seeked = st.seekedSize {
                    // Settled: the seek has brought the size to its end, or back.
                    self.remove(seeked)
                    st.seekedSize = nil
                    st.sizeAnim = Animatable(natural, converter: .size, clock: st.clock); st.sizeTarget = natural
                }
                let anim = st.sizeAnim!
                if st.seekedSize == nil && st.sizeTarget != natural {
                    let from = anim.value
                    st.sizeTarget = natural
                    let spec = sizeTransform.sizeAnimationSpec(from, natural)
                    Task { @MainActor in _ = await anim.animateTo(natural, animationSpec: spec) }
                }
                size = st.seekedSize?.value ?? anim.value
            }
            #endif
            st.targetSize = natural
            #if os(Android) || os(Linux)
            // Compose: without a SizeTransform the container is as large as its largest content.
            if sizeTransform == nil {
                size = CGSize(width: counted.map(\.1.width).max() ?? 0, height: counted.map(\.1.height).max() ?? 0)
            }
            #endif
            size = constraints.constrain(size)
            return SwiftMultiplatform.layout(size.width, size.height) { _ in
                for (_, p) in placed {
                    p.place(contentAlignment.align(CGSize(width: p.width, height: p.height), size, direction))
                }
            }
        }
    }
}

// MARK: - Crossfade

private final class CrossfadeState<S> { var visible: [S] = [] }

/// Compose's `Crossfade(targetState, modifier, animationSpec, label, content)`.
public func Crossfade<S: Hashable>(_ targetState: S, modifier: Modifier = .empty, animationSpec: AnimationSpec = .tween(),
                                   label: String = "Crossfade",
                                   file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                                   content: (S) -> Void) {
    let t = updateTransition(targetState, label: label, file: file, line: line, column: column)
    t.Crossfade(modifier: modifier, animationSpec: animationSpec, contentKey: { AnyHashable($0) },
                file: file, line: line, column: column, content: content)
}

/// SwiftUI's `.transition(.blurReplace)`, used like `Crossfade`: the old and the new content melt into each other
/// through a blur, as the content of a glass button does when its symbol changes (iOS 26: 0.5 s without a bounce).
public func BlurReplace<S: Hashable>(_ targetState: S, modifier: Modifier = .empty,
                                     animationSpec: AnimationSpec = .spring(dampingRatio: 1, stiffness: 158, visibilityThreshold: 0.001),
                                     blurRadius: CGFloat = 8, label: String = "BlurReplace",
                                     file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                                     content: (S) -> Void) {
    let t = updateTransition(targetState, label: label, file: file, line: line, column: column)
    t.crossfade(modifier: modifier, animationSpec: animationSpec, blurRadius: blurRadius, contentKey: { AnyHashable($0) },
                file: file, line: line, column: column, content: content)
}

public extension Transition {
    /// Compose's `Transition<S>.Crossfade(modifier, animationSpec, contentKey, content)`.
    func Crossfade(modifier: Modifier = .empty, animationSpec: AnimationSpec = .tween(),
                   contentKey: @escaping (S) -> AnyHashable,
                   file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                   content: (S) -> Void) {
        crossfade(modifier: modifier, animationSpec: animationSpec, blurRadius: 0, contentKey: contentKey,
                  file: file, line: line, column: column, content: content)
    }

    internal func crossfade(modifier: Modifier, animationSpec: AnimationSpec, blurRadius: CGFloat, contentKey: @escaping (S) -> AnyHashable,
                            file: StaticString, line: UInt, column: UInt, content: (S) -> Void) {
        guard let c = Composer.current else { preconditionFailure("Crossfade outside composition") }
        let st = c.rememberImpl(siteKey(file, line, column) &+ 5, keys: []) { CrossfadeState<S>() }
        let target = targetState
        if st.visible.isEmpty { st.visible = [currentState] }
        // The newest state of a kind takes the place of the one that is shown.
        if let i = st.visible.firstIndex(where: { contentKey($0) == contentKey(target) }) { st.visible[i] = target } else { st.visible.append(target) }
        if !isRunning && currentState == target { st.visible = st.visible.filter { contentKey($0) == contentKey(target) } }
        let states = st.visible
        Box(modifier, file: file, line: line, column: column) {
            for s in states {
                let k = contentKey(s)
                key(k) {
                    let alpha = self.animateFloat(transitionSpec: { _ in animationSpec }, label: "Crossfade") { contentKey($0) == k ? 1 : 0 }
                    Box(Modifier.graphicsLayer {
                        let a = CGFloat(min(max(alpha.value, 0), 1)), blur = blurRadius * 4 * a * (1 - a)      // sharp at both ends
                        $0.alpha = a
                        if blur > 0.1 { $0.renderEffect = BlurEffect(blur, blur, .decal) }
                    }) { content(s) }
                }
            }
        }
    }
}
#endif
