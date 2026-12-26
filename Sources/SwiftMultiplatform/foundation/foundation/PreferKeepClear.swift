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
// Modified for SwiftMultiplatform: translated to Swift. Elsewhere than on Android it does nothing.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

public extension Modifier {
    /// Compose's `preferKeepClear`: windows that float above the app, a video for one, should stay off this. Android 13 and later.
    __consuming func preferKeepClear() -> Modifier { then(RectListElement(list: .preferKeepClear, rect: nil)) }
    /// The same for a part of it, in its own coordinates.
    __consuming func preferKeepClear(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, _ rectProvider: @escaping (LayoutCoordinates) -> CGRect) -> Modifier {
        then(RectListElement(list: .preferKeepClear, rect: memoLambda(file, line, column, rectProvider)))
    }
}
#endif
