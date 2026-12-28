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
// Modified for SwiftMultiplatform: translated to Swift; positions and sizes are points.
#if canImport(UIKit) || os(Android) || os(Linux)
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#else
import UIKit
#endif
import SwiftMultiplatformRuntime

/// Compose's InjectionScope: the geometry of the node an input gesture is injected on, in its own coordinates (points).
public protocol InjectionScope: AnyObject {
    /// The node's visible size.
    var visibleSize: CGSize { get }
    /// The ViewConfiguration at the node.
    var viewConfiguration: ViewConfiguration { get }
    /// Lets virtual time pass before the next event.
    func advanceEventTime(_ millis: Int64)
}

public extension InjectionScope {
    /// Compose's default time between injected events.
    var eventPeriodMillis: Int64 { TouchInjectionScope.eventPeriodMillis }
    var width: CGFloat { visibleSize.width }
    var height: CGFloat { visibleSize.height }
    var left: CGFloat { 0 }
    var top: CGFloat { 0 }
    var right: CGFloat { width == 0 ? 0 : width - 1 }
    var bottom: CGFloat { height == 0 ? 0 : height - 1 }
    var center: CGPoint { CGPoint(x: width / 2, y: height / 2) }
    var centerX: CGFloat { width / 2 }
    var centerY: CGFloat { height / 2 }
    var topLeft: CGPoint { .zero }
    var topCenter: CGPoint { CGPoint(x: centerX, y: 0) }
    var topRight: CGPoint { CGPoint(x: right, y: 0) }
    var centerLeft: CGPoint { CGPoint(x: 0, y: centerY) }
    var centerRight: CGPoint { CGPoint(x: right, y: centerY) }
    var bottomLeft: CGPoint { CGPoint(x: 0, y: bottom) }
    var bottomCenter: CGPoint { CGPoint(x: centerX, y: bottom) }
    var bottomRight: CGPoint { CGPoint(x: right, y: bottom) }
    func percentOffset(_ x: CGFloat = 0, _ y: CGFloat = 0) -> CGPoint { CGPoint(x: width * x, y: height * y) }
}

/// What every injection scope of one block shares: the test, its view and the node's place in it.
struct InjectionContext {
    unowned let test: ComposeUiTest
    let view: ComposeView
    /// The node's bounds in the view.
    let bounds: CGRect
    let viewConfiguration: ViewConfiguration

    /// Compose's TestContext keeps what is pressed per root.
    var input: InputDispatcher { test.input(for: view) }
    var uptime: Int64 { test.mainClock.nanos / 1_000_000 }
    func toRoot(_ p: CGPoint) -> CGPoint { CGPoint(x: p.x + bounds.minX, y: p.y + bounds.minY) }
    func toLocal(_ p: CGPoint) -> CGPoint { CGPoint(x: p.x - bounds.minX, y: p.y - bounds.minY) }
    func advanceEventTime(_ millis: Int64) {
        guard input.check(millis >= 0, "duration of a delay can only be positive, not \(millis)") else { return }
        test.mainClock.advanceTimeBy(millis, ignoreFrameDuration: true)
        PointerTimeoutClock.advance(to: Double(test.mainClock.nanos) / 1e9)
        test.pump()
    }
}
#endif
