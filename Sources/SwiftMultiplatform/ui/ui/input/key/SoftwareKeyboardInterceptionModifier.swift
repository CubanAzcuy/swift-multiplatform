/*
 * Copyright 2023 The Android Open Source Project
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
    /// Called with a hardware key before the software keyboard sees it, from the focused element up. Return true to keep the key.
    __consuming func onInterceptKeyBeforeSoftKeyboard(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                                          _ onInterceptKeyBeforeSoftKeyboard: @escaping (KeyEvent) -> Bool) -> Modifier {
        then(SoftKeyboardInterceptionElement(onKeyEvent: memoLambda(file, line, column, onInterceptKeyBeforeSoftKeyboard), onPreKeyEvent: nil))
    }
    /// The same on the way down: the outermost element is asked first.
    __consuming func onPreInterceptKeyBeforeSoftKeyboard(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                                             _ onPreInterceptKeyBeforeSoftKeyboard: @escaping (KeyEvent) -> Bool) -> Modifier {
        then(SoftKeyboardInterceptionElement(onKeyEvent: nil, onPreKeyEvent: memoLambda(file, line, column, onPreInterceptKeyBeforeSoftKeyboard)))
    }
}

private struct SoftKeyboardInterceptionElement: ModifierNodeElement {
    let onKeyEvent: Lambda<(KeyEvent) -> Bool>?, onPreKeyEvent: Lambda<(KeyEvent) -> Bool>?
    func create() -> InterceptedKeyInputNode { let n = InterceptedKeyInputNode(); update(n); return n }
    func update(_ node: InterceptedKeyInputNode) {
        node.onEvent = onKeyEvent
        node.onPreEvent = onPreKeyEvent
    }
}

private final class InterceptedKeyInputNode: ModifierNode, SoftKeyboardInterceptionModifierNode {
    var onEvent: Lambda<(KeyEvent) -> Bool>?, onPreEvent: Lambda<(KeyEvent) -> Bool>?
    func onInterceptKeyBeforeSoftKeyboard(_ event: KeyEvent) -> Bool { onEvent?.fn(event) ?? false }
    func onPreInterceptKeyBeforeSoftKeyboard(_ event: KeyEvent) -> Bool { onPreEvent?.fn(event) ?? false }
}
#endif
