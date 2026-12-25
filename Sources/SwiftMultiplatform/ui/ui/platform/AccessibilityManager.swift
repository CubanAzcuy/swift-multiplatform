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
// Modified for SwiftMultiplatform: translated to Swift; AccessibilitySettings is the system's one, and an app's own goes in through its providing(_:).
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// Compose's AccessibilityManager: how long to leave something up that goes away by itself.
public protocol AccessibilityManager: AnyObject {
    func calculateRecommendedTimeoutMillis(_ originalTimeoutMillis: Int64, containsIcons: Bool, containsText: Bool, containsControls: Bool) -> Int64
}

/// The app's own manager inside AccessibilitySettings, which is compared to see whether it changed.
struct AccessibilityManagerBox: Equatable {
    var value: AccessibilityManager?
    static func == (a: Self, b: Self) -> Bool { a.value === b.value }
}
#endif
