/*
 * Copyright 2020 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift. The elements are resolved where a node is emitted (Modifier.materialized).
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// A modifier with state of its own: `factory` runs in the composition of every element the modifier is used on, so what it remembers belongs to that
/// element. A `ModifierNodeElement` is cheaper; this is for code that has to call composables.
public extension Modifier {
    __consuming func composed(_ factory: @escaping (Modifier) -> Modifier) -> Modifier {
        adding(ComposedElement(name: nil, keys: [], factory: factory), kind: .composed)
    }
    /// With a name and keys two of them are equal when those are, so an element that has one can be skipped.
    __consuming func composed(_ fullyQualifiedName: String, _ keys: AnyHashable?..., factory: @escaping (Modifier) -> Modifier) -> Modifier {
        adding(ComposedElement(name: fullyQualifiedName, keys: keys, factory: factory), kind: .composed)
    }

    /// The modifier with its `composed` elements run for the element composed now.
    /// - Parameter site: the element's own key, so that neighbours keep apart.
    internal __consuming func materialized(_ site: Int) -> Modifier {
        guard kinds.contains(.composed) else { return self }
        var out = Modifier.empty, n = 0
        for e in elements {
            if case .node(let a) = e, let c = a.element(ComposedElement.self) {
                n += 1
                key(site, n) { out = out.then(c.factory(.empty).materialized(site)) }
            } else { out = out.adding(e) }
        }
        return out
    }
}

struct ComposedElement: ModifierNodeElement {
    final class Token {}
    let name: String?, keys: [AnyHashable?], factory: (Modifier) -> Modifier
    let token = Token()         // one without a name is equal to itself alone, as Kotlin's instance
    static func == (a: Self, b: Self) -> Bool { a.name != nil ? a.name == b.name && a.keys == b.keys : a.token === b.token }
    func create() -> ModifierNode { ModifierNode() }
    func update(_ node: ModifierNode) {}
}
#endif
