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
// Modified for SwiftMultiplatform: translated to Swift; the button ids are PointerButtons' bits.
#if canImport(UIKit) || os(Android) || os(Linux)
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#else
import UIKit
#endif
import SwiftMultiplatformRuntime

public struct ScrollWheel: Equatable {
    public let value: Int
    public static let Horizontal = ScrollWheel(value: 0), Vertical = ScrollWheel(value: 1)
    public static let horizontal = Horizontal, vertical = Vertical
}

public struct MouseButton: Equatable {
    public let buttonId: Int
    public init(_ buttonId: Int) { self.buttonId = buttonId }
    public static let Primary = MouseButton(1), Secondary = MouseButton(2), Tertiary = MouseButton(4)
    public static let primary = Primary, secondary = Secondary, tertiary = Tertiary
}
#endif
