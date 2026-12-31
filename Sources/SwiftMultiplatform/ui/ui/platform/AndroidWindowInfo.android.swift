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
/// The same for what a physical keyboard types (Android 17 tells the two apart).
nonisolated(unsafe) var androidShowsKeyboardPasswords = true
/// A keyboard and a mouse are both connected.
package nonisolated(unsafe) let hasPrecisionPointer = mutableStateOf(false)

/// Size in dp and Android's settings (`Configuration`, `AccessibilityManager`).
public struct AndroidWindow {
    public var width: CGFloat, height: CGFloat, density: CGFloat, fontScale: CGFloat
    public var isNight = false, isRtl = false, isFocused = true, touchExploration = false, switchAccess = false, voiceAccess = false
    public var reducesMotion = false, bold = false
    /// Settings.Global.ANIMATOR_DURATION_SCALE; nil where the system only says whether animations run (`reducesMotion`).
    public var animatorDurationScale: Float?
    /// Configuration.fontWeightAdjustment (Android 12's Bold text), 0 none.
    public var fontWeightAdjustment = 0
    /// Kotlin's `configurationWords`: the rest of android.content.res.Configuration.
    var configurationWords: [Int32] = []
    /// The ComposeView's padding, in dp: left, top, right, bottom.
    var padding: [CGFloat] = [0, 0, 0, 0]
    /// The widest a dialog gets by itself (Android's config_prefDialogWidth).
    public var dialogWidth: CGFloat = 320
    /// Folds and hinges, in dp from the view's top left.
    public var foldingFeatures: [FoldingFeature] = []
    /// The phone's own touch settings: slop, long press, fling speeds.
    public var viewConfiguration = ViewConfiguration()
    private var configuration: Configuration {
        // The phone's languages: Foundation's Locale.current knows nothing of them on Android.
        let locales = LocaleList.current
        var c = Configuration(screenWidthDp: width, screenHeightDp: height, orientation: width > height ? .landscape : .portrait,
                              isNightMode: isNight, fontScale: fontScale, locale: locales.tags.first.map { Locale(identifier: $0) } ?? .current,
                              horizontalSizeClass: width < 600 ? .compact : .regular, verticalSizeClass: height < 480 ? .compact : .regular)
        c.locales = locales
        c.fontWeightAdjustment = fontWeightAdjustment
        c.densityDpi = Int((density * 160).rounded())
        c.smallestScreenWidthDp = Int(min(width, height))
        let w = configurationWords.map(Int.init)
        if w.count >= 13 {
            (c.uiMode, c.densityDpi, c.smallestScreenWidthDp, c.screenLayout) = (w[0], w[1], w[2], w[3])
            (c.keyboard, c.keyboardHidden, c.hardKeyboardHidden) = (w[4], w[5], w[6])
            (c.navigation, c.navigationHidden, c.touchscreen) = (w[7], w[8], w[9])
            (c.colorMode, c.mcc, c.mnc) = (w[10], w[11], w[12])
        }
        return c
    }
    var values: PlatformValues {
        PlatformValues(
            density: Density(density: density, fontScale: fontScale),
            configuration: configuration,
            windowInfo: WindowInfo(isWindowFocused: isFocused, containerSize: CGSize(width: width, height: height), foldingFeatures: foldingFeatures),
            accessibility: AccessibilitySettings(isVoiceOverRunning: touchExploration, isSwitchControlRunning: switchAccess, isReduceMotionEnabled: reducesMotion,
                                                 isReduceTransparencyEnabled: false, isBoldTextEnabled: bold, isInvertColorsEnabled: false,
                                                 isDarkerSystemColorsEnabled: false, prefersCrossFadeTransitions: reducesMotion, shouldDifferentiateWithoutColor: false).withVoiceAccess(voiceAccess),
            layoutDirection: isRtl ? .rtl : .ltr, viewConfiguration: viewConfiguration)
    }
}
public enum AndroidTouch: Int32 { case down = 0, up = 1, move = 2, cancel = 3 }
public struct AndroidFinger {
    public var id: Int64, x: Float, y: Float, pressure: Float, type: PointerType
    /// MotionEvent's own id of the pointer, where there is a MotionEvent.
    var pointerId: Int32? = nil
    /// Where it was before, in the same event (MotionEvent's historical samples), oldest first.
    var history: [(time: Int64, x: Float, y: Float)] = []
}

public extension WindowInfo {
    /// Compose's `isCrossWindowBlurEnabled`: whether windows can blur what is behind them (Android 12 up, unless the user or the
    /// battery saver turned it off). Reading it, a change recomposes.
    var isCrossWindowBlurEnabled: Bool {
        #if os(Android)
        MainActor.assumeIsolated { CrossWindowBlur.enabled.value }
        #else
        false
        #endif
    }
}

#if os(Android)
/// Compose's CrossWindowBlur: asked and listened for from the first read on.
@MainActor
private enum CrossWindowBlur {
    static let enabled: MutableState<Bool> = {
        let state = mutableStateOf(false)
        guard (JavaObject.field("android.os.Build$VERSION", "SDK_INT").int ?? 0) >= 31,
              let windows = javaActivity().call("getSystemService", .string("window")).object else { return state }
        state.value = windows.call("isCrossWindowBlurEnabled").bool == true
        if let listener = JavaObject.listener("java.util.function.Consumer", { _, args in state.value = args.first?.bool == true; return .null }) {
            windows.call("addCrossWindowBlurEnabledListener", .object(listener))
        }
        return state
    }()
}
#endif
#endif
