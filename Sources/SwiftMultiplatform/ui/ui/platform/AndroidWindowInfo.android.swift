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

// Modified for SwiftMultiplatform: translated to Swift; Kotlin sends the size together with the settings.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

// What Kotlin tells Swift about the window, the settings and the fingers.

/// "Show passwords" in Android's settings: the last typed character of a password shows for a moment.
nonisolated(unsafe) var androidShowsPasswords = true
/// A keyboard and a mouse are both connected.
nonisolated(unsafe) let hasPrecisionPointer = mutableStateOf(false)

/// Size in dp and Android's settings (`Configuration`, `AccessibilityManager`).
public struct AndroidWindow {
    public var width: CGFloat, height: CGFloat, density: CGFloat, fontScale: CGFloat
    public var isNight = false, isRtl = false, isFocused = true, touchExploration = false, switchAccess = false
    public var reducesMotion = false, bold = false
    /// The widest a dialog gets by itself (Android's config_prefDialogWidth).
    public var dialogWidth: CGFloat = 320
    /// Folds and hinges, in dp from the view's top left.
    public var foldingFeatures: [FoldingFeature] = []
    /// The phone's own touch settings: slop, long press, fling speeds.
    public var viewConfiguration = ViewConfiguration()
    var values: PlatformValues {
        PlatformValues(
            density: Density(density: density, fontScale: fontScale),
            configuration: Configuration(screenWidthDp: width, screenHeightDp: height, orientation: width > height ? .landscape : .portrait,
                                         isNightMode: isNight, fontScale: fontScale, locale: .current,
                                         horizontalSizeClass: width < 600 ? .compact : .regular, verticalSizeClass: height < 480 ? .compact : .regular),
            windowInfo: WindowInfo(isWindowFocused: isFocused, containerSize: CGSize(width: width, height: height), foldingFeatures: foldingFeatures),
            accessibility: AccessibilitySettings(isVoiceOverRunning: touchExploration, isSwitchControlRunning: switchAccess, isReduceMotionEnabled: reducesMotion,
                                                 isReduceTransparencyEnabled: false, isBoldTextEnabled: bold, isInvertColorsEnabled: false,
                                                 isDarkerSystemColorsEnabled: false, prefersCrossFadeTransitions: reducesMotion, shouldDifferentiateWithoutColor: false),
            layoutDirection: isRtl ? .rtl : .ltr, viewConfiguration: viewConfiguration)
    }
}
public enum AndroidTouch: Int32 { case down = 0, up = 1, move = 2, cancel = 3 }
public struct AndroidFinger {
    public var id: Int64, x: Float, y: Float, pressure: Float, type: PointerType
    /// MotionEvent's own id of the pointer, where there is a MotionEvent.
    var pointerId: Int32? = nil
}
#endif
