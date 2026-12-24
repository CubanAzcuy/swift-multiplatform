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
// Modified for SwiftMultiplatform: translated to Swift: one bit set holds primitive and object ids; no lock (main thread only); an entry is removed once its own animation has finished.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// The animations of a `styleable` node's properties, by property id.
final class StyleableAnimations {
    private var entries: [Int: StyleAnimationEntry] = [:]
    var isEmpty: Bool { entries.isEmpty }

    var phaseFlags: Int {
        var set: UInt64 = 0
        for id in entries.keys { set |= bit(id) }
        return phaseFlagsOf(set)
    }

    func time(of id: Int) -> Float { entries[id]?.time ?? 0 }

    func inFlight() -> UInt64 {
        var set: UInt64 = 0
        for (id, entry) in entries where entry.state == .interrupted || entry.state == .inserted || entry.animation.isRunning {
            set |= bit(id)
        }
        return set
    }

    /// Returns the ids whose animation starts from the values before.
    func recordAnimations(_ animating: UInt64, _ changes: UInt64, _ toSpecs: [Int: AnimationSpec], _ fromSpecs: [Int: AnimationSpec],
                          _ previousFromSpecs: [Int: AnimationSpec], _ node: StyleOuterNode) -> UInt64 {
        var started: UInt64 = 0
        for entry in entries.values {
            switch entry.state {
            case .inserted, .unchanged, .changed: entry.state = .untouched
            default: break
            }
        }
        forEachBit(animating) { id in
            let spec = toSpecs[id] ?? previousFromSpecs[id] ?? fromSpecs[id] ?? DefaultSpringSpec
            if record(id, changes & bit(id) != 0, spec, node) { started |= bit(id) }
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
        return started
    }

    private func record(_ id: Int, _ changed: Bool, _ spec: AnimationSpec, _ node: StyleOuterNode) -> Bool {
        if let entry = entries[id] {
            if changed || entry.spec != spec {
                entry.spec = spec
                entry.state = .changed
                return true
            }
            if entry.state != .interrupted { entry.state = .unchanged }
            return false
        }
        if changed { entries[id] = StyleAnimationEntry(spec, node.frameClock) }
        return true
    }

    private func run(_ entry: StyleAnimationEntry, _ node: StyleOuterNode) {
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
#endif
