/*
 * Copyright 2026 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift; offsets and sizes in points.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// Milliseconds for the velocity of a gesture, in tests.
var transformTestTimeSource: (() -> Double)?

// MARK: - MutableTransform and MutableTransformScope

/// Compose's MutableTransform: how a gesture moves content while its transition is deferred.
public final class MutableTransform {
    var veilMatchParentSize: Bool
    var offsetVelocityProvider: (() -> CGPoint)?
    var block: ((MutableTransformScope, CGSize) -> Void)?
    /// `offsetVelocityProvider`: points per second, for the handoff; without it the velocity is tracked.
    public init(veilMatchParentSize: Bool = false, offsetVelocityProvider: (() -> CGPoint)? = nil,
                block: ((MutableTransformScope, _ fullSize: CGSize) -> Void)? = nil) {
        self.veilMatchParentSize = veilMatchParentSize
        self.offsetVelocityProvider = offsetVelocityProvider
        self.block = block
    }
    public func update(_ block: @escaping (MutableTransformScope, _ fullSize: CGSize) -> Void) { self.block = block }
    func clear() { block = nil; veilMatchParentSize = false; offsetVelocityProvider = nil }
}

/// Compose's MutableTransformScope: what is set here is applied to the content instead of the transition's own value.
public protocol MutableTransformScope: AnyObject {
    var alpha: Float { get set }
    var scale: Float { get set }
    var transformOrigin: TransformOrigin { get set }
    var offset: CGPoint { get set }
    var veil: Color { get set }
}

final class MutableTransformScopeImpl: MutableTransformScope {
    private let alphaBox = mutableStateOf(Float(1)), scaleBox = mutableStateOf(Float(1))
    private let originBox = mutableStateOf(TransformOrigin.center), veilBox = mutableStateOf(Color(0, 0, 0, 0))
    private let alphaSet = mutableStateOf(false), scaleSet = mutableStateOf(false)
    private let originSet = mutableStateOf(false), veilSet = mutableStateOf(false)
    var isAlphaMutated: Bool { alphaSet.value }
    var isScaleMutated: Bool { scaleSet.value }
    var isTransformOriginMutated: Bool { originSet.value }
    var isVeilMutated: Bool { veilSet.value }
    private(set) var isOffsetMutated = false
    /// Plain, as in Compose: it is written inside placement, which would otherwise ask for itself again.
    private var offsetValue = CGPoint.zero
    var alpha: Float { get { alphaBox.value } set { alphaBox.value = newValue; alphaSet.value = true } }
    var scale: Float { get { scaleBox.value } set { scaleBox.value = newValue; scaleSet.value = true } }
    var offset: CGPoint { get { offsetValue } set { offsetValue = newValue; isOffsetMutated = true } }
    var transformOrigin: TransformOrigin { get { originBox.value } set { originBox.value = newValue; originSet.value = true } }
    var veil: Color { get { veilBox.value } set { veilBox.value = newValue; veilSet.value = true } }
    func reset() {
        alphaBox.value = 1; alphaSet.value = false
        scaleBox.value = 1; scaleSet.value = false
        offsetValue = .zero; isOffsetMutated = false
        originBox.value = .center; originSet.value = false
        veilBox.value = Color(0, 0, 0, 0); veilSet.value = false
    }
}

let ModifierLocalSharedMutableTransformState: ProvidableModifierLocal<SharedMutableTransformState?> = modifierLocalOf { nil }

enum MutationPhase { case idle, mutatingPendingCatchUp, mutatingCatchingUp, mutating, handoff }

// MARK: - SharedMutableTransformState

/// The speed of one value that a gesture writes: Compose's VelocityTracker (least squares, the last 100 ms, a 40 ms
/// gap starts anew, no limit), times in milliseconds, speeds per second.
private struct GestureTrack {
    private let x = VelocityTracker1D(strategy: .lsq2), y = VelocityTracker1D(strategy: .lsq2)
    private var value: CGPoint?
    private var time = 0.0

    mutating func add(_ new: CGPoint, at now: Double) {
        #if !(os(Android) || os(Linux))
        // The content may be placed more than once for one value: that is no sample of its own.
        if new == value { return }
        #endif
        value = new
        time = now
        x.addDataPoint(timeMillis: now, dataPoint: new.x)
        y.addDataPoint(timeMillis: now, dataPoint: new.y)
    }

    func speed(at now: Double) -> CGPoint {
        #if !(os(Android) || os(Linux))
        // As a finger that rests before it lifts, on Apple: nothing is carried on. Compose has no such sample at the
        // release and goes on with the last movement.
        if now - time > 40 { return .zero }
        #endif
        return CGPoint(x: x.calculateVelocity(), y: y.calculateVelocity())
    }

    mutating func reset() {
        value = nil
        x.resetTracking()
        y.resetTracking()
    }
}

final class SharedMutableTransformState {
    private let phaseBox = mutableStateOf(MutationPhase.idle)
    var mutationPhase: MutationPhase {
        get { phaseBox.value }
        set { if phaseBox.untrackedValue != newValue { phaseBox.value = newValue } }
    }
    var isMutating: Bool {
        let p = mutationPhase
        return p == .mutatingPendingCatchUp || p == .mutatingCatchingUp || p == .mutating
    }
    var isHandoffActive: Bool { mutationPhase == .handoff }

    func updateMutationState(isMutating: Bool, isSettled: Bool) {
        let current = phaseBox.untrackedValue
        if isMutating {
            if current == .idle || current == .handoff {
                transformScope.reset()
                mutationPhase = isSettled ? .mutating : .mutatingPendingCatchUp
                scaleHandoffVelocity = nil
                slideHandoffVelocity = nil
            }
        } else if current == .mutatingPendingCatchUp || current == .mutatingCatchingUp || current == .mutating {
            mutationPhase = .handoff
            calculateHandoffVelocities()
        }
    }

    private(set) var lastMutableData: MutableTransform?
    var mutableData: MutableTransform? {
        didSet { if let mutableData { lastMutableData = mutableData } }
    }
    let transformScope = MutableTransformScopeImpl()
    var activeScale: Float { transformScope.isScaleMutated ? transformScope.scale : 1 }
    var activeOffset: CGPoint { transformScope.isOffsetMutated ? transformScope.offset : .zero }
    var activeTransformOrigin: TransformOrigin { transformScope.isTransformOriginMutated ? transformScope.transformOrigin : .center }

    var parentLayoutCoordinates: LayoutCoordinates?
    var lastVeil = Color(0, 0, 0, 0)
    var lastAlpha: Float = 1
    var lastScale: Float = 1
    var lastTransformOrigin = TransformOrigin.center
    var lastSlide = CGPoint.zero
    var lastManualScale: Float = 1
    var lastManualSlide = CGPoint.zero

    var activeTransitionAlpha: Float = 1
    var activeTransitionScale: Float = 1
    var activeTransitionSlide = CGPoint.zero
    var activeTransitionVeil = Color(0, 0, 0, 0)
    var activeTransitionTransformOrigin = TransformOrigin.center

    var initialManualAlpha: Float = 1
    var initialManualScale: Float = 1
    var initialManualSlide = CGPoint.zero

    lazy var catchUpAlpha = Animatable<Float>(1, converter: .float, clock: clock)
    lazy var catchUpScale = Animatable<Float>(1, converter: .float, clock: clock)
    lazy var catchUpSlide = Animatable<CGPoint>(.zero, converter: .point, clock: clock)
    lazy var catchUpVeil = Animatable<Color>(Color(0, 0, 0, 0), converter: .color, clock: clock)
    lazy var catchUpTransformOrigin = Animatable<TransformOrigin>(.center, converter: .transformOrigin, clock: clock)
    weak var clock: FrameClock?

    /// The gesture starts while the transition still runs: goes over from where that is to where the gesture is.
    @MainActor func startCatchUp() async {
        let scope = transformScope
        initialManualAlpha = scope.isAlphaMutated ? scope.alpha : 1
        initialManualScale = scope.isScaleMutated ? scope.scale : 1
        initialManualSlide = scope.isOffsetMutated ? scope.offset : .zero
        let veil = scope.isVeilMutated ? scope.veil : Color(0, 0, 0, 0)
        let origin = scope.isTransformOriginMutated ? scope.transformOrigin : .center
        catchUpAlpha.snapTo(activeTransitionAlpha)
        catchUpScale.snapTo(activeTransitionScale)
        catchUpSlide.snapTo(activeTransitionSlide)
        catchUpVeil.snapTo(activeTransitionVeil)
        catchUpTransformOrigin.snapTo(activeTransitionTransformOrigin)
        guard mutationPhase == .mutatingPendingCatchUp else { return }
        mutationPhase = .mutatingCatchingUp
        var runs: [Task<Void, Never>] = []
        if scope.isAlphaMutated { let a = catchUpAlpha, to = initialManualAlpha; runs.append(Task { @MainActor in _ = await a.animateTo(to) }) }
        if scope.isScaleMutated { let a = catchUpScale, to = initialManualScale; runs.append(Task { @MainActor in _ = await a.animateTo(to) }) }
        if scope.isOffsetMutated { let a = catchUpSlide, to = initialManualSlide; runs.append(Task { @MainActor in _ = await a.animateTo(to) }) }
        if scope.isVeilMutated { let a = catchUpVeil; runs.append(Task { @MainActor in _ = await a.animateTo(veil) }) }
        if scope.isTransformOriginMutated { let a = catchUpTransformOrigin; runs.append(Task { @MainActor in _ = await a.animateTo(origin) }) }
        for run in runs { await run.value }
        if mutationPhase == .mutatingCatchingUp { mutationPhase = .mutating }
    }

    var veilRequiresAnimation: Bool {
        (mutableData?.block != nil && transformScope.isVeilMutated) || lastVeil != Color(0, 0, 0, 0)
    }
    var alphaRequiresAnimation: Bool { (mutableData?.block != nil && transformScope.isAlphaMutated) || lastAlpha != 1 }
    var scaleRequiresAnimation: Bool { (mutableData?.block != nil && transformScope.isScaleMutated) || lastScale != 1 }
    var slideRequiresAnimation: Bool { (mutableData?.block != nil && transformScope.isOffsetMutated) || lastSlide != .zero }

    var veilHandoffValue: Color? { isHandoffActive ? lastVeil : nil }
    var alphaHandoffValue: Float? { isHandoffActive ? lastAlpha : nil }
    var scaleHandoffValue: Float? { isHandoffActive ? lastScale : nil }
    var transformOriginHandoffValue: TransformOrigin? { isHandoffActive ? lastTransformOrigin : nil }
    var slideHandoffValue: CGPoint? { isHandoffActive ? lastSlide : nil }

    private var scaleTrack: GestureTrack?
    private var offsetTrack: GestureTrack?
    private(set) var scaleHandoffVelocity: [Float]?
    private(set) var slideHandoffVelocity: [Float]?

    private var currentMillis: Double { transformTestTimeSource?() ?? ProcessInfo.processInfo.systemUptime * 1000 }

    private func calculateHandoffVelocities() {
        let now = currentMillis
        scaleHandoffVelocity = [Float(scaleTrack?.speed(at: now).x ?? 0)]
        let given = lastMutableData?.offsetVelocityProvider?()   // NaN: unknown, the tracker's then
        let v = given.flatMap { $0.x.isFinite && $0.y.isFinite ? $0 : nil } ?? offsetTrack?.speed(at: now) ?? .zero
        slideHandoffVelocity = [Float(v.x), Float(v.y)]
    }

    private func track(_ track: inout GestureTrack?, _ value: CGPoint) {
        if track == nil { track = GestureTrack() }
        track?.add(value, at: currentMillis)
    }

    func evaluateTransformBlock(_ fullSize: CGSize) {
        if isMutating { mutableData?.block?(transformScope, fullSize) }
    }

    private var catchingUp: Bool { mutationPhase == .mutatingCatchingUp }
    private var follows: Bool { mutationPhase == .mutatingCatchingUp || mutationPhase == .mutating }

    func combinedAlpha(_ transitionValue: Float) -> Float {
        activeTransitionAlpha = transitionValue
        let isMutated = isMutating && transformScope.isAlphaMutated
        var combined = transitionValue
        if isMutated && catchingUp && catchUpAlpha.isRunning { combined = catchUpAlpha.value + (transformScope.alpha - initialManualAlpha) }
        else if isMutated && follows { combined = transformScope.alpha }
        if isMutating { lastAlpha = combined }
        return combined
    }

    func combinedScale(_ transitionValue: Float) -> Float {
        activeTransitionScale = transitionValue
        let isMutated = isMutating && transformScope.isScaleMutated
        var combined = transitionValue
        if isMutated && catchingUp && catchUpScale.isRunning { combined = catchUpScale.value + (transformScope.scale - initialManualScale) }
        else if isMutated && follows { combined = transformScope.scale }
        if isMutating {
            lastScale = combined
            lastManualScale = isMutated ? transformScope.scale : 1
            if isMutated { track(&scaleTrack, CGPoint(x: CGFloat(combined), y: 0)) }
        }
        return combined
    }

    func combinedTransformOrigin(_ transitionValue: TransformOrigin) -> TransformOrigin {
        activeTransitionTransformOrigin = transitionValue
        let isMutated = isMutating && transformScope.isTransformOriginMutated
        var combined = transitionValue
        if isMutated && catchingUp && catchUpTransformOrigin.isRunning { combined = catchUpTransformOrigin.value }
        else if isMutated && follows { combined = transformScope.transformOrigin }
        if isMutating { lastTransformOrigin = combined }
        return combined
    }

    func combinedSlide(_ transitionValue: CGPoint, _ fullSize: CGSize) -> CGPoint {
        evaluateTransformBlock(fullSize)
        activeTransitionSlide = transitionValue
        let isMutated = isMutating && transformScope.isOffsetMutated
        var combined = transitionValue
        if isMutated && catchingUp && catchUpSlide.isRunning {
            combined = CGPoint(x: catchUpSlide.value.x + transformScope.offset.x - initialManualSlide.x,
                               y: catchUpSlide.value.y + transformScope.offset.y - initialManualSlide.y)
        } else if isMutated && follows { combined = transformScope.offset }
        if isMutating {
            lastSlide = combined
            lastManualSlide = isMutated ? transformScope.offset : .zero
            if isMutated { track(&offsetTrack, combined) }
        }
        return combined
    }

    func combinedVeil(_ transitionValue: Color) -> Color {
        activeTransitionVeil = transitionValue
        let isMutated = isMutating && transformScope.isVeilMutated
        var combined = transitionValue
        if isMutated && catchingUp && catchUpVeil.isRunning { combined = catchUpVeil.value }
        else if isMutated && follows { combined = transformScope.veil }
        if isMutating { lastVeil = combined }
        return combined
    }

    func clear() {
        mutationPhase = .idle
        transformScope.reset()
        lastVeil = Color(0, 0, 0, 0)
        lastAlpha = 1
        lastScale = 1
        scaleTrack?.reset()
        lastTransformOrigin = .center
        lastSlide = .zero
        lastManualScale = 1
        lastManualSlide = .zero
        offsetTrack?.reset()
        scaleHandoffVelocity = nil
        slideHandoffVelocity = nil
        lastMutableData = nil
        mutableData = nil
    }

    /// The exit that goes on from what the gesture left.
    func handoffExit() -> ExitTransition {
        var exit = ExitTransition.None
        guard lastMutableData?.block != nil, isHandoffActive else { return exit }
        if transformScope.isScaleMutated { exit = exit + scaleOut(targetScale: lastScale) }
        if transformScope.isAlphaMutated { exit = exit + fadeOut(targetAlpha: lastAlpha) }
        if transformScope.isOffsetMutated { exit = exit + slideOut { [weak self] _ in self?.lastSlide ?? .zero } }
        if transformScope.isVeilMutated {
            exit = exit + veilOut(targetColor: lastVeil, matchParentSize: lastMutableData?.veilMatchParentSize ?? false)
        }
        return exit
    }

    /// The enter that goes on from what the gesture left.
    func handoffEnter() -> EnterTransition {
        var enter = EnterTransition.None
        guard lastMutableData?.block != nil, isHandoffActive else { return enter }
        if transformScope.isScaleMutated { enter = enter + scaleIn(initialScale: lastScale) }
        if transformScope.isAlphaMutated { enter = enter + fadeIn(initialAlpha: lastAlpha) }
        if transformScope.isOffsetMutated { enter = enter + slideIn { [weak self] _ in self?.lastSlide ?? .zero } }
        if transformScope.isVeilMutated {
            enter = enter + unveilIn(initialColor: lastVeil, matchParentSize: lastMutableData?.veilMatchParentSize ?? false)
        }
        return enter
    }
}

extension TwoWayConverter where T == TransformOrigin {
    static var transformOrigin: TwoWayConverter<T> {
        TwoWayConverter(visibilityThreshold: 0.01, toVector: { [Float($0.pivotFractionX), Float($0.pivotFractionY)] },
                        fromVector: { TransformOrigin(CGFloat($0[0]), CGFloat($0[1])) })
    }
}
#endif
