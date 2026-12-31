/*
 * Copyright 2022 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift. Whoever provides or reads a local is a node here, there are no Modifier.Element interfaces.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// Tells the readers of modifier locals when a provider above them came, went or changed its value. Once for all changes of a composition.
package final class ModifierLocalManager {
    private var changed: [(node: LinkedNode, key: ObjectIdentifier)] = [], new: [Weak<ModifierLocalConsumerNode>] = []
    /// Readers there are: without any, nothing is kept.
    var consumers = 0
    var request: () -> Void = {}
    var isPending: Bool { !changed.isEmpty || !new.isEmpty || !afterChanges.isEmpty }
    /// What waits for the end of the changes (Compose's registerOnEndApplyChangesListener).
    private var afterChanges: [() -> Void] = []
    func onEndApplyChanges(_ effect: @escaping () -> Void) {
        if afterChanges.isEmpty { request() }
        afterChanges.append(effect)
    }

    func updatedProvider(_ node: LayoutNode?, _ key: ObjectIdentifier) {
        guard consumers > 0, let node else { return }
        if changed.isEmpty && new.isEmpty { request() }
        changed.append((LinkedNode(node), key))
    }
    func insertedConsumer(_ c: ModifierLocalConsumerNode) {
        if changed.isEmpty && new.isEmpty { request() }
        new.append(Weak(c))
    }

    func triggerUpdates() {
        if !afterChanges.isEmpty { let a = afterChanges; afterChanges = []; for f in a { f() } }
        guard !changed.isEmpty || !new.isEmpty else { return }
        let (c, n) = (changed, new)
        changed = []; new = []
        var update: [ModifierLocalConsumerNode] = []
        var seen: Set<ObjectIdentifier> = []
        func add(_ x: ModifierLocalConsumerNode) { if x.isAttached, seen.insert(ObjectIdentifier(x)).inserted { update.append(x) } }
        for w in n { w.value.map(add) }
        for (w, key) in c {
            func visit(_ node: LayoutNode, _ first: Bool) {
                var provided = false
                for m in node.allModifierNodes {
                    if let x = m as? ModifierLocalConsumerNode, x.readValues.contains(key), !provided || first { add(x) }
                    if let p = m as? ModifierLocalModifierNode, p.provided(key) != nil { provided = true }
                }
                if provided && !first { return }
                for child in node.children { visit(child, false) }
            }
            if let node = w.value { visit(node, true) }
        }
        for x in update { x.updateModifierLocalConsumer() }
    }
}
#endif
