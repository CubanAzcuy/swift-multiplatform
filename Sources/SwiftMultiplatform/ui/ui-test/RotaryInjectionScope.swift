/*
 * Copyright 2022 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift; the pixels are points.
#if canImport(UIKit) || os(Android) || os(Linux)
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#else
import UIKit
#endif
import SwiftMultiplatformRuntime

/// Compose's RotaryInjectionScope: a crown or a knob; the events go to what has the focus.
public final class RotaryInjectionScope: InjectionScope {
    let context: InjectionContext
    init(_ context: InjectionContext) { self.context = context }

    public var visibleSize: CGSize { context.bounds.size }
    public var viewConfiguration: ViewConfiguration { context.viewConfiguration }
    public func advanceEventTime(_ millis: Int64 = TouchInjectionScope.eventPeriodMillis) { context.advanceEventTime(millis) }

    public func rotateToScrollHorizontally(_ horizontalScrollPixels: Float) { send(0, horizontalScrollPixels) }
    public func rotateToScrollVertically(_ verticalScrollPixels: Float) { send(verticalScrollPixels, 0) }
    private func send(_ vertical: Float, _ horizontal: Float) {
        _ = context.view.focusOwner.dispatchRotary(RotaryScrollEvent(verticalScrollPixels: vertical, horizontalScrollPixels: horizontal,
                                                                    uptimeMillis: context.uptime, inputDeviceId: 0))
        context.test.pump()
    }
}
#endif
