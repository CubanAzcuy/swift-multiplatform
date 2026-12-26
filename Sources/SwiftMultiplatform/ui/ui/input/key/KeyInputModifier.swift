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
// Modified for SwiftMultiplatform: translated to Swift.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

final class KeyInputNode: ModifierNode, KeyInputModifierNode {
    var onEvent: ((KeyEvent) -> Bool)?
    var onPreEvent: ((KeyEvent) -> Bool)?
    func onKeyEvent(_ event: KeyEvent) -> Bool { onEvent?(event) ?? false }
    func onPreKeyEvent(_ event: KeyEvent) -> Bool { onPreEvent?(event) ?? false }
}

struct KeyInputElement: ModifierNodeElement {
    let onEvent: Lambda<(KeyEvent) -> Bool>?
    let onPreEvent: Lambda<(KeyEvent) -> Bool>?
    func create() -> KeyInputNode { let n = KeyInputNode(); update(n); return n }
    func update(_ node: KeyInputNode) {
        node.onEvent = onEvent.map { l in { l.fn($0) } }
        node.onPreEvent = onPreEvent.map { l in { l.fn($0) } }
    }
}

public extension Modifier {
    /// Compose's `onKeyEvent`: called when the focused element (or a descendant) gets a key; return true
    /// if handled. Bubbles from the focused element up.
    __consuming func onKeyEvent(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                    _ onKeyEvent: @escaping (KeyEvent) -> Bool) -> Modifier {
        then(KeyInputElement(onEvent: memoLambda(file, line, column, onKeyEvent), onPreEvent: nil))
    }
    /// Compose's `onPreviewKeyEvent`: runs from the root down before `onKeyEvent`.
    __consuming func onPreviewKeyEvent(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                           _ onPreviewKeyEvent: @escaping (KeyEvent) -> Bool) -> Modifier {
        then(KeyInputElement(onEvent: nil, onPreEvent: memoLambda(file, line, column, onPreviewKeyEvent)))
    }
}
#endif
