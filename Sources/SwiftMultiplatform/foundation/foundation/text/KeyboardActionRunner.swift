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
// Modified for SwiftMultiplatform: translated to Swift. The field says what its default is while its handler runs.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// What a KeyboardActions handler can ask of the field.
public protocol KeyboardActionScope {
    /// The default for `imeAction`: Next and Previous move the focus, Done hides the keyboard.
    func defaultKeyboardAction(_ imeAction: ImeAction)
}

struct KeyboardActionRunner: KeyboardActionScope {
    let perform: (ImeAction) -> Void
    func defaultKeyboardAction(_ imeAction: ImeAction) { perform(imeAction) }

    nonisolated(unsafe) static var current = KeyboardActionRunner { _ in }
    static func running(_ perform: @escaping (ImeAction) -> Void, _ block: () -> Void) {
        let previous = current
        current = KeyboardActionRunner(perform: perform)
        defer { current = previous }
        block()
    }
}
#endif
