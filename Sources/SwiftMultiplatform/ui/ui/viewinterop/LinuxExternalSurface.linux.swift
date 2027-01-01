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
// Modified for SwiftMultiplatform: AndroidExternalSurface (foundation) for Linux: a wl_subsurface or X11 child window instead of a SurfaceView.
#if os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

public enum LinuxSurfaceKind: Sendable { case wayland, x11 }

/// A native surface, for a renderer of the app's: EGL or Vulkan, mpv, GStreamer.
public struct LinuxSurface {
    public let kind: LinuxSurfaceKind
    /// The window's `wl_display*`, or X11's `Display*`.
    public let display: UnsafeMutableRawPointer?
    /// The `wl_surface*`, or the X11 window.
    public let window: UInt
}

/// What to draw into a `LinuxSurface`.
public struct LinuxSurfaceFrame: Equatable {
    /// False while nothing of the element shows. Nothing may be drawn then: on Wayland a new picture would put it back.
    public var isVisible: Bool
    /// The surface's size, in pixels.
    public var width, height: Int
    /// Where the element's whole content lies, in the surface's pixels from its top left. It is the surface itself, except where
    /// the window's edge cuts the element on Wayland: there it starts before 0 or ends past `width` or `height`.
    public var content: CGRect
}

/// What can be told about a surface from within `onSurface`.
public final class LinuxSurfaceScope {
    var changed: ((LinuxSurfaceFrame) -> Void)?
    var destroyed: (() -> Void)?
    /// The surface's size, the content's place in it, or whether it shows changed. Always on the main thread.
    public func onChanged(_ onChanged: @escaping (_ frame: LinuxSurfaceFrame) -> Void) { changed = onChanged }
    /// The surface is going: all drawing into it must have stopped when this returns. Always on the main thread.
    public func onDestroyed(_ onDestroyed: @escaping () -> Void) { destroyed = onDestroyed }
}

/// A surface below the window's content, as Compose's `AndroidExternalSurface`: it moves and clips with the element, and what
/// is drawn over the element shows over it. It takes no input; put `clickable` and the like on `modifier`.
///
///     LinuxExternalSurface(modifier: Modifier.empty.fillMaxWidth().aspectRatio(16 / 9)) { scope, surface, frame in
///         player.attach(surface, frame)
///         scope.onChanged { player.resize($0) }
///         scope.onDestroyed { player.detach() }
///     }
///
/// `onSurface` runs on the main thread, once the element shows for the first time. Transforms other than a move and a scale, and
/// `alpha`, have no effect on the surface, and a hole under a layer with alpha below 1 does not show it. On X11 the surface lies
/// above the window's content: only popups and dialogs cover it. Without a GPU on Wayland, and in a window without either,
/// there is no surface and `onSurface` doesn't run.
///
/// `existing`: a `wl_surface*` (with no role yet) or X11 window of the app's own to place, read once. It is never destroyed, and
/// on Wayland its scaling is the app's to set.
public func LinuxExternalSurface(modifier: Modifier = .empty, existing: UInt? = nil,
                                 file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                                 onSurface: @escaping (_ scope: LinuxSurfaceScope, _ surface: LinuxSurface, _ frame: LinuxSurfaceFrame) -> Void) {
    guard let c = Composer.current, let view = ComposeView.current else { return }
    let holder = c.rememberImpl(siteKey(file, line, column) &+ 1, keys: []) { LinuxSurfaceHolder(view.nativeSurfaces, existing ?? 0) }
    holder.onSurface = onSurface
    // The hole, only once there is something to see through it: else it would show the desktop.
    let hole = Modifier.drawBehind(file: file, line: line, column: column &+ 5) { s in
        if holder.live.value { s.drawRect(Color(0, 0, 0, 1), blendMode: .clear) }
    }
    Box(modifier.then(LinuxSurfaceElement(holder: holder)).then(hole), file: file, line: line, column: column)
}

/// Ties the element's layout node to its holder.
struct LinuxSurfaceElement: ModifierNodeElement {
    let holder: LinuxSurfaceHolder
    func create() -> LinuxSurfaceNode { LinuxSurfaceNode(holder) }
    func update(_ node: LinuxSurfaceNode) { node.holder = holder; holder.node = node.owner }
    static func == (a: Self, b: Self) -> Bool { a.holder === b.holder }
    func hash(into h: inout Hasher) { h.combine(ObjectIdentifier(holder)) }
}
final class LinuxSurfaceNode: ModifierNode {
    var holder: LinuxSurfaceHolder
    init(_ holder: LinuxSurfaceHolder) { self.holder = holder }
    override func onAttach() { holder.node = owner }
}

final class LinuxSurfaceHolder: RememberObserver {
    private let surfaces: NativeSurfaces
    let existing: UInt
    @WeakNode var node: LayoutNode?
    var onSurface: ((LinuxSurfaceScope, LinuxSurface, LinuxSurfaceFrame) -> Void)?
    /// There is a surface behind the element.
    let live = mutableStateOf(false)
    let scope = LinuxSurfaceScope()
    /// The window's number for the surface.
    var id: Int?
    var failed = false
    var geometry: SurfaceGeometry?
    var frame: LinuxSurfaceFrame?
    init(_ surfaces: NativeSurfaces, _ existing: UInt) { self.surfaces = surfaces; self.existing = existing }
    func onRemembered() { surfaces.holders.append(self) }
    func onForgotten() { surfaces.remove(self) }
    func onAbandoned() {}
}

/// What a window offers for native surfaces. Tests stand in for it.
protocol NativeSurfaceSystem: AnyObject {
    /// `unit`: pixels per unit of the window system. nil when the window can have no native surfaces.
    var surfaceWindow: (kind: LinuxSurfaceKind, display: UnsafeMutableRawPointer?, unit: Double)? { get }
    func makeSurface(existing: UInt) -> (id: Int, window: UInt, scales: Bool)?
    func placeSurface(_ id: Int, _ geometry: SurfaceGeometry)
    func hideSurface(_ id: Int)
    /// Bottom to top.
    func stackSurfaces(_ ids: [Int])
    func destroySurface(_ id: Int)
}

/// A ComposeView's native surfaces.
final class NativeSurfaces {
    weak var system: NativeSurfaceSystem?
    var holders: [LinuxSurfaceHolder] = []
    private var scaling: Set<Int> = []
    private var order: [Int] = []
    /// Surfaces whose element left: they go after the frame that no longer has their hole has been shown.
    private var leaving: [Int] = []

    func remove(_ holder: LinuxSurfaceHolder) {
        holders.removeAll { $0 === holder }
        guard let id = holder.id else { return }
        holder.id = nil
        holder.scope.destroyed?()
        leaving.append(id)
    }

    /// After the frame has been shown.
    func reap() {
        for id in leaving { system?.destroySurface(id); scaling.remove(id) }
        leaving = []
    }

    /// Puts each surface where its element is now; after layout and before the frame is shown. True when something changed.
    func sync(_ view: ComposeView, window: CGSize, density: Double) -> Bool {
        guard !holders.isEmpty, let system, let host = system.surfaceWindow else { return false }
        var changed = false, placed: [Int] = []
        for holder in ordered(view) {
            // The app's own surface is scaled by the app, so it is told pixels. One not made yet is taken to scale.
            let scales = holder.existing != 0 || holder.id.map { scaling.contains($0) } ?? true
            var geometry = self.geometry(holder, view, host.kind, window: window, density: density, unit: host.unit, scales: scales)
            if holder.id == nil {
                guard geometry != nil, !holder.failed else { continue }
                guard let made = system.makeSurface(existing: holder.existing) else { holder.failed = true; continue }
                if made.scales { scaling.insert(made.id) }
                // No viewporter: one pixel per window unit after all.
                else if holder.existing == 0 { geometry = self.geometry(holder, view, host.kind, window: window, density: density, unit: host.unit, scales: false) }
                let g = geometry!
                let frame = LinuxSurfaceFrame(isVisible: true, width: g.width, height: g.height, content: g.content)
                holder.id = made.id; holder.geometry = g; holder.frame = frame
                system.placeSurface(made.id, g)
                holder.onSurface?(holder.scope, LinuxSurface(kind: host.kind, display: host.display, window: made.window), frame)
                holder.live.value = true
                changed = true
            } else if let id = holder.id, geometry != holder.geometry {
                holder.geometry = geometry
                var frame = holder.frame!
                frame.isVisible = geometry != nil
                if let g = geometry {
                    frame.width = g.width; frame.height = g.height; frame.content = g.content
                    system.placeSurface(id, g)
                }
                if frame != holder.frame { holder.frame = frame; holder.scope.changed?(frame) }
                // After the renderer has heard: a picture drawn later would show it again.
                if geometry == nil { system.hideSurface(id) }
                changed = true
            }
            if let id = holder.id { placed.append(id) }
        }
        if placed != order { order = placed; system.stackSurfaces(placed); changed = true }
        return changed
    }

    /// Where the holder's surface goes; nil when nothing of it shows.
    private func geometry(_ holder: LinuxSurfaceHolder, _ view: ComposeView, _ kind: LinuxSurfaceKind,
                          window: CGSize, density: Double, unit: Double, scales: Bool) -> SurfaceGeometry? {
        guard let node = holder.node, shows(node) else { return nil }
        var element = node.contentRect, visible = element
        for step in SemanticsGeometry.steps(to: node, before: node.modifier.elements.count).reversed() {
            switch step {
            case .clip(let c): visible = visible.intersection(c)
            case .transform(let m): element = element.applying(m); visible = visible.applying(m)
            }
        }
        switch kind {
        case .wayland:
            return SurfacePlacement.wayland(element: element, visible: visible, window: window, density: density, unit: unit, scales: scales)
        case .x11:
            let covers = view.overlayNodes.filter { $0 !== node && !node.isDescendant(of: $0) }.map(\.frame)
            return SurfacePlacement.x11(element: element, visible: visible, window: window, density: density, covers: covers)
        }
    }

    /// Placed, and not faded out.
    private func shows(_ node: LayoutNode) -> Bool {
        var n: LayoutNode? = node
        while let x = n {
            if !x.isPlaced { return false }
            if let layer = x.isolationLayer, layer.resolvedProps().alpha <= 0.001 { return false }
            for slot in x.slots { if let layer = slot?.layer, layer.resolvedProps().alpha <= 0.001 { return false } }
            n = x.parent
        }
        return true
    }

    /// In Compose's draw order: the root's content, then popups and dialogs.
    private func ordered(_ view: ComposeView) -> [LinuxSurfaceHolder] {
        if holders.count < 2 { return holders }
        var drawn: [ObjectIdentifier: Int] = [:]
        var queue = [view.rootNode] + view.overlayNodes
        queue.reverse()
        while let node = queue.popLast() {
            drawn[ObjectIdentifier(node)] = drawn.count
            queue.append(contentsOf: node.drawOrder.reversed())
        }
        return holders.sorted { a, b in (a.node.map { drawn[ObjectIdentifier($0)] ?? 0 } ?? 0) < (b.node.map { drawn[ObjectIdentifier($0)] ?? 0 } ?? 0) }
    }
}
#endif
