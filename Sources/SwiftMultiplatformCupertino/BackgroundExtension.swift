#if canImport(UIKit)
import UIKit
import SwiftMultiplatform

// SwiftUI's `.backgroundExtensionEffect()`: what touches the edge of the safe area goes on past it, mirrored about that edge and
// blurred: under the sidebar of a split view, its inspector and the bars. Measured on iPadOS 26.5: no change of color; the blur
// grows from none at the edge to sigma 10 pt at 50 pt out.

/// The safe area of a column or of the content beside an inspector: the node that fills it.
let LocalSafeContainer = staticCompositionLocalOf { Optional<NodeAnchor>.none }

enum BackgroundExtensionLook {
    /// Bands by distance from the edge, each with one blur: sigma = distance / 5 at its middle, 10 from 50 on. Narrow enough that
    /// neighbours can't be told apart (at most 1.1 pt of sigma between them).
    static let bands: [(to: CGFloat, sigma: CGFloat)] = {
        let edges: [CGFloat] = [0, 4, 8, 12, 16, 20, 25, 30, 35, 40, 45]
        return zip(edges, edges.dropFirst()).map { ($1, ($0 + $1) / 10) } + [(.infinity, 10)]
    }()

    /// How far past its own edges a view at `frame` goes on: to the window's edge on the sides where it touches the safe area.
    static func reach(_ frame: CGRect, safe: CGRect, window: CGSize) -> (left: CGFloat, top: CGFloat, right: CGFloat, bottom: CGFloat) {
        guard !frame.isEmpty else { return (0, 0, 0, 0) }
        return (frame.minX <= safe.minX + 0.5 ? max(0, frame.minX) : 0, frame.minY <= safe.minY + 0.5 ? max(0, frame.minY) : 0,
                frame.maxX >= safe.maxX - 0.5 ? max(0, window.width - frame.maxX) : 0, frame.maxY >= safe.maxY - 0.5 ? max(0, window.height - frame.maxY) : 0)
    }
}

public extension Modifier {
    /// SwiftUI's `.backgroundExtensionEffect(isEnabled:)`, for a picture or a color behind a page.
    __consuming func backgroundExtensionEffect(isEnabled: Bool = true, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> Modifier {
        let frame = remember(file: file, line: line, column: column) { mutableStateOf(CGRect.zero) }
        let container = LocalSafeContainer.current, page = LocalNavigationPage.current, bars = WindowInsets.systemBars
        let window = CGSize(width: CGFloat(LocalConfiguration.current.screenWidthDp), height: CGFloat(LocalConfiguration.current.screenHeightDp))
        guard isEnabled else { return self }
        return onGloballyPositioned(file: file, line: line, column: column) { c in
            let f = c.layoutRect
            if frame.value != f { frame.value = f }
        }.drawWithContent { s in
            var safe = CGRect(x: bars.left, y: max(bars.top, page?.barHeight.value ?? 0), width: window.width - bars.left - bars.right, height: 0)
            safe.size.height = window.height - bars.bottom - safe.minY
            if let column = container?.frame, !column.isEmpty { safe = safe.intersection(column) }
            let reach = BackgroundExtensionLook.reach(frame.value, safe: safe, window: window)
            drawBackgroundExtension(s, reach)
            s.drawContent()
        }
    }
}

private func drawBackgroundExtension(_ s: ContentDrawScope, _ reach: (left: CGFloat, top: CGFloat, right: CGFloat, bottom: CGFloat)) {
    let w = s.size.width, h = s.size.height
    guard w > 0, h > 0, max(reach.left, reach.top, reach.right, reach.bottom) > 0 else { return }
    // The content and its mirror images, those that reach into `area`.
    func mirrored(_ area: CGRect) {
        for dx in [-1, 0, 1] where dx == 0 || (dx < 0 ? reach.left : reach.right) > 0 {
            for dy in [-1, 0, 1] where dy == 0 || (dy < 0 ? reach.top : reach.bottom) > 0 {
                guard area.intersects(CGRect(x: CGFloat(dx) * w, y: CGFloat(dy) * h, width: w, height: h)) else { continue }
                let x = s.origin.x + (dx > 0 ? w : 0), y = s.origin.y + (dy > 0 ? h : 0)
                s.withTransform({ t in
                    t = CGAffineTransform(translationX: -x, y: -y).concatenating(CGAffineTransform(scaleX: dx == 0 ? 1 : -1, y: dy == 0 ? 1 : -1))
                        .concatenating(CGAffineTransform(translationX: x, y: y)).concatenating(t)
                }) { s.drawContent() }
            }
        }
    }
    var from: CGFloat = 0
    for band in BackgroundExtensionLook.bands {
        let l = min(reach.left, band.to), t = min(reach.top, band.to), r = min(reach.right, band.to), b = min(reach.bottom, band.to)
        let il = min(reach.left, from), it = min(reach.top, from), ir = min(reach.right, from), ib = min(reach.bottom, from)
        let strips = [CGRect(x: -l, y: -it, width: l - il, height: h + it + ib), CGRect(x: w + ir, y: -it, width: r - ir, height: h + it + ib),
                      CGRect(x: -l, y: -t, width: w + l + r, height: t - it), CGRect(x: -l, y: h + ib, width: w + l + r, height: b - ib)]
        // Under half a point of sigma nothing is blurred, and nothing drawn offscreen.
        let radius = max(0, band.sigma - 0.5) / 0.57735, blur = radius > 0 ? RenderEffect.blur(radiusX: radius, radiusY: radius, edgeTreatment: .clamp) : nil
        for strip in strips where strip.width > 0.5 && strip.height > 0.5 {
            // Whole points of room: a layer that starts between pixels is resampled and leaves a hairline at the content's edge.
            let room = (2 * band.sigma).rounded(.up), area = strip.insetBy(dx: -room, dy: -room)
            guard let end = s.beginEffectLayer(blur, rect: area, shown: strip) else { continue }
            mirrored(area)
            end()
        }
        from = band.to
    }
}
#endif
