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
    /// Compose's `systemGestureExclusion`: drags that begin here are the app's, not the system's Back swipe. For a slider or a drawing
    /// at the edge of the screen. Android 10 and later; other systems have no such areas.
    __consuming func systemGestureExclusion() -> Modifier { then(RectListElement(list: .systemGestureExclusion, rect: nil)) }
    /// The same for a part of it, in its own coordinates.
    __consuming func systemGestureExclusion(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, _ exclusion: @escaping (LayoutCoordinates) -> CGRect) -> Modifier {
        then(RectListElement(list: .systemGestureExclusion, rect: memoLambda(file, line, column, exclusion)))
    }
}
#endif
