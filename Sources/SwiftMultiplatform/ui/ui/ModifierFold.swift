/*
 * Copyright 2019 The Android Open Source Project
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
// Modified for SwiftMultiplatform: Modifier.foldIn, foldOut, any and all. An element of the chain is a Modifier with just that one in it, as Compose's Modifier.Element is; the rest of the file is Modifier.swift.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

public extension Modifier {
    /// The elements in order, each a modifier of its own (Compose's `Modifier.Element`).
    private var parts: [Modifier] { elements.map { Modifier.empty.adding($0) } }

    /// Goes through the elements from the outermost in.
    func foldIn<R>(_ initial: R, _ operation: (_ result: R, _ element: Modifier) throws -> R) rethrows -> R { try parts.reduce(initial, operation) }
    /// Goes through them from the innermost out.
    func foldOut<R>(_ initial: R, _ operation: (_ element: Modifier, _ result: R) throws -> R) rethrows -> R {
        try parts.reversed().reduce(initial) { try operation($1, $0) }
    }
    func any(_ predicate: (_ element: Modifier) throws -> Bool) rethrows -> Bool { try parts.contains(where: predicate) }
    func all(_ predicate: (_ element: Modifier) throws -> Bool) rethrows -> Bool { try parts.allSatisfy(predicate) }

    /// This element as Compose's `SemanticsModifier`, when it declares semantics: `element as? SemanticsModifier` in Kotlin.
    var semanticsModifier: SemanticsModifier? { nodeElement(as: SemanticsElement.self) }

    /// This element as the `ModifierNodeElement` it was made from, when it is one of that type: `(it as? MyElement)` in Kotlin.
    func nodeElement<E: ModifierNodeElement>(as type: E.Type = E.self) -> E? {
        guard elements.count == 1, case .node(let e) = elements[0] else { return nil }
        return e.value as? E
    }
}
#endif
