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
// Modified for SwiftMultiplatform: translated to Swift. TransformableState is a class (the closure form is the only one there is), and also the TransformScope of its own sessions; zoomBy, panBy and rotateBy are immediate.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// The centroid that is not known (Compose's Offset.Unspecified).
private let UnspecifiedCentroid = CGPoint(x: CGFloat.nan, y: .nan)

/// What a transform session transforms through.
@MainActor
public protocol TransformScope: AnyObject {
    /// `centroid`: the point zooming and rotation happen around, in the element's coordinates; NaN: not known.
    func transformByWithCentroid(centroid: CGPoint, zoomChange: CGFloat, panChange: CGPoint, rotationChange: CGFloat)
}
public extension TransformScope {
    func transformByWithCentroid(centroid: CGPoint, zoomChange: CGFloat = 1, panChange: CGPoint = .zero) {
        transformByWithCentroid(centroid: centroid, zoomChange: zoomChange, panChange: panChange, rotationChange: 0)
    }
}

/// Compose's TransformableState: zoom (multiplier), pan (points) and rotation (degrees) deltas.
public final class TransformableState {
    let onTransformation: LambdaBox<(CGPoint, CGFloat, CGPoint, CGFloat) -> Void>
    let inProgress = mutableStateOf(false)
    private let mutex = MutatorMutex()
    /// The turn of the fingers (or the Ctrl+wheel) that have it.
    private var held: MutatorMutex.Turn?
    weak var clock: FrameClock?
    init(box: LambdaBox<(CGPoint, CGFloat, CGPoint, CGFloat) -> Void>) { onTransformation = box }
    public convenience init(onTransformation: @escaping (_ zoomChange: CGFloat, _ panChange: CGPoint, _ rotationChange: CGFloat) -> Void) {
        self.init(box: LambdaBox({ _, z, p, r in onTransformation(z, p, r) }))
    }
    public convenience init(onTransformation: @escaping (_ centroid: CGPoint, _ zoomChange: CGFloat, _ panChange: CGPoint, _ rotationChange: CGFloat) -> Void) {
        self.init(box: LambdaBox(onTransformation))
    }
    public var isTransformInProgress: Bool { inProgress.value }

    /// Calls the callback at once, outside any session.
    public func transformBy(zoomChange: CGFloat = 1, panChange: CGPoint = .zero, rotationChange: CGFloat = 0) {
        onTransformation.fn(UnspecifiedCentroid, zoomChange, panChange, rotationChange)
    }

    /// Compose's `transform(transformPriority) { }`: one at a time; a higher or equal priority takes over.
    @MainActor
    public func transform(_ transformPriority: MutatePriority = .default, _ block: @escaping @MainActor (TransformScope) async -> Void) async {
        var task: Task<Void, Never>?
        guard let turn = mutex.take(transformPriority, cancel: { task?.cancel() }) else { return }
        inProgress.value = true
        defer {
            if !turn.isOver { inProgress.value = false }
            mutex.end(turn)
        }
        let running = Task { @MainActor in await block(self) }
        task = running
        await withTaskCancellationHandler { await running.value } onCancel: { running.cancel() }
    }

    /// Takes over from whatever runs at `.default` priority, does `change` and is done; nothing while fingers have it.
    @MainActor private func atOnce(_ change: () -> Void) {
        guard let turn = mutex.take(.default) else { return }
        defer { mutex.end(turn) }
        change()
        if inProgress.untrackedValue { inProgress.value = false }
    }
    @MainActor public func zoomBy(_ zoomFactor: CGFloat, centroid: CGPoint = CGPoint(x: CGFloat.nan, y: .nan)) {
        precondition(zoomFactor > 0, "zoom value should be greater than 0")
        atOnce { transformByWithCentroid(centroid: centroid, zoomChange: zoomFactor, panChange: .zero, rotationChange: 0) }
    }
    @MainActor public func panBy(_ offset: CGPoint, centroid: CGPoint = CGPoint(x: CGFloat.nan, y: .nan)) {
        atOnce { transformByWithCentroid(centroid: centroid, zoomChange: 1, panChange: offset, rotationChange: 0) }
    }
    @MainActor public func rotateBy(_ degrees: CGFloat, centroid: CGPoint = CGPoint(x: CGFloat.nan, y: .nan)) {
        atOnce { transformByWithCentroid(centroid: centroid, zoomChange: 1, panChange: .zero, rotationChange: degrees) }
    }

    /// Compose's suspending `zoomBy`, `panBy` and `rotateBy`: they wait their turn and interrupt what transforms at a lower
    /// priority, where the forms above act at once. Named as Kotlin's parameters.
    @MainActor public func zoomBy(zoomFactor: CGFloat, centroid: CGPoint = CGPoint(x: CGFloat.nan, y: .nan)) async {
        precondition(zoomFactor > 0, "zoom value should be greater than 0")
        await transform { $0.transformByWithCentroid(centroid: centroid, zoomChange: zoomFactor, panChange: .zero, rotationChange: 0) }
    }
    @MainActor public func panBy(offset: CGPoint, centroid: CGPoint = CGPoint(x: CGFloat.nan, y: .nan)) async {
        await transform { $0.transformByWithCentroid(centroid: centroid, zoomChange: 1, panChange: offset, rotationChange: 0) }
    }
    @MainActor public func rotateBy(degrees: CGFloat, centroid: CGPoint = CGPoint(x: CGFloat.nan, y: .nan)) async {
        await transform { $0.transformByWithCentroid(centroid: centroid, zoomChange: 1, panChange: .zero, rotationChange: degrees) }
    }

    @MainActor public func animateZoomBy(_ zoomFactor: CGFloat, animationSpec: AnimationSpec = .spring(stiffness: Spring.StiffnessLow),
                                         centroid: CGPoint = CGPoint(x: CGFloat.nan, y: .nan)) async {
        precondition(zoomFactor > 0, "zoom value should be greater than 0")
        let clock = self.clock
        await transform { scope in
            var last: CGFloat = 1
            _ = await animateScalar(from: 1, to: zoomFactor, velocity: 0, spec: animationSpec, clock: clock, isCurrent: { !Task.isCancelled }) { z in
                scope.transformByWithCentroid(centroid: centroid, zoomChange: last == 0 ? 1 : z / last, panChange: .zero, rotationChange: 0); last = z
            }
        }
    }
    @MainActor public func animatePanBy(_ offset: CGPoint, animationSpec: AnimationSpec = .spring(stiffness: Spring.StiffnessLow),
                                        centroid: CGPoint = CGPoint(x: CGFloat.nan, y: .nan)) async {
        // Along the way in points, so that it ends within a hundredth of one.
        let length = hypot(offset.x, offset.y)
        let clock = self.clock
        await transform { scope in
            guard length > 0 else { return }
            var last: CGFloat = 0
            _ = await animateScalar(from: 0, to: length, velocity: 0, spec: animationSpec, clock: clock, isCurrent: { !Task.isCancelled }) { f in
                let step = CGPoint(x: offset.x * (f - last) / length, y: offset.y * (f - last) / length)
                scope.transformByWithCentroid(centroid: centroid, zoomChange: 1, panChange: step, rotationChange: 0); last = f
            }
        }
    }
    @MainActor public func animateRotateBy(_ degrees: CGFloat, animationSpec: AnimationSpec = .spring(stiffness: Spring.StiffnessLow),
                                           centroid: CGPoint = CGPoint(x: CGFloat.nan, y: .nan)) async {
        let clock = self.clock
        await transform { scope in
            var last: CGFloat = 0
            _ = await animateScalar(from: 0, to: degrees, velocity: 0, spec: animationSpec, clock: clock, isCurrent: { !Task.isCancelled }) { r in
                scope.transformByWithCentroid(centroid: centroid, zoomChange: 1, panChange: .zero, rotationChange: r - last); last = r
            }
        }
    }
    /// Compose's `animateBy`: zoom, pan and rotation together, each with its own spec, in one session.
    @MainActor public func animateBy(zoomFactor: CGFloat, panOffset: CGPoint, rotationDegrees: CGFloat,
                                     zoomAnimationSpec: AnimationSpec = .spring(stiffness: Spring.StiffnessLow),
                                     panAnimationSpec: AnimationSpec = .spring(stiffness: Spring.StiffnessLow),
                                     rotationAnimationSpec: AnimationSpec = .spring(stiffness: Spring.StiffnessLow),
                                     centroid: CGPoint = CGPoint(x: CGFloat.nan, y: .nan)) async {
        precondition(zoomFactor > 0, "zoom value should be greater than 0")
        let clock = self.clock
        await transform { scope in
            let starts: [[Float]] = [[1], [0, 0], [0]]
            let ends: [[Float]] = [[Float(zoomFactor)], [Float(panOffset.x), Float(panOffset.y)], [Float(rotationDegrees)]]
            let engines = zip([zoomAnimationSpec, panAnimationSpec, rotationAnimationSpec], zip(starts, ends)).map { spec, v in
                SpecEngine(spec: spec, start: v.0, end: v.1, startVelocity: v.0.map { _ in 0 }, threshold: 0.01)
            }
            var values = starts, velocities = starts.map { $0.map { _ in Float(0) } }, done = [false, false, false]
            var start: Int64?, last: Int64 = 0
            while !done.allSatisfy({ $0 }) {
                let now: Int64
                if let c = FrameClock.current ?? clock { now = await c.awaitFrame() } else { now = await withFrameNanos() }
                if Task.isCancelled { return }
                if start == nil { start = now; last = now }
                let dt = Float(min(now - last, 33_333_333)) / 1e9
                last = now
                let before = values
                for i in 0..<3 where !done[i] {
                    let step = engines[i].value(elapsedNanos: now - start!, dt: dt, current: values[i], velocity: &velocities[i])
                    done[i] = step.finished
                    values[i] = step.finished ? ends[i] : step.value
                }
                scope.transformByWithCentroid(centroid: centroid,
                                              zoomChange: before[0][0] == 0 ? 1 : CGFloat(values[0][0] / before[0][0]),
                                              panChange: CGPoint(x: CGFloat(values[1][0] - before[1][0]), y: CGFloat(values[1][1] - before[1][1])),
                                              rotationChange: CGFloat(values[2][0] - before[2][0]))
            }
        }
    }
    /// Ends the session that runs, unless its priority is higher.
    @MainActor public func stopTransformation(_ terminationPriority: MutatePriority = .default) {
        guard let turn = mutex.take(terminationPriority) else { return }
        mutex.end(turn)
        inProgress.value = false
    }

    /// Fingers take over from an animation; false when something that goes first runs.
    @MainActor @discardableResult func begin() -> Bool {
        guard let turn = mutex.take(.userInput) else { return false }
        held = turn
        inProgress.value = true
        return true
    }
    /// A change of the fingers' session, unless it was taken from them.
    @MainActor func drag(centroid: CGPoint, zoom: CGFloat, pan: CGPoint, rotation: CGFloat) {
        guard let held, !held.isOver else { return }
        onTransformation.fn(centroid, zoom, pan, rotation)
    }
    @MainActor func end() {
        guard let turn = held else { return }
        held = nil
        if !turn.isOver, inProgress.untrackedValue { inProgress.value = false }
        mutex.end(turn)
    }
}

extension TransformableState: TransformScope {
    public func transformByWithCentroid(centroid: CGPoint, zoomChange: CGFloat, panChange: CGPoint, rotationChange: CGFloat) {
        onTransformation.fn(centroid, zoomChange, panChange, rotationChange)
    }
}

/// Compose's `rememberTransformableState { zoomChange, panChange, rotationChange -> }`.
public func rememberTransformableState(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                                       _ onTransformation: @escaping (CGFloat, CGPoint, CGFloat) -> Void) -> TransformableState {
    rememberTransformableState(file: file, line: line, column: column) { _, z, p, r in onTransformation(z, p, r) }
}
/// Compose's `rememberTransformableState { centroid, zoomChange, panChange, rotationChange -> }`.
public func rememberTransformableState(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                                       _ onTransformation: @escaping (CGPoint, CGFloat, CGPoint, CGFloat) -> Void) -> TransformableState {
    let box = memoLambda(file, line, column, onTransformation)
    let s = remember(file: file, line: line, column: column) { TransformableState(box: box) }
    if s.clock == nil { s.clock = Composer.current?.composition.recomposer?.frameClock }
    return s
}
#endif
