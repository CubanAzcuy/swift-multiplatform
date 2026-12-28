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
// Modified for SwiftMultiplatform: translated to Swift; the button ids are PointerButtons' bits.
#if canImport(UIKit) || os(Android) || os(Linux)
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#else
import UIKit
#endif
import SwiftMultiplatformRuntime

public struct TrackpadButton: Equatable {
    public let buttonId: Int
    public init(_ buttonId: Int) { self.buttonId = buttonId }
    public static let Primary = TrackpadButton(1), Secondary = TrackpadButton(2), Tertiary = TrackpadButton(4)
    public static let primary = Primary, secondary = Secondary, tertiary = Tertiary
}
#endif
