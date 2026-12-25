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
// Modified for SwiftMultiplatform: the locals that are the same on every platform.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// The user's languages, the preferred one first (Compose's `LocalLocaleList`).
public let LocalLocaleList = compositionLocalWithComputedDefaultOf { scope -> LocaleList in
    #if os(Android) || os(Linux)
    return scope.currentValue(LocalConfiguration).locales
    #else
    _ = scope.currentValue(LocalConfiguration)
    return LocaleList.current
    #endif
}

/// The first of them (Compose's `LocalLocale`).
public let LocalLocale = compositionLocalWithComputedDefaultOf { scope -> Locale in scope.currentValue(LocalConfiguration).locale }

/// Compose's TaskDispatchers: where the toolkit's own background work goes, for a test or a preview to replace.
public protocol TaskDispatchers {
    var Default: CoroutineDispatcher { get }
    var IO: CoroutineDispatcher { get }
}
private struct PlatformTaskDispatchers: TaskDispatchers {
    var Default: CoroutineDispatcher { Dispatchers.Default }
    var IO: CoroutineDispatcher { Dispatchers.IO }
}
public let LocalTaskDispatchers = staticCompositionLocalOf { PlatformTaskDispatchers() as TaskDispatchers }
#endif
