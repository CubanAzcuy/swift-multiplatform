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
// Modified for SwiftMultiplatform: 
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// Runs a CommonStyle against a StyleResolver: what it provides goes into the resolver, and what changed inside `animate` moves.
final class StylePropertyCollector: CommonStyleScope {
    private var node: StyleResolverNode?
    private var currentDensity: Density = Density(density: 1)
    private var properties: StyleProperties?
    private var layers: [AnyStyleProperty: Int] = [:]
    private var previous: StyleProperties?
    private var animatingProperties: Set<AnyStyleProperty> = []
    private var previousAnimatingProperties: Set<AnyStyleProperty> = []
    private var changes: Set<AnyStyleProperty> = []
    private var toSpecs: [AnyStyleProperty: AnimationSpec] = [:]
    private var fromSpecs: [AnyStyleProperty: AnimationSpec] = [:]
    private var previousFromSpecs: [AnyStyleProperty: AnimationSpec] = [:]
    private var nestedStyleKey: NestedStyleKey?
    private var nestedStateOverride: StyleState?
    private var nestedStyleKeys: Set<NestedStyleKey> = []
    // nil: outside any `animate` block.
    private var defaultToSpec: AnimationSpec?
    private var defaultFromSpec: AnimationSpec?
    private var layer = 0

    var density: CGFloat { currentDensity.density }
    var fontScale: CGFloat { currentDensity.fontScale }
    var state: StyleState { nestedStateOverride ?? node!.state }
    func currentValue<T>(_ local: CompositionLocal<T>) -> T { node!.currentValueOf(local) }

    func provide<T>(_ property: ProvidableStyleProperty<T>, _ value: T) {
        if !nestedStyleKeys.isEmpty { return }
        let effectiveLayer = layers[property] ?? 0
        if layer >= effectiveLayer {
            recordWrite(property, defaultToSpec, defaultFromSpec)
            properties?[property] = value
            if layer > effectiveLayer { layers[property] = layer }
        }
    }

    func state<T>(_ key: StyleStateKey<T>, _ block: () -> Void, active: (StyleStateKey<T>, StyleState) -> Bool) {
        if active(key, state) { styleLayer(block) }
    }

    func styleLayer(_ block: () -> Void) {
        layer += 1
        block()
        layer -= 1
    }

    func animate(toSpec: AnimationSpec, fromSpec: AnimationSpec, _ block: () -> Void) {
        let previousToSpec = defaultToSpec, previousFromSpec = defaultFromSpec
        defaultToSpec = toSpec
        defaultFromSpec = fromSpec
        block()
        defaultToSpec = previousToSpec
        defaultFromSpec = previousFromSpec
    }

    func applyNestedStyle(_ key: NestedStyleKey) {
        let previousKey = nestedStyleKey
        nestedStyleKey = key
        node!.styleResolverField.resolveNestedStyle(key) { style, state in
            let previousStateOverride = nestedStateOverride
            nestedStateOverride = state
            style.applyStyle(self)
            nestedStateOverride = previousStateOverride
        }
        nestedStyleKey = previousKey
    }

    func provideNestedStyle(_ key: NestedStyleKey, _ style: CommonStyle) {
        if nestedStyleKey != key {
            nestedStyleKeys.insert(key)
        } else {
            nestedStyleKey = nil
            let previousStateOverride = nestedStateOverride
            nestedStateOverride = nil
            style.applyStyle(self)
            nestedStyleKey = key
            nestedStateOverride = previousStateOverride
        }
    }

    private func recordWrite(_ property: AnyStyleProperty, _ to: AnimationSpec?, _ from: AnimationSpec?) {
        let effectiveTo = to ?? (animatingProperties.contains(property) ? toSpecs[property] ?? DefaultSpringSpec : nil)
        let effectiveFrom = from ?? (animatingProperties.contains(property) ? fromSpecs[property] ?? DefaultSpringSpec : nil)
        if let spec = effectiveTo, spec != DefaultSpringSpec { toSpecs[property] = spec } else { toSpecs[property] = nil }
        if let spec = effectiveFrom, spec != DefaultSpringSpec { fromSpecs[property] = spec } else { fromSpecs[property] = nil }
        if effectiveTo != nil && effectiveFrom != nil { animatingProperties.insert(property) }
    }

    func collect(_ style: CommonStyle, _ node: StyleResolverNode, _ density: Density) {
        startCollect(node, density)
        style.applyStyle(self)
        doneCollect()
    }

    private func startCollect(_ node: StyleResolverNode, _ density: Density) {
        self.node = node
        currentDensity = density
        let last = properties
        var next = previous ?? StyleProperties()
        next.clear()
        properties = next
        previous = last
        previousFromSpecs = fromSpecs
        defaultToSpec = nil
        defaultFromSpec = nil
        fromSpecs = [:]
        toSpecs = [:]
        previousAnimatingProperties = animatingProperties
        animatingProperties = []
        layers.removeAll(keepingCapacity: true)
        nestedStyleKeys = []
    }

    private func doneCollect() {
        let node = self.node!
        self.node = nil
        layers.removeAll(keepingCapacity: true)
        let resolver = node.styleResolverField
        resolver.updateProperties(properties!, nestedStyleKeys)
        // Nested keys only hold back `provide` while this collect runs.
        nestedStyleKeys = []
        let animations = resolver.animations
        if let properties, let previous {
            if !animations.isEmpty || !animatingProperties.isEmpty || !previousAnimatingProperties.isEmpty {
                properties.diff(into: &changes, previous)
                animations.recordAnimations(animatingProperties.union(previousAnimatingProperties), changes,
                                            toSpecs, fromSpecs, previousFromSpecs, previous, properties, node)
                changes.removeAll(keepingCapacity: true)
            }
            resolver.discardUnneededProperties(properties, previous)
        }
    }
}
#endif
