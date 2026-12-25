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
// Modified for SwiftMultiplatform: translated to Swift: resolve gives the block its scope (values.value(property)); the maps of entries are plain, as a changed value already tells its readers.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

public protocol StyleResolverScope: StylePropertyAccessorScope {
    var density: CGFloat { get }
    var fontScale: CGFloat { get }
    func currentValue<T>(_ local: CompositionLocal<T>) -> T
}

/// The values of a CommonStyle for a component that draws and lays out itself. Bind it with `Modifier.styleResolver`.
public final class StyleResolver: RememberObserver {
    let style: CommonStyle
    let styleState: StyleState
    private(set) var resolvedProperties = ResolvedProperties()
    private(set) var resolvedLocals = ResolvedProperties()
    let animations = StyleAnimations()
    private weak var boundNode: StyleResolverNode?
    private var resolvedAtLeastOnce = false
    private let collector = StylePropertyCollector()
    private let nestedStyleKeys = SnapshotStateSet<NestedStyleKey>()
    private var parentOverride: StyleResolver?

    public init(_ style: CommonStyle, _ styleState: StyleState = MutableStyleState(nil)) {
        self.style = style
        self.styleState = styleState
    }

    private var node: StyleResolverNode {
        guard let boundNode else {
            preconditionFailure("Unbound style resolver. Cannot read an style resolver before it has been bound to a styleResolver modifier.")
        }
        return boundNode
    }

    /// Reads resolved values. Only after composition: in layout, drawing or a layer block.
    public func resolve<R>(_ block: (StyleResolverScope) -> R) -> R {
        node.ensureResolved()
        precondition(resolvedAtLeastOnce,
                     "Unresolved style properties. A style resolved property cannot be used until it is both bound and resolved.")
        return block(Accessor(resolver: self))
    }

    public func onRemembered() {}
    public func onForgotten() { dispose() }
    public func onAbandoned() { dispose() }

    func bind(_ node: StyleResolverNode) {
        precondition(boundNode == nil || boundNode === node, "Cannot bind a style resolver to more than one styleResolver modifier")
        boundNode = node
    }
    func bindParent(_ parent: StyleResolver) { parentOverride = parent }
    func unbind() {
        boundNode = nil
        parentOverride = nil
    }
    func dispose() {
        unbind()
        animations.close()
    }

    func collect() { collector.collect(style, node, node.requireDensity()) }

    private struct Accessor: StyleResolverScope {
        let resolver: StyleResolver
        func value<T>(_ property: StyleProperty<T>) -> T {
            getOrNull(property) ?? property.defaultValue()
        }
        func isSet(_ property: AnyStyleProperty) -> Bool {
            if !property.isLocal { return resolver.resolvedProperties.contains(property) }
            if resolver.resolvedLocals.contains(property) { return true }
            var result = false
            resolver.traverseAncestors {
                result = $0.resolvedLocals.contains(property)
                return !result
            }
            return result
        }
        func getOrNull<T>(_ property: StyleProperty<T>) -> T? {
            if !property.isLocal { return resolver.resolvedProperties.getOrNull(property) }
            return resolver.resolvedLocals.getOrNull(property) ?? resolver.resolveLocal(property) as? T
        }
        func anySet(_ properties: Set<AnyStyleProperty>) -> Bool { properties.contains { isSet($0) } }
        var density: CGFloat { resolver.node.requireDensity().density }
        var fontScale: CGFloat { resolver.node.requireDensity().fontScale }
        func currentValue<T>(_ local: CompositionLocal<T>) -> T { resolver.node.currentValueOf(local) }
    }

    /// The value of a local property from the nearest ancestor that set it.
    func resolveLocal(_ local: AnyStyleProperty) -> Any? {
        var result: Any?
        traverseAncestors {
            result = $0.resolvedLocals.anyValue(local)
            return result == nil
        }
        return result
    }

    func traverseAncestors(_ block: (StyleResolver) -> Bool) {
        if var parent = parentOverride {
            while block(parent), let next = parent.parentOverride { parent = next }
            return
        }
        boundNode?.traverseAncestors("StyleResolverNodeKey") {
            guard let node = $0 as? StyleResolverNode else { return true }
            return block(node.styleResolver)
        }
    }

    func updateProperties(_ properties: StyleProperties, _ newNestedStyleKeys: Set<NestedStyleKey>) {
        for (property, value) in properties.properties {
            if property.isLocal {
                resolvedLocals.update(property, animations, value)
            } else {
                resolvedProperties.update(property, animations, value)
            }
        }
        if newNestedStyleKeys.isEmpty {
            nestedStyleKeys.removeAll()
        } else {
            for key in newNestedStyleKeys { nestedStyleKeys.insert(key) }
            for key in nestedStyleKeys.elements.subtracting(newNestedStyleKeys) { nestedStyleKeys.remove(key) }
        }
        resolvedAtLeastOnce = true
    }

    func resolveNestedStyle(_ key: NestedStyleKey, _ block: (CommonStyle, StyleState) -> Void) {
        var resolvers: [StyleResolver] = []
        traverseAncestors {
            if $0.nestedStyleKeys.contains(key) { resolvers.append($0) }
            return true
        }
        // The outermost first, so nearer ones win.
        for resolver in resolvers.reversed() { block(resolver.style, resolver.styleState) }
    }

    func discardUnneededProperties(_ current: StyleProperties, _ previous: StyleProperties) {
        for (property, value) in resolvedProperties.map where !current.contains(property) {
            value.update(property.anyDefaultValue)
        }
        for (property, _) in resolvedProperties.map
            where !current.contains(property) && !previous.contains(property) && !animations.animating(property) {
            resolvedProperties.remove(property)
        }
        for (property, value) in resolvedLocals.map where !current.contains(property) {
            value.update(resolveLocal(property) ?? property.anyDefaultValue)
        }
        for (property, _) in resolvedLocals.map
            where !current.contains(property) && !previous.contains(property) && !animations.animating(property) {
            resolvedLocals.remove(property)
        }
    }
}
#endif
