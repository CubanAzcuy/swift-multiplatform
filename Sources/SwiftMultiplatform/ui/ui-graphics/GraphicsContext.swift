/*
 * Copyright 2024 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 *
 * Modified for SwiftMultiplatform: translated to Swift.
 */
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// Creates graphics layers that outlive a composition: each one is given back with `releaseGraphicsLayer`.
public protocol GraphicsContext {
    func createGraphicsLayer() -> GraphicsLayer
    func releaseGraphicsLayer(_ layer: GraphicsLayer)
    var shadowContext: ShadowContext { get }
}

struct LayerGraphicsContext: GraphicsContext {
    /// One for the app, as Android's GraphicsContext has one per view.
    nonisolated(unsafe) static let shadows = ShadowContext()
    var shadowContext: ShadowContext { Self.shadows }
    func createGraphicsLayer() -> GraphicsLayer { GraphicsLayer() }
    func releaseGraphicsLayer(_ layer: GraphicsLayer) { layer.release() }
}

public let LocalGraphicsContext = staticCompositionLocalOf { LayerGraphicsContext() as any GraphicsContext }
#endif
