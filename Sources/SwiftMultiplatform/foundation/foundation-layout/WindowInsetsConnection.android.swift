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
// Modified for SwiftMultiplatform: Modifier.imeNestedScroll. Only the bottom side, the only one public code can ask for. Kotlin keeps the system's controller (ImeInsetsControl).
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// Kotlin's ImeInsetsControl of the view; nil where there is none (Linux).
nonisolated(unsafe) var askImeControl: ((_ view: Int32, _ what: ImeControl, _ value: Int32) -> Int32)?
enum ImeControl: Int32 { case supported, request, hasController, hidden, shown, current, set, finish, dispose }

public extension Modifier {
    /// Scrolls the keyboard in and out with the content it is under, as Compose's `imeNestedScroll`. From Android 11; nothing
    /// elsewhere.
    __consuming func imeNestedScroll() -> Modifier {
        #if os(Android) || os(Linux)
        return composed("imeNestedScroll") { modifier in
            guard let view = LocalView.current, askImeControl?(view.number, .supported, 0) == 1 else { return modifier }
            let insets = LocalWindowInsetsHolder.current          // a dialog has its own
            let connection = remember(view.number, ObjectIdentifier(insets)) { WindowInsetsNestedScrollConnection(view.number, insets, scale: view.scale) }
            DisposableEffect(ObjectIdentifier(connection)) { { connection.dispose() } }
            return modifier.nestedScroll(connection)
        }
        #else
        return self
        #endif
    }
}

#if os(Android) || os(Linux)
/// Scroll distances are in points here, the system's insets in pixels.
final class WindowInsetsNestedScrollConnection: NestedScrollConnection {
    /// The connections that wait for Kotlin's controller, by view.
    nonisolated(unsafe) private static var connections: [Int32: WindowInsetsNestedScrollConnection] = [:]
    /// The controller a view asked for is ready, or is gone.
    static func controlChanged(_ view: Int32, ready: Bool) { connections[view]?.controlChanged(ready: ready) }

    private let view: Int32
    private let insets: WindowInsetsHolder
    private let scale: CGFloat
    private var partialConsumption: CGFloat = 0
    private var animationJob: Task<Void, Never>?
    private var waiting: CheckedContinuation<Bool, Never>?

    init(_ view: Int32, _ insets: WindowInsetsHolder, scale: CGFloat) {
        self.view = view; self.insets = insets; self.scale = scale
    }

    private func ask(_ what: ImeControl, _ value: Int32 = 0) -> Int32 { askImeControl?(view, what, value) ?? 0 }
    private var hasController: Bool { ask(.hasController) != 0 }
    private var isVisible: Bool { insets.isVisible(.ime) }

    private func requestAnimationController() {
        Self.connections[view] = self
        _ = ask(.request)
    }

    @MainActor private func getAnimationController() async -> Bool {
        if hasController { return true }
        waiting?.resume(returning: false)
        return await withCheckedContinuation { c in
            waiting = c
            requestAnimationController()
        }
    }

    private func controlChanged(ready: Bool) {
        if !ready {
            animationJob?.cancel()
            animationJob = nil
            partialConsumption = 0
        }
        waiting?.resume(returning: ready)
        waiting = nil
    }

    func onPreScroll(_ available: CGPoint, source: NestedScrollSource) -> CGPoint {
        scroll(available, min(-available.y, 0))     // towards hidden
    }

    func onPostScroll(consumed: CGPoint, available: CGPoint, source: NestedScrollSource) -> CGPoint {
        scroll(available, max(-available.y, 0))     // towards shown
    }

    private func scroll(_ available: CGPoint, _ scrollAmount: CGFloat) -> CGPoint {
        animationJob?.cancel()
        animationJob = nil
        let controlled = hasController
        if scrollAmount == 0 || (isVisible == (scrollAmount > 0) && !controlled) { return .zero }
        let consumed = CGPoint(x: 0, y: available.y)
        if !controlled {
            partialConsumption = 0
            requestAnimationController()
            return consumed
        }
        let hidden = ask(.hidden), shown = ask(.shown), current = ask(.current)
        if current == (scrollAmount > 0 ? shown : hidden) {
            partialConsumption = 0
            return .zero
        }
        let total = CGFloat(current) + scrollAmount * scale + partialConsumption
        let next = min(max(Int32(total.rounded()), hidden), shown)
        partialConsumption = total - total.rounded()
        if next != current { _ = ask(.set, next) }
        return consumed
    }

    @MainActor func onPreFling(_ available: Velocity) async -> Velocity {
        await fling(available, min(-CGFloat(available.y), 0), towardShown: false)
    }

    @MainActor func onPostFling(consumed: Velocity, available: Velocity) async -> Velocity {
        await fling(available, max(-CGFloat(available.y), 0), towardShown: true)
    }

    /// `flingAmount` is in points a second, upwards.
    @MainActor private func fling(_ available: Velocity, _ flingAmount: CGFloat, towardShown: Bool) async -> Velocity {
        animationJob?.cancel()
        animationJob = nil
        partialConsumption = 0
        if (flingAmount == 0 && !towardShown) || (!hasController && isVisible == towardShown) { return .Zero }
        guard await getAnimationController() else { return .Zero }
        let hidden = ask(.hidden), shown = ask(.shown), current = ask(.current)
        if (flingAmount <= 0 && current == hidden) || (flingAmount >= 0 && current == shown) {
            _ = ask(.finish, current == shown ? 1 : 0)
            return .Zero
        }
        let spec = SplineBasedFloatDecayAnimationSpec(density: Float(scale))
        let velocity = Float(flingAmount * scale)
        let distance = spec.getTargetValue(initialValue: Float(current), initialVelocity: velocity)
        let targetShown = (distance - Float(hidden)) / Float(shown - hidden) > 0.5
        let target = targetShown ? shown : hidden
        let leftOver = LeftOver()
        if distance > Float(shown) || distance < Float(hidden) {
            animationJob = Task { @MainActor in
                await animateDecay(initialValue: Float(current), initialVelocity: velocity, animationSpec: spec) { value, v in
                    guard !Task.isCancelled else { return }
                    if value >= Float(hidden), value <= Float(shown) {
                        self.adjustInsets(value)
                    } else {
                        leftOver.velocity = v
                        _ = self.ask(.finish, targetShown ? 1 : 0)
                        self.animationJob?.cancel()
                    }
                }
            }
        } else {
            animationJob = Task { @MainActor in
                await animate(initialValue: Float(current), targetValue: Float(target), initialVelocity: velocity) { value, _ in
                    if !Task.isCancelled { self.adjustInsets(value) }
                }
                if !Task.isCancelled { _ = self.ask(.finish, targetShown ? 1 : 0) }
            }
        }
        await animationJob?.value
        // Google gives the y that is left as the fling took it: what wasn't used of an upward velocity is added back.
        return Velocity(0, available.y + CGFloat(leftOver.velocity) / scale)
    }

    private final class LeftOver { var velocity: Float = 0 }

    private func adjustInsets(_ inset: Float) {
        if hasController { _ = ask(.set, Int32(inset.rounded())) }
    }

    func dispose() {
        waiting?.resume(returning: false)
        waiting = nil
        animationJob?.cancel()
        _ = ask(.dispose)
        if Self.connections[view] === self { Self.connections[view] = nil }
    }
}
#endif
#endif
