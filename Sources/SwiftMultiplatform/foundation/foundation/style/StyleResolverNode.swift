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
// Modified for SwiftMultiplatform: translated to Swift: interactions come through InteractionSource.addObserver.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

public extension Modifier {
    /// Binds `styleResolver` here: it resolves at this element's place and follows its state's interaction source.
    __consuming func styleResolver(_ styleResolver: StyleResolver) -> Modifier { then(StyleResolverElement(styleResolver: styleResolver)) }
}

struct StyleResolverElement: ModifierNodeElement {
    let styleResolver: StyleResolver
    static func == (a: StyleResolverElement, b: StyleResolverElement) -> Bool { a.styleResolver === b.styleResolver }
    func create() -> StyleResolverNode { StyleResolverNode(styleResolver, nil) }
    func update(_ node: StyleResolverNode) { node.use(styleResolver) }
    func inspectableProperties(_ info: inout InspectorInfo) { info.name = "styleResolver" }
}

/// A style's value that readers follow, on its way while it animates.
final class AnimatableStylePropertyValue {
    let property: AnyStyleProperty
    private let animations: StyleAnimations
    private let currentValue: MutableState<Any>

    init(_ property: AnyStyleProperty, _ initialValue: Any, _ animations: StyleAnimations) {
        self.property = property
        self.animations = animations
        currentValue = mutableStateOf(initialValue, policy: SnapshotMutationPolicy(equivalent: { styleValuesEqual($0, $1) }))
    }

    var value: Any {
        // Read while animating too: a reader must hear of the value after the animation's entry is gone.
        let current = currentValue.value
        return animations.animatedValueOrElse(property) { current }
    }
    func update(_ newValue: Any) { currentValue.value = newValue }
}

struct ResolvedProperties {
    private let state = SnapshotStateMap<AnyStyleProperty, AnimatableStylePropertyValue>()
    var map: [AnyStyleProperty: AnimatableStylePropertyValue] { state.entries }
    func contains(_ property: AnyStyleProperty) -> Bool { state[property] != nil }
    func anyValue(_ property: AnyStyleProperty) -> Any? { state[property]?.value }
    func getOrNull<T>(_ property: StyleProperty<T>) -> T? { state[property].flatMap { $0.value as? T } }
    func update(_ property: AnyStyleProperty, _ animations: StyleAnimations, _ value: Any) {
        if let existing = state[property] {
            existing.update(value)
        } else {
            state[property] = AnimatableStylePropertyValue(property, value, animations)
        }
    }
    func remove(_ property: AnyStyleProperty) { state.removeValue(forKey: property) }
}

final class StyleResolverNode: ModifierNode, TraversableNode, ObserverModifierNode, CompositionLocalConsumerModifierNode {
    private(set) var styleResolverField: StyleResolver
    private let overrideScope: TaskScope?
    private var resolved = false
    private var stopInteractions: (() -> Void)?
    private var currentInteractionSource: InteractionSource?

    init(_ styleResolver: StyleResolver, _ overrideScope: TaskScope?) {
        styleResolverField = styleResolver
        self.overrideScope = overrideScope
        super.init()
    }

    var styleResolver: StyleResolver {
        ensureResolved()
        return styleResolverField
    }

    func use(_ value: StyleResolver) {
        let previous = styleResolverField
        if previous === value { return }
        if isAttached {
            previous.dispose()
            value.bind(self)
        }
        styleResolverField = value
        resolved = false
        invalidateMeasurement()
        invalidateDraw()
    }

    var state: StyleState { styleResolverField.styleState }
    var animationScope: TaskScope { overrideScope ?? coroutineScope }
    var traverseKey: AnyHashable { "StyleResolverNodeKey" }

    func ensureResolved() {
        if !resolved {
            resolved = true
            resolveStyle()
        }
    }

    func onObservedReadsChanged() { resolveStyle() }

    private func resolveStyle() {
        let resolver = styleResolverField
        observeReads { resolver.collect() }
        let state = resolver.styleState
        if state.interactionSource !== currentInteractionSource {
            stopInteractions?()
            stopInteractions = nil
            currentInteractionSource = state.interactionSource
            if let source = currentInteractionSource { stopInteractions = (state as? MutableStyleState)?.processInteractions(source) }
        }
    }

    override func onAttach() { styleResolverField.bind(self) }

    override func onDetach() {
        stopInteractions?()
        stopInteractions = nil
        currentInteractionSource = nil
        resolved = false
        styleResolverField.dispose()
    }
}
#endif
