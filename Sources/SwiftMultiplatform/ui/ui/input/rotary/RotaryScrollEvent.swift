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
// Modified for SwiftMultiplatform: translated to Swift, with the Android half in one type. Apple devices send none.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// A turn of a watch crown, a rotating bezel or a car's knob. Positive is down or to the right.
public struct RotaryScrollEvent: Hashable, CustomStringConvertible {
    public let verticalScrollPixels: Float
    public let horizontalScrollPixels: Float
    public let uptimeMillis: Int64
    public let inputDeviceId: Int
    init(verticalScrollPixels: Float, horizontalScrollPixels: Float, uptimeMillis: Int64, inputDeviceId: Int) {
        self.verticalScrollPixels = verticalScrollPixels; self.horizontalScrollPixels = horizontalScrollPixels
        self.uptimeMillis = uptimeMillis; self.inputDeviceId = inputDeviceId
    }
    public var description: String {
        "RotaryScrollEvent(verticalScrollPixels=\(verticalScrollPixels),horizontalScrollPixels=\(horizontalScrollPixels),uptimeMillis=\(uptimeMillis),deviceId=\(inputDeviceId))"
    }
}
#endif
