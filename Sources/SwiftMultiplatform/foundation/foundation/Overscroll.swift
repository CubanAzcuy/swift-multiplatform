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
// Modified for SwiftMultiplatform: translated to Swift. Scrolling works on one axis at a time, so deltas are numbers. The factory is read
// when a gesture starts, so verticalScroll and the lazy lists need no parameter for it. Not here: withoutVisualEffect,
// withoutEventHandling.

#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)
import SwiftMultiplatformRuntime

/// Compose's OverscrollFactory: makes what a scroll container shows at its ends. Two equal factories (`Hashable`) keep the same effects.
public protocol OverscrollFactory: Hashable {
    func createOverscrollEffect() -> OverscrollEffect
}

/// UIScrollView's bounce, on every platform.
public struct IOSOverscrollFactory: OverscrollFactory {
    public init() {}
    public func createOverscrollEffect() -> OverscrollEffect { IOSOverscrollEffect() }
}

/// What the platform does: the bounce on Apple's, the stretch on Android (a glow before Android 12), nothing on Linux.
public func defaultOverscrollFactory() -> (any OverscrollFactory)? {
    #if os(Android)   // Android only
    return AndroidOverscrollFactory()
    #elseif os(Linux)
    return nil
    #else
    return IOSOverscrollFactory()
    #endif
}

/// Compose's LocalOverscrollFactory: the ends of every scroll container below. nil: they just stop.
/// `CompositionLocalProvider(LocalOverscrollFactory.provides(IOSOverscrollFactory())) { … }`
public let LocalOverscrollFactory = compositionLocalOf { defaultOverscrollFactory() }

/// Compose's `rememberOverscrollEffect()`: an effect of the local factory, for `Modifier.scrollable` and `Modifier.overscroll`.
public func rememberOverscrollEffect(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> OverscrollEffect? {
    guard let factory = LocalOverscrollFactory.current else { return nil }
    let e = remember(AnyHashable(factory), file: file, line: line, column: column) { factory.createOverscrollEffect() }
    if let e = e as? IOSOverscrollEffect, e.clock == nil { e.clock = Composer.current?.composition.recomposer?.frameClock }
    return e
}

/// The default of a container's `overscrollEffect` parameter: the effect of `LocalOverscrollFactory`, made by the container (Compose's
/// `rememberOverscrollEffect()`). `nil` there is no effect.
public final class FactoryOverscrollEffect: OverscrollEffect {
    nonisolated(unsafe) public static let shared = FactoryOverscrollEffect()
    private init() {}
    public func applyToScroll(_ delta: CGFloat, source: NestedScrollSource, performScroll: (CGFloat) -> CGFloat) -> CGFloat { performScroll(delta) }
    @MainActor public func applyToFling(_ velocity: CGFloat, performFling: @MainActor (CGFloat) async -> CGFloat) async { _ = await performFling(velocity) }
    public var isInProgress: Bool { false }
    public var displacement: CGFloat { 0 }
}

/// An effect drawn into a layer, which has to know where it is.
protocol LayerOverscrollEffect: OverscrollEffect {
    func attach(to node: LayoutNode?, layer: RenderNode?, vertical: Bool)
    /// A touch may have landed while it still moves: it stops there.
    func hold()
}

/// The effect of one scroll container. `bounce` belongs to its state for good; another factory's effect is made when first needed.
final class ContainerOverscroll {
    let bounce = IOSOverscrollEffect()
    private(set) var made: OverscrollEffect?
    private var factory: AnyHashable?

    func effect(on node: LayoutNode?, layer: @autoclosure () -> RenderNode?, vertical: Bool) -> OverscrollEffect? {
        let f = node.map { LocalOverscrollFactory.value(in: $0.compositionLocals) } ?? LocalOverscrollFactory.defaultValue
        guard let f else { return nil }
        if f is IOSOverscrollFactory { return bounce }
        if factory != AnyHashable(f) { factory = AnyHashable(f); made = f.createOverscrollEffect() }
        (made as? LayerOverscrollEffect)?.attach(to: node, layer: layer(), vertical: vertical)
        return made
    }
}
#endif
