/*
 * Copyright 2024 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift.

/// Compose's DeferredTargetAnimation: an animation whose target is only known later than in composition, while measuring for instance.
/// It starts where its first target is, and animates to each one after that.
public final class DeferredTargetAnimation<T> {
    private let vectorConverter: TwoWayConverter<T>
    private let pending: MutableState<T?>
    private var animatable: Animatable<T>?

    public init(_ vectorConverter: TwoWayConverter<T>) {
        self.vectorConverter = vectorConverter
        pending = MutableState(nil, policy: { a, b in
            switch (a, b) {
            case (nil, nil): return true
            case let (a?, b?): return vectorConverter.toVector(a) == vectorConverter.toVector(b)
            default: return false
            }
        })
    }

    /// The target given last, nil before the first. Observable.
    public var pendingTarget: T? { pending.value }
    /// The value now, nil before the first target. Observable: it changes on every frame.
    public var value: T? { animatable?.value }

    /// Sets the target and returns the value now.
    @discardableResult
    public func updateTarget(_ target: T, coroutineScope: TaskScope, animationSpec: AnimationSpec = .spring()) -> T {
        pending.value = target
        let anim = animatable ?? Animatable(target, converter: vectorConverter)
        animatable = anim
        let same = vectorConverter.toVector
        coroutineScope.launch { @MainActor [weak self] in
            guard let self, let last = self.pending.untrackedValue, same(anim.targetValue) != same(last) else { return }
            await anim.animateTo(target, animationSpec: animationSpec)
        }
        return anim.value
    }

    /// Whether the value is at its target.
    public var isIdle: Bool {
        guard let p = pending.value else { return animatable == nil }
        guard let a = animatable else { return false }
        return vectorConverter.toVector(p) == vectorConverter.toVector(a.targetValue) && !a.isRunning
    }
}
