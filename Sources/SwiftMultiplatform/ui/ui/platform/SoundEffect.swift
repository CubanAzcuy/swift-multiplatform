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
// Modified for SwiftMultiplatform: translated to Swift.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// Plays the system's sounds for touches.
public protocol SoundEffect {
    /// The click of a button. Silent when the user has touch sounds off; Apple's systems have none.
    func playClickSound()
}
struct NoSoundEffect: SoundEffect, Equatable {
    func playClickSound() {}
}
/// What clickables play. `SoundEffectOnInteraction` turns it off for a part of the UI.
public let LocalSoundEffect = staticCompositionLocalOf { NoSoundEffect() as SoundEffect }
#endif
