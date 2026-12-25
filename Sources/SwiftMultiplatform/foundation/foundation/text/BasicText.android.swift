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
// Modified for SwiftMultiplatform: translated to Swift; the text is measured in Kotlin (BasicText.android.kt), an executor of ours stands for java.util.concurrent.Executor, and elsewhere than on Android it does nothing.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)
#if os(Android)
import Android
#endif

/// The `java.util.concurrent.Executor` that text is measured on in the background. Make one once and keep it:
///
///     let textExecutor = TextMeasurementExecutor.newSingleThreadExecutor()
///
/// Only Android measures there; elsewhere it stands for nothing.
public final class TextMeasurementExecutor: @unchecked Sendable {
#if os(Android)
    private var own: JavaObject?
    /// The Java executor; `Executors.newSingleThreadExecutor()` is made when first asked for, on the main thread.
    var java: JavaObject {
        if let own { return own }
        let made = JavaObject.call("java.util.concurrent.Executors", "newSingleThreadExecutor").object!
        own = made
        return made
    }
    /// An executor your own Kotlin or Java code made: any `java.util.concurrent.Executor`.
    public init(_ executor: JavaObject) { own = executor }
#endif
    private init() {}
    /// `Executors.newSingleThreadExecutor()`.
    public static func newSingleThreadExecutor() -> TextMeasurementExecutor { TextMeasurementExecutor() }
}

/// CompositionLocal that provides an Executor for background text processing to potentially get run
/// on.
///
/// BasicText premeasure is the process of using a background thread to early start metrics
/// calculation for Text composables on Android to warm up the underlying text layout cache. This
/// becomes especially useful in LazyLists when precomposition may precede premeasurement by at least
/// a frame, which gives the background thread enough time to fully calculate text metrics. This
/// approximately reduces text layout duration on main thread from 50% to 90%.
///
/// By default this CompositionLocal provides nil, which means that any text prefetch behavior will
/// revert to the system default.
///
/// Please note that prefetch text does not guarantee a net performance increase. It may actually be
/// harmful in certain scenarios where there is not enough time between composition and measurement
/// for background thread to actually start warming the cache, or when the text is long enough that
/// it floods the cache and overflows it, at around 5000 words.
///
/// Use benchmarking tools to check whether enabling this behavior works well for your use case.
public let LocalBackgroundTextMeasurementExecutor: CompositionLocal<TextMeasurementExecutor?> =
    staticCompositionLocalOf { nil }

/// The minimum number of CPU cores that should exist for us to consider attempting text prefetch.
private let PrefetchTextMinimumCoreCount = 4

/// Defines the shortest text length that can be considered for prefetching. Texts that are shorter
/// than this number are usually not worth creating a threading overhead.
private let MinTextLengthThreshold = 8

/// Defines the longest text length that can be considered for prefetching. Texts that are longer
/// than this number have a chance to flood the cache to cause overflow, essentially leading to
/// double measurement that causes performance regression.
private let MaxTextLengthThreshold = 1000

/// Android 9 (API 28) on, a text of a length worth it, and cores enough. The length is in UTF-16 units.
func shouldPrefetch(_ textLength: Int, apiLevel: Int, coreCount: Int) -> Bool {
    apiLevel >= 28 && textLength >= MinTextLengthThreshold && textLength < MaxTextLengthThreshold
        && coreCount >= PrefetchTextMinimumCoreCount
}

#if os(Android)
/// Reading the core count is expensive. Do it once and cache it globally.
private let coreCount = Int(sysconf(Int32(_SC_NPROCESSORS_CONF)))     // Runtime.availableProcessors
private let apiLevel = Int(android_get_device_api_level())

/// What BasicText calls as it composes. `last` is what this text was last measured with: a change of colour alone
/// measures nothing again.
func BackgroundTextMeasurement(_ text: TextPayload, last: TextPayloadHolder, _ executor: TextMeasurementExecutor) {
    guard shouldPrefetch(text.text.length, apiLevel: apiLevel, coreCount: coreCount) else { return }
    var text = text
    text.fontScale = TextLayouter.shared.override(LocalDensity.current)
    let direction = LocalLayoutDirection.current
    if last.direction == direction && text.layoutEquals(last.text) { return }
    last.text = text; last.direction = direction
    TextLayouter.shared.measureInBackground(text.input(Constraints(), direction), executor)
}

final class TextPayloadHolder { var text: TextPayload?; var direction: LayoutDirection? }
#endif
#endif
