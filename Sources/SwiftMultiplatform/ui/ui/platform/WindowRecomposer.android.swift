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
// Modified for SwiftMultiplatform: Swift's side: one recomposer for each window, WindowRecomposerPolicy, and View.compositionContext. The lifecycle and the frames are WindowRecomposer.android.kt's.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

#if os(Android)

/// Makes the recomposer of a window. The library pauses it while the window's lifecycle is stopped and cancels it when
/// the window's content view goes, whoever made it.
public struct WindowRecomposerFactory {
    let create: ((JavaObject) -> Recomposer)?
    public init(_ createRecomposer: @escaping (_ windowRootView: JavaObject) -> Recomposer) { create = createRecomposer }
    private init() { create = nil }
    /// One that follows the window's lifecycle: what there is without a factory of your own.
    public nonisolated(unsafe) static let LifecycleAware = WindowRecomposerFactory()
    public func createRecomposer(_ windowRootView: JavaObject) -> Recomposer { create?(windowRootView) ?? Recomposer() }
}

/// Which factory makes the recomposers of the windows that come.
public enum WindowRecomposerPolicy {
    nonisolated(unsafe) static var factory = WindowRecomposerFactory.LifecycleAware
    public static func setFactory(_ factory: WindowRecomposerFactory) { self.factory = factory }
    public static func withFactory<R>(_ factory: WindowRecomposerFactory, _ block: () throws -> R) rethrows -> R {
        let old = self.factory
        self.factory = factory
        defer { self.factory = old }
        return try block()
    }
}

extension ComposeView {
    /// By the number Kotlin gave the window's content view.
    nonisolated(unsafe) private static var windows: [Int32: Recomposer] = [:]
    nonisolated(unsafe) private static var pausedWindows: Set<Int32> = []
    /// Asks Kotlin for a frame of the window's clock.
    nonisolated(unsafe) static var requestTick: (Int32) -> Void = { _ in }

    static func windowRecomposer(_ number: Int32) -> Recomposer {
        if let r = windows[number] { return r }
        let factory = WindowRecomposerPolicy.factory
        // The root is only asked for where a factory of the app's wants it.
        let root = factory.create == nil ? nil : JavaObject.call("dev.swiftmultiplatform.Bridge", "windowRootView", .int(number)).object
        let recomposer = root.map(factory.createRecomposer) ?? Recomposer()
        windows[number] = recomposer
        let views = RecomposerViews.of(recomposer)
        views.isPaused = pausedWindows.contains(number)
        views.clock = { ComposeView.requestTick(number) }
        return recomposer
    }

    /// The window's frame: its animations and recomposition, before its views lay out and draw.
    static func tick(_ number: Int32, _ nanos: Int64) {
        guard let recomposer = windows[number] else { return }
        let views = RecomposerViews.of(recomposer)
        // Frame callbacks find a view of this window as the current one.
        if let view = all.values.first(where: { $0.recomposer === recomposer }) { select(view.number) { views.tick(nanos) } }
        else { views.tick(nanos) }
    }

    static func pauseRecomposer(_ number: Int32, _ isPaused: Bool) {
        if isPaused { pausedWindows.insert(number) } else { pausedWindows.remove(number) }
        if let r = windows[number] { RecomposerViews.of(r).isPaused = isPaused }
    }

    /// The window's content view is gone, or its lifecycle destroyed.
    static func cancelRecomposer(_ number: Int32) {
        pausedWindows.remove(number)
        guard let r = windows.removeValue(forKey: number) else { return }
        RecomposerViews.of(r).clock = nil
        r.cancel()
    }

    /// What `View.compositionContext` was set to from Swift, by the negative number the view's tag holds.
    nonisolated(unsafe) static var viewContexts: [Int32: CompositionContext] = [:]
    nonisolated(unsafe) static var lastViewContext: Int32 = 0
}

public extension JavaObject {
    /// Compose's `View.compositionContext`, for an `android.view.View`: ComposeViews in it compose with this as their parent
    /// (`rememberCompositionContext()`) instead of the window's. Set it back to nil when the view is done with.
    var compositionContext: CompositionContext? {
        get { ComposeView.viewContexts[Int32(JavaObject.call("dev.swiftmultiplatform.Bridge", "compositionContextNumber", .object(self)).int ?? 0)] }
        set {
            let old = Int32(JavaObject.call("dev.swiftmultiplatform.Bridge", "compositionContextNumber", .object(self)).int ?? 0)
            ComposeView.viewContexts[old] = nil
            var number: Int32 = 0
            if let newValue {
                ComposeView.lastViewContext -= 1
                number = ComposeView.lastViewContext
                ComposeView.viewContexts[number] = newValue
            }
            JavaObject.call("dev.swiftmultiplatform.Bridge", "setCompositionContext", .object(self), .int(number))
        }
    }
}
#endif
#endif
