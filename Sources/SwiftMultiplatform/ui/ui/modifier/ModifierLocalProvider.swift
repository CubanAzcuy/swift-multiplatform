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
// Modified for SwiftMultiplatform: translated to Swift.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

public extension Modifier {
    /// Gives `value` to the modifiers after this one and to everything inside. State read in `value` keeps it up to date.
    __consuming func modifierLocalProvider<T>(_ key: ProvidableModifierLocal<T>, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                                  value: @escaping () -> T) -> Modifier {
        then(ModifierLocalProviderElement(key: key, value: memoLambda(file, line, column, value)))
    }
}

struct ModifierLocalProviderElement<T>: ModifierNodeElement {
    let key: ProvidableModifierLocal<T>, value: Lambda<() -> T>
    static func == (a: Self, b: Self) -> Bool { a.key === b.key && a.value == b.value }
    func create() -> ModifierLocalProviderNode<T> { ModifierLocalProviderNode(self) }
    func update(_ node: ModifierLocalProviderNode<T>) { node.change(to: self) }
}
final class ModifierLocalProviderNode<T>: ModifierNode, ModifierLocalModifierNode, ObserverModifierNode {
    private var element: ModifierLocalProviderElement<T>
    var providedLocals: [ObjectIdentifier: Any] = [:]
    init(_ e: ModifierLocalProviderElement<T>) { element = e; super.init() }
    private func read() { observeReads { provide(element.key, element.value.fn()) } }
    func change(to e: ModifierLocalProviderElement<T>) {
        if e.key !== element.key { withdraw(element.key) }
        element = e
        if isAttached { read() }
    }
    func onObservedReadsChanged() { read() }
    override func onAttach() { read() }
    override func onDetach() { withdraw(element.key) }
}
#endif
