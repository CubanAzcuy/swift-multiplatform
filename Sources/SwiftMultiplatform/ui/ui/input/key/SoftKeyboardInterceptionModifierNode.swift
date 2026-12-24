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

/// Gets keys before the software keyboard does, which would otherwise keep some for itself.
public protocol SoftKeyboardInterceptionModifierNode: ModifierNode {
    func onInterceptKeyBeforeSoftKeyboard(_ event: KeyEvent) -> Bool
    func onPreInterceptKeyBeforeSoftKeyboard(_ event: KeyEvent) -> Bool
}

extension FocusOwner {
    func interceptBeforeSoftKeyboard(_ e: KeyEvent) -> Bool {
        focusedPath(SoftKeyboardInterceptionModifierNode.self, pre: { $0.onPreInterceptKeyBeforeSoftKeyboard(e) }, post: { $0.onInterceptKeyBeforeSoftKeyboard(e) })
    }
    /// The nodes of a kind around the focused target and in front of it, asked from the outside in, then back out, until one says yes.
    func focusedPath<T>(_ kind: T.Type, pre: (T) -> Bool, onFocused: () -> Bool = { false }, post: (T) -> Bool) -> Bool {
        guard let f = focused, let own = f.owner else { return false }
        var path: [T] = [], n: LayoutNode? = own          // from the inside out
        while let x = n {
            var list = x.allModifierNodes
            if x === own, let i = list.firstIndex(where: { $0 === f }) { list.removeSubrange((i + 1)...) }
            path += list.reversed().compactMap { $0 as? T }
            n = x.parent
        }
        return path.reversed().contains(where: pre) || !path.isEmpty && onFocused() || path.contains(where: post)
    }
}
#endif
