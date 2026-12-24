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
// Modified for MetalCompose: translated to Swift; the constants are an option set, `UiMode`, combined with `|` or `[…]`.

/// The ui modes of a preview, Android's `Configuration.uiMode` bits.
public struct UiMode: OptionSet, Hashable, Sendable {
    public var rawValue: Int
    public init(rawValue: Int) { self.rawValue = rawValue }
    public init() { rawValue = 0 }

    /// Bits that encode the mode type.
    public static let UI_MODE_TYPE_MASK = UiMode(rawValue: 0x0f)
    public static let UI_MODE_TYPE_UNDEFINED = UiMode(rawValue: 0x00)
    public static let UI_MODE_TYPE_NORMAL = UiMode(rawValue: 0x01)
    public static let UI_MODE_TYPE_DESK = UiMode(rawValue: 0x02)
    public static let UI_MODE_TYPE_CAR = UiMode(rawValue: 0x03)
    public static let UI_MODE_TYPE_TELEVISION = UiMode(rawValue: 0x04)
    public static let UI_MODE_TYPE_APPLIANCE = UiMode(rawValue: 0x05)
    public static let UI_MODE_TYPE_WATCH = UiMode(rawValue: 0x06)
    public static let UI_MODE_TYPE_VR_HEADSET = UiMode(rawValue: 0x07)
    /// Bits that encode the night mode.
    public static let UI_MODE_NIGHT_MASK = UiMode(rawValue: 0x30)
    public static let UI_MODE_NIGHT_UNDEFINED = UiMode(rawValue: 0x00)
    public static let UI_MODE_NIGHT_NO = UiMode(rawValue: 0x10)
    public static let UI_MODE_NIGHT_YES = UiMode(rawValue: 0x20)

    /// Kotlin's `or`.
    public static func | (a: UiMode, b: UiMode) -> UiMode { UiMode(rawValue: a.rawValue | b.rawValue) }

    /// Dark, light, or nil when the night bits say neither.
    public var isNightMode: Bool? {
        switch rawValue & 0x30 {
        case 0x20: true
        case 0x10: false
        default: nil
        }
    }
}
