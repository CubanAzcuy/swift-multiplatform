/*
 * Copyright 2019 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift (with AndroidComposeUiTest.android.kt and AndroidOutput.android.kt): what
// ui-test needs on Android: the main thread's queue, logcat, a host without an activity.
#if os(Android)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

@_silgen_name("__android_log_write") @discardableResult private func logWrite(_ priority: Int32, _ tag: UnsafePointer<CChar>, _ text: UnsafePointer<CChar>) -> Int32

/// Coroutines hop through the global pool on their way back to the main queue, which takes a moment of real time.
/// The queue is not drained from inside one of its own blocks: start a test from a Handler or another call of Java's.
func drainTestMainQueue(_ seconds: Double) {
    drainMainQueue(nil)
    usleep(useconds_t(max(250, seconds * 1e6)))
}

/// Android's `Log.d`, a line at a time: logcat cuts a long message off.
func logTest(_ tag: String, _ message: String) {
    for line in message.split(separator: "\n", omittingEmptySubsequences: false) { logWrite(3, tag, String(line)) }
}

extension ComposeUiTest {
    /// A ComposeView no activity shows, with a number that none of Kotlin's views has.
    func headlessHost(_ content: @escaping () -> Void) -> ComposeView {
        let d = Self.hostDensity
        Self.hostNumber -= 1
        return ComposeView(AndroidWindow(width: size.width, height: size.height, density: d, fontScale: 1), number: Self.hostNumber, saved: [], content: content)
    }
    nonisolated(unsafe) private static var hostNumber: Int32 = 0
}
#endif
