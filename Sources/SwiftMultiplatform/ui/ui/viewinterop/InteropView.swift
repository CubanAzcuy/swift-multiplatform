/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
// Linux has no views to embed: LinuxExternalSurface gives a surface to draw into.
#if canImport(UIKit) || os(Android)   // Android only
import SwiftMultiplatformRuntime

/// A view of the platform: a UIView, or on Android a JavaObject that is an android.view.View (Compose's InteropView).
#if canImport(UIKit)
public typealias InteropView = UIView
#else
public typealias InteropView = JavaObject
#endif

/// Where a view that waits for its next use came from: the place in the code, and the lazy layout that reuses it.
struct KeptKey: Hashable { let site: Int; let owner: ObjectIdentifier? }

/// A lazy layout left: the native views it kept for reuse are released.
func releaseKeptViews(of owner: ObjectIdentifier) {
    #if canImport(UIKit)
    KeptNativeViews.release(of: owner)
    #else
    ViewFactoryHolder.releaseKept(of: owner)
    #endif
}

/// How a native view and the Compose content around it are layered.
public enum InteropLayer {
    /// What fits the platform best: on Android the view takes part in the drawing order, on Apple's systems it lies above.
    case automatic
    /// Above everything but popups and dialogs. On Android the same as `automatic`.
    case above
    /// Compose can draw over the view. On Apple's systems it lies below and shows through a hole.
    case below
}

/// One native view with the same call on every platform. What makes the view differs, the rest does not:
///
///     NativeView(factory: { makePlayer() }, modifier: Modifier.empty.fillMaxWidth().aspectRatio(16 / 9), update: { v in … })
///
/// With `onReset`, a view that leaves with its row of a lazy list is kept for the next row from the same place in the code;
/// `onReset` puts it back to how `factory` made it. UIKitView and AndroidView have more options.
public func NativeView(factory: @escaping () -> InteropView, modifier: Modifier = .empty, layer: InteropLayer = .automatic,
                       onRelease: @escaping (InteropView) -> Void = { _ in }, onReset: ((InteropView) -> Void)? = nil,
                       update: @escaping (InteropView) -> Void = { _ in },
                       file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    #if canImport(UIKit)
    UIKitView(factory: factory, modifier: modifier, update: update, onReset: onReset, onRelease: onRelease, properties: UIKitInteropProperties(placedAsOverlay: layer != .below), file: file, line: line, column: column)
    #else
    AndroidView(factory: { _ in factory() }, modifier: modifier, onReset: onReset, onRelease: onRelease, update: update, file: file, line: line, column: column)
    #endif
}
#endif
