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
// Modified for SwiftMultiplatform: translated to Swift. A handler may take the KeyboardActionScope or nothing.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

public struct KeyboardActions {
    public var onDone, onGo, onNext, onPrevious, onSearch, onSend: (() -> Void)?
    public init(onDone: (() -> Void)? = nil, onGo: (() -> Void)? = nil, onNext: (() -> Void)? = nil,
                onPrevious: (() -> Void)? = nil, onSearch: (() -> Void)? = nil, onSend: (() -> Void)? = nil) {
        self.onDone = onDone; self.onGo = onGo; self.onNext = onNext; self.onPrevious = onPrevious
        self.onSearch = onSearch; self.onSend = onSend
    }
    /// `KeyboardActions(onDone: { $0.defaultKeyboardAction(.done) })`.
    @_disfavoredOverload
    public init(onDone: ((KeyboardActionScope) -> Void)? = nil, onGo: ((KeyboardActionScope) -> Void)? = nil,
                onNext: ((KeyboardActionScope) -> Void)? = nil, onPrevious: ((KeyboardActionScope) -> Void)? = nil,
                onSearch: ((KeyboardActionScope) -> Void)? = nil, onSend: ((KeyboardActionScope) -> Void)? = nil) {
        func scoped(_ h: ((KeyboardActionScope) -> Void)?) -> (() -> Void)? { h.map { h in { h(KeyboardActionRunner.current) } } }
        self.init(onDone: scoped(onDone), onGo: scoped(onGo), onNext: scoped(onNext), onPrevious: scoped(onPrevious),
                  onSearch: scoped(onSearch), onSend: scoped(onSend))
    }
    /// The same handler for every action.
    public init(onAny: @escaping (KeyboardActionScope) -> Void) {
        self.init(onDone: onAny, onGo: onAny, onNext: onAny, onPrevious: onAny, onSearch: onAny, onSend: onAny)
    }
    public static let Default = KeyboardActions()
    package func handler(for a: ImeAction) -> (() -> Void)? {
        switch a { case .done: return onDone; case .go: return onGo; case .next: return onNext
        case .previous: return onPrevious; case .search: return onSearch; case .send: return onSend; default: return nil }
    }
}
#endif
