// SPDX-License-Identifier: Apache-2.0
// Where a LinuxExternalSurface's native surface goes for an element of the composition. Only numbers, so tests run it headless.
#if os(Linux)
import SwiftMultiplatformFoundation

struct SurfaceRect: Equatable { var x, y, width, height: Int32 }

struct SurfaceGeometry: Equatable {
    /// In the window system's units, from the window's corner.
    var place: SurfaceRect
    /// X11: the parts of it to show, from its own corner.
    var shape: [SurfaceRect]
    /// The pixels to draw into it.
    var width, height: Int
    /// Where the whole element lies among those pixels; it reaches past them where the window's edge cuts it.
    var content: CGRect
}

enum SurfacePlacement {
    /// Wayland: the surface lies below the window, so Compose's own drawing clips it. Only the window's edge doesn't, as a
    /// subsurface may stick out of its parent: the surface is cut there.
    /// `element`, `visible` (what clips leave of it) and `window` are dp. `density`: pixels per dp. `unit`: pixels per window unit.
    /// `scales`: the surface can have `unit` pixels per window unit; else one.
    static func wayland(element: CGRect, visible: CGRect, window: CGSize, density: Double, unit: Double, scales: Bool) -> SurfaceGeometry? {
        let all = CGRect(x: 0, y: 0, width: window.width, height: window.height)
        let crop = element.intersection(all), seen = visible.intersection(element).intersection(all)
        if crop.isNull || crop.isEmpty || seen.isNull || seen.isEmpty { return nil }
        let k = CGFloat(density / unit), buffer = CGFloat(scales ? unit : 1)
        // Outwards: at a fraction of a scale the surface reaches under the opaque pixels around the hole, never short of it.
        let left = (crop.minX * k + 0.001).rounded(.down), top = (crop.minY * k + 0.001).rounded(.down)
        let right = (crop.maxX * k - 0.001).rounded(.up), bottom = (crop.maxY * k - 0.001).rounded(.up)
        return SurfaceGeometry(place: SurfaceRect(x: Int32(left), y: Int32(top), width: Int32(right - left), height: Int32(bottom - top)), shape: [],
                               width: Int(((right - left) * buffer).rounded()), height: Int(((bottom - top) * buffer).rounded()),
                               content: CGRect(x: (element.minX * k - left) * buffer, y: (element.minY * k - top) * buffer,
                                               width: element.width * k * buffer, height: element.height * k * buffer))
    }

    /// X11: a child window lies above what its parent draws. It keeps the element's size (the parent cuts it at its edges) and is
    /// shaped to what clips leave of it, without `covers`: popups and dialogs. Units are pixels.
    static func x11(element: CGRect, visible: CGRect, window: CGSize, density: Double, covers: [CGRect]) -> SurfaceGeometry? {
        let all = CGRect(x: 0, y: 0, width: window.width, height: window.height)
        let seen = visible.intersection(element).intersection(all)
        if seen.isNull || seen.isEmpty { return nil }
        let k = CGFloat(density)
        let left = (element.minX * k).rounded(), top = (element.minY * k).rounded()
        let width = (element.maxX * k).rounded() - left, height = (element.maxY * k).rounded() - top
        var parts = [pixels(seen, k)]
        for cover in covers { parts = subtract(parts, pixels(cover, k)) }
        let shape = parts.filter { !$0.isEmpty }.map { SurfaceRect(x: Int32($0.minX - left), y: Int32($0.minY - top), width: Int32($0.width), height: Int32($0.height)) }
        if shape.isEmpty || width < 1 || height < 1 { return nil }
        return SurfaceGeometry(place: SurfaceRect(x: Int32(left), y: Int32(top), width: Int32(width), height: Int32(height)), shape: shape,
                               width: Int(width), height: Int(height), content: CGRect(x: 0, y: 0, width: width, height: height))
    }

    private static func pixels(_ r: CGRect, _ k: CGFloat) -> CGRect {
        let left = (r.minX * k).rounded(), top = (r.minY * k).rounded()
        return CGRect(x: left, y: top, width: (r.maxX * k).rounded() - left, height: (r.maxY * k).rounded() - top)
    }

    /// `parts` without `hole`: above it, below it, and left and right of it.
    static func subtract(_ parts: [CGRect], _ hole: CGRect) -> [CGRect] {
        var out: [CGRect] = []
        for part in parts {
            let cut = part.intersection(hole)
            if cut.isNull || cut.isEmpty { out.append(part); continue }
            if cut.minY > part.minY { out.append(CGRect(x: part.minX, y: part.minY, width: part.width, height: cut.minY - part.minY)) }
            if cut.maxY < part.maxY { out.append(CGRect(x: part.minX, y: cut.maxY, width: part.width, height: part.maxY - cut.maxY)) }
            if cut.minX > part.minX { out.append(CGRect(x: part.minX, y: cut.minY, width: cut.minX - part.minX, height: cut.height)) }
            if cut.maxX < part.maxX { out.append(CGRect(x: cut.maxX, y: cut.minY, width: part.maxX - cut.maxX, height: cut.height)) }
        }
        return out
    }
}
#endif
