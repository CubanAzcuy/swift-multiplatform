/*
 * Copyright 2023 The Android Open Source Project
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
// Modified for SwiftMultiplatform: a surface is a JavaObject; a TextureView's transform is a CGAffineTransform in points.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

#if os(Android)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

/// What can be told about a surface from within `AndroidExternalSurfaceScope.onSurface`.
public final class SurfaceScope {
    fileprivate var changed: ((_ surface: JavaObject, _ width: Int, _ height: Int) -> Void)?
    fileprivate var destroyed: ((_ surface: JavaObject) -> Void)?
    /// Invoked when the surface's geometry (width and height, in pixels) changes. Always on the main thread.
    public func onChanged(_ onChanged: @escaping (_ surface: JavaObject, _ width: Int, _ height: Int) -> Void) { changed = onChanged }
    /// Invoked when the surface is destroyed: all rendering into it must have stopped when this returns. Always on the main thread.
    public func onDestroyed(_ onDestroyed: @escaping (_ surface: JavaObject) -> Void) { destroyed = onDestroyed }
}

/// To provide a surface to `onSurface`.
public class AndroidExternalSurfaceScope {
    fileprivate typealias OnSurface = @MainActor (_ scope: SurfaceScope, _ surface: JavaObject, _ width: Int, _ height: Int) async -> Void
    fileprivate var block: OnSurface?
    private let scope = SurfaceScope()
    private var job: Task<Void, Never>?
    fileprivate init() {}

    /// Runs on the main thread when a surface is created, with it (an `android.view.Surface`) and its size in pixels. The task is
    /// cancelled when the surface is destroyed; work that takes time belongs in another one.
    public func onSurface(_ onSurface: @escaping @MainActor (_ scope: SurfaceScope, _ surface: JavaObject, _ width: Int, _ height: Int) async -> Void) { block = onSurface }

    fileprivate func dispatchSurfaceCreated(_ surface: JavaObject, _ width: Int, _ height: Int) {
        guard let block else { return }
        let before = job, scope = self.scope
        // Started at once, as Compose's (CoroutineStart.UNDISPATCHED): the callbacks are set before `surfaceCreated` returns.
        job = Task.immediate { @MainActor in
            before?.cancel(); await before?.value
            guard !Task.isCancelled else { return }
            await block(scope, surface, width, height)
        }
    }
    fileprivate func dispatchSurfaceChanged(_ surface: JavaObject, _ width: Int, _ height: Int) { scope.changed?(surface, width, height) }
    fileprivate func dispatchSurfaceDestroyed(_ surface: JavaObject) { scope.destroyed?(surface); job?.cancel() }
}

private final class AndroidExternalSurfaceState: AndroidExternalSurfaceScope {
    private var lastWidth = -1, lastHeight = -1
    override init() { super.init() }
    /// SurfaceHolder.Callback
    func called(_ method: String, _ args: [JavaValue]) {
        guard let holder = args.first?.object, let surface = holder.call("getSurface").object else { return }
        switch method {
        case "surfaceCreated":
            let frame = holder.call("getSurfaceFrame").object
            lastWidth = frame?.call("width").int ?? 0; lastHeight = frame?.call("height").int ?? 0
            dispatchSurfaceCreated(surface, lastWidth, lastHeight)
        case "surfaceChanged":
            guard args.count > 3, let w = args[2].int, let h = args[3].int, w != lastWidth || h != lastHeight else { return }
            lastWidth = w; lastHeight = h
            dispatchSurfaceChanged(surface, w, h)
        case "surfaceDestroyed": dispatchSurfaceDestroyed(surface)
        default: break
        }
    }
}

/// How the surface of an `AndroidExternalSurface` lies relative to the app's window and to other surfaces.
public struct AndroidExternalSurfaceZOrder: Hashable {
    public let zOrder: Int
    private init(_ z: Int) { zOrder = z }
    /// Behind the window, and behind other surfaces: it shows through a hole.
    public static let Behind = AndroidExternalSurfaceZOrder(0)
    /// Behind the window, above surfaces that are `Behind`.
    public static let MediaOverlay = AndroidExternalSurfaceZOrder(1)
    /// Above the window: nothing of the app's can be drawn over it.
    public static let OnTop = AndroidExternalSurfaceZOrder(2)
}

/// Provides a dedicated drawing surface as a separate layer positioned by default behind the window (a `SurfaceView`). Best for
/// video, the camera and OpenGL or Vulkan: it costs no copy, but transformations and `alpha` have no effect on it.
/// `surfaceSize`: a fixed size in pixels, scaled to the element; zero follows the element.
public func AndroidExternalSurface(modifier: Modifier = .empty, isOpaque: Bool = true, surfaceSize: IntSize = .Zero,
                                   zOrder: AndroidExternalSurfaceZOrder = .Behind, isSecure: Bool = false,
                                   file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                                   onInit: @escaping (AndroidExternalSurfaceScope) -> Void) {
    guard let c = Composer.current else { return }
    let state = c.rememberImpl(siteKey(file, line, column) &+ 7, keys: []) { AndroidExternalSurfaceState() }
    AndroidView(factory: { context in
        let view = JavaObject("android.view.SurfaceView", .object(context))!
        onInit(state)
        view.call("getHolder").object?.set("addCallback", "android.view.SurfaceHolder$Callback") { state.called($0, $1); return nil }
        return view
    }, modifier: modifier, onReset: { _ in }, update: { view in
        guard let holder = view.call("getHolder").object else { return }
        if surfaceSize != .Zero { holder.call("setFixedSize", .int(Int32(surfaceSize.width)), .int(Int32(surfaceSize.height))) } else { holder.call("setSizeFromLayout") }
        holder.call("setFormat", .int(isOpaque ? -1 : -3))        // PixelFormat.OPAQUE, TRANSLUCENT
        switch zOrder {
        case .MediaOverlay: view.call("setZOrderMediaOverlay", true)
        case .OnTop: view.call("setZOrderOnTop", true)
        default: view.call("setZOrderOnTop", false)
        }
        view.call("setSecure", .bool(isSecure))
    }, file: file, line: line, column: column)
}

private final class AndroidEmbeddedExternalSurfaceState: AndroidExternalSurfaceScope {
    var surfaceSize = IntSize.Zero, isListening = false
    private var surface: JavaObject?
    override init() { super.init() }
    /// TextureView.SurfaceTextureListener
    func called(_ method: String, _ args: [JavaValue]) -> JavaValue {
        guard let texture = args.first?.object else { return nil }
        func size() -> (Int, Int) {
            guard surfaceSize != .Zero else { return (args.count > 2 ? args[1].int ?? 0 : 0, args.count > 2 ? args[2].int ?? 0 : 0) }
            texture.call("setDefaultBufferSize", .int(Int32(surfaceSize.width)), .int(Int32(surfaceSize.height)))
            return (surfaceSize.width, surfaceSize.height)
        }
        switch method {
        case "onSurfaceTextureAvailable":
            let (w, h) = size()
            surface = JavaObject("android.view.Surface", .object(texture))
            if let surface { dispatchSurfaceCreated(surface, w, h) }
        case "onSurfaceTextureSizeChanged":
            let (w, h) = size()
            if let surface { dispatchSurfaceChanged(surface, w, h) }
        case "onSurfaceTextureDestroyed":
            if let surface { dispatchSurfaceDestroyed(surface) }
            surface = nil
            return true
        default: break       // onSurfaceTextureUpdated
        }
        return nil
    }
}

/// Provides a dedicated drawing surface embedded directly in the content (a `TextureView`): it can be moved, faded, clipped and drawn
/// over like everything else, and costs a copy for each frame. Prefer `AndroidExternalSurface` where that isn't needed.
/// `transform`: applied to the picture, in points.
public func AndroidEmbeddedExternalSurface(modifier: Modifier = .empty, isOpaque: Bool = true, surfaceSize: IntSize = .Zero, transform: CGAffineTransform? = nil,
                                           file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                                           onInit: @escaping (AndroidExternalSurfaceScope) -> Void) {
    guard let c = Composer.current else { return }
    let state = c.rememberImpl(siteKey(file, line, column) &+ 7, keys: []) { AndroidEmbeddedExternalSurfaceState() }
    AndroidView(factory: { JavaObject("android.view.TextureView", .object($0))! }, modifier: modifier, onReset: { _ in }, update: { view in
        if surfaceSize != .Zero {
            view.call("getSurfaceTexture").object?.call("setDefaultBufferSize", .int(Int32(surfaceSize.width)), .int(Int32(surfaceSize.height)))
        }
        state.surfaceSize = surfaceSize
        if !state.isListening {
            state.isListening = true
            onInit(state)
            view.set("setSurfaceTextureListener", "android.view.TextureView$SurfaceTextureListener") { state.called($0, $1) }
        }
        view.call("setOpaque", .bool(isOpaque))
        view.call("setTransform", transform.flatMap(androidMatrix).map { .object($0) } ?? nil)
    }, file: file, line: line, column: column)
}

/// An android.graphics.Matrix in pixels, made of a rotation, a scale and a skew.
private func androidMatrix(_ t: CGAffineTransform) -> JavaObject? {
    let sx = (t.a * t.a + t.b * t.b).squareRoot()
    guard let m = JavaObject("android.graphics.Matrix") else { return nil }
    guard sx > 0 else { m.call("setScale", .float(0), .float(0)); return m }     // nil would show it at full size
    let cos = t.a / sx, sin = t.b / sx, skew = cos * t.c + sin * t.d, sy = cos * t.d - sin * t.c, s = PixelGrid.scale
    m.call("setSinCos", .float(Float(sin)), .float(Float(cos)))
    m.call("preScale", .float(Float(sx)), .float(Float(sy)))
    m.call("preSkew", .float(Float(skew / sx)), .float(0))
    m.call("postTranslate", .float(Float(t.tx * s)), .float(Float(t.ty * s)))
    return m
}
#endif
#endif
