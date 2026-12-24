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
// Modified for SwiftMultiplatform: translated to Swift: everything runs on the main thread, so there is no lock; an entry is removed once its own animation has finished, as a job here starts later than in Kotlin.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

let DefaultSpringSpec: AnimationSpec = .spring()

enum StyleEntryState { case untouched, unchanged, changed, inserted, interrupted, removing }

/// One running 0...1 animation of a style value. Starting it again keeps its velocity.
class StyleAnimationEntry {
    var spec: AnimationSpec
    var state = StyleEntryState.inserted
    private(set) var finished = false
    private(set) var animation: Animatable<Float>
    private var job: Task<Void, Never>?
    private var generation = 0

    init(_ spec: AnimationSpec, _ clock: FrameClock?) {
        self.spec = spec
        animation = Animatable(0, converter: .float, clock: clock)
    }

    /// How far it is: 0 until the job that restarts it has run. The value is read either way, so who draws by it hears of it.
    var time: Float {
        let value = animation.value
        return state == .interrupted ? 0 : value
    }
    /// The same while resolving, which must not run again for every frame of an animation.
    var untrackedTime: Float { state == .interrupted ? 0 : animation.asState.untrackedValue }

    func animate(_ scope: TaskScope, _ done: @escaping () -> Void) {
        // Read before the old job is cancelled, which stops the animation.
        let velocity = animation.velocity
        generation += 1
        let mine = generation
        finished = false
        job?.cancel()
        job = scope.launch { [weak self] in
            guard let self, mine == generation else { return }
            if state == .interrupted { state = .unchanged }
            animation.snapTo(0)
            await animation.animateTo(1, animationSpec: spec, initialVelocity: velocity)
            guard mine == generation else { return }
            finished = true
            done()
        }
    }

    func close() {
        generation += 1
        job?.cancel()
        job = nil
    }
}

/// The animations of a StyleResolver's properties.
final class StyleAnimations {
    final class Entry: StyleAnimationEntry {
        var start: Any, end: Any
        init(_ spec: AnimationSpec, _ start: Any, _ end: Any, _ clock: FrameClock?) {
            self.start = start; self.end = end
            super.init(spec, clock)
        }
    }

    private(set) var entries: [AnyStyleProperty: Entry] = [:]
    var isEmpty: Bool { entries.isEmpty }
    func animating(_ property: AnyStyleProperty) -> Bool { entries[property] != nil }

    func animatedValueOrElse(_ property: AnyStyleProperty, _ defaultValue: () -> Any) -> Any {
        guard let entry = entries[property] else { return defaultValue() }
        return property.lerpAny(entry.start, entry.end, entry.time)
    }

    func recordAnimations(_ animating: Set<AnyStyleProperty>, _ changes: Set<AnyStyleProperty>,
                          _ toSpecs: [AnyStyleProperty: AnimationSpec], _ fromSpecs: [AnyStyleProperty: AnimationSpec],
                          _ previousFromSpecs: [AnyStyleProperty: AnimationSpec], _ startValues: StyleProperties,
                          _ endValues: StyleProperties, _ node: StyleResolverNode) {
        for entry in entries.values {
            switch entry.state {
            case .inserted, .unchanged, .changed: entry.state = .untouched
            default: break
            }
        }
        for property in animating {
            let spec = toSpecs[property] ?? previousFromSpecs[property] ?? fromSpecs[property] ?? DefaultSpringSpec
            record(property, changes.contains(property), spec, startValues, endValues, node)
        }
        for entry in entries.values {
            switch entry.state {
            case .inserted: run(entry, node)
            case .untouched: entry.state = .removing
            case .changed:
                entry.state = .interrupted
                run(entry, node)
            default: break
            }
        }
    }

    private func record(_ property: AnyStyleProperty, _ changed: Bool, _ spec: AnimationSpec, _ startValues: StyleProperties,
                        _ endValues: StyleProperties, _ node: StyleResolverNode) {
        let start = startValues.properties[property] ?? property.anyDefaultValue
        let end = endValues.properties[property] ?? property.anyDefaultValue
        if let entry = entries[property] {
            if changed || entry.spec != spec {
                entry.spec = spec
                entry.start = property.lerpAny(entry.start, entry.end, entry.untrackedTime)
                entry.end = end
                entry.state = .changed
            } else if entry.state != .interrupted {
                entry.state = .unchanged
            }
        } else if changed {
            entries[property] = Entry(spec, start, end, node.frameClock)
        }
    }

    private func run(_ entry: Entry, _ node: StyleResolverNode) {
        entry.animate(node.animationScope) { [weak self] in
            guard let self else { return }
            entries = entries.filter { !$0.value.finished }
        }
    }

    func close() {
        for entry in entries.values { entry.close() }
        entries = [:]
    }
}

extension ModifierNode {
    var frameClock: FrameClock? { owner?.rootOwner?.frameClock }
}
#endif
