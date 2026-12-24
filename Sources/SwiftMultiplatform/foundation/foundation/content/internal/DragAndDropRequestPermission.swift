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
// Modified for SwiftMultiplatform: translated to Swift. Android's request is in Kotlin (ComposeView.android.kt).
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// Files of another app can be read only after asking; UIKit lets the app read what was dropped.
func dragAndDropRequestPermission(_ event: DragAndDropEvent) {
#if !canImport(UIKit)
    if event.clipData?.items.contains(where: { $0.uri?.lowercased().hasPrefix("content:") == true }) == true { AndroidDrags.requestPermission() }
#endif
}
#if !canImport(UIKit)
enum AndroidDrags { nonisolated(unsafe) static var requestPermission: () -> Void = {} }
#endif
#endif
