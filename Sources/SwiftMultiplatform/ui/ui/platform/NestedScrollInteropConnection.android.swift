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
// Modified for SwiftMultiplatform: translated to Swift. This half turns points into pixels; what asks the views is in Kotlin (NestedScrollInteropConnection.android.kt).
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

/// Asks the views around the ComposeView: 0 before a scroll, 1 after it, 2 before a fling, 3 after it. In pixels, and what they took.
typealias NestedScrollInterop = (_ kind: Int32, _ x: Float, _ y: Float, _ consumedX: Float, _ consumedY: Float, _ isTouch: Bool) -> (Float, Float)

final class NestedScrollInteropConnection: NestedScrollConnection {
    private weak var view: ComposeView?
    // Asked once at the start (3 stops nothing that isn't running): the view is then known as a nested scrolling child before a first scroll.
    init(_ v: ComposeView) { view = v; _ = v.nestedScrollInterop(3, 0, 0, 0, 0, false) }
    private func ask(_ kind: Int32, _ a: CGPoint, _ c: CGPoint = .zero, _ touch: Bool = false) -> CGPoint {
        guard let view else { return .zero }
        let k = view.scale, r = view.nestedScrollInterop(kind, Float(a.x * k), Float(a.y * k), Float(c.x * k), Float(c.y * k), touch)
        return CGPoint(x: CGFloat(r.0) / k, y: CGFloat(r.1) / k)
    }
    func onPreScroll(_ available: CGPoint, source: NestedScrollSource) -> CGPoint { ask(0, available, .zero, source == .userInput) }
    func onPostScroll(consumed: CGPoint, available: CGPoint, source: NestedScrollSource) -> CGPoint { ask(1, available, consumed, source == .userInput) }
    @MainActor func onPreFling(_ available: Velocity) async -> Velocity { let r = ask(2, CGPoint(x: available.x, y: available.y)); return Velocity(r.x, r.y) }
    @MainActor func onPostFling(consumed: Velocity, available: Velocity) async -> Velocity { _ = ask(3, .zero); return .Zero }
}

/// For `Modifier.nestedScroll`: lets the Android views around the ComposeView, such as a CoordinatorLayout with its app bar, take part in the scrolling.
public func rememberNestedScrollInteropConnection(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> NestedScrollConnection {
    let view = LocalView.current!      // a ComposeView always gives itself
    return remember(ObjectIdentifier(view), file: file, line: line, column: column) { NestedScrollInteropConnection(view) }
}
#endif
