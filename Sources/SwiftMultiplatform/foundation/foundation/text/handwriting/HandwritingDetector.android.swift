/*
 * Copyright 2024 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift. No hover icon.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

public extension Modifier {
    /// For an element that looks like a text field and isn't one: a pen that starts writing on it calls `callback`, which
    /// shows and focuses the real field, one with `handwritingHandler`. Nothing before Android 14.
    __consuming func handwritingDetector(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                             _ callback: @escaping () -> Void) -> Modifier {
        let box = memoLambda(file, line, column, callback)
        return stylusHandwriting(ObjectIdentifier(box), slop: { ComposeView.current?.handwritingSlop ?? 0 }) {
            box.fn()
            ComposeView.current?.ime(.prepareStylusHandwritingDelegation)
        }
    }
}
#endif
