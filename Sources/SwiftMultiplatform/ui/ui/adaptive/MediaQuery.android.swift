/*
 * Copyright 2026 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift: Kotlin looks at the devices (ComposeView.writeWindow) and sends the answers with the window.
#if os(Android) || os(Linux)
import SwiftMultiplatformRuntime

/// Bits of `ComposeView.writeWindow`, from the 12th on.
struct AndroidDeviceFacts: Equatable {
    var bits: Int32 = 0
    var microphone: Bool { bits & 1 != 0 }
    var camera: Bool { bits & 2 != 0 }
    /// A car, or a phone in a dock.
    var stands: Bool { bits & 4 != 0 }
    var pointer: PointerPrecision { PointerPrecision(rawValue: Int(bits >> 3 & 3)) ?? .None }
    var keyboard: Bool { bits & 32 != 0 }
}
nonisolated(unsafe) let androidDevice = mutableStateOf(AndroidDeviceFacts())

extension DeviceMediaScope {
    var isImeVisible: Bool { insets.isVisible(.ime) }
    var hasMicrophone: Bool { androidDevice.value.microphone }
    var hasCamera: Bool { androidDevice.value.camera }
    #if os(Linux)
    var pointerPrecision: PointerPrecision { .Fine }          // nothing tells it: a desktop's mouse and keys
    var hasPhysicalKeyboard: Bool { true }
    #else
    var hasPhysicalKeyboard: Bool { androidDevice.value.keyboard }
    var pointerPrecision: PointerPrecision { androidDevice.value.pointer }
    #endif
    var viewingDistance: ViewingDistance { androidIsTelevision ? .Far : androidDevice.value.stands ? .Medium : .Near }
}
#endif
