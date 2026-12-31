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
// Modified for SwiftMultiplatform: translated to Swift: the shape in between is a kind of Shape here (`ShapeMorph`). SplitButton.swift centres by the corners of the shape in between.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
import SwiftMultiplatform

/// Moves between shapes; turning back half way keeps the speed.
final class AnimatedShapeState {
    let spec: AnimationSpec
    private let progress = Animatable<Float>(1, converter: .float)
    private(set) var shape: Shape
    private var start: Shape, target: Shape

    init(_ initial: Shape, _ spec: AnimationSpec) {
        self.spec = spec; start = initial; target = initial; shape = initial
        let value = progress.asState
        morph = ShapeMorph(start: initial, target: initial, progress: { value.value })
        shape = Shape(kind: .morphing(morph))
    }
    private let morph: ShapeMorph

    @MainActor func animate(to new: Shape) async {
        if target == new { return }
        if new == start {
            start = target; target = new
            let p = progress.asState.untrackedValue, v = progress.velocity
            morph.start = start; morph.target = target
            progress.snapTo(1 - p)
            await progress.animateTo(1, animationSpec: spec, initialVelocity: -v)
        } else {
            let p = progress.asState.untrackedValue, from = start, to = target
            start = p == 1 ? to : p == 0 ? from : Shape(kind: .morphing(ShapeMorph(start: from, target: to, progress: { p })))
            target = new
            morph.start = start; morph.target = target
            progress.snapTo(0)
            await progress.animateTo(1, animationSpec: spec)
        }
    }
}

/// A shape that moves to `current` whenever that changes.
func rememberAnimatedShape(_ current: Shape, _ spec: AnimationSpec, restartOn key: AnyHashable = 0, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> Shape {
    let state = remember(EqualKey(spec), key, file: file, line: line, column: column) { AnimatedShapeState(current, spec) }
    LaunchedEffect(EqualKey(current), ObjectIdentifier(state), file: file, line: line, column: column) { _ in await state.animate(to: current) }
    return state.shape
}
/// Something that can be compared, as a key.
struct EqualKey<T: Equatable>: Hashable {
    let value: T
    init(_ v: T) { value = v }
    func hash(into h: inout Hasher) {}
}
#endif
