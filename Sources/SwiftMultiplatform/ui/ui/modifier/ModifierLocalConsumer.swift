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

/// Reads modifier locals.
public protocol ModifierLocalReadScope {
    /// The value of the nearest provider outside, or the local's default.
    func current<T>(_ local: ProvidableModifierLocal<T>) -> T
}

public extension Modifier {
    /// Calls `consumer` with the modifier locals provided further out, and again when one it read changes.
    __consuming func modifierLocalConsumer(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                               _ consumer: @escaping (ModifierLocalReadScope) -> Void) -> Modifier {
        then(ModifierLocalConsumerElement(consumer: memoLambda(file, line, column, consumer)))
    }
}

struct ModifierLocalConsumerElement: ModifierNodeElement {
    let consumer: Lambda<(ModifierLocalReadScope) -> Void>
    func create() -> ModifierLocalConsumerNode { ModifierLocalConsumerNode(consumer) }
    func update(_ node: ModifierLocalConsumerNode) { node.consumer = consumer; node.updateModifierLocalConsumer() }
}
final class ModifierLocalConsumerNode: ModifierNode, ObserverModifierNode, ModifierLocalReadScope {
    var consumer: Lambda<(ModifierLocalReadScope) -> Void>
    private(set) var readValues: Set<ObjectIdentifier> = []
    private weak var manager: ModifierLocalManager?
    init(_ c: Lambda<(ModifierLocalReadScope) -> Void>) { consumer = c }
    func current<T>(_ local: ProvidableModifierLocal<T>) -> T {
        readValues.insert(ObjectIdentifier(local))
        return modifierLocal(local)
    }
    func updateModifierLocalConsumer() {
        guard isAttached else { return }
        readValues.removeAll()
        observeReads { consumer.fn(self) }
    }
    func onObservedReadsChanged() { updateModifierLocalConsumer() }
    override func onAttach() {
        manager = owner?.rootOwner?.modifierLocalManager
        manager?.consumers += 1
        manager?.insertedConsumer(self)
    }
    override func onDetach() { manager?.consumers -= 1; manager = nil }
}
#endif
